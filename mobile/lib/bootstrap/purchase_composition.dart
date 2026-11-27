import 'package:http/http.dart' as http;

import 'local_shopping_path.dart';

import '../features/account/application/session.dart';
import '../features/account/infrastructure/http_accounts.dart';
import '../features/orders/application/purchase_confirmation.dart';
import '../features/orders/application/purchase_intents.dart';
import '../features/orders/infrastructure/http_card_payments.dart';
import '../features/orders/infrastructure/http_checkout.dart';
import '../features/orders/infrastructure/purchase_operation_id.dart';
import '../features/orders/infrastructure/sqlite_purchase_intents.dart';
import '../shared/http/api_endpoint.dart';

/// Owns the local purchase database; widgets receive only the use case.
final class PurchaseComposition {
  PurchaseComposition(this.client, this.endpoint, this.accounts);
  final http.Client client;
  final ApiEndpoint endpoint;
  final HttpAccounts accounts;
  Future<SqlitePurchaseIntents>? _opening;
  bool _closed = false;

  Future<PurchaseConfirmation> forSession(Session session) async {
    final buyer = await accounts.identify(session);
    if (_closed) throw const PurchaseStorageFailure();
    final store = await (_opening ??= _open());
    if (_closed) throw const PurchaseStorageFailure();
    return PurchaseConfirmation(
      checkout: HttpCheckout(client, endpoint),
      cardPayments: HttpCardPayments(client, endpoint),
      intents: store,
      scope: endpoint.route(['checkout']).resolve('.').toString(),
      buyerId: buyer,
      newOperationId: newPurchaseOperationId,
    );
  }

  Future<SqlitePurchaseIntents> _open() async {
    try {
      return await SqlitePurchaseIntents.open(await localShoppingPath());
    } catch (_) {
      _opening = null;
      throw const PurchaseStorageFailure();
    }
  }

  Future<void> close() async {
    _closed = true;
    final opening = _opening;
    if (opening == null) return;
    try {
      await (await opening).close();
    } on PurchaseStorageFailure {
      // Failed opening owns no database handle.
    }
  }
}
