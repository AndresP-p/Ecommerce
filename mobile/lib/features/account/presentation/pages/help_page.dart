import 'package:flutter/material.dart';

class HelpPage extends StatelessWidget {
  const HelpPage({super.key, required this.onCopyDiagnostics});
  final Future<void> Function() onCopyDiagnostics;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ayuda')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Si algo falla, copia el diagnóstico para compartirlo con atención al cliente. Solo incluye tipos de fallo y fechas de esta sesión.',
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              var copied = false;
              try {
                await onCopyDiagnostics();
                copied = true;
              } catch (_) {
                // Clipboard failure must remain visible to the user.
              }
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    copied
                        ? 'Diagnóstico copiado. Puedes pegarlo al pedir ayuda.'
                        : 'No pudimos copiar el diagnóstico. Inténtalo de nuevo.',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.copy_outlined),
            label: const Text('Copiar diagnóstico'),
          ),
        ],
      ),
    ),
  );
}
