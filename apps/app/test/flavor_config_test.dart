import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:team_notes/data/firebase/firebase_options_emulator.dart';
import 'package:team_notes/flavor_config.dart';

void main() {
  const titles = {Flavor.dev: 'Team Notes Dev', Flavor.staging: 'Team Notes Staging', Flavor.prod: 'Team Notes'};

  for (final flavor in Flavor.values) {
    test('the ${flavor.name} config carries its flavor and title and runs on the emulator project', () {
      final config = FlavorConfig.of(flavor: flavor);

      expect(config.flavor, flavor);
      expect(config.appTitle, titles[flavor]);
      expect(config.firebaseOptions, emulatorFirebaseOptions);
      expect(config.firebaseOptions.projectId, 'demo-team-notes');
      expect(config.useEmulators, isTrue);
    });
  }

  test('every flavor has its own title', () {
    expect(Flavor.values.map((flavor) => FlavorConfig.of(flavor: flavor).appTitle).toSet(), hasLength(Flavor.values.length));
  });

  test('a scope without a flavor override refuses to guess one', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(() => container.read(flavorConfigProvider), throwsA(isA<ProviderException>().having((error) => error.exception, 'exception', isA<StateError>())));
  });

  test('the override is what the scope reads', () {
    final container = ProviderContainer(overrides: [flavorConfigProvider.overrideWithValue(FlavorConfig.staging)]);
    addTearDown(container.dispose);

    expect(container.read(flavorConfigProvider), same(FlavorConfig.staging));
  });
}
