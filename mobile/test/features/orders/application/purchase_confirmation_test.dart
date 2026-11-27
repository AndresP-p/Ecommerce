import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/account/application/session.dart';
import 'package:ecommerce_mobile/features/orders/application/checkout.dart';
import 'package:ecommerce_mobile/features/orders/application/purchase_confirmation.dart';
import 'package:ecommerce_mobile/features/orders/application/purchase_intents.dart';

void main() {
  const scope = 'https://shop.example/api';
  const operation = '4a2b581d-3bd3-41ba-8a30-c77155701983';
  const session = Session('access', 'refresh', 3600);
  final quote = CheckoutQuote(
    currency: 'USD',
    precision: 2,
    untaxed: 20,
    tax: 3,
    total: 23,
    acceptanceToken: 'accepted',
    expiresAt: DateTime.utc(2030),
  );
  PurchaseConfirmation service(_Store store, _Checkout checkout) =>
      PurchaseConfirmation(
        checkout: checkout,
        intents: store,
        scope: scope,
        buyerId: 'alice',
        newOperationId: () => operation,
        now: () => DateTime.utc(2026),
      );

  test(
    'only confirmed terminal acknowledgement requests durable cart consumption',
    () async {
      for (final state in [CheckoutState.confirmed, CheckoutState.rejected]) {
        final store = _Store();
        final useCase = service(store, _Checkout());
        await useCase.confirm(session, [const CheckoutLine(7, 2)], quote);
        final saved = store.saved!;
        final outcome = CheckoutOutcome(
          saved.operationId,
          state,
          receipt: state == CheckoutState.confirmed
              ? const CheckoutReceipt(42, 'S0042', 'sale')
              : null,
        );
        expect(await useCase.acknowledge(saved, outcome), isTrue);
        expect(store.consumeRequested, state == CheckoutState.confirmed);
      }
    },
  );

  test('resuming the same cart preserves the saved key instead of allocating another purchase', () async {
    const savedKey = '4a2b581d-3bd3-41ba-8a30-c77155701984';
    final store = _Store()
      ..saved = PurchaseIntent(scope, 'alice', savedKey, [
        const CheckoutLine(7, 2),
      ]);
    final checkout = _Checkout();
    final outcome = await service(
      store,
      checkout,
    ).confirm(session, [const CheckoutLine(7, 2)], quote);
    expect(outcome.operationId, savedKey);
    expect(checkout.operation, savedKey);
  });
  test('an expired quote never reserves or sends a purchase', () async {
    final store = _Store();
    final checkout = _Checkout();
    final expired = CheckoutQuote(
      currency: 'USD',
      precision: 2,
      untaxed: 20,
      tax: 3,
      total: 23,
      acceptanceToken: 'expired',
      expiresAt: DateTime.utc(2025),
    );
    await expectLater(
      service(
        store,
        checkout,
      ).confirm(session, [const CheckoutLine(7, 2)], expired),
      throwsA(
        isA<CheckoutFailure>().having(
          (error) => error.kind,
          'kind',
          CheckoutFailureKind.reviewRequired,
        ),
      ),
    );
    expect(store.saved, isNull);
    expect(checkout.confirmations, 0);
  });
  test(
    'confirmation waits for durable reservation and keeps uncertain intent',
    () async {
      final store = _Store()..gate = Completer<void>();
      final checkout = _Checkout();
      final result = service(
        store,
        checkout,
      ).confirm(session, [const CheckoutLine(7, 2)], quote);
      await Future<void>.delayed(Duration.zero);
      expect(checkout.confirmations, 0);
      store.gate!.complete();
      expect((await result).state, CheckoutState.pending);
      expect(store.saved!.operationId, operation);
      expect(checkout.operation, operation);
    },
  );
  test(
    'failed storage sends nothing and another pending cart cannot be replaced',
    () async {
      final store = _Store()..fail = true;
      final checkout = _Checkout();
      await expectLater(
        service(
          store,
          checkout,
        ).confirm(session, [const CheckoutLine(7, 2)], quote),
        throwsA(isA<PurchaseStorageFailure>()),
      );
      expect(checkout.confirmations, 0);
      store.fail = false;
      store.saved = PurchaseIntent(scope, 'alice', operation, [
        const CheckoutLine(9, 1),
      ]);
      await expectLater(
        service(
          store,
          checkout,
        ).confirm(session, [const CheckoutLine(7, 2)], quote),
        throwsA(isA<PurchaseInProgress>()),
      );
      expect(checkout.confirmations, 0);
      expect(store.saved!.lines.single.productId, 9);
    },
  );
  test(
    'a second tap cannot issue another confirmation while first is active',
    () async {
      final store = _Store()..gate = Completer<void>();
      final checkout = _Checkout();
      final useCase = service(store, checkout);
      final first = useCase.confirm(session, [const CheckoutLine(7, 2)], quote);
      await expectLater(
        useCase.confirm(session, [const CheckoutLine(7, 2)], quote),
        throwsA(isA<PurchaseBusy>()),
      );
      store.gate!.complete();
      await first;
      expect(checkout.confirmations, 1);
    },
  );
  test(
    'pending acknowledgement cannot erase the persisted operation',
    () async {
      final store = _Store();
      final checkout = _Checkout();
      final useCase = service(store, checkout);
      final result = await useCase.confirm(session, [
        const CheckoutLine(7, 2),
      ], quote);
      await expectLater(
        useCase.acknowledge(store.saved!, result),
        throwsArgumentError,
      );
      expect(store.saved, isNotNull);
    },
  );
}

final class _Store implements PurchaseIntents {
  PurchaseIntent? saved;
  Completer<void>? gate;
  bool fail = false;
  bool? consumeRequested;
  @override
  Future<PurchaseIntent?> read(String scope, String buyerId) async => saved;
  @override
  Future<PurchaseIntent> reserve(PurchaseIntent proposed) async {
    await gate?.future;
    if (fail) throw const PurchaseStorageFailure();
    return saved ??= proposed;
  }

  @override
  Future<bool> clear(
    PurchaseIntent acknowledged, {
    bool consumeCart = false,
  }) async {
    consumeRequested = consumeCart;
    saved = null;
    return true;
  }
}

final class _Checkout implements Checkout {
  int confirmations = 0;
  String? operation;
  @override
  Future<CheckoutOutcome> confirm(
    Session session,
    String operationId,
    List<CheckoutLine> lines,
    String acceptanceToken, {
    String? stripeSessionId,
  }) async {
    confirmations++;
    operation = operationId;
    return CheckoutOutcome(operationId, CheckoutState.pending);
  }

  @override
  Future<CheckoutQuote> quote(Session session, List<CheckoutLine> lines) =>
      throw UnimplementedError();
  @override
  Future<CheckoutOutcome> retry(Session session, String operationId) =>
      throw UnimplementedError();
  @override
  Future<CheckoutOutcome?> status(Session session, String operationId) =>
      throw UnimplementedError();
}
