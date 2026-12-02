import '../entities/depot_hub.dart';
import '../entities/load_balance_recommendation.dart';

abstract class LoadBalancerRepository {
  Future<List<DepotHub>> getAllDepots();

  Future<FleetLoadBalanceSummary> calculateLoadBalancingPlan();

  Future<FleetLoadBalanceSummary> applyAllocationTransfer({
    required LoadBalanceAllocation allocation,
  });

  Future<FleetLoadBalanceSummary> applyAllRecommendations();

  Future<FleetLoadBalanceSummary> updateDepotCounts({
    required String depotId,
    required int availableIdleTrucks,
    required int pendingWaybills,
  });

  Future<FleetLoadBalanceSummary> resetDepotsToBaseline();
}
