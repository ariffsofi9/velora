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

  @override
  Widget build(BuildContext context) => Form(
    key: formKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SetupHeading(
          title: 'Set Up Your Business',
          subtitle: 'Name your business and choose its Workspace category',
        ),
        const SizedBox(height: 28),
        const SetupLabel('Business Name'),
        TextFormField(
          key: const ValueKey('business-name'),
          controller: name,
          style: const TextStyle(fontWeight: FontWeight.w400),
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'e.g. Tasty Bites'),
          validator: (value) =>
              WorkspaceCreationRequest.validateBusinessName(value ?? ''),
        ),
        const SizedBox(height: 24),
        const SetupLabel('Workspace category'),
        FormField<String>(
          initialValue: draft.businessType,
          validator: (value) =>
              WorkspaceCreationRequest.businessTypeLabels.containsKey(value)
              ? null
              : 'Please select a Workspace category.',
          builder: (field) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final labels = WorkspaceCreationRequest.businessTypeLabels;
                  final scaledText = MediaQuery.textScalerOf(context).scale(12);
                  return SetupChoices(
                    group: 'type',
                    options: labels.keys.toList(),
                    labels: labels,
                    selected: draft.businessType,
                    columns: constraints.maxWidth >= 25 * scaledText ? 3 : 2,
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
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: AppColors.danger),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        const SetupLabel('Business Address (Optional)'),
        TextFormField(
          key: const ValueKey('business-address'),
          controller: address,
          validator: (value) =>
              WorkspaceCreationRequest.validateAddress(value ?? ''),
          style: const TextStyle(fontWeight: FontWeight.w400),
          decoration: const InputDecoration(
            hintText: 'Enter address',
            prefixIcon: Icon(Icons.location_on_outlined),
          ),
        ),
      ],
    ),
  );
}
