import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'package:findit/app/firebase_initializer.dart';
import 'package:findit/core/app_exception.dart';
import 'package:findit/features/items/controllers/item_form_controller.dart';
import 'package:findit/features/items/item.dart';
import 'package:findit/features/items/item_draft.dart';
import 'package:findit/features/items/item_service.dart';
import 'package:findit/main.dart' as app;

/// Manual SDK network fault probe. Uses the existing verified device session.
/// Only its newly generated scratch document is removed during cleanup.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kDebugMode || !const bool.fromEnvironment('FINDIT_LIVE_NETWORK_PROBE')) {
    debugPrint('[Live network] Disabled; opening FindIt.');
    app.main();
    return;
  }
  await initializeFirebase();
  final db = FirebaseFirestore.instance;
  db.settings = const Settings(host: '127.0.0.1:28080', sslEnabled: false);
  final service = _RecordingService();
  final controller = ItemFormController(service);
  final title = 'TEST ONLY - NETWORK ${DateTime.now().millisecondsSinceEpoch}';
  var passed = false;
  try {
    _check(Firebase.app().options.projectId == 'findit-340bc', 'project');
    final auth = FirebaseAuth.instance;
    await auth.currentUser?.reload();
    final user = auth.currentUser;
    _check(user != null && user.emailVerified, 'verified session');
    await user!.getIdToken(true);
    await _proxyMode('online');
    const previousTitle = String.fromEnvironment(
      'FINDIT_NETWORK_CLEANUP_TITLE',
    );
    if (previousTitle.isNotEmpty) {
      _check(
        RegExp(r'^TEST ONLY - NETWORK [0-9]{13}$').hasMatch(previousTitle),
        'previous scratch title',
      );
      final previous = await db
          .collection('items')
          .where('title', isEqualTo: previousTitle)
          .get(const GetOptions(source: Source.server));
      _check(previous.docs.length <= 1, 'single previous scratch');
      for (final document in previous.docs) {
        final data = document.data();
        _check(
          data['authorId'] == user.uid &&
              data['location'] == 'TEST ONLY - NETWORK PROBE',
          'previous scratch ownership and scope',
        );
        await service.delete(document.id);
        _check(
          await service.getItem(document.id) == null,
          'previous scratch absent',
        );
      }
      debugPrint('[Live network] PASS: previous scoped scratch absent.');
    }
    final online = await service
        .watchItems()
        .firstWhere((page) => !page.isFromCache)
        .timeout(const Duration(seconds: 30));
    _check(
      online.items.isNotEmpty,
      'at least one existing item for cache check',
    );
    final cachedId = online.items.first.id;

    await db.disableNetwork();
    final offline = await service.watchItems().first.timeout(
      const Duration(seconds: 10),
    );
    _check(offline.isFromCache, 'offline metadata');
    _check(
      offline.items.any((item) => item.id == cachedId),
      'cached item retained',
    );
    debugPrint('[Live network] PASS: offline cache retains existing item.');

    try {
      await service.getItem(cachedId);
      throw StateError('server-only read unexpectedly succeeded offline');
    } on AppException catch (error) {
      _check(
        error.code == AppErrorCode.unavailable,
        'server read error category',
      );
      _check(
        error.message.contains('인터넷 연결'),
        'server read connection message',
      );
    }
    debugPrint(
      '[Live network] PASS: server-only read reports connection error.',
    );

    // disableNetwork() alone did not block native transactions in this setup.
    // A local gRPC UNAVAILABLE response covers the transaction path as well.
    await db.enableNetwork();
    await _proxyMode('offline');
    final draft = ItemDraft(
      type: ItemType.lost,
      category: ItemCategory.other,
      title: title,
      description: 'Temporary SDK network recovery test. Not a real lost item.',
      location: 'TEST ONLY - NETWORK PROBE',
      occurredAt: DateTime.utc(2020),
      handoffInfo: 'TEST ONLY. No contact or handoff required.',
    );
    final first = await controller.save(authorId: user.uid, draft: draft);
    _check(
      !first && controller.savedItemId == null,
      'offline save not successful',
    );
    _check(!controller.action.isBusy, 'offline save releases busy state');
    _check(
      controller.action.error?.code == AppErrorCode.unavailable,
      'offline save connection error',
    );
    debugPrint(
      '[Live network] PASS: offline save fails without reporting success.',
    );

    await _proxyMode('online');
    await db.disableNetwork();
    await db.enableNetwork();
    final retry = await controller.save(authorId: user.uid, draft: draft);
    _check(retry && controller.savedItemId != null, 'retry successful');
    _check(
      service.ids.length == 2 && service.ids[0] == service.ids[1],
      'same document ID on retry',
    );
    _check(controller.action.error == null, 'retry clears error');
    final id = controller.savedItemId!;
    final created = await service.getItem(id);
    _check(
      created?.title == title && created?.authorId == user.uid,
      'server-confirmed retry content',
    );
    debugPrint(
      '[Live network] PASS: restored connection saves same document ID.',
    );

    _check(
      await controller.save(authorId: user.uid, draft: draft),
      'repeated save succeeds',
    );
    final repeated = await service.getItem(id);
    _check(repeated?.createdAt == created?.createdAt, 'createdAt preserved');
    final matches = await db
        .collection('items')
        .where('title', isEqualTo: title)
        .get(const GetOptions(source: Source.server));
    _check(matches.docs.length == 1, 'no duplicate document');
    debugPrint('[Live network] PASS: repeated save produces no duplicate.');
    passed = true;
  } on FirebaseException catch (error) {
    debugPrint('[Live network] FAIL: Firebase code=${error.code}');
  } catch (error) {
    debugPrint('[Live network] FAIL: $error');
  } finally {
    try {
      await _proxyMode('online');
      await db.enableNetwork();
      if (service.ids.isNotEmpty) {
        final id = service.ids.first!;
        final scratch = await service.getItem(id);
        if (scratch != null) {
          _check(
            scratch.title == title &&
                scratch.authorId == FirebaseAuth.instance.currentUser?.uid,
            'cleanup scope',
          );
          await service.delete(id);
          _check(await service.getItem(id) == null, 'scratch deleted');
        }
      }
      debugPrint('[Live network] PASS: SDK network enabled; scratch absent.');
    } catch (error) {
      passed = false;
      final reason = error is AppException
          ? '${error.code.name}: ${error.message}'
          : error is FirebaseException
          ? error.code
          : error is StateError
          ? error.message.toString()
          : error.runtimeType.toString();
      debugPrint('[Live network] FAIL: cleanup incomplete ($reason).');
    }
    controller.dispose();
  }
  debugPrint('[Live network] ${passed ? 'PASS' : 'FAIL'}: probe completed.');
  app.main();
}

void _check(bool condition, String label) {
  if (!condition) throw StateError(label);
}

Future<void> _proxyMode(String mode) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  try {
    final request = await client.postUrl(
      Uri.parse('http://127.0.0.1:28081/$mode'),
    );
    final response = await request.close();
    await response.drain<void>();
    _check(response.statusCode == 200, 'fault proxy control');
  } finally {
    client.close(force: true);
  }
}

class _RecordingService extends ItemService {
  final ids = <String?>[];
  @override
  Future<String> create({
    required String authorId,
    required ItemDraft draft,
    String? itemId,
  }) {
    ids.add(itemId);
    return super.create(authorId: authorId, draft: draft, itemId: itemId);
  }
}
