import 'package:flutter/services.dart';

abstract final class InputRules {
  static final name = [_allow(r"[\p{L}\p{M} '\-’]")];
  static final email = [
    FilteringTextInputFormatter.deny(RegExp(r'[\s\x00-\x1f\x7f-\x9f]')),
  ];
  static final password = [
    FilteringTextInputFormatter.deny(RegExp(r'[\x00-\x1f\x7f-\x9f]')),
  ];
  static final search = [_allow(r"[\p{L}\p{M}\p{N} _\-]")];
  static final code = [_allow(r'[a-zA-Z0-9_\-]')];
  static final reference = [_allow(r'[a-zA-Z0-9 _\-]')];
  static final addressLine = [_allow(r"[\p{L}\p{M}\p{N} .,'’#()°º/\-]")];
  static final digits = [FilteringTextInputFormatter.digitsOnly];
  static final expiry = [_allow(r'[0-9/]')];

  static TextInputFormatter _allow(String pattern) =>
      FilteringTextInputFormatter.allow(RegExp(pattern, unicode: true));
}
