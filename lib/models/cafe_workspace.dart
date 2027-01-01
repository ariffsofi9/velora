enum CafeRole { owner, staff }

/// A validated resolution result, never an authorization token.
class CafeWorkspace {
  static const categoryLabels = {
    'Restaurant': 'Restaurant',
    'Caf\u00e9': 'Caf\u00e9',
    'Bakery': 'Bakery',
    'Beverage Shop': 'Beverage Shop',
    'Catering': 'Catering',
    'Food Stall / Kiosk': 'Food Stall / Kiosk',
    'Food Truck': 'Food Truck',
    'Cloud Kitchen': 'Cloud Kitchen',
    'Other': 'Other F&B Business',
  };
  static const _categoryAliases = {
    'cafe': 'Caf\u00e9',
    'restaurant': 'Restaurant',
    'bakery': 'Bakery',
  };

  static String canonicalBusinessType(String value) =>
      _categoryAliases[value] ?? value;

  static String? categoryLabelFor(String? value) =>
      value == null ? null : categoryLabels[canonicalBusinessType(value)];

  final String cafeId;
  final String uid;
  final String ownerUid;
  final CafeRole role;
  final int membershipGeneration;
  final String? businessName;
  final String? businessType;
  final String? businessAddress;

  const CafeWorkspace({
    required this.cafeId,
    required this.uid,
    required this.ownerUid,
    required this.role,
    this.membershipGeneration = 0,
    this.businessName,
    this.businessType,
    this.businessAddress,
  });
}

enum WorkspaceFailure {
  unauthenticated,
  missingMembership,
  inconsistentMembership,
  accessRemoved,
  unavailable,
  quotaUnavailable,
  sessionChanged,
}

class WorkspaceResolutionException implements Exception {
  final WorkspaceFailure failure;
  const WorkspaceResolutionException(this.failure);

  @override
  String toString() => 'Workspace resolution failed: ${failure.name}';
}
