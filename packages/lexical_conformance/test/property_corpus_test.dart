import 'dart:convert';
import 'dart:io';

import 'package:lexical_conformance/lexical_conformance.dart';
import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

/// The wire contract, sampled from upstream's own serialization schemas.
///
/// `test/property/corpus.jsonl.gz` is written by `tool/fixtures/gen_property.mjs`:
/// for every node type, documents whose properties are drawn from the schema
/// the node declares in Lexical, canonicalized by real Lexical, each in two
/// encodings — the legacy `full` form every version reads, and the `compact`
/// form Lexical 0.51+ writes with `toJSON(true)`, which omits defaults and
/// derived fields. Both must decode to the same document.
///
/// The hand-written corpus mostly holds default values, and a dropped property
/// compares equal to its default; these samples mostly do not.
void main() {
  final cases = <String, List<(Map<String, Object?>, Map<String, Object?>)>>{};
  final bytes = File('test/property/corpus.jsonl.gz').readAsBytesSync();
  for (final line in const LineSplitter().convert(
    utf8.decode(gzip.decode(bytes)),
  )) {
    if (line.isEmpty) continue;
    final c = jsonDecode(line) as Map<String, Object?>;
    (cases[c['name']! as String] ??= []).add((
      c['full']! as Map<String, Object?>,
      c['compact']! as Map<String, Object?>,
    ));
  }

  test('the corpus covers every sampled type', () {
    expect(cases.keys, hasLength(19));
    expect(cases.values.fold<int>(0, (n, l) => n + l.length), 4085);
  });

  for (final MapEntry(key: type, value: samples) in cases.entries) {
    group(type, () {
      for (final (label, pick) in [
        ('full', (int i) => samples[i].$1),
        ('compact', (int i) => samples[i].$2),
      ]) {
        test('$label form decodes to the canonical document', () {
          final failures = <String>[];
          for (var i = 0; i < samples.length; i++) {
            final full = samples[i].$1;
            final encoded = createFullEditor()
                .parseEditorState(pick(i))
                .toJson();
            final difference = jsonFirstDifference(full, encoded);
            if (difference != null) failures.add('#$i $difference');
          }
          expect(
            failures,
            isEmpty,
            reason:
                '${failures.length} of ${samples.length} $type samples '
                'differ; first: ${failures.take(3).join(' | ')}',
          );
        });
      }
    });
  }
}
