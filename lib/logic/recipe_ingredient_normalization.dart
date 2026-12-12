import 'recipe_ingredient_unicode_data.dart';

// ECMAScript WhiteSpace and LineTerminator, as used by the recipe backend.
final _whitespace = RegExp(
  r'[\u0009-\u000d\u0020\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]+',
);
final _edgeWhitespace = RegExp(
  '^${_whitespace.pattern}|${_whitespace.pattern}\$',
);
final _beforeFinalSigma = RegExp(
  r'(?!\p{Case_Ignorable})\p{Cased}\p{Case_Ignorable}*$',
  unicode: true,
);
final _afterFinalSigma = RegExp(
  r'^\p{Case_Ignorable}*(?!\p{Case_Ignorable})\p{Cased}',
  unicode: true,
);

String trimRecipeIngredientName(String name) =>
    name.replaceAll(_edgeWhitespace, '');

/// Validation comparison only. Keep the original name in content and hashes.
String recipeIngredientDuplicateKey(String name) {
  final normalized = _normalizeCompatibility(name);
  final lowered = StringBuffer();
  var offset = 0;
  for (final scalar in normalized.runes) {
    final end = offset + (scalar > 0xffff ? 2 : 1);
    if (scalar == 0x03a3 &&
        _beforeFinalSigma.hasMatch(normalized.substring(0, offset)) &&
        !_afterFinalSigma.hasMatch(normalized.substring(end))) {
      lowered.writeCharCode(0x03c2);
    } else {
      lowered.write(
        ingredientUnicodeLowercase[scalar] ?? String.fromCharCode(scalar),
      );
    }
    offset = end;
  }
  return lowered.toString().replaceAll(_whitespace, ' ');
}

String _normalizeCompatibility(String text) {
  final ordered = <int>[];
  const hangulBase = 0xac00;
  const leadBase = 0x1100;
  const vowelBase = 0x1161;
  const trailBase = 0x11a7;
  const trails = 28;
  const vowels = 21;
  const syllablesPerLead = vowels * trails;
  const syllables = 19 * syllablesPerLead;

  for (final scalar in text.runes) {
    final hangul = scalar - hangulBase;
    if (hangul >= 0 && hangul < syllables) {
      ordered.add(leadBase + hangul ~/ syllablesPerLead);
      ordered.add(vowelBase + (hangul % syllablesPerLead) ~/ trails);
      if (hangul % trails != 0) ordered.add(trailBase + hangul % trails);
      continue;
    }
    final expanded = ingredientUnicodeDecomposition[scalar]?.runes ?? [scalar];
    for (final part in expanded) {
      final order = ingredientUnicodeCombiningClass[part] ?? 0;
      var position = ordered.length;
      while (order != 0 &&
          position > 0 &&
          (ingredientUnicodeCombiningClass[ordered[position - 1]] ?? 0) >
              order) {
        position--;
      }
      ordered.insert(position, part);
    }
  }

  final result = <int>[];
  var starter = -1;
  var previousOrder = 0;
  for (final part in ordered) {
    final order = ingredientUnicodeCombiningClass[part] ?? 0;
    if (starter >= 0 && (previousOrder == 0 || previousOrder < order)) {
      final first = result[starter];
      final lead = first - leadBase;
      final vowel = part - vowelBase;
      final syllable = first - hangulBase;
      final trail = part - trailBase;
      final int? composite;
      if (lead >= 0 && lead < 19 && vowel >= 0 && vowel < vowels) {
        composite = hangulBase + (lead * vowels + vowel) * trails;
      } else if (syllable >= 0 &&
          syllable < syllables &&
          syllable % trails == 0 &&
          trail > 0 &&
          trail < trails) {
        composite = first + trail;
      } else {
        composite = ingredientUnicodeComposition[first * 0x110000 + part];
      }
      if (composite != null) {
        result[starter] = composite;
        continue;
      }
    }
    if (order == 0) starter = result.length;
    result.add(part);
    previousOrder = order;
  }
  return String.fromCharCodes(result);
}
