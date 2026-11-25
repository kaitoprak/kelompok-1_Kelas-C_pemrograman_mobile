import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/domain/media_entry.dart';

/// The field list of a `function <name>() { return [ ... ]; }` in
/// firestore.rules.
List<String> _rulesFieldList(String rules, String function) {
  final match = RegExp(
    'function $function\\(\\) \\{\\s*return \\[([^\\]]*)\\];',
  ).firstMatch(rules);
  expect(match, isNotNull, reason: '$function() not found in firestore.rules');
  return RegExp("'([a-z_]+)'")
      .allMatches(match!.group(1)!)
      .map((m) => m.group(1)!)
      .toList();
}

void main() {
  final rules = File('firestore.rules').readAsStringSync();

  test('firestore.rules accepts exactly the fields MediaEntry.toMap() '
      'writes', () {
    final written = MediaEntry(
      type: MediaType.book,
      title: 'Dune',
      status: MediaStatus.completed,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    ).toMap().keys.where((key) => key != 'id').toSet();
    expect(_rulesFieldList(rules, 'mediaFields').toSet(), written);
  });

  test('firestore.rules lists every media type and status', () {
    for (final type in MediaType.values) {
      expect(rules, contains("'${type.name}'"));
    }
    final statusList = RegExp(r'data\.status in \[([^\]]*)\]')
        .firstMatch(rules)!
        .group(1)!;
    for (final status in MediaStatus.values) {
      expect(statusList, contains("'${status.name}'"), reason: status.name);
    }
  });
}
