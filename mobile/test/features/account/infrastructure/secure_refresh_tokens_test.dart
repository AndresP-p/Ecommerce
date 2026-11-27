import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:ecommerce_mobile/features/account/infrastructure/secure_refresh_tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test(
    'secure adapter isolates server prefixes and clears only its own token',
    () async {
      final store = SecureRefreshTokens();
      await store.write('https://shop.example/api/', 'first-refresh');
      await store.write('https://shop.example/other/api/', 'second-refresh');
      expect(await store.read('https://shop.example/api/'), 'first-refresh');
      expect(await store.read('https://other.example/api/'), isNull);
      final values = await const FlutterSecureStorage().readAll();
      expect(values.length, 2);
      expect(values.values.toSet(), {'first-refresh', 'second-refresh'});
      await store.clear('https://shop.example/api/');
      expect(await store.read('https://shop.example/api/'), isNull);
      expect(
        await store.read('https://shop.example/other/api/'),
        'second-refresh',
      );
    },
  );
}
