/// The exact bilingual title pair verified in the bundled recipe catalog.
String recipeTitleForDisplay(String title, String languageCode) {
  return switch ((title.trim().toLowerCase(), languageCode)) {
    ('banana bread', 'ms') => 'Roti Pisang',
    ('roti pisang', 'en') => 'Banana Bread',
    _ => title,
  };
}
