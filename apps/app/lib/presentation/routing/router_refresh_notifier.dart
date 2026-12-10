import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Refreshes after the frame: the router commits a redirect only then, so an earlier refresh drops the deep link.
class RouterRefreshNotifier extends ChangeNotifier {
  bool _scheduled = false;
  bool _disposed = false;

  void refresh() {
    if (_scheduled || _disposed) return;
    _scheduled = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _scheduled = false;
        if (!_disposed) notifyListeners();
      }, debugLabel: 'RouterRefreshNotifier.refresh')
      ..ensureVisualUpdate();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
