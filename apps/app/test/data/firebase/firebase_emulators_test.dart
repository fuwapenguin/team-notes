import 'package:flutter_test/flutter_test.dart';
import 'package:team_notes/data/firebase/firebase_emulators.dart';
import 'package:team_notes/flavor_config.dart';

void main() {
  group('emulatorsInUse', () {
    const cases = [
      (useEmulators: false, requested: false, expected: false),
      (useEmulators: false, requested: true, expected: false),
      (useEmulators: true, requested: false, expected: false),
      (useEmulators: true, requested: true, expected: true),
    ];

    for (final c in cases) {
      test('useEmulators ${c.useEmulators} and requested ${c.requested} gives ${c.expected}', () {
        expect(emulatorsInUse(useEmulators: c.useEmulators, requested: c.requested), c.expected);
      });
    }
  });

  group('demoProjectWithoutEmulatorsError', () {
    test('a demo project without the emulators fails with a message naming the project and the fix', () {
      final error = demoProjectWithoutEmulatorsError(projectId: 'demo-team-notes', emulatorsInUse: false);

      expect(error, isA<StateError>());
      expect(error!.message, contains('demo-team-notes'));
      expect(error.message, contains('USE_EMULATOR=true'));
    });

    test('a demo project on the emulators is fine', () {
      expect(demoProjectWithoutEmulatorsError(projectId: 'demo-team-notes', emulatorsInUse: true), isNull);
    });

    test('a real project is fine with or without the emulators', () {
      expect(demoProjectWithoutEmulatorsError(projectId: 'team-notes-prod', emulatorsInUse: false), isNull);
      expect(demoProjectWithoutEmulatorsError(projectId: 'team-notes-prod', emulatorsInUse: true), isNull);
    });

    test('only the prefix counts, not a demo- elsewhere in the id', () {
      expect(demoProjectWithoutEmulatorsError(projectId: 'team-notes-demo-1', emulatorsInUse: false), isNull);
    });

    for (final flavor in Flavor.values) {
      test('the shipped ${flavor.name} flavor fails fast in a build that does not request the emulators', () {
        final config = FlavorConfig.of(flavor: flavor);
        final inUse = emulatorsInUse(useEmulators: config.useEmulators, requested: false);

        expect(demoProjectWithoutEmulatorsError(projectId: config.firebaseOptions.projectId, emulatorsInUse: inUse), isA<StateError>());
      });
    }
  });

  test('a debug test run requests the emulators by default, so the shipped flavors start', () {
    for (final flavor in Flavor.values) {
      final config = FlavorConfig.of(flavor: flavor);

      expect(usesLocalEmulators(config: config), isTrue);
      expect(emulatorMisconfiguration(config: config), isNull);
    }
  });
}
