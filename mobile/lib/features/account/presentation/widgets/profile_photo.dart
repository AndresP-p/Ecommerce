import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfilePhoto extends StatefulWidget {
  const ProfilePhoto({super.key, required this.buyerId});

  final String buyerId;

  @override
  State<ProfilePhoto> createState() => _ProfilePhotoState();
}

class _ProfilePhotoState extends State<ProfilePhoto> {
  SharedPreferencesAsync get _storage => SharedPreferencesAsync();
  MemoryImage? _photo;
  bool _loading = true;

  String get _key => 'profile_photo:${widget.buyerId}';

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final value = await _storage.getString(_key);
      if (mounted && value != null) {
        _photo = MemoryImage(base64Decode(value));
      }
    } catch (_) {
      // An unavailable local photo leaves the fallback initials visible.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pick() async {
    setState(() => _loading = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxHeight: 512,
        maxWidth: 512,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (file == null || !mounted) return;
      if (await file.length() > 1024 * 1024) {
        throw const FormatException();
      }
      final data = await file.readAsBytes();
      final image = await decodeImageFromList(data);
      image.dispose();
      await _storage.setString(_key, base64Encode(data));
      if (mounted) setState(() => _photo = MemoryImage(data));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No pudimos guardar la foto. Elige otra imagen.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox.square(
      dimension: 96,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              shape: BoxShape.circle,
              border: Border.all(color: Theme.of(context).colorScheme.outline),
            ),
            clipBehavior: Clip.antiAlias,
            child: _photo == null
                ? _placeholder(context)
                : Image(
                    image: _photo!,
                    fit: BoxFit.cover,
                    semanticLabel: 'Foto de perfil',
                    errorBuilder: (context, _, _) => _placeholder(context),
                  ),
          ),
          PositionedDirectional(
            end: 7,
            bottom: 7,
            child: IconButton.filledTonal(
              tooltip: 'Cambiar foto de perfil',
              icon: const Icon(Icons.edit_outlined, size: 17),
              onPressed: _loading ? null : _pick,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _placeholder(BuildContext context) => Icon(
    Icons.person_outline_rounded,
    size: 42,
    color: Theme.of(context).colorScheme.onSurface,
    semanticLabel: 'Avatar de perfil',
  );
}
