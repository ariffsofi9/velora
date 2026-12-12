import 'package:flutter/material.dart';

import 'settings_section_card.dart';

class AppInfoCard extends StatelessWidget {
  const AppInfoCard({super.key});

  @override
  Widget build(BuildContext context) {
    final ms = Localizations.localeOf(context).languageCode == 'ms';
    return SettingsSectionCard(
      title: ms ? 'Maklumat Aplikasi' : 'App Information',
      children: [
        SettingsDetailRow(
          label: ms ? 'Nama Aplikasi' : 'App Name',
          value: 'Velora',
        ),
        SettingsDetailRow(label: ms ? 'Versi' : 'Version', value: '1.0.0'),
        SettingsDetailRow(
          label: ms ? 'Tujuan' : 'Purpose',
          value: ms ? 'Inventori Pintar AI' : 'AI Smart Inventory',
        ),
      ],
    );
  }
}
