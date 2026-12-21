/// How emphasis markers read the characters beside them.
///
/// Upstream: meta/lexical#9430, meta/lexical#9735 (`utils.ts` and
/// `@lexical/internal/isCjkCharacter` of Lexical 0.54). Import reads as the
/// CommonMark CJK-friendly amendment does, which is Lexical 0.54's default;
/// export writes for every reader in [_strictReaders], as Lexical 0.54's
/// default `'strict-commonmark'` export does.
library;

// CommonMark counts every character in the Unicode P (punctuation) and S
// (symbol) general categories as punctuation. Its Unicode whitespace is Zs
// plus tab, line feed, form feed and carriage return; a vertical tab, which
// Office writes for a soft line break, counts too, as commonmark.js,
// markdown-it and micromark read it. Readers read U+0000 as the U+FFFD that
// replaces it, a symbol.
final RegExp _punctuation = RegExp(r'^[\0\p{P}\p{S}]$', unicode: true);
final RegExp _whitespace = RegExp(r'^[\p{Zs}\t\n\v\f\r]$', unicode: true);

// Flanking classes as bits. CJK readers alone set the CJK and IVS bits.
const int _other = 0;
const int _punctuationClass = 1;
const int _cjkClass = 2;
const int _whitespaceClass = 4;
const int _ivsClass = 8;

// Ideographic variation selectors; before a marker, one counts as CJK.
final RegExp _ivs = RegExp(r'^[\u{e0100}-\u{e01ef}]$', unicode: true);
// The general-use variation selectors other than the emoji one: before a
// marker, the character it varies is read instead.
final RegExp _variationSelector = RegExp(r'^[\ufe00-\ufe0e]$');
// Quotation marks that U+FE01 asks to show full width, as CJK punctuation.
final RegExp _cjkQuote = RegExp('^[‘’“”]\$');

// The CJK characters of the CommonMark CJK-friendly amendment
// (https://github.com/tats-u/markdown-cjk-friendly): East Asian Width F, H
// and W, without the characters shown as emoji, and the Hangul script, as
// upstream's `isCjkCharacter` lists them.
final RegExp _cjk = RegExp(
  r'^[\u1100-\u11ff\u20a9\u2329\u232a\u2630-\u2637\u268a-\u268f\u2e80-\u2e99'
  r'\u2e9b-\u2ef3\u2f00-\u2fd5\u2ff0-\u303e\u3041-\u3096\u3099-\u30ff'
  r'\u3105-\u312f\u3131-\u318e\u3190-\u31e5\u31ef-\u321e\u3220-\u3247'
  r'\u3250-\ua48c\ua490-\ua4c6\ua960-\ua97c\uac00-\ud7a3\ud7b0-\ud7c6'
  r'\ud7cb-\ud7fb\uf900-\ufaff\ufe10-\ufe19\ufe30-\ufe52\ufe54-\ufe66'
  r'\ufe68-\ufe6b\uff01-\uffbe\uffc2-\uffc7\uffca-\uffcf\uffd2-\uffd7'
  r'\uffda-\uffdc\uffe0-\uffe6\uffe8-\uffee\u{16fe0}-\u{16fe4}'
  r'\u{16ff0}-\u{16ff6}\u{17000}-\u{18cda}\u{18cff}-\u{18d20}'
  r'\u{18d80}-\u{18df2}\u{18e00}-\u{19191}\u{191a0}-\u{191d2}'
  r'\u{1aff0}-\u{1aff3}\u{1aff5}-\u{1affb}\u{1affd}\u{1affe}'
  r'\u{1b000}-\u{1b128}\u{1b132}\u{1b150}-\u{1b152}\u{1b155}'
  r'\u{1b164}-\u{1b168}\u{1b170}-\u{1b2fb}\u{1d300}-\u{1d356}'
  r'\u{1d360}-\u{1d376}\u{1f1ae}\u{1f200}\u{1f202}\u{1f210}-\u{1f219}'
  r'\u{1f21b}-\u{1f22e}\u{1f230}\u{1f231}\u{1f237}\u{1f23b}'
  r'\u{1f240}-\u{1f248}\u{1f260}-\u{1f265}\u{1f7da}\u{20000}-\u{2fffd}'
  r'\u{30000}-\u{3fffd}]$',
  unicode: true,
);

