import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/depot_hub.dart';
import '../../domain/entities/load_balance_recommendation.dart';
import '../../domain/repositories/load_balancer_repository.dart';
import '../models/depot_hub_model.dart';

class LoadBalancerRepositoryImpl implements LoadBalancerRepository {
  final AppDatabase database;

  static const double roadTortuosityFactor = 1.25;
  static const double commercialFuelLitersPerKm = 0.35;

  LoadBalancerRepositoryImpl({required this.database});

  @override
  Future<List<DepotHub>> getAllDepots() async {
    final db = await database.database;
    final maps = await db.query('freight_depots', orderBy: 'id ASC');
    return maps.map((m) => DepotHubModel.fromMap(m)).toList();
  }

  @override
  Future<FleetLoadBalanceSummary> calculateLoadBalancingPlan() async {
    final db = await database.database;
    final depots = await getAllDepots();
    final transfersCount =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM load_balance_transfers'),
        ) ??
        0;

    return computeSummaryFromDepots(
      depots: depots,
      executedTransfersCount: transfersCount,
    );
  }

  @override
  Future<FleetLoadBalanceSummary> applyAllocationTransfer({
    required LoadBalanceAllocation allocation,
  }) async {
    final db = await database.database;

    await db.transaction((txn) async {
      await _executeTransferInTxn(txn, allocation);
    });

    return calculateLoadBalancingPlan();
  }

  @override
  Future<FleetLoadBalanceSummary> applyAllRecommendations() async {
    final plan = await calculateLoadBalancingPlan();
    if (plan.allocations.isEmpty) {
      return plan;
    }

    final db = await database.database;
    await db.transaction((txn) async {
      for (final allocation in plan.allocations) {
        await _executeTransferInTxn(txn, allocation);
      }
    });

    return calculateLoadBalancingPlan();
  }

  Future<void> _executeTransferInTxn(
    Transaction txn,
    LoadBalanceAllocation allocation,
  ) async {
    final sourceMaps = await txn.query(
      'freight_depots',
      where: 'id = ?',
      whereArgs: [allocation.sourceDepotId],
    );
    final targetMaps = await txn.query(
      'freight_depots',
      where: 'id = ?',
      whereArgs: [allocation.targetDepotId],
    );

    if (sourceMaps.isEmpty || targetMaps.isEmpty) return;

    final source = DepotHubModel.fromMap(sourceMaps.first);
    final target = DepotHubModel.fromMap(targetMaps.first);

    final transferable = math.min(
      allocation.trucksToRelocate,
      source.availableIdleTrucks,
    );
    if (transferable <= 0) return;

    await txn.update(
      'freight_depots',
      {'available_idle_trucks': source.availableIdleTrucks - transferable},
      where: 'id = ?',
      whereArgs: [source.id],
    );

    await txn.update(
      'freight_depots',
      {'available_idle_trucks': target.availableIdleTrucks + transferable},
      where: 'id = ?',
      whereArgs: [target.id],
    );

    final logId =
        'LBT-${DateTime.now().microsecondsSinceEpoch}-${source.id}-${target.id}';
    await txn.insert('load_balance_transfers', {
      'id': logId,
      'source_depot_id': source.id,
      'target_depot_id': target.id,
      'trucks_moved': transferable,
      'deadhead_saved_km': allocation.deadheadReductionKm,
      'applied_at': DateTime.now().toIso8601String(),
    });
  }

  @override
  Future<FleetLoadBalanceSummary> updateDepotCounts({
    required String depotId,
    required int availableIdleTrucks,
    required int pendingWaybills,
  }) async {
    final db = await database.database;
    await db.update(
      'freight_depots',
      {
        'available_idle_trucks': math.max(0, availableIdleTrucks),
        'pending_waybills': math.max(0, pendingWaybills),
      },
      where: 'id = ?',
      whereArgs: [depotId],
    );

    return calculateLoadBalancingPlan();
  }

  @override
  Future<FleetLoadBalanceSummary> resetDepotsToBaseline() async {
    final db = await database.database;
    await db.transaction((txn) async {
      await txn.delete('load_balance_transfers');
      for (final seed in AppDatabase.defaultFreightDepotSeeds) {
        await txn.insert(
          'freight_depots',
          seed,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });

    return calculateLoadBalancingPlan();
  }

  /// Pure optimization solver: pairs oversaturated (surplus) depots with
  /// high-demand (deficit) depots in ascending order of road deadhead distance.
  static FleetLoadBalanceSummary computeSummaryFromDepots({
    required List<DepotHub> depots,
    int executedTransfersCount = 0,
  }) {
    final totalIdle = depots.fold<int>(
      0,
      (sum, d) => sum + d.availableIdleTrucks,
    );
    final totalWaybills = depots.fold<int>(
      0,
      (sum, d) => sum + d.pendingWaybills,
    );

    final surplusRem = <String, int>{};
    final deficitRem = <String, int>{};
    final depotById = <String, DepotHub>{};

    for (final depot in depots) {
      depotById[depot.id] = depot;
      final balance = depot.netTruckBalance;
      if (balance > 0) {
        surplusRem[depot.id] = balance;
      } else if (balance < 0) {
        deficitRem[depot.id] = -balance;
      }
    }

    // Build all candidate source -> target pairs sorted by shortest road distance
    final candidates = <_DepotPairCandidate>[];
    for (final sId in surplusRem.keys) {
      for (final tId in deficitRem.keys) {
        final source = depotById[sId]!;
        final target = depotById[tId]!;
        final distKm = computeRoadDistanceKm(
          source.latitude,
          source.longitude,
          target.latitude,
          target.longitude,
        );
        candidates.add(
          _DepotPairCandidate(
            source: source,
            target: target,
            roadDistanceKm: distKm,
          ),
        );
      }
    }

    candidates.sort((a, b) => a.roadDistanceKm.compareTo(b.roadDistanceKm));

    final allocations = <LoadBalanceAllocation>[];
    int totalRebalanced = 0;
    double totalDeadheadSavedKm = 0.0;
    double totalFuelSaved = 0.0;

    for (final pair in candidates) {
      final avail = surplusRem[pair.source.id] ?? 0;
      final need = deficitRem[pair.target.id] ?? 0;
      if (avail <= 0 || need <= 0) continue;

      final moveQty = math.min(avail, need);
      surplusRem[pair.source.id] = avail - moveQty;
      deficitRem[pair.target.id] = need - moveQty;

      final baselineDeadhead =
          moveQty * pair.target.baselineDeadheadKmPerRebalance;
      final optimizedDeadhead = moveQty * pair.roadDistanceKm;
      final deadheadSaved = math.max(0.0, baselineDeadhead - optimizedDeadhead);
      final fuelSaved = deadheadSaved * commercialFuelLitersPerKm;

      totalRebalanced += moveQty;
      totalDeadheadSavedKm += deadheadSaved;
      totalFuelSaved += fuelSaved;

      allocations.add(
        LoadBalanceAllocation(
          id: 'ALLOC-${pair.source.id}-${pair.target.id}',
          sourceDepotId: pair.source.id,
          sourceDepotName: pair.source.name,
          targetDepotId: pair.target.id,
          targetDepotName: pair.target.name,
          trucksToRelocate: moveQty,
          transferDistanceKm: pair.roadDistanceKm,
          baselineDeadheadKm: baselineDeadhead,
          optimizedDeadheadKm: optimizedDeadhead,
          deadheadReductionKm: deadheadSaved,
          estimatedFuelSavedLiters: fuelSaved,
        ),
      );
    }

    // Compute current and projected balance scores
    final currentScore = computeBalanceScorePct(depots);

    // Build virtual projected depots after applying all allocations
    final projectedCounts = <String, int>{
      for (final d in depots) d.id: d.availableIdleTrucks,
    };
    for (final a in allocations) {
      projectedCounts[a.sourceDepotId] =
          (projectedCounts[a.sourceDepotId] ?? 0) - a.trucksToRelocate;
      projectedCounts[a.targetDepotId] =
          (projectedCounts[a.targetDepotId] ?? 0) + a.trucksToRelocate;
    }
    final projectedDepots = depots
        .map((d) => d.copyWith(availableIdleTrucks: projectedCounts[d.id]))
        .toList();
    final projectedScore = computeBalanceScorePct(projectedDepots);

    return FleetLoadBalanceSummary(
      depots: List.unmodifiable(depots),
      allocations: List.unmodifiable(allocations),
      totalIdleTrucks: totalIdle,
      totalPendingWaybills: totalWaybills,
      totalTrucksRebalanced: totalRebalanced,
      totalDeadheadReductionKm: totalDeadheadSavedKm,
      totalFuelSavedLiters: totalFuelSaved,
      currentBalanceScorePct: currentScore,
      projectedBalanceScorePct: projectedScore,
      executedTransfersCount: executedTransfersCount,
    );
  }

  /// Calculates road-adjusted Haversine distance between two coordinates.
  static double computeRoadDistanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const p = 0.017453292519943295;
    final a =
        0.5 -
        math.cos((lat2 - lat1) * p) / 2 +
        math.cos(lat1 * p) *
            math.cos(lat2 * p) *
            (1 - math.cos((lon2 - lon1) * p)) /
            2;
    final straightKm = 12742 * math.asin(math.sqrt(a));
    return straightKm * roadTortuosityFactor;
  }

  /// Measures percentage of total pending waybills backed by local vehicles.
  static double computeBalanceScorePct(List<DepotHub> depots) {
    final totalWaybills = depots.fold<int>(
      0,
      (sum, d) => sum + d.pendingWaybills,
    );
    if (totalWaybills <= 0) return 100.0;

    final unmetDeficit = depots.fold<int>(
      0,
      (sum, d) => sum + math.max(0, d.pendingWaybills - d.availableIdleTrucks),
    );
    return (((totalWaybills - unmetDeficit) / totalWaybills) * 100.0).clamp(
      0.0,
      100.0,
    );
  }
}

class _DepotPairCandidate {
  final DepotHub source;
  final DepotHub target;
  final double roadDistanceKm;

  const _DepotPairCandidate({
    required this.source,
    required this.target,
    required this.roadDistanceKm,
  });
}
