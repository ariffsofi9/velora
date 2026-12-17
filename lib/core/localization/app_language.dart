import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLanguage {
  AppLanguage._();

  static const preferenceKey = 'velora.language';
  static const supportedLocales = [Locale('en'), Locale('ms')];
  static final locale = ValueNotifier<Locale?>(null);
  static bool _saving = false;
  static Locale? _guestLocale;

  static void restoreGuestImmediately() {
    locale.value = _guestLocale;
  }

  static String accountPreferenceKey(String uid) =>
      '$preferenceKey.account.$uid';

  static bool isSupported(String? code) => code == 'en' || code == 'ms';

  static String label(BuildContext context, String en, String ms) =>
      Localizations.localeOf(context).languageCode == 'ms' ? ms : en;

  static String? selectedCode(SharedPreferences preferences) {
    final code = preferences.getString(preferenceKey);
    return isSupported(code) ? code : null;
  }

  static Future<bool> rememberAccount(
    SharedPreferences preferences,
    String uid,
    String code,
  ) async {
    if (uid.isEmpty || !isSupported(code)) return false;
    return preferences.setString(accountPreferenceKey(uid), code);
  }

  static void restoreAccount(SharedPreferences preferences, String uid) {
    final code = preferences.getString(accountPreferenceKey(uid));
    locale.value = isSupported(code) ? Locale(code!) : null;
  }

  static Future<void> restoreOrInitializeAccount(
    SharedPreferences preferences,
    String uid, {
    required bool Function() isCurrent,
  }) async {
    if (!isCurrent()) return;
    final guestCode = selectedCode(preferences);
    _guestLocale = guestCode == null ? null : Locale(guestCode);
    final key = accountPreferenceKey(uid);
    final existing = preferences.getString(key);

    if (isSupported(existing)) {
      restoreAccount(preferences, uid);
      return;
    }

    final code =
        selectedCode(preferences) ??
        resolve(
          WidgetsBinding.instance.platformDispatcher.locales,
          supportedLocales,
        ).languageCode;

    await rememberAccount(preferences, uid, code);
    if (isCurrent()) {
      locale.value = Locale(code);
    }
  }

  static Locale resolve(List<Locale>? preferred, Iterable<Locale> supported) {
    for (final candidate in preferred ?? const <Locale>[]) {
      for (final available in supported) {
        if (candidate.languageCode == available.languageCode) {
          return available;
        }
      }
    }
    return const Locale('en');
  }

  static void restore(SharedPreferences preferences) {
    final code = selectedCode(preferences);
    locale.value = code == null ? null : Locale(code);
  }

  static Future<bool> select(String code) async {
    if (_saving || !isSupported(code)) {
      return false;
    }
    _saving = true;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.setString(preferenceKey, code)) {
        return false;
      }
      locale.value = Locale(code);
      return true;
    } catch (_) {
      return false;
    } finally {
      _saving = false;
    }
  }
}

class AppLanguageSelector extends StatelessWidget {
  const AppLanguageSelector({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final theme = Theme.of(context);

    return PopupMenuButton<String>(
      tooltip: ms ? 'Pilih bahasa' : 'Choose language',
      initialValue: ms ? 'ms' : 'en',
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (value) async {
        final saved = await AppLanguage.select(value);
        if (!saved && context.mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: Text(
                ms
                    ? 'Bahasa tidak dapat disimpan.'
                    : 'Unable to save language.',
              ),
            ),
          );
        }
      },
      itemBuilder: (context) => [
        CheckedPopupMenuItem<String>(
          value: 'en',
          checked: !ms,
          child: const Text('English'),
        ),
        CheckedPopupMenuItem<String>(
          value: 'ms',
          checked: ms,
          child: const Text('Bahasa Melayu'),
        ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            constraints: BoxConstraints(
              minHeight: compact ? 38 : 48,
              minWidth: 48,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 12,
              vertical: compact ? 6 : 8,
            ),
            decoration: BoxDecoration(
              border: Border.all(color: theme.colorScheme.outlineVariant),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.language_rounded,
                  size: compact ? 16 : 18,
                  color: theme.colorScheme.primary,
                ),
                SizedBox(width: compact ? 4 : 6),
                Text(
                  ms ? 'BM' : 'EN',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontSize: compact ? 12 : null,
                    color: theme.colorScheme.primary,
                  ),
                ),
                SizedBox(width: compact ? 3 : 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: compact ? 14 : 16,
                  color: theme.colorScheme.primary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
