import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'services/android_pilot_policy.dart';
import 'services/firebase_startup_config.dart';
import 'services/real_workspace_origin.dart';
import 'core/theme/app_theme.dart';
import 'core/localization/app_language.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

// SERVICES

// AUTH
import 'screens/auth/splash_page.dart';
import 'screens/auth/login_page.dart';
import 'screens/auth/workspace_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final policy = AndroidPilotPolicy.fromBuildConfiguration(
    isWeb: kIsWeb,
    platform: defaultTargetPlatform,
    androidFlavor: appFlavor,
  );
  const configuration = FirebaseStartupConfig.current;
  late final FirebaseOptions startupOptions;
  try {
    await initializeVeloraFirebase(
      policy: policy,
      configuration: configuration,
      isWeb: kIsWeb,
      platform: defaultTargetPlatform,
      androidFlavor: appFlavor,
      initialize: (options) async {
        if (kIsWeb &&
            options.projectId == AndroidPilotPolicy.approvedProject &&
            configuration.cloudProject == null &&
            !_isApprovedHostedWebOrigin(Uri.base) &&
            !_isLocalWebDebugOrigin(Uri.base)) {
          throw FirebaseConfigurationException(
            'Launch REAL Firebase with '
            '--dart-define=VELORA_FIREBASE_PROJECT=velora-73222.',
          );
        }
        final app = await Firebase.initializeApp(options: options);
        if (kIsWeb) {
          FirebaseStartupProfile.validateActiveApp(options, app.options);
        }
        startupOptions = options;
      },
    );
  } on FirebaseConfigurationException catch (error) {
    runApp(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(error.toString()),
            ),
          ),
        ),
      ),
    );
    return;
  }
  try {
    final preferences = await SharedPreferences.getInstance();
    AppLanguage.restore(preferences);
    AppTheme.mode.value = AppTheme.modeFor(preferences.getBool('darkModePrep'));
  } catch (_) {
    AppTheme.mode.value = ThemeMode.system;
  }
  runApp(
    FirebaseStartupProfile(
      options: startupOptions,
      child: VeloraApp(
        pilot: policy.isRestricted
            ? AndroidPilotAuthDependencies(policy: policy)
            : null,
      ),
    ),
  );
}

bool _isApprovedHostedWebOrigin(Uri uri) =>
    uri.scheme == 'https' && isApprovedWorkspaceBrowserOrigin(uri.origin);

bool _isLocalWebDebugOrigin(Uri uri) =>
    kDebugMode &&
    uri.scheme == 'http' &&
    uri.userInfo.isEmpty &&
    const {'localhost', '127.0.0.1', '::1'}.contains(uri.host);

/// Startup admission shared with offline tests. Resolves/validates before the
/// initializer can run; tests supply a synthetic callback, never Firebase.
Future<void> initializeVeloraFirebase({
  required AndroidPilotPolicy policy,
  required FirebaseStartupConfig configuration,
  required bool isWeb,
  required TargetPlatform platform,
  String? androidFlavor,
  required Future<void> Function(FirebaseOptions options) initialize,
}) async {
  final options = configuration.resolve(
    pilotPolicy: policy,
    isWeb: isWeb,
    platform: platform,
    androidFlavor: androidFlavor,
  );
  await initialize(options);
}

class VeloraApp extends StatelessWidget {
  final AndroidPilotAuthDependencies? pilot;
  const VeloraApp({super.key, this.pilot});

  @override
  Widget build(BuildContext context) {
    if (pilot?.policy.isValid == false) {
      return MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: AppTheme.mode.value,
        home: const PilotAccessBlockedPage(),
      );
    }
    final contained = pilot?.policy.isRestricted == true;
    Widget blocked(BuildContext context) => contained
        ? const PilotAccessBlockedPage()
        : const Scaffold(
            body: SafeArea(
              child: Center(
                child: Text('Open this feature from your verified workspace.'),
              ),
            ),
          );
    final routes = <String, WidgetBuilder>{
      '/login': (context) => LoginPage(pilot: pilot),
      '/home': contained ? (context) => WorkspaceGate(pilot: pilot) : blocked,
      '/add-item': blocked,
      '/discover': blocked,
      '/business-setup': blocked,
    };
    final app = ValueListenableBuilder<Locale?>(
      valueListenable: AppLanguage.locale,
      builder: (context, locale, _) => ValueListenableBuilder<ThemeMode>(
        valueListenable: AppTheme.mode,
        builder: (context, mode, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Velora',
          locale: locale,
          supportedLocales: AppLanguage.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          localeListResolutionCallback: AppLanguage.resolve,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: mode,
          routes: routes,
          onGenerateInitialRoutes: (initial) => [
            MaterialPageRoute<void>(
              settings: RouteSettings(name: initial),
              builder: (context) => !contained || initial == '/'
                  ? SplashPage(pilot: pilot)
                  : (routes[initial] ?? blocked)(context),
            ),
          ],
          onUnknownRoute: (settings) =>
              MaterialPageRoute<void>(settings: settings, builder: blocked),
        ),
      ),
    );
    if (pilot != null) {
      return AndroidPilotAuthScope(dependencies: pilot!, child: app);
    }
    if (kIsWeb &&
        Firebase.apps.isNotEmpty &&
        Firebase.app().options.projectId ==
            AndroidPilotPolicy.approvedProject) {
      return _RealWebAuthListener(child: app);
    }
    return app;
  }
}

class _RealWebAuthListener extends StatefulWidget {
  final Widget child;
  const _RealWebAuthListener({required this.child});

  @override
  State<_RealWebAuthListener> createState() => _RealWebAuthListenerState();
}

class _RealWebAuthListenerState extends State<_RealWebAuthListener> {
  late final StreamSubscription<User?> _subscription;

  @override
  void initState() {
    super.initState();
    // Keep FlutterFire's shared Web listener connected across route changes.
    // Reconnecting it can replay the initial user after a route's own snapshot.
    _subscription = FirebaseAuth.instance.authStateChanges().listen(
      (_) {},
      onError: (Object _) {
        // The route's own verification listener handles Auth failures.
      },
    );
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
