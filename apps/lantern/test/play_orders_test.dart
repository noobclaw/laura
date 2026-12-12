import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:lantern/play_orders.dart';

void main() {
  for (final status in PurchaseStatus.values) {
    test('Google Play ${status.name} delivery waits for a durable grant', () async {
      final queue = PlayConsumables();
      final order = PurchaseDetails(productID: PlayConsumables.ids.first,
        verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: 'token', source: 'google_play'),
        transactionDate: null, status: status);
      final events = <String>[];
      queue.receive(order, (id, token) => events.add('deliver:$token'));
      final paid = status == PurchaseStatus.purchased || status == PurchaseStatus.restored;
      expect(events, paid ? ['deliver:token'] : isEmpty);
      final state = {'hints': 10, 'blasts': 0, 'done': ['token']};
      await queue.finish('token', {'done': []}, (_) async => fail('unconfirmed grant'), (_) async => fail('early consume'));
      if (paid) {
        await expectLater(queue.finish('token', state, (_) async => throw StateError('disk full'),
          (_) async => fail('consumed before save')), throwsStateError);
      }
      await queue.finish('token', state, (_) async => events.add('save'), (_) async => events.add('consume'));
      await queue.finish('token', state, (_) async => fail('duplicate save'), (_) async => fail('duplicate consume'));
      expect(events, paid ? ['deliver:token', 'save', 'consume'] : isEmpty);
    });
  }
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
