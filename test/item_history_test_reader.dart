import 'package:velora/repositories/workspace_activity_repository.dart';
import 'package:velora/repositories/workspace_inventory_movement_repository.dart';

class EmptyHistoryMovementReader implements WorkspaceInventoryMovementReader {
  @override
  Future<WorkspaceMovementPage> getItemMovements(
    String itemId, {
    WorkspaceMovementCursor? cursor,
  }) async => const WorkspaceMovementPage(movements: []);
}

/// Explicit empty Activity source for movement-only test scenarios.
/// Never used in production code.
class EmptyHistoryActivityReader implements WorkspaceActivityReader {
  final calls = <WorkspaceActivityCursor?>[];

  @override
  Future<WorkspaceActivityPage> getActivities({
    WorkspaceActivityCursor? cursor,
  }) async {
    calls.add(cursor);
    return const WorkspaceActivityPage(activities: []);
  }
}
