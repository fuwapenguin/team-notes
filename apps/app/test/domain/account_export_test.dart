import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:team_notes/domain/account/account_export.dart';

void main() {
  test('counts teams and notes and encodes as indented JSON', () {
    final export = AccountExport(
      data: {
        'uid': 'u1',
        'teams': [
          {'teamId': 't1'},
          {'teamId': 't2'},
        ],
        'notes': [
          {'noteId': 'n1'},
        ],
      },
    );
    expect(export.teamCount, 2);
    expect(export.noteCount, 1);
    expect(export.toPrettyJson(), contains('\n  "uid": "u1"'));
    expect(jsonDecode(export.toPrettyJson()), export.data);
  });

  test('counts zero when a list is missing or malformed', () {
    final export = AccountExport(data: {'teams': 'not a list'});
    expect(export.teamCount, 0);
    expect(export.noteCount, 0);
  });
}
