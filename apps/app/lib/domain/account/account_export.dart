import 'dart:convert';

/// The caller's data as `exportMyData` returned it (GDPR Art. 15/20), kept as plain JSON.
class AccountExport {
  AccountExport({required this.data});

  final Map<String, Object?> data;

  int get teamCount => _listLength(key: 'teams');

  int get noteCount => _listLength(key: 'notes');

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(data);

  int _listLength({required String key}) {
    final value = data[key];
    return value is List ? value.length : 0;
  }
}
