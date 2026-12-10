import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'sign_up_in_progress.g.dart';

/// Holds the router on sign-up until the profile is written, so a failed write is shown there.
@Riverpod(keepAlive: true)
class SignUpInProgress extends _$SignUpInProgress {
  @override
  bool build() => false;

  void start() => state = true;

  void finish() => state = false;
}
