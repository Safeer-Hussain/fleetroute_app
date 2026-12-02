import 'package:flutter_test/flutter_test.dart';
import 'package:fleetroute_app/data/repositories/load_balancer_repository_impl.dart';
import 'package:fleetroute_app/domain/entities/depot_hub.dart';
import 'package:fleetroute_app/domain/entities/load_balance_recommendation.dart';
import 'package:fleetroute_app/domain/repositories/load_balancer_repository.dart';
import 'package:fleetroute_app/presentation/load_balancer/cubit/load_balancer_cubit.dart';
import 'package:fleetroute_app/presentation/load_balancer/cubit/load_balancer_state.dart';

class MockLoadBalancerRepository implements LoadBalancerRepository {
  List<DepotHub> depots = [
    const DepotHub(
      id: 'DEP-001',
      name: 'Thokar Main Freight Terminal',
      region: 'West M-2 Gateway Corridor',
      latitude: 31.4700,
      longitude: 74.2720,
      totalBayCapacity: 18,
      availableIdleTrucks: 9,
      pendingWaybills: 3,
      baselineDeadheadKmPerRebalance: 46.0,
    ),
    const DepotHub(
      id: 'DEP-002',
      name: 'Sundar Industrial Cargo Hub',
      region: 'South Heavy Manufacturing',
      latitude: 31.2820,
      longitude: 74.1750,
      totalBayCapacity: 14,
      availableIdleTrucks: 1,
      pendingWaybills: 6,
      baselineDeadheadKmPerRebalance: 68.0,
    ),
    const DepotHub(
      id: 'DEP-003',
      name: 'Shahdara N-5 Logistics Plaza',
      region: 'North Trunk Road Hub',
      latitude: 31.6220,
      longitude: 74.2890,
      totalBayCapacity: 16,
      availableIdleTrucks: 7,
      pendingWaybills: 2,
      baselineDeadheadKmPerRebalance: 44.0,
    ),
    const DepotHub(
      id: 'DEP-004',
      name: 'Kot Lakhpat Dry Port Terminal',
      region: 'Central Rail & Express Hub',
      latitude: 31.4420,
      longitude: 74.3310,
      totalBayCapacity: 15,
      availableIdleTrucks: 2,
      pendingWaybills: 7,
      baselineDeadheadKmPerRebalance: 58.0,
    ),
  ];

  int executedTransfers = 0;
  bool shouldThrow = false;

  @override
  Future<List<DepotHub>> getAllDepots() async {
    if (shouldThrow) throw Exception('Database failure');
    return List.unmodifiable(depots);
  }

  @override
  Future<FleetLoadBalanceSummary> calculateLoadBalancingPlan() async {
    if (shouldThrow) throw Exception('Solver calculation failure');
    return LoadBalancerRepositoryImpl.computeSummaryFromDepots(
      depots: depots,
      executedTransfersCount: executedTransfers,
    );
  }

  @override
  Future<FleetLoadBalanceSummary> applyAllocationTransfer({
    required LoadBalanceAllocation allocation,
  }) async {
    if (shouldThrow) throw Exception('Transaction aborted');

    depots = depots.map((d) {
      if (d.id == allocation.sourceDepotId) {
        return d.copyWith(
          availableIdleTrucks:
              d.availableIdleTrucks - allocation.trucksToRelocate,
        );
      }
      if (d.id == allocation.targetDepotId) {
        return d.copyWith(
          availableIdleTrucks:
              d.availableIdleTrucks + allocation.trucksToRelocate,
        );
      }
      return d;
    }).toList();

    executedTransfers++;
    return calculateLoadBalancingPlan();
  }

  @override
  Future<FleetLoadBalanceSummary> applyAllRecommendations() async {
    if (shouldThrow) throw Exception('Bulk rebalance failure');
    final plan = await calculateLoadBalancingPlan();
    for (final alloc in plan.allocations) {
      await applyAllocationTransfer(allocation: alloc);
    }
    return calculateLoadBalancingPlan();
  }

