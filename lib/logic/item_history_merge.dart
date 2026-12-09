enum ItemHistorySource { movement, activity }

enum ItemHistoryKind { initialStock, stockIn, stockOut, other }

/// Presentation-only projection of an authorized repository record.
/// The original record remains available in [payload].
class ItemHistoryEntry<T> {
  final String id;
  final String cafeId;
  final String itemId;
  final DateTime createdAt;
  final ItemHistorySource source;
  final ItemHistoryKind kind;
  final T payload;

  const ItemHistoryEntry({
    required this.id,
    required this.cafeId,
    required this.itemId,
    required this.createdAt,
    required this.source,
    required this.kind,
    required this.payload,
  });
}

/// One presentation record may contain both the movement and
/// its corresponding activity event. Neither source is discarded.
class ItemHistoryRecord<T> {
  final ItemHistoryEntry<T>? movement;
  final ItemHistoryEntry<T>? activity;

  const ItemHistoryRecord._({this.movement, this.activity});

  ItemHistoryEntry<T> get primary => movement ?? activity!;

  ItemHistoryKind get kind => primary.kind;

  DateTime get createdAt {
    final movementDate = movement?.createdAt;
    final activityDate = activity?.createdAt;

    if (movementDate == null) return activityDate!;
    if (activityDate == null) return movementDate;

    return movementDate.isAfter(activityDate) ? movementDate : activityDate;
  }

  String get key => '${primary.source.name}:${primary.id}';
}

class ItemHistoryMerge {
  const ItemHistoryMerge._();

  /// Correlate only explicitly related canonical transaction IDs.
  /// Similar names, quantities or timestamps are not sufficient.
  static String? _correlation<T>(ItemHistoryEntry<T> entry) {
    final movement = entry.source == ItemHistorySource.movement;

    final prefix = switch (entry.kind) {
      ItemHistoryKind.initialStock =>
        movement ? 'create_' : 'inventory_create_',
      ItemHistoryKind.stockIn ||
      ItemHistoryKind.stockOut => movement ? 'stock_' : 'inventory_stock_',
      ItemHistoryKind.other => null,
    };

    if (prefix == null || !entry.id.startsWith(prefix)) {
      return null;
    }

    final token = entry.id.substring(prefix.length);

    if (token.isEmpty || token.trim() != token) {
      return null;
    }

    return '${entry.kind.name}:$token';
  }

  /// Merges records already loaded from both repositories.
  ///
  /// This does not perform database reads and does not establish
  /// that either repository has reached the end of pagination.
  ///
  /// Any unexpected scope fails closed before records are returned.
  static List<ItemHistoryRecord<T>> merge<T>({
    required String cafeId,
    required String itemId,
    required Iterable<ItemHistoryEntry<T>> entries,
  }) {
    if (cafeId.trim().isEmpty || itemId.trim().isEmpty) {
      throw ArgumentError('History requires a verified item scope.');
    }

    final seen = <String, ItemHistoryEntry<T>>{};
    final movement = <String, ItemHistoryEntry<T>>{};
    final activity = <String, ItemHistoryEntry<T>>{};
    final result = <ItemHistoryRecord<T>>[];

    for (final entry in entries) {
      if (entry.cafeId != cafeId || entry.itemId != itemId) {
        throw StateError('History record scope mismatch.');
      }

      if (entry.id.trim().isEmpty) {
        throw StateError('History record has no identity.');
      }

      final identity = '${entry.source.name}:${entry.id}';
      final previous = seen[identity];

      if (previous != null) {
        if (previous.kind != entry.kind ||
            previous.createdAt != entry.createdAt) {
          throw StateError('Conflicting history record identity.');
        }

        continue;
      }

      seen[identity] = entry;

      final correlation = _correlation(entry);

      if (correlation == null) {
        result.add(
          ItemHistoryRecord<T>._(
            movement: entry.source == ItemHistorySource.movement ? entry : null,
            activity: entry.source == ItemHistorySource.activity ? entry : null,
          ),
        );

        continue;
      }

      final target = entry.source == ItemHistorySource.movement
          ? movement
          : activity;

      if (target.containsKey(correlation)) {
        throw StateError('Ambiguous history correlation.');
      }

      target[correlation] = entry;
    }

    final correlations = <String>{...movement.keys, ...activity.keys};

    for (final correlation in correlations) {
      result.add(
        ItemHistoryRecord<T>._(
          movement: movement[correlation],
          activity: activity[correlation],
        ),
      );
    }

    result.sort((a, b) {
      final byDate = b.createdAt.compareTo(a.createdAt);

      if (byDate != 0) return byDate;

      return a.key.compareTo(b.key);
    });

    return List.unmodifiable(result);
  }

  /// Only returns records whose chronological position is confirmed
  /// by both repository pagination frontiers.
  ///
  /// An incomplete source without a known frontier cannot establish
  /// a reliable newest-record preview.
  static List<ItemHistoryRecord<T>> confirmedPreview<T>({
    required List<ItemHistoryRecord<T>> records,
    required bool movementsComplete,
    required bool activitiesComplete,
    DateTime? movementFrontier,
    DateTime? activityFrontier,
    int limit = 2,
  }) {
    if (limit < 0) {
      throw ArgumentError.value(limit, 'limit');
    }

    if ((!movementsComplete && movementFrontier == null) ||
        (!activitiesComplete && activityFrontier == null)) {
      return List<ItemHistoryRecord<T>>.unmodifiable([]);
    }

    final confirmed = records.where((record) {
      final movementConfirmed =
          movementsComplete || record.createdAt.isAfter(movementFrontier!);

      final activityConfirmed =
          activitiesComplete || record.createdAt.isAfter(activityFrontier!);

      return movementConfirmed && activityConfirmed;
    });

    return List.unmodifiable(confirmed.take(limit));
  }
}
