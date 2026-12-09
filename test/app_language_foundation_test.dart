import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velora/core/localization/app_language.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLanguage.locale.value = null;
  });

  test('Malay device locale is supported', () {
    expect(
      AppLanguage.resolve(const [
        Locale('ms', 'MY'),
      ], AppLanguage.supportedLocales),
      const Locale('ms'),
    );
  });

  test('Unsupported locale falls back to English', () {
    expect(
      AppLanguage.resolve(const [Locale('ja')], AppLanguage.supportedLocales),
      const Locale('en'),
    );
  });

  test('Language preference persists and restores', () async {
    expect(await AppLanguage.select('ms'), isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AppLanguage.preferenceKey), 'ms');
    AppLanguage.locale.value = null;
    AppLanguage.restore(prefs);
    expect(AppLanguage.locale.value, const Locale('ms'));
  });

  test('Invalid language is rejected', () async {
    expect(await AppLanguage.select('invalid'), isFalse);
    expect(AppLanguage.locale.value, isNull);
  });

  test('Missing preference follows device', () async {
    AppLanguage.restore(await SharedPreferences.getInstance());
    expect(AppLanguage.locale.value, isNull);
  });

  test('Account language preferences remain independent', () async {
    final prefs = await SharedPreferences.getInstance();

    expect(
      await AppLanguage.rememberAccount(prefs, 'owner-test', 'en'),
      isTrue,
    );
    expect(
      await AppLanguage.rememberAccount(prefs, 'staff-test', 'ms'),
      isTrue,
    );

    AppLanguage.restoreAccount(prefs, 'owner-test');
    expect(AppLanguage.locale.value, const Locale('en'));

    AppLanguage.restoreAccount(prefs, 'staff-test');
    expect(AppLanguage.locale.value, const Locale('ms'));

    AppLanguage.restoreAccount(prefs, 'unknown-test');
    expect(AppLanguage.locale.value, isNull);
  });

  test('Account preference rejects unsupported languages', () async {
    final prefs = await SharedPreferences.getInstance();

    expect(
      await AppLanguage.rememberAccount(prefs, 'owner-test', 'invalid'),
      isFalse,
    );
    expect(await AppLanguage.rememberAccount(prefs, '', 'ms'), isFalse);
  });

  test('Guest language remains separate from account language', () async {
    final prefs = await SharedPreferences.getInstance();

    expect(await AppLanguage.select('en'), isTrue);
    expect(
      await AppLanguage.rememberAccount(prefs, 'staff-test', 'ms'),
      isTrue,
    );

    AppLanguage.restoreAccount(prefs, 'staff-test');
    expect(AppLanguage.locale.value, const Locale('ms'));

    AppLanguage.restore(prefs);
    expect(AppLanguage.locale.value, const Locale('en'));
  });

  test('Obsolete session cannot apply account language', () async {
    final prefs = await SharedPreferences.getInstance();

    expect(await AppLanguage.select('en'), isTrue);
    await AppLanguage.rememberAccount(prefs, 'staff-test', 'ms');

    await AppLanguage.restoreOrInitializeAccount(
      prefs,
      'staff-test',
      isCurrent: () => false,
    );

    expect(AppLanguage.locale.value, const Locale('en'));
  });

  test('Guest language restoration does not require storage access', () async {
    final prefs = await SharedPreferences.getInstance();

    expect(await AppLanguage.select('en'), isTrue);
    expect(
      await AppLanguage.rememberAccount(prefs, 'staff-logout', 'ms'),
      isTrue,
    );

    await AppLanguage.restoreOrInitializeAccount(
      prefs,
      'staff-logout',
      isCurrent: () => true,
    );

    expect(AppLanguage.locale.value, const Locale('ms'));

    AppLanguage.restoreGuestImmediately();

    expect(AppLanguage.locale.value, const Locale('en'));
  });
}
