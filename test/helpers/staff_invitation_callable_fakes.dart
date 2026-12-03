// Network-free double for the injected invitation transport.
import 'package:velora/services/staff_invitation_service.dart';

class StaffCallableFunctions implements StaffInvitationCallable {
  StaffCallableFunctions(this.projectId);

  @override
  final String projectId;
  final names = <String>[];
  final payloads = <Map<String, Object>>[];
  Future<Object?> Function() respond = () async =>
      throw StateError('No response configured');

  @override
  Future<Map<String, dynamic>> call(
    String name,
    Map<String, Object> data,
  ) async {
    names.add(name);
    payloads.add(Map.unmodifiable(data));
    return await respond() as Map<String, dynamic>;
  }
}