  @override
  Future<FleetLoadBalanceSummary> updateDepotCounts({
    required String depotId,
    required int availableIdleTrucks,
    required int pendingWaybills,
  }) async {
    if (shouldThrow) throw Exception('Depot update failed');
    depots = depots.map((d) {
      if (d.id == depotId) {
        return d.copyWith(
          availableIdleTrucks: availableIdleTrucks,
          pendingWaybills: pendingWaybills,
        );
      }
      return d;
    }).toList();
    return calculateLoadBalancingPlan();
  }

  @override
  Future<FleetLoadBalanceSummary> resetDepotsToBaseline() async {
    executedTransfers = 0;
    depots = [
      const DepotHub(
        id: 'DEP-001',
        name: 'Thokar Main Freight Terminal',
        region: 'West M-2 Gateway Corridor',
        latitude: 31.4700,
        longitude: 74.2720,
        totalBayCapacity: 18,
        availableIdleTrucks: 9,
        pendingWaybills: 3,
        baselineDeadheadKmPerRebalance: 46.0,
      ),
      const DepotHub(
        id: 'DEP-002',
        name: 'Sundar Industrial Cargo Hub',
        region: 'South Heavy Manufacturing',
        latitude: 31.2820,
        longitude: 74.1750,
        totalBayCapacity: 14,
        availableIdleTrucks: 1,
        pendingWaybills: 6,
        baselineDeadheadKmPerRebalance: 68.0,
      ),
    ];
    return calculateLoadBalancingPlan();
  }
}

