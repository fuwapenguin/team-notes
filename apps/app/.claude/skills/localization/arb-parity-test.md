# ARB parity test

Put this at `test/localization/arb_parity_test.dart`. It runs in `flutter test`, so CI and the
pre-push hook enforce parity for every change, by a person or by Claude.

`gen-l10n` does not fail when a key is missing from a locale; it silently falls back to the
template. This test makes the gap loud. It compares message keys only: `@`-metadata blocks
legitimately differ (placeholder metadata is required on the template, optional elsewhere).

Set `templateLocale` to the locale in `l10n.yaml`'s `template-arb-file`.

```dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const arbDir = 'lib/localization';
const templateLocale = 'en'; // must match template-arb-file in l10n.yaml

Set<String> messageKeys(File file) {
  final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  return decoded.keys.where((k) => !k.startsWith('@')).toSet();
}

void main() {
  final arbFiles = Directory(arbDir)
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.arb'))
      .toList();
  final template = arbFiles.singleWhere(
    (f) => f.uri.pathSegments.last == 'app_$templateLocale.arb',
  );
  final templateKeys = messageKeys(template);

  for (final file in arbFiles.where((f) => f != template)) {
    final name = file.uri.pathSegments.last;

    test('$name exposes the same message keys as the template', () {
      final keys = messageKeys(file);
      final missing = templateKeys.difference(keys).toList()..sort();
      final orphans = keys.difference(templateKeys).toList()..sort();

      expect(
        missing,
        isEmpty,
        reason: 'In the template but missing from $name; users of that locale silently '
            'see the template text. Add each key, then run flutter gen-l10n:\n  '
            '${missing.join('\n  ')}',
      );
      expect(
        orphans,
        isEmpty,
        reason: 'In $name but not in the template, so no getter is generated. Add them to '
            'the template or remove them:\n  ${orphans.join('\n  ')}',
      );
    });
  }
}
```

The `check-arb-parity` Stop hook in the library does the same comparison in-session, so the gap is
fixed before the turn ends rather than at push time.
