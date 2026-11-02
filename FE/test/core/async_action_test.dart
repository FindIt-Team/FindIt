import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:findit/core/async_action.dart';

void main() {
  test('실행 중 중복 제출을 막고 dispose 후 알리지 않는다', () async {
    final model = AsyncAction();
    final completion = Completer<void>();
    var calls = 0;
    var notifications = 0;
    model.addListener(() => notifications++);
    final first = model.run(() async {
      calls++;
      await completion.future;
    });
    expect(model.isBusy, isTrue);
    expect(
      await model.run(() async {
        calls++;
      }),
      isFalse,
    );
    expect(calls, 1);

    model.dispose();
    final before = notifications;
    completion.complete();
    expect(await first, isFalse);
    expect(notifications, before);
  });

  test('실패 시 오류를 제공하고 다음 요청을 다시 실행할 수 있다', () async {
    final model = AsyncAction();
    addTearDown(model.dispose);
    expect(
      await model.run(() async {
        throw StateError('test');
      }),
      isFalse,
    );
    expect(model.error, isNotNull);
    expect(model.isBusy, isFalse);
    expect(await model.run(() async {}), isTrue);
    expect(model.error, isNull);
  });
}
