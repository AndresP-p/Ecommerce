import 'package:ecommerce_mobile/shared/presentation/input_rules.dart';
import 'package:flutter/material.dart';

import '../../application/buyer_profile.dart';
import '../widgets/profile_photo.dart';
import '../widgets/delivery_address.dart';
import '../../../../shared/presentation/confirm_dialog.dart';
import '../../../../shared/presentation/section_panel.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({
    super.key,
    this.showAppBar = true,
    required this.signedIn,
    required this.busy,
    this.onSignIn,
    this.onSignOut,
    this.restoring = false,
    this.sessionNotice,
    this.onRetrySession,
    this.onViewOrders,
    this.onViewFavorites,
    this.loadProfile,
    this.saveName,
  });
  final bool signedIn, busy, restoring;
  final String? sessionNotice;
  final VoidCallback? onRetrySession;
  final VoidCallback? onSignIn, onSignOut;
  final VoidCallback? onViewOrders;
  final VoidCallback? onViewFavorites;
  final bool showAppBar;
  final Future<BuyerProfile> Function()? loadProfile;
  final Future<BuyerProfile> Function(String)? saveName;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  Future<void> _confirmSignOut(VoidCallback signOut) async {
    final accepted = await confirmAction(
      context,
      title: '¿Cerrar sesión?',
      message:
          'Tu carrito queda guardado. Para comprar o ver tus pedidos tendrás que iniciar sesión de nuevo.',
      confirmLabel: 'Cerrar sesión',
      destructive: true,
    );
    if (accepted && mounted) signOut();
  }

  Future<BuyerProfile>? _profile;
  final _nameForm = GlobalKey<FormState>();
  bool _editing = false;
  bool _saving = false;
  String? _saveError;
  Future<void> _save() async {
    final saveName = widget.saveName;
    if (_saving || saveName == null || !_nameForm.currentState!.validate()) {
      return;
    }
    _nameForm.currentState!.save();
  }

  Future<void> _submit(String name) async {
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final profile = await widget.saveName!(name.trim());
      if (!mounted) return;
      setState(() {
        _profile = Future.value(profile);
        _editing = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _saveError = 'No se pudo guardar el nombre. Inténtalo de nuevo.';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _profile = widget.loadProfile?.call();
  }

  @override
  void didUpdateWidget(AccountPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loadProfile == null || oldWidget.loadProfile == null) {
      _profile = widget.loadProfile?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AccountPage(
      :showAppBar,
      :signedIn,
      :busy,
      :restoring,
      :sessionNotice,
      :onRetrySession,
      :onSignIn,
      :onSignOut,
    ) = widget;
    return Scaffold(
      appBar: showAppBar ? AppBar(title: const Text('Cuenta')) : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              children: [
                if (restoring)
                  Semantics(
                    liveRegion: true,
                    child: const Text('Comprobando sesión…'),
                  ),
                if (sessionNotice != null) ...[
                  Semantics(liveRegion: true, child: Text(sessionNotice)),
                  if (onRetrySession != null)
                    TextButton(
                      onPressed: busy ? null : onRetrySession,
                      child: const Text('Reintentar sesión'),
                    ),
                ],
                if (!signedIn)
                  SectionPanel(
                    title: 'Acceso a tu cuenta',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('Inicia sesión o crea tu cuenta.'),
                        if (onSignIn != null) ...[
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: busy || restoring ? null : onSignIn,
                            child: const Text('Iniciar sesión'),
                          ),
                        ],
                      ],
                    ),
                  ),
                if (_profile != null)
                  SectionPanel(
                    title: 'Datos personales',
                    child: FutureBuilder<BuyerProfile>(
                      future: _profile,
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return TextButton(
                            onPressed: () => setState(() {
                              _profile = widget.loadProfile?.call();
                            }),
                            child: const Text('Reintentar carga de tus datos'),
                          );
                        }
                        final profile = snapshot.data;
                        if (profile == null) {
                          return const Text('Cargando tus datos…');
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ProfilePhoto(
                              key: ValueKey(profile.id),
                              buyerId: profile.id,
                            ),
                            if (profile.name case final name?)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 12,
                                  bottom: 16,
                                ),
                                child: Text(
                                  'Hola, $name',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall,
                                ),
                              ),
                            if (_editing)
                              Form(
                                key: _nameForm,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TextFormField(
                                      initialValue: profile.name,
                                      inputFormatters: InputRules.name,
                                      maxLength: 120,
                                      enabled: !_saving,
                                      textCapitalization:
                                          TextCapitalization.words,
                                      decoration: const InputDecoration(
                                        labelText: 'Nombre completo',
                                      ),
                                      validator: (value) {
                                        final name = value ?? '';
                                        if (name.trim().isEmpty) {
                                          return 'Ingresa tu nombre.';
                                        }
                                        if (name.length > 120) {
                                          return 'Usa hasta 120 caracteres.';
                                        }
                                        if (RegExp(r'[\x00-\x1f\x7f-\x9f]')
                                            .hasMatch(name)) {
                                          return 'Revisa los caracteres del nombre.';
                                        }
                                        return null;
                                      },
                                      onSaved: (value) => _submit(value!),
                                    ),
                                    if (_saveError case final error?)
                                      Semantics(
                                        liveRegion: true,
                                        child: Text(error),
                                      ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 8,
                                      children: [
                                        FilledButton(
                                          onPressed: _saving ? null : _save,
                                          child: Text(
                                            _saving
                                                ? 'Guardando…'
                                                : 'Guardar nombre',
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: _saving
                                              ? null
                                              : () => setState(() {
                                                  _editing = false;
                                                  _saveError = null;
                                                }),
                                          child: const Text('Cancelar'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              )
                            else if (profile.name case final name?)
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  _ProfileValue(
                                    label: 'Nombre completo',
                                    value: name,
                                  ),
                                  if (!_editing && widget.saveName != null)
                                    TextButton.icon(
                                      onPressed: busy
                                          ? null
                                          : () =>
                                                setState(() => _editing = true),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Editar nombre'),
                                    ),
                                ],
                              ),
                            if (profile.email case final email?) ...[
                              const SizedBox(height: 8),
                              _ProfileValue(
                                label: 'Correo electrónico',
                                value: email,
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),

                if (signedIn) ...[
                  if (widget.onViewFavorites != null) ...[
                    const SizedBox(height: 16),
                    SectionPanel(
                      title: 'Mis favoritos',
                      child: Row(
                        children: [
                          const Icon(
                            Icons.favorite_border,
                            size: 28,
                            color: Color(0xffb00020),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Lista de deseos',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  'Revisa tus calzados preferidos.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Color(0xff625f59),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          FilledButton.tonal(
                            onPressed: widget.onViewFavorites,
                            child: const Text('Ver favoritos'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FutureBuilder<BuyerProfile>(
                    future: _profile,
                    builder: (context, snapshot) {
                      final buyer = snapshot.data;
                      return buyer == null
                          ? const SizedBox.shrink()
                          : DeliveryAddress(
                              key: ValueKey(buyer.id),
                              buyerId: buyer.id,
                            );
                    },
                  ),
                  const SizedBox(height: 16),
                  const SectionPanel(
                    title: 'Atención al cliente',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.support_agent_outlined,
                              size: 24,
                              color: Color(0xff625f59),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Soporte directo UTA Calzado',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 6),
                        Text(
                          '• WhatsApp / Teléfono: +593 99 123 4567\n'
                          '• Correo: soporte@calzadoartesanal.ec\n'
                          '• Horario: Lun-Vie 08:30 - 18:00\n'
                          '• Garantía de cambio gratuito (7 días)',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: Color(0xff55524d),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (signedIn && onSignOut != null) ...[
                  const SizedBox(height: 16),
                  SectionPanel(
                    title: 'Sesión',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton.tonal(
                          onPressed: busy || _saving
                              ? null
                              : () => _confirmSignOut(onSignOut),
                          child: Text(
                            busy ? 'Cerrando sesión…' : 'Cerrar sesión',
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: busy || _saving
                              ? null
                              : () => _confirmSignOut(onSignOut),
                          child: Text(
                            busy
                                ? 'Cerrando sesión…'
                                : 'Cerrar sesión en todos los dispositivos',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileValue extends StatelessWidget {
  const _ProfileValue({required this.label, required this.value});

  final String label, value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelMedium),
      const SizedBox(height: 4),
      Text(value, style: Theme.of(context).textTheme.bodyLarge),
    ],
  );
}
