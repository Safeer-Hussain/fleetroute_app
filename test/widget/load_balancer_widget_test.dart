import 'package:fleetroute_app/core/theme/app_theme.dart';
import 'package:fleetroute_app/domain/entities/depot_hub.dart';
import 'package:fleetroute_app/domain/entities/load_balance_recommendation.dart';
import 'package:fleetroute_app/domain/repositories/load_balancer_repository.dart';
import 'package:fleetroute_app/data/repositories/load_balancer_repository_impl.dart';
import 'package:fleetroute_app/presentation/load_balancer/cubit/load_balancer_cubit.dart';
import 'package:fleetroute_app/presentation/load_balancer/load_balancer_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class WidgetTestMockLoadBalancerRepository implements LoadBalancerRepository {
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

  @override
  Future<List<DepotHub>> getAllDepots() async => depots;

  @override
  Future<FleetLoadBalanceSummary> calculateLoadBalancingPlan() async {
    return LoadBalancerRepositoryImpl.computeSummaryFromDepots(
      depots: depots,
      executedTransfersCount: executedTransfers,
    );
  }

  @override
  Future<FleetLoadBalanceSummary> applyAllocationTransfer({
    required LoadBalanceAllocation allocation,
  }) async {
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
    return calculateLoadBalancingPlan();
  }
}

void main() {
  group('LoadBalancerView Widget Tests', () {
    late WidgetTestMockLoadBalancerRepository mockRepo;
    late LoadBalancerCubit cubit;

    setUp(() {
      mockRepo = WidgetTestMockLoadBalancerRepository();
      cubit = LoadBalancerCubit(loadBalancerRepository: mockRepo);
    });

    tearDown(() {
      cubit.close();
    });

    Widget buildApp() {
      return MaterialApp(
        theme: AppTheme.darkTheme,
        home: LoadBalancerView(cubit: cubit),
      );
    }

    testWidgets(
      'Renders KPI summary, deadhead metrics, recommendations, and depot cards',
      (tester) async {
        tester.view.physicalSize = const Size(420, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        expect(find.text('Multi-Depot Fleet Load Balancer'), findsOneWidget);
        expect(find.text('Network Balance & Deadhead KPI'), findsOneWidget);
        expect(find.text('REBALANCE READY'), findsOneWidget);
        expect(find.text('Thokar Main Freight Terminal'), findsWidgets);
        expect(find.text('Kot Lakhpat Dry Port Terminal'), findsWidgets);
        expect(find.text('Execute Transfer'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Tapping Execute Transfer updates depot allocations and shows feedback',
      (tester) async {
        tester.view.physicalSize = const Size(420, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        expect(mockRepo.executedTransfers, 0);

        final transferBtn = find.text('Execute Transfer').first;
        await tester.ensureVisible(transferBtn);
        await tester.tap(transferBtn);
        await tester.pumpAndSettle();

        expect(mockRepo.executedTransfers, 1);
        expect(find.text('Moves Applied: 1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Incrementing depot pending waybills recalculates demand dynamically',
      (tester) async {
        tester.view.physicalSize = const Size(420, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        final waybillStepper = find.byKey(
          const Key('stepper_waybills_DEP-001'),
        );
        expect(waybillStepper, findsOneWidget);
        await tester.ensureVisible(waybillStepper);

        final addIcon = find.descendant(
          of: waybillStepper,
          matching: find.byIcon(Icons.add_circle_outline),
        );
        await tester.tap(addIcon);
        await tester.pumpAndSettle();

        final updatedDep1 = mockRepo.depots.firstWhere(
          (d) => d.id == 'DEP-001',
        );
        expect(updatedDep1.pendingWaybills, 4);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Landscape 800x360 viewport safety: Two-pane master-detail renders with zero RenderFlex overflows',
      (tester) async {
        tester.view.physicalSize = const Size(800, 360);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        expect(find.text('Fleet Load Balancer'), findsOneWidget);
        expect(find.text('Network Balance & Deadhead KPI'), findsOneWidget);
        expect(
          find.text('Depot Availability vs Pending Waybill Ratio (3)'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
