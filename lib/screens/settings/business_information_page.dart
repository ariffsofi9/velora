import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/workspace_session.dart';
import '../team/team_management_widgets.dart';
import 'widgets_settings/settings_section_card.dart';

class BusinessInformationPage extends StatelessWidget {
  const BusinessInformationPage({
    super.key,
    required this.session,
    required this.auth,
    required this.isCurrent,
  });

  final WorkspaceSession session;
  final FirebaseAuth auth;
  final bool Function() isCurrent;

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    final missingName = ms
        ? 'Nama perniagaan tidak tersedia'
        : 'Business name unavailable';
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        toolbarHeight: MediaQuery.textScalerOf(context).scale(18) * 2 + 20,
        title: Text(
          ms ? 'Maklumat Perniagaan' : 'Business Information',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        top: false,
        child: StreamBuilder<User?>(
          stream: auth.idTokenChanges(),
          builder: (context, snapshot) => ListenableBuilder(
            listenable: session,
            builder: (context, _) {
              if (!isCurrent() ||
                  !session.isActive ||
                  auth.currentUser?.uid != session.uid ||
                  (auth.currentUser?.emailVerified != true &&
                      !session.isOwner)) {
                return Center(
                  child: Text(
                    ms ? 'Akses tidak tersedia.' : 'Access unavailable.',
                  ),
                );
              }
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: [
                      WorkspaceSummaryCard(
                        businessName: session.businessName,
                        role: session.role,
                      ),
                      const SizedBox(height: 16),
                      SettingsSectionCard(
                        title: ms ? 'Butiran Perniagaan' : 'Business Details',
                        children: [
                          SettingsDetailRow(
                            label: ms ? 'Nama Perniagaan' : 'Business Name',
                            value: session.businessName ?? missingName,
                          ),
                          SettingsDetailRow(
                            label: ms ? 'Kategori' : 'Workspace',
                            value:
                                session.workspaceCategory ??
                                (ms
                                    ? 'Kategori tidak tersedia'
                                    : 'Workspace category unavailable'),
                          ),
                          SettingsDetailRow(
                            label: ms
                                ? 'Alamat Perniagaan'
                                : 'Business Address',
                            value: session.businessAddress ?? '-',
                          ),
                          SettingsDetailRow(
                            label: ms ? 'Peranan Akaun' : 'Account Role',
                            value: session.isOwner
                                ? (ms ? 'Pemilik' : 'Owner')
                                : (ms ? 'Kakitangan' : 'Staff'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
