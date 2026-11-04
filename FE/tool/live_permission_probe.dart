import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'package:findit/app/firebase_initializer.dart';
import 'package:findit/main.dart' as app;

/// Explicitly enabled manual probe using the device's existing signed-in session.
/// No passwords, tokens, account identifiers, or document identifiers are logged.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kDebugMode ||
      !const bool.fromEnvironment('FINDIT_LIVE_PERMISSION_PROBE')) {
    debugPrint('[Live permissions] Disabled; opening FindIt.');
    app.main();
    return;
  }
  try {
    await initializeFirebase();
    if (Firebase.app().options.projectId != 'findit-340bc') {
      throw StateError('Unexpected project');
    }
    final auth = FirebaseAuth.instance;
    await auth.currentUser?.reload();
    final user = auth.currentUser;
    if (user == null || !user.emailVerified) {
      throw StateError('A verified signed-in test account is required');
    }
    await user.getIdToken(true);
    final db = FirebaseFirestore.instance;
    final matches = await db
        .collection('items')
        .where('title', isEqualTo: 'TEST ONLY - LOST WALLET 1104')
        .get(const GetOptions(source: Source.server));
    if (matches.docs.length != 1) {
      throw StateError('Exactly one named test document is required');
    }
    final target = matches.docs.single;
    final before = target.data();
    if (before['authorId'] == user.uid ||
        before['location'] != 'TEST LOCATION - not a real lost item' ||
        before['status'] != 'OPEN') {
      throw StateError(
        'Target must be the other account\'s open test document',
      );
    }
    await _expectDenied(
      'foreign update',
      () => target.reference.update({
        'description': before['description'],
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
    await _expectDenied(
      'foreign complete',
      () => target.reference.update({
        'status': 'COMPLETED',
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
    await _expectDenied('foreign delete', target.reference.delete);
    final after = await target.reference.get(
      const GetOptions(source: Source.server),
    );
    if (!after.exists || !mapEquals(before, after.data())) {
      throw StateError('Test document unexpectedly changed');
    }
    debugPrint(
      '[Live permissions] PASS: all 3 writes denied; document unchanged.',
    );
  } on FirebaseException catch (error) {
    debugPrint('[Live permissions] FAIL: Firebase code=${error.code}');
  } catch (error) {
    debugPrint('[Live permissions] FAIL: $error');
  }
  app.main();
}

Future<void> _expectDenied(
  String label,
  Future<void> Function() operation,
) async {
  try {
    await operation().timeout(const Duration(seconds: 20));
  } on FirebaseException catch (error) {
    if (error.code == 'permission-denied') {
      debugPrint('[Live permissions] PASS: $label permission-denied');
      return;
    }
    rethrow;
  }
  throw StateError('$label was unexpectedly allowed; remaining writes aborted');
}
