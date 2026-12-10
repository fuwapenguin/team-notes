import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

/// Whether the person asked the OS to reduce motion; animations then render their settled end state.
bool useReducedMotion() {
  final context = useContext();
  return MediaQuery.disableAnimationsOf(context);
}
