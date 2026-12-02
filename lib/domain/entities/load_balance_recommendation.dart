import 'package:equatable/equatable.dart';

import 'depot_hub.dart';

class LoadBalanceAllocation extends Equatable {
  final String id;
  final String sourceDepotId;
  final String sourceDepotName;
  final String targetDepotId;
  final String targetDepotName;
  final int trucksToRelocate;
  final double transferDistanceKm;
  final double baselineDeadheadKm;
  final double optimizedDeadheadKm;
  final double deadheadReductionKm;
  final double estimatedFuelSavedLiters;

  const LoadBalanceAllocation({
    required this.id,
    required this.sourceDepotId,
    required this.sourceDepotName,
    required this.targetDepotId,
    required this.targetDepotName,
    required this.trucksToRelocate,
    required this.transferDistanceKm,
    required this.baselineDeadheadKm,
    required this.optimizedDeadheadKm,
    required this.deadheadReductionKm,
    required this.estimatedFuelSavedLiters,
  });

  double get efficiencyGainPct {
    if (baselineDeadheadKm <= 0) return 0.0;
    return ((deadheadReductionKm / baselineDeadheadKm) * 100.0).clamp(
      0.0,
      100.0,
    );
  }

  @override
  List<Object?> get props => [
    id,
    sourceDepotId,
    sourceDepotName,
    targetDepotId,
    targetDepotName,
    trucksToRelocate,
    transferDistanceKm,
    baselineDeadheadKm,
    optimizedDeadheadKm,
    deadheadReductionKm,
    estimatedFuelSavedLiters,
  ];
}

class FleetLoadBalanceSummary extends Equatable {
  final List<DepotHub> depots;
  final List<LoadBalanceAllocation> allocations;
  final int totalIdleTrucks;
  final int totalPendingWaybills;
  final int totalTrucksRebalanced;
  final double totalDeadheadReductionKm;
  final double totalFuelSavedLiters;
  final double currentBalanceScorePct;
  final double projectedBalanceScorePct;
  final int executedTransfersCount;

  const FleetLoadBalanceSummary({
    required this.depots,
    required this.allocations,
    required this.totalIdleTrucks,
    required this.totalPendingWaybills,
    required this.totalTrucksRebalanced,
    required this.totalDeadheadReductionKm,
    required this.totalFuelSavedLiters,
    required this.currentBalanceScorePct,
    required this.projectedBalanceScorePct,
    this.executedTransfersCount = 0,
  });

  bool get hasRecommendations => allocations.isNotEmpty;

  double get fleetAvailabilityRatio {
    if (totalPendingWaybills <= 0) return totalIdleTrucks.toDouble();
    return totalIdleTrucks / totalPendingWaybills;
  }

  @override
  List<Object?> get props => [
    depots,
    allocations,
    totalIdleTrucks,
    totalPendingWaybills,
    totalTrucksRebalanced,
    totalDeadheadReductionKm,
    totalFuelSavedLiters,
    currentBalanceScorePct,
    projectedBalanceScorePct,
    executedTransfersCount,
  ];
}