/// How flanking sees [character]; `null` is the edge of the line, which
/// reads as whitespace. A character followed by a variation selector, from
/// [flankingBefore], reads as the character for CJK readers and as the
/// selector otherwise.
int _classify(String? character, bool cjk) {
  if (character == null || character.isEmpty) return _whitespaceClass;
  final last = character[character.length - 1];
  if (character.length > 1 && _variationSelector.hasMatch(last)) {
    final base = character.substring(0, character.length - 1);
    final baseClass = _classify(base, cjk);
    return !cjk || baseClass == _whitespaceClass
        ? _other
        : last == '\ufe01' && _cjkQuote.hasMatch(base)
        ? _cjkClass | _punctuationClass
        : baseClass & ~_ivsClass;
  }
  if (_whitespace.hasMatch(character)) return _whitespaceClass;
  final base = _punctuation.hasMatch(character) ? _punctuationClass : _other;
  // Nothing below U+1100 is CJK or an ideographic variation selector.
  return cjk && character.runes.first >= 0x1100
      ? base |
            (_cjk.hasMatch(character) ? _cjkClass : 0) |
            (_ivs.hasMatch(character) ? _ivsClass : 0)
      : base;
}

/// Whether [character] is a variation selector that flanking reads as the
/// character before it.
bool isVariationSelector(String? character) =>
    character != null && _variationSelector.hasMatch(character);

/// Whitespace or punctuation that is not CJK.
bool _isSpaceOrPunctuationClass(int characterClass) =>
    characterClass == _whitespaceClass ||
    (characterClass & (_punctuationClass | _cjkClass)) == _punctuationClass;

bool _isFlankedByClass(int primary, int secondary, bool isLeft) =>
    !_isSpaceOrPunctuationClass(primary) ||
    (primary != _whitespaceClass &&
        (_isSpaceOrPunctuationClass(secondary) ||
            (secondary & (isLeft ? _cjkClass | _ivsClass : _cjkClass)) != 0));

/// Whether a delimiter run can open and close emphasis.
typedef EmphasisSides = ({bool canOpen, bool canClose});

EmphasisSides _sides(String marker, int beforeClass, int afterClass) {
  final isLeft = _isFlankedByClass(afterClass, beforeClass, true);
  final isRight = _isFlankedByClass(beforeClass, afterClass, false);
  return marker == '_'
      ? (
          canOpen:
              isLeft && (!isRight || (beforeClass & _punctuationClass) > 0),
          canClose:
              isRight && (!isLeft || (afterClass & _punctuationClass) > 0),
        )
      : (canOpen: isLeft, canClose: isRight);
}

/// Whether a delimiter run of [marker] between [before] and [after] can open
/// and close emphasis, as import reads it; `_` opens or closes inside a word
/// only beside punctuation. `null` is the edge of the line.
/// https://spec.commonmark.org/0.31.2/#can-open-emphasis
EmphasisSides emphasisSides(String marker, String? before, String? after) =>
    _sides(marker, _classify(before, true), _classify(after, true));

// Readers built on micromark count U+2028, U+2029 and U+FEFF as whitespace,
// and without the CJK-friendly extension read a character outside the Basic
// Multilingual Plane one UTF-16 unit at a time, so as a letter.
// micromark-extension-cjk-friendly reads a variation selector after a U+0000,
// which micromark keeps apart as a U+FFFD, as the selector itself.
final RegExp _readOtherwiseByMicromark = RegExp(
  '^(?:[\u2028\u2029\ufeff]|\\x00[\ufe00-\ufe0e])\$',
);
bool _isReadOtherwiseByMicromark(String character) =>
    _readOtherwiseByMicromark.hasMatch(character);

typedef _Reader = int Function(String? character);

