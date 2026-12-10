// GENERATED CODE - DO NOT MODIFY BY HAND

// dart format width=80

part of 'tn_team_service.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(tnTeamService)
final tnTeamServiceProvider = TnTeamServiceProvider._();

final class TnTeamServiceProvider
    extends $FunctionalProvider<TnTeamService, TnTeamService, TnTeamService>
    with $Provider<TnTeamService> {
  TnTeamServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tnTeamServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tnTeamServiceHash();

  @$internal
  @override
  $ProviderElement<TnTeamService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  TnTeamService create(Ref ref) {
    return tnTeamService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TnTeamService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TnTeamService>(value),
    );
  }
}

String _$tnTeamServiceHash() => r'4765d4959789729b74876d110c414676db6dddef';

/// The signed-in person's teams; rebuilt on every sign-in, sign-out and account switch.

@ProviderFor(userTeams)
final userTeamsProvider = UserTeamsProvider._();

/// The signed-in person's teams; rebuilt on every sign-in, sign-out and account switch.

final class UserTeamsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Team>>,
          List<Team>,
          Stream<List<Team>>
        >
    with $FutureModifier<List<Team>>, $StreamProvider<List<Team>> {
  /// The signed-in person's teams; rebuilt on every sign-in, sign-out and account switch.
  UserTeamsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'userTeamsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$userTeamsHash();

  @$internal
  @override
  $StreamProviderElement<List<Team>> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<List<Team>> create(Ref ref) {
    return userTeams(ref);
  }
}

String _$userTeamsHash() => r'68cdf86249a3d76dfad6ee641ade61f457471b07';

@ProviderFor(team)
final teamProvider = TeamFamily._();

final class TeamProvider
    extends $FunctionalProvider<AsyncValue<Team?>, Team?, Stream<Team?>>
    with $FutureModifier<Team?>, $StreamProvider<Team?> {
  TeamProvider._({
    required TeamFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'teamProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$teamHash();

  @override
  String toString() {
    return r'teamProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<Team?> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<Team?> create(Ref ref) {
    final argument = this.argument as String;
    return team(ref, teamId: argument);
  }

  @override
  bool operator ==(Object other) {
    return other is TeamProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$teamHash() => r'646465a7e51b1affaf3238611c7d0774f7b324e3';

final class TeamFamily extends $Family
    with $FunctionalFamilyOverride<Stream<Team?>, String> {
  TeamFamily._()
    : super(
        retry: null,
        name: r'teamProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  TeamProvider call({required String teamId}) =>
      TeamProvider._(argument: teamId, from: this);

  @override
  String toString() => r'teamProvider';
}
