import 'android_pilot_policy.dart';
import 'workspace_session.dart';

enum StockDirection { stockIn, stockOut }

class WorkspaceInventoryStockRequest {
  final String idempotencyKey;
  final String itemId;
  final StockDirection direction;
  final int quantity;
  final int expectedVersion;
  final String reason;
  final String? movementUnit;

  const WorkspaceInventoryStockRequest({
    required this.idempotencyKey,
    required this.itemId,
    required this.direction,
    required this.quantity,
    required this.expectedVersion,
    this.reason = '',
    this.movementUnit,
  });

  String get directionValue =>
      direction == StockDirection.stockIn ? 'in' : 'out';

  Map<String, Object> toCallableData() => {
    'idempotencyKey': idempotencyKey,
    'itemId': itemId,
    'direction': directionValue,
    'quantity': quantity,
    'expectedVersion': expectedVersion,
    if (reason.trim().isNotEmpty) 'reason': reason.trim(),
    'movementUnit': ?movementUnit,
  };

  String get fingerprint => [
    itemId,
    directionValue,
    quantity,
    expectedVersion,
    reason.trim(),
    ?movementUnit,
  ].join('\u0000');
}

class WorkspaceInventoryStockResult {
  final String itemId;
  final StockDirection direction;
  final int quantity;
  final int resultingQuantity;
  final int version;
  final bool adjusted;

  const WorkspaceInventoryStockResult({
    required this.itemId,
    required this.direction,
    required this.quantity,
    required this.resultingQuantity,
    required this.version,
    required this.adjusted,
  });
}

enum WorkspaceInventoryStockFailure {
  unauthenticated,
  invalidInput,
  permissionDenied,
  notFound,
  conflict,
  stale,
  insufficientStock,
  outOfRange,
  unavailable,
  internal,
}

class WorkspaceInventoryStockException implements Exception {
  final WorkspaceInventoryStockFailure failure;
  const WorkspaceInventoryStockException(this.failure);
}

abstract interface class WorkspaceInventoryStockAdjuster {
  Future<WorkspaceInventoryStockResult> adjustStock(
    WorkspaceInventoryStockRequest request,
  );
}

class WorkspaceInventoryStockTransportException implements Exception {
  final String code;
  final Object? details;
  const WorkspaceInventoryStockTransportException({
    required this.code,
    this.details,
  });
}

abstract interface class WorkspaceInventoryStockCallable {
  Future<Map<String, dynamic>> call(Map<String, Object> data);
}

class FirebaseWorkspaceInventoryStockCallable
    implements WorkspaceInventoryStockCallable {
  final AndroidPilotPolicy pilotPolicy;

  FirebaseWorkspaceInventoryStockCallable({required this.pilotPolicy});

  @override
  Future<Map<String, dynamic>> call(Map<String, Object> data) async {
    _requirePolicy(pilotPolicy);
    throw const WorkspaceInventoryStockException(
      WorkspaceInventoryStockFailure.unavailable,
    );
  }
}

class FirebaseWorkspaceInventoryStockAdjuster
    implements WorkspaceInventoryStockAdjuster {
  final AndroidPilotPolicy pilotPolicy;
  final WorkspaceSession? session;
  final WorkspaceInventoryStockCallable _callable;

  FirebaseWorkspaceInventoryStockAdjuster({
    required this.pilotPolicy,
    this.session,
    WorkspaceInventoryStockCallable? callable,
  }) : _callable =
           callable ??
           FirebaseWorkspaceInventoryStockCallable(pilotPolicy: pilotPolicy);

  @override
  Future<WorkspaceInventoryStockResult> adjustStock(
    WorkspaceInventoryStockRequest request,
  ) async {
    _requirePolicy(pilotPolicy);
    try {
      final captured = captureMutationSession(request, session);
      final payload = {...request.toCallableData(), ...captured.mutationData};
      final data = await _callable.call(payload);
      captured.requireActive();
      final direction = switch (data['direction']) {
        'in' => StockDirection.stockIn,
        'out' => StockDirection.stockOut,
        _ => null,
      };
      if (data['itemId'] is! String ||
          direction == null ||
          data['quantity'] is! int ||
          data['resultingQuantity'] is! int ||
          data['version'] is! int ||
          data['adjusted'] is! bool) {
        throw const WorkspaceInventoryStockException(
          WorkspaceInventoryStockFailure.internal,
        );
      }
      return WorkspaceInventoryStockResult(
        itemId: data['itemId'] as String,
        direction: direction,
        quantity: data['quantity'] as int,
        resultingQuantity: data['resultingQuantity'] as int,
        version: data['version'] as int,
        adjusted: data['adjusted'] as bool,
      );
    } on WorkspaceInventoryStockTransportException catch (error) {
      if (error.code == 'failed-precondition' &&
          error.details is Map &&
          (error.details as Map)['reason'] == 'insufficient-stock') {
        throw const WorkspaceInventoryStockException(
          WorkspaceInventoryStockFailure.insufficientStock,
        );
      }
      throw WorkspaceInventoryStockException(_mapCode(error.code));
    } on WorkspaceInventoryStockException {
      rethrow;
    } catch (_) {
      throw const WorkspaceInventoryStockException(
        WorkspaceInventoryStockFailure.unavailable,
      );
    }
  }

  static WorkspaceInventoryStockFailure _mapCode(String code) => switch (code) {
    'unauthenticated' => WorkspaceInventoryStockFailure.unauthenticated,
    'invalid-argument' => WorkspaceInventoryStockFailure.invalidInput,
    'permission-denied' => WorkspaceInventoryStockFailure.permissionDenied,
    'not-found' => WorkspaceInventoryStockFailure.notFound,
    'already-exists' => WorkspaceInventoryStockFailure.conflict,
    'aborted' => WorkspaceInventoryStockFailure.stale,
    'failed-precondition' => WorkspaceInventoryStockFailure.unavailable,
    'out-of-range' => WorkspaceInventoryStockFailure.outOfRange,
    'unavailable' ||
    'deadline-exceeded' => WorkspaceInventoryStockFailure.unavailable,
    _ => WorkspaceInventoryStockFailure.internal,
  };
}

class InventoryStockPilotPolicyException
    extends WorkspaceInventoryStockException {
  const InventoryStockPilotPolicyException()
    : super(WorkspaceInventoryStockFailure.permissionDenied);
}

void _requirePolicy(AndroidPilotPolicy policy) {
  if (policy.state != AndroidPilotState.normal &&
      !policy.permits(AndroidPilotCapability.inventoryMutations)) {
    throw const InventoryStockPilotPolicyException();
  }
}
