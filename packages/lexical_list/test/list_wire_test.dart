// A list in the compact form Lexical >= 0.51 writes with `toJSON(true)`:
// every property equal to its schema default is left out, and the derived
// ones (`tag`, `value`) too. The defaults are upstream 0.54's
// `listNodeSchema`: `listType` is an enum whose first member, `number`, is
// the default, with `ul`/`ol` read as aliases.
import 'dart:convert';

import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_list/lexical_list.dart';
import 'package:test/test.dart';

Map<String, Object?> _roundTrip(Map<String, Object?> json) =>
    LexicalEditor(nodes: listNodes).parseEditorState(json).toJson();

Map<String, Object?> _decode(String source) =>
    jsonDecode(source) as Map<String, Object?>;

String _full({required String listType, required String tag}) =>
    '{"root":{"children":[{"children":[{"children":[{"detail":0,"format":0,'
    '"mode":"normal","style":"","text":"x","type":"text","version":1}],'
    '"direction":null,"format":"","indent":0,"type":"listitem","value":1,'
    '"version":1}],"direction":null,"format":"","indent":0,'
    '"listType":"$listType","start":1,"tag":"$tag","textFormat":1600,'
    '"textStyle":">33o","type":"list","version":1}],"direction":null,'
    '"format":"","indent":0,"type":"root","version":1}}';

String _compact(String listTypeEntry) =>
    '{"root":{"children":[{"children":[{"children":[{"text":"x",'
    '"type":"text"}],"type":"listitem"}],$listTypeEntry"textFormat":1600,'
    '"textStyle":">33o","type":"list"}],"type":"root"}}';

void main() {
  test('a compact list without listType reads as a number list', () {
    // Upstream: facebook/lexical#8602 (compact export), canonical document
    // from Lexical 0.54.
    final full = _decode(_full(listType: 'number', tag: 'ol'));
    expect(_roundTrip(_decode(_compact(''))), full);
    expect(_roundTrip(full), full);
  });

  test('the legacy tag-form listType reads through its alias', () {
    expect(
      _roundTrip(_decode(_compact('"listType":"ul",'))),
      _decode(_full(listType: 'bullet', tag: 'ul')),
    );
    expect(
      _roundTrip(_decode(_compact('"listType":"ol",'))),
      _decode(_full(listType: 'number', tag: 'ol')),
    );
  });

  test('a listType outside the enum falls back to the default', () {
    expect(
      _roundTrip(_decode(_compact('"listType":"weird",'))),
      _decode(_full(listType: 'number', tag: 'ol')),
    );
  });

  test('bullet and check lists keep their type', () {
    expect(
      _roundTrip(_decode(_compact('"listType":"bullet",'))),
      _decode(_full(listType: 'bullet', tag: 'ul')),
    );
    expect(
      _roundTrip(_decode(_compact('"listType":"check",'))),
      _decode(_full(listType: 'check', tag: 'ul')),
    );
  });
}
