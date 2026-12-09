import '../../core/localization/app_language.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/theme/app_theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/user_profile_service.dart';
import '../../services/workspace_session.dart';
import '../../services/android_pilot_policy.dart';
import '../../models/user_profile.dart';
import '../auth/workspace_gate.dart';
import '../auth/login_page.dart';
import '../team/team_management_page.dart';
import 'appearance_page.dart';
import 'widgets_settings/app_info_card.dart';
import 'edit_profile_page.dart';
import '../../repositories/profile_avatar_repository.dart';
import 'widgets_settings/logout_card.dart';
import 'widgets_settings/preferences_settings_card.dart';
import 'widgets_settings/profile_header_card.dart';
import '../../widgets/workspace_profile_avatar.dart';
import 'widgets_settings/settings_section_card.dart';

class SettingsPage extends StatefulWidget {
  final AndroidPilotAuthDependencies? pilot;
  final WorkspaceSession? workspaceSession;
  final FirebaseAuth? auth;
  final FirebaseFirestore? avatarFirestore;
  final Future<SharedPreferences> Function()? preferences;
  final VoidCallback? onOpenNotifications;
  const SettingsPage({
    super.key,
    this.pilot,
    this.workspaceSession,
    this.auth,
    this.avatarFirestore,
    this.preferences,
    this.onOpenNotifications,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  AndroidPilotAuthDependencies? get _pilot =>
      widget.pilot ?? AndroidPilotAuthScope.read(context);
  bool get _contained =>
      _pilot != null && _pilot!.policy.state != AndroidPilotState.normal;
  bool _allows(AndroidPilotCapability capability) =>
      _pilot?.allows(capability) ?? true;
  FirebaseAuth get _auth =>
      _pilot?.auth ?? widget.auth ?? FirebaseAuth.instance;
  UserProfile? _pilotProfile;
  AndroidPilotAuthDependencies? _boundPilot;
  bool _profileLoading = false;
  String? _profileError;
  StreamSubscription<User?>? _authChanges;
  int _generation = 0;
  Route<dynamic>? _destination;

  bool _avatarEditorOpening = false;
  bool _loggingOut = false, _saving = false, _preferencesReady = false;
  bool _preferencesLoading = false;
  String? _preferencesError;
  bool get _baseAuthorized =>
      (_pilot?.policy.isValid ?? true) &&
      !_loggingOut &&
      widget.workspaceSession?.isActive == true &&
      _auth.currentUser?.uid == widget.workspaceSession?.uid &&
      _auth.currentUser?.emailVerified == true &&
      (!_contained ||
          _pilot!.policy.matchesBinding(
            uid: widget.workspaceSession!.uid,
            cafeId: widget.workspaceSession!.cafeId,
          ));
  bool get _authorized =>
      _baseAuthorized && (!_contained || _pilotProfile != null);
  bool _current(int generation) =>
      mounted && generation == _generation && _authorized;
  Future<SharedPreferences> _preferences() =>
      (widget.preferences ?? SharedPreferences.getInstance)();
  void _feedback(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  bool? darkModePrep;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  void _bind() {
    _boundPilot = _pilot;
    _authChanges?.cancel();
    _pilotProfile = null;
    _profileLoading = false;
    _profileError = null;
    if (_pilot?.policy.isValid == false) {
      _profileError = 'Profile could not be verified.';
      return;
    }
    final auth = _auth;
    final session = widget.workspaceSession;
    final pilot = _pilot;
    bool currentBinding() =>
        mounted &&
        identical(auth, _auth) &&
        identical(session, widget.workspaceSession) &&
        identical(pilot, _pilot);
    _preferencesLoading = false;
    var sawIdentity = false;
    _authChanges =
        (_contained ? auth.authStateChanges() : auth.idTokenChanges()).listen(
          (user) {
            if (!currentBinding()) return;
            if (user?.uid != widget.workspaceSession?.uid ||
                user?.emailVerified != true ||
                (_contained && sawIdentity)) {
              _invalidatePresentation();
              widget.workspaceSession?.invalidate();
              _pilotProfile = null;
              _profileLoading = false;
            }
            sawIdentity = true;
            if (mounted) setState(() {});
          },
          onError: (Object _) {
            if (!currentBinding()) return;
            _invalidatePresentation();
            widget.workspaceSession?.invalidate();
            _pilotProfile = null;
            _profileLoading = false;
            if (mounted) setState(() {});
          },
        );
    _loadSettings();
    if (_contained) unawaited(_loadPilotProfile());
  }

  Future<void> _loadPilotProfile() async {
    if (!mounted) return;
    final pilot = _pilot;
    if (pilot == null || !_baseAuthorized) {
      if (mounted) {
        setState(() => _profileError = 'Profile could not be verified.');
      }
      return;
    }
    final generation = ++_generation;
    final session = widget.workspaceSession;
    bool current() =>
        mounted &&
        generation == _generation &&
        identical(pilot, _pilot) &&
        identical(session, widget.workspaceSession) &&
        _baseAuthorized;
    setState(() {
      _pilotProfile = null;
      _profileLoading = true;
      _profileError = null;
    });
    try {
      await pilot.authService.requirePilotProfileEligibility(
        cafeId: session!.cafeId,
      );
      if (!current()) return;
      final profile =
          await UserProfileService(
                firestore: pilot.firestore,
                pilotPolicy: pilot.policy,
              )
              .readExistingServerProfile(pilot.auth.currentUser!)
              .timeout(const Duration(seconds: 15));
      if (!current()) return;
      setState(() => _pilotProfile = profile);
    } catch (_) {
      if (current()) {
        setState(() => _profileError = 'Profile could not be verified.');
      }
    } finally {
      if (current()) setState(() => _profileLoading = false);
    }
  }

  Future<void> _loadSettings() async {
    if (!mounted) return;
    if (!_allows(AndroidPilotCapability.preferenceWrites) ||
        !_authorized ||
        _preferencesLoading) {
      return;
    }
    final generation = _generation;
    setState(() {
      _preferencesLoading = true;
      _preferencesError = null;
    });
    try {
      final prefs = await _preferences();
      if (!_current(generation)) return;
      setState(() {
        darkModePrep = prefs.getBool('darkModePrep');
        _preferencesReady = true;
        _preferencesError = null;
      });
    } catch (_) {
      if (_current(generation)) {
        setState(() {
          _preferencesReady = false;
          _preferencesError = 'Local preferences could not be loaded.';
        });
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() {
          _preferencesLoading = false;
          if (!_preferencesReady) {
            _preferencesError ??= 'Local preferences could not be loaded.';
          }
        });
      }
    }
  }

  Future<void> _saveLanguage(String code) async {
    if (!mounted ||
        !_authorized ||
        !_preferencesReady ||
        _saving ||
        !_allows(AndroidPilotCapability.preferenceWrites)) {
      return;
    }
    final generation = _generation;
    setState(() => _saving = true);
    try {
      final prefs = await _preferences();
      if (!_current(generation)) return;
      if (code != 'en' && code != 'ms') return;
      final uid = widget.workspaceSession?.uid;
      if (uid == null || _auth.currentUser?.uid != uid) return;
      final saved = await AppLanguage.rememberAccount(prefs, uid, code);
      if (!_current(generation)) return;
      if (!saved) {
        _feedback('Unable to save language.');
        return;
      }
      AppLanguage.restoreAccount(prefs, uid);
    } catch (_) {
      if (_current(generation)) {
        _feedback('Unable to save language.');
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _saving = false);
      }
    }
  }

  Future<bool> _savePreview(bool? value) async {
    if (!mounted || !_authorized || !_preferencesReady || _saving) {
      return false;
    }
    final generation = _generation;
    setState(() => _saving = true);
    try {
      final prefs = await _preferences();
      if (!_current(generation)) return false;
      final saved = value == null
          ? await prefs.remove('darkModePrep')
          : await prefs.setBool('darkModePrep', value);
      if (!saved) return false;
      if (!_current(generation)) return false;
      setState(() => darkModePrep = value);
      AppTheme.mode.value = AppTheme.modeFor(value);
      return true;
    } catch (_) {
      return false;
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _saving = false);
      }
    }
  }

  void _invalidatePresentation() {
    _generation++;
    final route = _destination;
    _destination = null;
    if (route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
  }

  Future<void> _openDestination<T>(Route<T> route) async {
    if (!_authorized || _destination != null) return;
    _destination = route;
    try {
      await Navigator.of(context).push<T>(route);
    } finally {
      if (identical(_destination, route)) _destination = null;
    }
  }

  Future<void> _openAvatarEditor(User user, int generation) async {
    final session = widget.workspaceSession;

    if (_avatarEditorOpening ||
        _destination != null ||
        session == null ||
        !_current(generation) ||
        _contained ||
        !_allows(AndroidPilotCapability.profileWrites)) {
      return;
    }

    final auth = _auth;
    final pilot = _pilot;

    _avatarEditorOpening = true;

    bool bindingCurrent() =>
        mounted &&
        _avatarEditorOpening &&
        generation == _generation &&
        !_loggingOut &&
        identical(auth, _auth) &&
        identical(pilot, _pilot) &&
        identical(session, widget.workspaceSession) &&
        session.canReadCached &&
        auth.currentUser?.uid == user.uid &&
        auth.currentUser?.emailVerified == true &&
        (_pilot?.policy.isValid ?? true) &&
        !_contained &&
        _allows(AndroidPilotCapability.profileWrites);

    bool current() =>
        bindingCurrent() && session.isActive && _current(generation);

    void requireCurrent() {
      if (!current()) {
        throw StateError('Current verified workspace required.');
      }
    }

    try {
      requireCurrent();

      final repository = ProfileAvatarRepository(
        auth: auth,
        firestore:
            widget.avatarFirestore ??
            FirebaseFirestore.instanceFor(app: auth.app),
        session: session,
        isCurrent: current,
      );

      // Never open the editor with an unconfirmed photo state.
      final avatar = await repository.read();
      requireCurrent();

      final account = auth.currentUser!;
      final initialName = account.displayName ?? '';
      final initialEmail = account.email;

      if (initialEmail == null || initialEmail.isEmpty) {
        throw StateError('Verified email required.');
      }

      if (!mounted ||
          _destination != null ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      var confirmed = false;

      await _openDestination(
        MaterialPageRoute<bool>(
          builder: (_) => EditProfilePage(
            displayName: initialName,
            email: initialEmail,
            emailVerified: account.emailVerified,
            imageBytes: avatar?.imageBytes,
            authorityChanges: session,
            canSaveChanges: current,
            isCurrent: bindingCurrent,
            onSave: (name, photoChanged, bytes) async {
              requireCurrent();

              await repository.saveProfileChanges(
                initialName: initialName,
                displayName: name,
                photoChanged: photoChanged,
                imageBytes: bytes,
              );

              requireCurrent();
              confirmed = true;
            },
          ),
        ),
      );

      if (current()) {
        setState(() {});

        if (confirmed) {
          _feedback('Profile changes saved.');
        }
      }
    } catch (_) {
      if (current()) {
        _feedback('Profile could not be verified. Please try again.');
      }
    } finally {
      _avatarEditorOpening = false;
    }
  }

  Future<void> _openEditProfile(User user, int generation) =>
      _openAvatarEditor(user, generation);

  Future<void> _handleLogout() async {
    if (!mounted || _loggingOut) return;
    final pilot = _pilot;
    _invalidatePresentation();
    widget.workspaceSession?.invalidate();
    setState(() => _loggingOut = true);
    try {
      await _auth.signOut();
    } catch (_) {
      if (mounted) {
        setState(() => _loggingOut = false);
        _feedback('Sign out failed. Please retry.');
      }
      return;
    }

    if (!mounted) return;
    if (_auth.currentUser != null) {
      setState(() => _loggingOut = false);
      _feedback('Session changed. Please sign out again.');
      return;
    }

    if (!mounted || _auth.currentUser != null) return;
    AppLanguage.restoreGuestImmediately();

    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      _contained
          ? PageRouteBuilder<void>(
              transitionDuration: Duration.zero,
              reverseTransitionDuration: Duration.zero,
              pageBuilder: (context, animation, secondaryAnimation) =>
                  LoginPage(pilot: pilot),
            )
          : MaterialPageRoute(builder: (_) => LoginPage(pilot: pilot)),
      (route) => false,
    );
  }

  void _openTeamManagement() {
    if (!mounted ||
        !_allows(AndroidPilotCapability.teamCallables) ||
        !_authorized) {
      return;
    }
    final auth = _auth, workspace = widget.workspaceSession!;
    unawaited(
      _openDestination(
        MaterialPageRoute<void>(
          builder: (_) =>
              TeamManagementPage(auth: auth, workspaceSession: workspace),
        ),
      ),
    );
  }

  void _openAppearance() {
    if (!mounted ||
        !_allows(AndroidPilotCapability.preferenceWrites) ||
        !_preferencesReady) {
      return;
    }
    unawaited(
      _openDestination(
        MaterialPageRoute<void>(
          builder: (_) => AppearancePage(
            initialDarkModePreference: darkModePrep,
            onPreferenceChanged: _savePreview,
          ),
        ),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.dependOnInheritedWidgetOfExactType<AndroidPilotAuthScope>();
    if (!identical(_boundPilot, _pilot)) {
      _invalidatePresentation();
      _preferencesReady = false;
      _saving = false;
      _bind();
    }
  }

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.workspaceSession, widget.workspaceSession) ||
        !identical(oldWidget.pilot, widget.pilot) ||
        !identical(oldWidget.auth, widget.auth) ||
        !identical(oldWidget.avatarFirestore, widget.avatarFirestore)) {
      _invalidatePresentation();
      _saving = false;
      _preferencesReady = false;
      _bind();
    }
  }

  @override
  void dispose() {
    _invalidatePresentation();
    _authChanges?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final generation = _generation;
    final authorized = _authorized;
    final user = authorized ? _auth.currentUser : null;
    final workspace = authorized ? widget.workspaceSession : null;
    final matchingAccount =
        widget.workspaceSession != null &&
        _auth.currentUser?.uid == widget.workspaceSession!.uid;
    final canPreview =
        authorized && _allows(AndroidPilotCapability.preferenceWrites);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
              children: [
                const Text(
                  'Profile',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Account, workspace and settings',
                  style: TextStyle(
                    fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),

                if (_contained)
                  SettingsSectionCard(
                    title: 'Read-only profile',
                    children: [
                      if (_profileLoading)
                        const Text('Verifying profileÃ¢â‚¬Â¦'),
                      if (_authorized) ...[
                        Text(_pilotProfile!.username),
                        Text(user?.email ?? 'No email connected'),
                        const Text(
                          'Verified',
                          style: TextStyle(color: AppColors.verified),
                        ),
                      ],
                      if (_profileError != null) Text(_profileError!),
                      if (!_authorized &&
                          !_profileLoading &&
                          _profileError == null)
                        const Text('Profile could not be verified.'),
                      if (!_profileLoading &&
                          _baseAuthorized &&
                          _pilotProfile == null)
                        TextButton(
                          onPressed: _loadPilotProfile,
                          child: const Text('Retry profile'),
                        ),
                    ],
                  )
                else
                  ProfileHeaderCard(
                    allowLegacyPhoto: false,
                    avatar: user != null && workspace != null && !_contained
                        ? WorkspaceProfileAvatar(
                            auth: _auth,
                            firestore: widget.avatarFirestore,
                            session: workspace,
                            displayName: user.displayName ?? '',
                            radius: 28,
                            isCurrent: () => _current(generation),
                          )
                        : null,
                    user: user,
                    onEdit:
                        user == null ||
                            (_contained ||
                                workspace == null ||
                                !workspace.isActive ||
                                !_allows(AndroidPilotCapability.profileWrites))
                        ? null
                        : () => _openEditProfile(user, generation),
                  ),

                const SizedBox(height: 18),

                SettingsSectionCard(
                  title: (Localizations.localeOf(context).languageCode == 'ms'
                      ? 'Perniagaan'
                      : 'Business'),
                  children: [
                    if (!authorized &&
                        matchingAccount &&
                        _auth.currentUser?.emailVerified == false)
                      const Text('Email unverified'),
                    if (!authorized || workspace == null)
                      const _AccountTile(
                        icon: Icons.admin_panel_settings_outlined,
                        title: 'Account Role',
                        subtitle: 'Workspace access not verified',
                      ),
                    _AccountTile(
                      icon: Icons.storefront_outlined,
                      title:
                          Localizations.localeOf(context).languageCode == 'ms'
                          ? 'Maklumat Perniagaan'
                          : 'Business Information',
                      subtitle: authorized
                          ? (workspace?.businessName ?? '')
                          : '',
                      onTap: authorized && workspace != null
                          ? () {
                              final session = workspace;
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (context) => StreamBuilder(
                                    stream: _auth.idTokenChanges(),
                                    builder: (context, snapshot) => ListenableBuilder(
                                      listenable: session,
                                      builder: (context, _) {
                                        final ms =
                                            Localizations.localeOf(
                                              context,
                                            ).languageCode ==
                                            'ms';
                                        final current =
                                            _current(generation) &&
                                            session.isActive &&
                                            _auth.currentUser?.uid ==
                                                session.uid &&
                                            _auth.currentUser?.emailVerified ==
                                                true;
                                        return Scaffold(
                                          appBar: AppBar(
                                            title: Text(
                                              ms
                                                  ? 'Maklumat Perniagaan'
                                                  : 'Business Information',
                                            ),
                                          ),
                                          body: !current
                                              ? Center(
                                                  child: Text(
                                                    ms
                                                        ? 'Akses tidak tersedia.'
                                                        : 'Access unavailable.',
                                                  ),
                                                )
                                              : Center(
                                                  child: ConstrainedBox(
                                                    constraints:
                                                        const BoxConstraints(
                                                          maxWidth: 600,
                                                        ),
                                                    child: ListView(
                                                      padding:
                                                          const EdgeInsets.all(
                                                            16,
                                                          ),
                                                      children: [
                                                        Icon(
                                                          Icons
                                                              .storefront_outlined,
                                                          size: 48,
                                                          color: Theme.of(
                                                            context,
                                                          ).colorScheme.primary,
                                                        ),
                                                        const SizedBox(
                                                          height: 12,
                                                        ),
                                                        Text(
                                                          session.businessName ??
                                                              '',
                                                          textAlign:
                                                              TextAlign.center,
                                                          style:
                                                              Theme.of(context)
                                                                  .textTheme
                                                                  .titleLarge,
                                                        ),
                                                        const SizedBox(
                                                          height: 20,
                                                        ),
                                                        SettingsSectionCard(
                                                          title: ms
                                                              ? 'Butiran Perniagaan'
                                                              : 'Business Details',
                                                          children: [
                                                            _AccountTile(
                                                              icon: Icons
                                                                  .storefront_outlined,
                                                              title: ms
                                                                  ? 'Nama Perniagaan'
                                                                  : 'Business Name',
                                                              subtitle:
                                                                  session
                                                                      .businessName ??
                                                                  'Business name unavailable',
                                                            ),
                                                            _AccountTile(
                                                              icon: Icons
                                                                  .category_outlined,
                                                              title: ms
                                                                  ? 'Kategori'
                                                                  : 'Workspace',
                                                              subtitle:
                                                                  session
                                                                      .workspaceCategory ??
                                                                  'Workspace category unavailable',
                                                            ),
                                                            _AccountTile(
                                                              icon: Icons
                                                                  .location_on_outlined,
                                                              title: ms
                                                                  ? 'Alamat Perniagaan'
                                                                  : 'Business Address',
                                                              subtitle:
                                                                  session
                                                                      .businessAddress ??
                                                                  '-',
                                                            ),
                                                            _AccountTile(
                                                              icon: Icons
                                                                  .admin_panel_settings_outlined,
                                                              title: ms
                                                                  ? 'Peranan Akaun'
                                                                  : 'Account Role',
                                                              subtitle:
                                                                  session
                                                                      .isOwner
                                                                  ? (ms
                                                                        ? 'Pemilik'
                                                                        : 'Owner')
                                                                  : (ms
                                                                        ? 'Kakitangan'
                                                                        : 'Staff'),
                                                            ),
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              );
                            }
                          : null,
                    ),
                    _AccountTile(
                      icon: Icons.groups_2_outlined,
                      title:
                          (Localizations.localeOf(context).languageCode == 'ms'
                          ? 'Pengurusan Pasukan'
                          : 'Team Management'),
                      subtitle: workspace?.isOwner == true
                          ? 'Manage staff and invitations'
                          : 'View your membership',
                      onTap:
                          authorized &&
                              _allows(AndroidPilotCapability.teamCallables)
                          ? _openTeamManagement
                          : null,
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                if (canPreview) ...[
                  if (_preferencesError != null) ...[
                    Text(_preferencesError!),
                    TextButton(
                      onPressed: _loadSettings,
                      child: const Text('Retry preferences'),
                    ),
                  ] else if (!_preferencesReady)
                    const Text('Loading appearance preference...')
                  else
                    PreferencesSettingsCard(
                      darkModePrep: darkModePrep,
                      onOpenAppearance: _openAppearance,
                      onThemeChanged: _saving
                          ? null
                          : (value) async {
                              if (!_allows(
                                AndroidPilotCapability.preferenceWrites,
                              )) {
                                return;
                              }
                              final generation = _generation;
                              final saved = await _savePreview(value);
                              if (!saved && _current(generation)) {
                                _feedback(
                                  'Preference could not be saved. Please retry.',
                                );
                              }
                            },
                      onLanguageChanged: _saving ? null : _saveLanguage,
                    ),
                  const SizedBox(height: 16),
                ],

                if (authorized &&
                    !_contained &&
                    widget.onOpenNotifications != null) ...[
                  SettingsSectionCard(
                    title: (Localizations.localeOf(context).languageCode == 'ms'
                        ? 'Pemberitahuan'
                        : 'Notifications'),
                    children: [
                      _AccountTile(
                        icon: Icons.notifications_outlined,
                        title:
                            (Localizations.localeOf(context).languageCode ==
                                'ms'
                            ? 'Tetapan Pemberitahuan'
                            : 'Notification Settings'),
                        subtitle: 'Alerts and notification history',
                        onTap: widget.onOpenNotifications,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],

                SettingsSectionCard(
                  title: Localizations.localeOf(context).languageCode == 'ms'
                      ? 'Akaun'
                      : 'Account',
                  children: [
                    _AccountTile(
                      icon: Icons.info_outline,
                      title:
                          Localizations.localeOf(context).languageCode == 'ms'
                          ? 'Maklumat Aplikasi'
                          : 'App Information',
                      subtitle: '',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) => Scaffold(
                            appBar: AppBar(
                              title: Text(
                                Localizations.localeOf(context).languageCode ==
                                        'ms'
                                    ? 'Maklumat Aplikasi'
                                    : 'App Information',
                              ),
                            ),
                            body: const SingleChildScrollView(
                              padding: EdgeInsets.all(16),
                              child: AppInfoCard(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                LogoutCard(onLogout: _handleLogout),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _AccountTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        icon,
        size: 21,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w400)),
      subtitle: subtitle.isEmpty
          ? null
          : Text(
              subtitle,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
      trailing: onTap == null ? null : const Icon(Icons.chevron_right_rounded),
    );
  }
}
