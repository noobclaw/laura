import 'package:flutter_test/flutter_test.dart';
import 'package:spin_mower_ios/play_orders.dart';

void main() {
  for (final pending in [true, false]) {
    test('delivered Play consumable is consumed even on redelivery, pending=$pending', () async {
      final calls = <String>[];
      await settleOrder(playConsumable: true, pendingCompletion: pending,
        consume: () async => calls.add('consume'), complete: () async => calls.add('complete'));
      expect(calls, ['consume']);
    });
    test('permanent purchase is completed only when required, pending=$pending', () async {
      final calls = <String>[];
      await settleOrder(playConsumable: false, pendingCompletion: pending,
        consume: () async => calls.add('consume'), complete: () async => calls.add('complete'));
      expect(calls, pending ? ['complete'] : isEmpty);
    });
  }
  test('failed Play consumption is surfaced for retry', () async {
    await expectLater(settleOrder(playConsumable: true, pendingCompletion: true,
      consume: () async => throw StateError('offline'), complete: () async => fail('unexpected completion')),
      throwsStateError);
  });
}
