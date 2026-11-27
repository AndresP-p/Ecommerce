import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class AppUpdateTile extends StatefulWidget {
  const AppUpdateTile({super.key});

  static const repository = String.fromEnvironment('APP_RELEASE_REPOSITORY');
  static final configured = RegExp(r'^[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+$')
      .hasMatch(repository);

  @override
  State<AppUpdateTile> createState() => _AppUpdateTileState();
}

class _AppUpdateTileState extends State<AppUpdateTile> {
  static const _platform = MethodChannel('ec.edu.ecommerce/releases');
  late Future<Uri?> _release = _check();

  Future<Uri?> _check() async {
    final code = await _platform.invokeMethod<int>('versionCode');
    if (code == null) return null;
    final repo = AppUpdateTile.repository;
    final response = await http
        .get(
          Uri.https('api.github.com', '/repos/$repo/releases/latest'),
          headers: {'Accept': 'application/vnd.github+json'},
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) throw StateError('Release unavailable');
    final release = jsonDecode(response.body) as Map<String, dynamic>;
    final match = RegExp(r'^v\d+\.\d+\.\d+\+(\d+)$')
        .firstMatch(release['tag_name'] as String? ?? '');
    if (match == null || (int.tryParse(match[1]!) ?? 0) <= code) return null;
    for (final asset in release['assets'] as List<dynamic>) {
      if (asset['name'] != 'ecommerce-android.apk') continue;
      final uri = Uri.tryParse(asset['browser_download_url'] as String? ?? '');
      if (uri != null &&
          uri.scheme == 'https' &&
          uri.authority == 'github.com' &&
          uri.path.startsWith('/$repo/releases/download/'))
        return uri;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uri?>(
    future: _release,
    builder: (context, snapshot) {
      final download = snapshot.data;
      final checking = snapshot.connectionState != ConnectionState.done;
      return ListTile(
        leading: const Icon(Icons.system_update_alt),
        title: Text(switch ((checking, snapshot.hasError, download)) {
          (true, _, _) => 'Buscando actualización…',
          (_, true, _) => 'Reintentar búsqueda de actualizaciones',
          (_, _, final Uri _) => 'Nueva actualización disponible',
          _ => 'Buscar actualizaciones',
        }),
        subtitle: download == null ? null : const Text('Descargar APK'),
        onTap: checking
            ? null
            : () async {
                if (download == null) {
                  setState(() => _release = _check());
                  return;
                }
                try {
                  await _platform.invokeMethod<void>(
                    'openDownload',
                    download.toString(),
                  );
                } on PlatformException {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('No pudimos abrir la descarga.'),
                      ),
                    );
                  }
                }
              },
      );
    },
  );
}
