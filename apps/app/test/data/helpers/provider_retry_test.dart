import 'package:flutter_test/flutter_test.dart';
import 'package:team_notes/data/helpers/provider_retry.dart';
import 'package:team_notes/domain/exceptions/app_exceptions.dart';
import 'package:team_notes/domain/exceptions/auth_exceptions.dart';
import 'package:team_notes/domain/exceptions/team_exceptions.dart';

void main() {
  test('never retries a refusal, a missing team or an ended session', () {
    expect(tnProviderRetry(0, PermissionDeniedException()), isNull);
    expect(tnProviderRetry(0, TeamNotFoundException()), isNull);
    expect(tnProviderRetry(0, UserNotAuthenticatedException()), isNull);
  });

  test('retries a network failure with backoff, then gives up', () {
    final first = tnProviderRetry(0, NetworkUnavailableException());
    final later = tnProviderRetry(3, NetworkUnavailableException());
    expect(first, isNotNull);
    expect(later! > first!, isTrue);
    expect(tnProviderRetry(10, NetworkUnavailableException()), isNull);
  });
}
