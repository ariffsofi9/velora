import 'package:flutter/material.dart';
import '../../core/theme/app_tokens.dart';
import 'business_setup_draft.dart';
import 'business_setup_widgets.dart';
import '../../services/workspace_provisioning_service.dart';

class BusinessInformationStep extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController name;
  final TextEditingController address;
  final BusinessSetupDraft draft;
  final ValueChanged<String> onTypeChanged;
  const BusinessInformationStep({
    super.key,
    required this.formKey,
    required this.name,
    required this.address,
    required this.draft,
    required this.onTypeChanged,
  });

  IconData _categoryIcon(String label) {
    final value = label.toLowerCase();

    if (value.contains('truck')) return Icons.local_shipping_outlined;
    if (value.contains('cloud')) return Icons.soup_kitchen_outlined;
    if (value.contains('stall') || value.contains('kiosk')) {
      return Icons.storefront_outlined;
    }
    if (value.contains('bakery')) return Icons.bakery_dining_outlined;
    if (value.contains('beverage')) return Icons.local_drink_outlined;
    if (value.contains('caf')) return Icons.coffee_outlined;
    if (value.contains('catering')) return Icons.room_service_outlined;

    return Icons.restaurant_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final sectionGap = ((viewport.height - keyboard - 650) / 12 + 12)
        .clamp(12.0, 24.0)
        .toDouble();
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SetupHeading(
            compact: true,
            title: setupLabel(
              context,
              'Set up your business',
              'Sediakan Perniagaan Anda',
            ),
            subtitle: setupLabel(
              context,
              'Tell us about your business to get your inventory workspace ready.',
              'Beritahu kami tentang perniagaan anda untuk menyediakan ruang kerja inventori.',
            ),
          ),
          SizedBox(height: sectionGap),
          SetupLabel(setupLabel(context, 'Business name', 'Nama perniagaan')),
          TextFormField(
            key: const ValueKey('business-name'),
            controller: name,
            style: const TextStyle(fontWeight: FontWeight.w400),
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              constraints: const BoxConstraints(minHeight: 48),
              hintText: setupLabel(
                context,
                'Enter business name',
                'Masukkan nama perniagaan',
              ),
            ),
            validator: (value) =>
                WorkspaceCreationRequest.validateBusinessName(value ?? ''),
          ),
          SizedBox(height: sectionGap),
          SetupLabel(
            setupLabel(context, 'Business category', 'Kategori perniagaan'),
          ),
          FormField<String>(
            initialValue: draft.businessType,
            validator: (value) =>
                WorkspaceCreationRequest.businessTypeLabels.containsKey(value)
                ? null
                : setupLabel(
                    context,
                    'Please select a business category.',
                    'Sila pilih kategori perniagaan.',
                  ),
            builder: (field) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final labels = WorkspaceCreationRequest.businessTypeLabels;
                    final scaledText = MediaQuery.textScalerOf(
                      context,
                    ).scale(12);
                    return SetupChoices(
                      group: 'type',
                      guided: true,
                      options: labels.keys
                          .where((key) => key != 'Other')
                          .toList(),
                      labels: labels,
                      icons: {
                        for (final entry in labels.entries)
                          entry.key: _categoryIcon(entry.value),
                      },
                      selected: draft.businessType,
                      columns: constraints.maxWidth >= 18 * scaledText ? 2 : 1,
                      onSelected: (value) {
                        field.didChange(value);
                        onTypeChanged(value);
                      },
                    );
                  },
                ),
                if (field.hasError)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        field.errorText!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: sectionGap),
          Wrap(
            spacing: 6,
            children: [
              SetupLabel(
                setupLabel(context, 'Business address', 'Alamat perniagaan'),
              ),
              Text(
                setupLabel(context, 'Optional', 'Pilihan'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          TextFormField(
            key: const ValueKey('business-address'),
            controller: address,
            validator: (value) =>
                WorkspaceCreationRequest.validateAddress(value ?? ''),
            style: const TextStyle(fontWeight: FontWeight.w400),
            decoration: InputDecoration(
              constraints: const BoxConstraints(minHeight: 48),
              hintText: setupLabel(
                context,
                'Enter business address',
                'Masukkan alamat perniagaan',
              ),
              prefixIcon: const Icon(Icons.location_on_outlined),
            ),
          ),
        ],
      ),
    );
  }
}
