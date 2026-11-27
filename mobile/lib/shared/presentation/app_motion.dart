import 'package:flutter/widgets.dart';

/// One motion policy; OS reduced-motion settings override all authored effects.
abstract final class AppMotion {
  static Duration feedback(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 140);
  static Duration stateChange(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 200);
}