String? _asMicromarkReads(String? character) =>
    character == null || !_isReadOtherwiseByMicromark(character)
    ? character
    : character[0] == '\x00'
    // The selector after the U+0000.
    ? character.substring(1)
    : ' ';

int _readCjkFriendly(String? character) => _classify(character, true);
int _readMicromarkCjkFriendly(String? character) =>
    _classify(_asMicromarkReads(character), true);
int _readStrict(String? character) => _classify(character, false);
int _readMicromarkStrict(String? character) => _classify(
  character != null && character.length > 1
      ? 'a'
      : _asMicromarkReads(character),
  false,
);

// CJK-friendly readers read whatever strict readers read the same way, but
// for corner cases, so an export for strict readers is checked with both.
const List<_Reader> _strictReaders = [
  _readStrict,
  _readMicromarkStrict,
  _readCjkFriendly,
];
const List<_Reader> _strictAndMicromarkReaders = [
  _readStrict,
  _readMicromarkStrict,
  _readCjkFriendly,
  _readMicromarkCjkFriendly,
];

/// The readers export writes for that can read [a] and [b] differently.
List<_Reader> _readers(String? a, [String? b]) =>
    (a != null && _isReadOtherwiseByMicromark(a)) ||
        (b != null && _isReadOtherwiseByMicromark(b))
    ? _strictAndMicromarkReaders
    : _strictReaders;

/// Whether a delimiter run with [primary] on the side it faces (after it for
/// left-flanking, before it for right-flanking) and [secondary] on the other
/// side is flanking for every reader export writes for.
/// https://spec.commonmark.org/0.31.2/#left-flanking-delimiter-run
bool isPortablyFlankedBy(String? primary, String? secondary, bool isLeft) =>
    _readers(primary, secondary).every(
      (read) => _isFlankedByClass(read(primary), read(secondary), isLeft),
    );

/// [emphasisSides], for every reader export writes for.
EmphasisSides portableEmphasisSides(
  String marker,
  String? before,
  String? after,
) {
  var canOpen = true;
  var canClose = true;
  for (final read in _readers(before, after)) {
    final sides = _sides(marker, read(before), read(after));
    canOpen = canOpen && sides.canOpen;
    canClose = canClose && sides.canClose;
  }
  return (canOpen: canOpen, canClose: canClose);
}

/// Whether some reader export writes for reads [character] as a letter.
bool isLetterForSomeReader(String character) => _readers(
  character,
).any((read) => !_isSpaceOrPunctuationClass(read(character)));

/// The character (code point) that ends just before [index], as flanking
/// reads it: with the character before it when it is a variation selector,
/// which is the last character of [outside], what lies before the text, when
/// the selector starts it.
String? flankingBefore(String text, int index, [String? outside]) {
  final character = characterBefore(text, index);
  if (character == null || !isVariationSelector(character)) return character;
  final base = index > 1
      ? characterBefore(text, index - 1)
      : outside == null || outside.isEmpty
      ? null
      : characterBefore(outside, outside.length);
  return base == null ? character : base + character;
}

/// The character (code point) that starts at [index], if any.
String? characterAt(String text, int index) {
  if (index < 0 || index >= text.length) return null;
  final unit = text.codeUnitAt(index);
  if (_isHighSurrogate(unit) &&
      index + 1 < text.length &&
      _isLowSurrogate(text.codeUnitAt(index + 1))) {
    return text.substring(index, index + 2);
  }
  return text[index];
}

/// The character (code point) that ends just before [index], if any.
String? characterBefore(String text, int index) {
  if (index <= 0 || index > text.length) return null;
  if (index >= 2 &&
      _isLowSurrogate(text.codeUnitAt(index - 1)) &&
      _isHighSurrogate(text.codeUnitAt(index - 2))) {
    return text.substring(index - 2, index);
  }
  return text[index - 1];
}

bool _isHighSurrogate(int unit) => unit >= 0xd800 && unit <= 0xdbff;
bool _isLowSurrogate(int unit) => unit >= 0xdc00 && unit <= 0xdfff;

/// [character] as a decimal numeric character reference.
String toCharacterReference(String character) => '&#${character.runes.first};';