void main() {
  group('Multi-Depot Load Balancing Mathematical Formulas & Entity Tests', () {
    test('DepotHub computes ratio, net balance, and status accurately', () {
      const surplus = DepotHub(
        id: 'D1',
        name: 'Surplus Hub',
        region: 'West',
        latitude: 31.47,
        longitude: 74.27,
        totalBayCapacity: 15,
        availableIdleTrucks: 9,
        pendingWaybills: 3,
        baselineDeadheadKmPerRebalance: 45.0,
      );
      expect(surplus.truckToWaybillRatio, 3.0);
      expect(surplus.netTruckBalance, 6);
      expect(surplus.loadStatus, DepotLoadStatus.surplus);
      expect(surplus.formattedRatio, '3.00:1');

      const deficit = DepotHub(
        id: 'D2',
        name: 'Deficit Hub',
        region: 'South',
        latitude: 31.28,
        longitude: 74.17,
        totalBayCapacity: 15,
        availableIdleTrucks: 2,
        pendingWaybills: 8,
        baselineDeadheadKmPerRebalance: 60.0,
      );
      expect(deficit.truckToWaybillRatio, 0.25);
      expect(deficit.netTruckBalance, -6);
      expect(deficit.loadStatus, DepotLoadStatus.deficit);

      const zeroWaybillDepot = DepotHub(
        id: 'D3',
        name: 'Zero Waybill Hub',
        region: 'East',
        latitude: 31.51,
        longitude: 74.41,
        totalBayCapacity: 10,
        availableIdleTrucks: 4,
        pendingWaybills: 0,
        baselineDeadheadKmPerRebalance: 40.0,
      );
      expect(zeroWaybillDepot.truckToWaybillRatio, 4.0);
      expect(zeroWaybillDepot.loadStatus, DepotLoadStatus.surplus);
      expect(zeroWaybillDepot.formattedRatio, '4:0 Idle');
    });

    test('computeRoadDistanceKm applies road tortuosity factor cleanly', () {
      final roadKm = LoadBalancerRepositoryImpl.computeRoadDistanceKm(
        31.4700,
        74.2720,
        31.4420,
        74.3310,
      );
      // Straight line ~6.4km * 1.25 road factor ~= 8.0km
      expect(roadKm, greaterThan(7.0));
      expect(roadKm, lessThan(9.5));
    });

    test(
      'Solver prioritizes shortest road distance pair and reduces deadhead',
      () {
        const depots = [
          DepotHub(
            id: 'S_NEAR',
            name: 'Near Surplus',
            region: 'Central',
            latitude: 31.4700,
            longitude: 74.2720,
            totalBayCapacity: 15,
            availableIdleTrucks: 6,
            pendingWaybills: 1,
            baselineDeadheadKmPerRebalance: 50.0,
          ),
          DepotHub(
            id: 'S_FAR',
            name: 'Far Surplus',
            region: 'North',
            latitude: 31.6500,
            longitude: 74.3500,
            totalBayCapacity: 15,
            availableIdleTrucks: 6,
            pendingWaybills: 1,
            baselineDeadheadKmPerRebalance: 50.0,
          ),
          DepotHub(
            id: 'T_DEFICIT',
            name: 'Close Demand Terminal',
            region: 'Central-East',
            latitude: 31.4420,
            longitude: 74.3310,
            totalBayCapacity: 15,
            availableIdleTrucks: 1,
            pendingWaybills: 6,
            baselineDeadheadKmPerRebalance: 58.0,
          ),
        ];

        final summary = LoadBalancerRepositoryImpl.computeSummaryFromDepots(
          depots: depots,
        );

        // Should fulfill all 5 needed trucks from S_NEAR (not S_FAR)
        expect(summary.allocations.length, 1);
        final alloc = summary.allocations.first;
        expect(alloc.sourceDepotId, 'S_NEAR');
        expect(alloc.targetDepotId, 'T_DEFICIT');
        expect(alloc.trucksToRelocate, 5);
        expect(alloc.baselineDeadheadKm, closeTo(5 * 58.0, 0.01));
        expect(
          alloc.optimizedDeadheadKm,
          closeTo(5 * alloc.transferDistanceKm, 0.01),
        );
        expect(
          alloc.deadheadReductionKm,
          closeTo(alloc.baselineDeadheadKm - alloc.optimizedDeadheadKm, 0.01),
        );
        expect(
          alloc.estimatedFuelSavedLiters,
          closeTo(alloc.deadheadReductionKm * 0.35, 0.01),
        );
        expect(summary.projectedBalanceScorePct, 100.0);
      },
    );

    test(
      'Already balanced depots produce empty allocations and 100% score',
      () {
        const depots = [
          DepotHub(
            id: 'D1',
            name: 'Hub A',
            region: 'R1',
            latitude: 31.47,
            longitude: 74.27,
            totalBayCapacity: 10,
            availableIdleTrucks: 5,
            pendingWaybills: 5,
            baselineDeadheadKmPerRebalance: 45.0,
          ),
          DepotHub(
            id: 'D2',
            name: 'Hub B',
            region: 'R2',
            latitude: 31.51,
            longitude: 74.41,
            totalBayCapacity: 10,
            availableIdleTrucks: 3,
            pendingWaybills: 3,
            baselineDeadheadKmPerRebalance: 40.0,
          ),
        ];

        final summary = LoadBalancerRepositoryImpl.computeSummaryFromDepots(
          depots: depots,
        );

        expect(summary.allocations, isEmpty);
        expect(summary.totalTrucksRebalanced, 0);
        expect(summary.totalDeadheadReductionKm, 0.0);
        expect(summary.currentBalanceScorePct, 100.0);
        expect(summary.hasRecommendations, isFalse);
      },
    );

    test(
      'Partial surplus satisfies deficit only up to available idle surplus',
      () {
        const depots = [
          DepotHub(
            id: 'S1',
            name: 'Small Surplus',
            region: 'R1',
            latitude: 31.47,
            longitude: 74.27,
            totalBayCapacity: 10,
            availableIdleTrucks: 4,
            pendingWaybills: 2, // +2 surplus
            baselineDeadheadKmPerRebalance: 45.0,
          ),
          DepotHub(
            id: 'T1',
            name: 'Large Deficit',
            region: 'R2',
            latitude: 31.44,
            longitude: 74.33,
            totalBayCapacity: 12,
            availableIdleTrucks: 1,
            pendingWaybills: 7, // -6 deficit
            baselineDeadheadKmPerRebalance: 58.0,
          ),
        ];

        final summary = LoadBalancerRepositoryImpl.computeSummaryFromDepots(
          depots: depots,
        );

        expect(summary.allocations.length, 1);
        expect(summary.allocations.first.trucksToRelocate, 2);
        // Before: (9 - 6) / 9 = 33.3%; After: (9 - 4) / 9 = 55.6%
        expect(summary.currentBalanceScorePct, closeTo(33.33, 0.1));
        expect(summary.projectedBalanceScorePct, closeTo(55.55, 0.1));
      },
    );
  });

  group('LoadBalancerCubit State & Action Tests', () {
    late MockLoadBalancerRepository mockRepo;
    late LoadBalancerCubit cubit;

    setUp(() {
      mockRepo = MockLoadBalancerRepository();
      cubit = LoadBalancerCubit(loadBalancerRepository: mockRepo);
    });

    tearDown(() {
      cubit.close();
    });

    test('Initial state starts clean before loading', () {
      expect(cubit.state.status, LoadBalancerStatus.initial);
      expect(cubit.state.summary, isNull);
      expect(cubit.state.filterStatus, isNull);
    });

    test(
      'loadBalancingPlan computes multi-depot plan and populates metrics',
      () async {
        await cubit.loadBalancingPlan();

        expect(cubit.state.status, LoadBalancerStatus.loaded);
        final summary = cubit.state.summary;
        expect(summary, isNotNull);
        expect(summary!.depots.length, 4);
        expect(summary.allocations, isNotEmpty);
        expect(summary.totalTrucksRebalanced, 10);
        expect(summary.totalDeadheadReductionKm, greaterThan(200.0));
        expect(summary.projectedBalanceScorePct, 100.0);
      },
    );

    test('setFilter isolates surplus vs deficit depots cleanly', () async {
      await cubit.loadBalancingPlan();

      cubit.setFilter(DepotLoadStatus.surplus);
      expect(cubit.state.filteredDepots.length, 2);
      expect(
        cubit.state.filteredDepots.every(
          (d) => d.loadStatus == DepotLoadStatus.surplus,
        ),
        isTrue,
      );

      cubit.setFilter(DepotLoadStatus.deficit);
      expect(cubit.state.filteredDepots.length, 2);

      cubit.setFilter(null);
      expect(cubit.state.filteredDepots.length, 4);
    });

    test(
      'applyAllocation executes single transfer and updates depot balances',
      () async {
        await cubit.loadBalancingPlan();
        final firstAlloc = cubit.state.summary!.allocations.first;

        await cubit.applyAllocation(firstAlloc);

        expect(cubit.state.status, LoadBalancerStatus.loaded);
        expect(cubit.state.statusMessage, contains('Relocated'));
        expect(cubit.state.summary!.executedTransfersCount, 1);

        final updatedTarget = cubit.state.summary!.depots.firstWhere(
          (d) => d.id == firstAlloc.targetDepotId,
        );
        expect(updatedTarget.netTruckBalance, 0);
      },
    );

    test(
      'applyAllRecommendations balances all deficit terminals cleanly',
      () async {
        await cubit.loadBalancingPlan();

        await cubit.applyAllRecommendations();

        expect(cubit.state.status, LoadBalancerStatus.loaded);
        expect(cubit.state.summary!.allocations, isEmpty);
        expect(cubit.state.summary!.currentBalanceScorePct, 100.0);
        expect(cubit.state.statusMessage, contains('Applied all transfers'));
      },
    );

    test(
      'updateDepotDemand recalculates deadhead allocations dynamically',
      () async {
        await cubit.loadBalancingPlan();

        // Make DEP-004 even higher demand (10 pending waybills)
        await cubit.updateDepotDemand(
          depotId: 'DEP-004',
          availableIdleTrucks: 2,
          pendingWaybills: 10,
        );

        final updatedTarget = cubit.state.summary!.depots.firstWhere(
          (d) => d.id == 'DEP-004',
        );
        expect(updatedTarget.pendingWaybills, 10);
        expect(updatedTarget.netTruckBalance, -8);
      },
    );

    test(
      'Repository errors emit LoadBalancerStatus.error defensively',
      () async {
        mockRepo.shouldThrow = true;

        await cubit.loadBalancingPlan();

        expect(cubit.state.status, LoadBalancerStatus.error);
        expect(
          cubit.state.errorMessage,
          contains('Failed to compute load balance plan'),
        );
      },
    );
  });
}
