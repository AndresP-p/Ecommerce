import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../shared/presentation/input_rules.dart';
import '../../../../shared/presentation/section_panel.dart';

class DeliveryAddress extends StatefulWidget {
  const DeliveryAddress({super.key, required this.buyerId});

  final String buyerId;

  @override
  State<DeliveryAddress> createState() => _DeliveryAddressState();
}

class _DeliveryAddressState extends State<DeliveryAddress> {
  late Future<List<String>?> _address;

  String get _key => 'delivery_address:${widget.buyerId}';

  Future<List<String>?> _read() async {
    final address = await SharedPreferencesAsync().getStringList(_key);
    return address?.length == _fields.length ? address : null;
  }

  @override
  void initState() {
    super.initState();
    _address = _read();
  }

  Future<void> _edit(List<String>? current) async {
    final address = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (_) => _AddressForm(
          initial: current,
          save: (address) async {
            await SharedPreferencesAsync().setStringList(_key, address);
          },
        ),
      ),
    );
    if (mounted && address != null) {
      setState(() => _address = Future.value(address));
    }
  }

  @override
  Widget build(BuildContext context) => SectionPanel(
    title: 'Dirección de entrega',
    child: FutureBuilder<List<String>?>(
      future: _address,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Text('Cargando dirección…');
        }
        if (snapshot.hasError) {
          return TextButton(
            onPressed: () => setState(() {
              _address = _read();
            }),
            child: const Text('Reintentar carga de la dirección'),
          );
        }
        final address = snapshot.data;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (address == null)
              const Text('Todavía no tienes una dirección guardada.')
            else
              for (var index = 0; index < _fields.length; index++)
                if (address[index].isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('${_fields[index].label}: ${address[index]}'),
                  ),
            TextButton.icon(
              onPressed: () => _edit(address),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(
                address == null ? 'Agregar dirección' : 'Editar dirección',
              ),
            ),
          ],
        );
      },
    ),
  );
}

const _fields = [
  (label: 'Ciudad', limit: 60, hint: 'Ambato', required: true),
  (label: 'Provincia', limit: 60, hint: 'Tungurahua', required: true),
  (
    label: 'Calle principal y número',
    limit: 120,
    hint: 'Av. Los Chasquis #12-34',
    required: true,
  ),
  (
    label: 'Calle secundaria',
    limit: 120,
    hint: 'Río Guayllabamba',
    required: false,
  ),
  (
    label: 'Referencia',
    limit: 160,
    hint: 'Frente a la entrada principal',
    required: false,
  ),
];

final _letters = RegExp(r'\p{L}', unicode: true);
final _addressContent = RegExp(r'[\p{L}\p{N}]', unicode: true);

class _AddressForm extends StatefulWidget {
  const _AddressForm({required this.initial, required this.save});

  final List<String>? initial;
  final Future<void> Function(List<String>) save;

  @override
  State<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends State<_AddressForm> {
  final _form = GlobalKey<FormState>();
  final _values = List.filled(_fields.length, '');
  bool _saving = false;
  bool _saveFailed = false;

  Future<void> _submit() async {
    if (_saving || !_form.currentState!.validate()) return;
    _form.currentState!.save();
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      await widget.save(_values);
      if (mounted) Navigator.of(context).pop(_values);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveFailed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Dirección de entrega')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _form,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                for (var index = 0; index < _fields.length; index++)
                  _buildField(index),
                if (_saveFailed)
                  Semantics(
                    liveRegion: true,
                    child: const Text(
                      'No pudimos guardar la dirección. Inténtalo de nuevo.',
                    ),
                  ),
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: Text(_saving ? 'Guardando…' : 'Guardar dirección'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildField(int index) {
    final field = _fields[index];
    final locality = index < 2;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        initialValue: widget.initial?[index],
        enabled: !_saving,
        inputFormatters: locality ? InputRules.name : InputRules.addressLine,
        maxLength: field.limit,
        textCapitalization: locality
            ? TextCapitalization.words
            : TextCapitalization.sentences,
        textInputAction: index == _fields.length - 1
            ? TextInputAction.done
            : TextInputAction.next,
        decoration: InputDecoration(
          labelText: field.label,
          hintText: field.hint,
          helperText: field.required ? null : 'Opcional',
        ),
        validator: (value) {
          final text = (value ?? '').trim();
          if (text.isEmpty) {
            return field.required ? 'Completa este campo.' : null;
          }
          if (text.characters.length > field.limit) {
            return 'Usa hasta ${field.limit} caracteres.';
          }
          if (!(locality ? _letters : _addressContent).hasMatch(text)) {
            return locality
                ? 'Escribe el nombre con letras.'
                : 'Incluye letras o números.';
          }
          return null;
        },
        onSaved: (value) => _values[index] = value!.trim(),
      ),
    );
  }
}
