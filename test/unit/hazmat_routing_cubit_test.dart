import 'package:fleetroute_app/core/database/app_database.dart';
import 'package:fleetroute_app/data/models/hazmat_restriction_zone_model.dart';
import 'package:fleetroute_app/data/repositories/hazmat_repository_impl.dart';
import 'package:fleetroute_app/domain/entities/hazmat_classification.dart';
import 'package:fleetroute_app/domain/entities/hazmat_restriction_zone.dart';
import 'package:fleetroute_app/domain/entities/hazmat_route_assessment.dart';
import 'package:fleetroute_app/domain/entities/route_plan.dart';
import 'package:fleetroute_app/domain/entities/waybill_stop.dart';
import 'package:fleetroute_app/domain/repositories/hazmat_repository.dart';
import 'package:fleetroute_app/presentation/hazmat/cubit/hazmat_routing_cubit.dart';
import 'package:fleetroute_app/presentation/hazmat/cubit/hazmat_routing_state.dart';
import 'package:flutter_test/flutter_test.dart';

class MockHazmatRepository implements HazmatRepository {
  final List<HazmatRestrictionZone> zones;
  final Map<String, HazmatClass> assignments = {};
  final List<HazmatAuditEntry> audits = [];
  bool shouldThrow = false;

  MockHazmatRepository({required this.zones});

  @override
  Future<List<HazmatRestrictionZone>> getAllRestrictionZones() async {
    if (shouldThrow) throw Exception('Geofence DB offline');
    return zones;
  }

  @override
  Future<HazmatClass> getRouteHazmatClass(String routeId) async {
    if (shouldThrow) throw Exception('Assignment query failed');
    return assignments[routeId] ?? HazmatClass.class3;
  }

  @override
  Future<void> saveRouteHazmatClass(
    String routeId,
    HazmatClass hazmatClass,
  ) async {
    if (shouldThrow) throw Exception('Assignment save failed');
    assignments[routeId] = hazmatClass;
  }

  @override
  Future<HazmatRouteAssessment> evaluateAndRouteHazmat({
    required RoutePlan route,
    required List<WaybillStop> stops,
    required HazmatClass hazmatClass,
  }) async {
    if (shouldThrow) throw Exception('Spatial solver error');
    assignments[route.id] = hazmatClass;
    return HazmatRepositoryImpl.evaluateRoute(
      route: route,
      stops: stops,
      hazmatClass: hazmatClass,
      allZones: zones,
      assessedAtOverride: '2026-12-22T14:25:00',
    );
  }

  @override
  Future<void> logComplianceAudit(HazmatRouteAssessment assessment) async {
    if (shouldThrow) throw Exception('Audit insert failed');
    audits.insert(
      0,
      HazmatAuditEntry(
        id: 'HZA-${audits.length + 1}',
        routeId: assessment.routeId,
        hazmatClass: assessment.classification,
        violationsCount: assessment.violations.length,
        detourDeltaKm: assessment.detourDeltaKm,
        fallbackVerified: assessment.isFallbackVerifiedClean,
        bypassSummary: assessment.appliedBypassCorridors.join('; '),
        assessedAt: assessment.assessedAt,
      ),
    );
  }

  @override
  Future<List<HazmatAuditEntry>> getComplianceAuditHistory(
    String routeId,
  ) async {
    if (shouldThrow) throw Exception('Audit fetch failed');
    return audits.where((a) => a.routeId == routeId).toList();
  }
}

void main() {
  final seededZones = AppDatabase.defaultHazmatZoneSeeds()
      .map((row) => HazmatRestrictionZoneModel.fromMap(row))
      .toList();

  const rt201 = RoutePlan(
    id: 'RT-201',
    name: 'Lahore Freight Trunk Corridor Alpha',
    vehicleId: 'VH-101',
    originName: 'Thokar Logistics Depot',
    originLat: 31.4700,
    originLng: 74.2720,
    destinationName: 'Sundar Freight Terminal',
    destinationLat: 31.2820,
    destinationLng: 74.1750,
    totalDistanceKm: 48.6,
    optimizedDistanceKm: 39.2,
    fuelSavedLiters: 3.8,
    minutesSaved: 24,
    isOptimized: true,
    status: 'ACTIVE',
  );

  const rt201Stops = [
    WaybillStop(
      id: 'WB-7001',
      routeId: 'RT-201',
      sequenceOrder: 1,
      stopName: 'Multan Road Logistics Depot',
      latitude: 31.4700,
      longitude: 74.2720,
      cargoDescription: 'High-Density Pallet Freight',
      weightKg: 4200.0,
      priority: 'SCHEDULED_FREIGHT',
      status: 'DELIVERED',
    ),
    WaybillStop(
      id: 'WB-7002',
      routeId: 'RT-201',
      sequenceOrder: 2,
      stopName: 'Gulberg Commercial Distribution Hub',
      latitude: 31.5150,
      longitude: 74.3450,
      cargoDescription: 'Insulated Biologics & Vaccines',
      weightKg: 650.0,
      priority: 'URGENT_COLD_CHAIN',
      status: 'OUT_FOR_DELIVERY',
    ),
    WaybillStop(
      id: 'WB-7003',
      routeId: 'RT-201',
      sequenceOrder: 3,
      stopName: 'Kot Lakhpat Industrial Park',
      latitude: 31.4420,
      longitude: 74.3310,
      cargoDescription: 'Precision Electronic Components',
      weightKg: 1200.0,
      priority: 'STANDARD_PARCEL',
      status: 'PENDING',
    ),
    WaybillStop(
      id: 'WB-7004',
      routeId: 'RT-201',
      sequenceOrder: 4,
      stopName: 'Sundar Industrial Estate Terminal',
      latitude: 31.2820,
      longitude: 74.1750,
      cargoDescription: 'Industrial Machinery Spares',
      weightKg: 3100.0,
      priority: 'SCHEDULED_FREIGHT',
      status: 'PENDING',
    ),
  ];

  group('HAZMAT Classification & Geofence Intersection Geometry Tests', () {
    test('All 9 HAZMAT classification tags round-trip cleanly', () {
      expect(HazmatClass.values.length, 9);
      for (int i = 1; i <= 9; i++) {
        final expectedTag = 'HAZMAT_CLASS_$i';
        final parsed = HazmatClass.fromTag(expectedTag);
        expect(parsed.tag, expectedTag);
      }
      expect(HazmatClass.fromTag('UNKNOWN_TAG'), HazmatClass.class3);
    });

    test(
      'isPointInPolygon detects interior, exterior, and boundary points',
      () {
        const square = [
          GeoPoint(31.4860, 74.3000),
          GeoPoint(31.4990, 74.3000),
          GeoPoint(31.4990, 74.3180),
          GeoPoint(31.4860, 74.3180),
        ];

        expect(
          HazmatRepositoryImpl.isPointInPolygon(
            const GeoPoint(31.4925, 74.3085),
            square,
          ),
          isTrue,
        );
        expect(
          HazmatRepositoryImpl.isPointInPolygon(
            const GeoPoint(31.4860, 74.3090),
            square,
          ),
          isTrue,
        );
        expect(
          HazmatRepositoryImpl.isPointInPolygon(
            const GeoPoint(31.5200, 74.3085),
            square,
          ),
          isFalse,
        );
      },
    );

    test('segmentIntersectsPolygon catches crossing and interior segments', () {
      final tunnel = seededZones.firstWhere((z) => z.id == 'HZ-TUN-01');

      // Direct Thokar -> Gulberg crosses tunnel
      expect(
        HazmatRepositoryImpl.segmentIntersectsPolygon(
          const GeoPoint(31.4700, 74.2720),
          const GeoPoint(31.5150, 74.3450),
          tunnel.polygon,
        ),
        isTrue,
      );

      // Endpoint strictly inside tunnel
      expect(
        HazmatRepositoryImpl.segmentIntersectsPolygon(
          const GeoPoint(31.4925, 74.3085),
          const GeoPoint(31.5300, 74.3085),
          tunnel.polygon,
        ),
        isTrue,
      );

      // Outer north bypass clears tunnel completely
      expect(
        HazmatRepositoryImpl.segmentIntersectsPolygon(
          const GeoPoint(31.5250, 74.2700),
          const GeoPoint(31.5310, 74.3360),
          tunnel.polygon,
        ),
        isFalse,
      );
    });

    test(
      'CLASS_3 route bypasses tunnel, urban core, and water reservoir cleanly',
      () {
        final assessment = HazmatRepositoryImpl.evaluateRoute(
          route: rt201,
          stops: rt201Stops,
          hazmatClass: HazmatClass.class3,
          allZones: seededZones,
          assessedAtOverride: '2026-12-22T14:25:00',
        );

        expect(assessment.isCompliant, isFalse);
        final hitIds = assessment.violations.map((v) => v.zone.id).toSet();
        expect(hitIds, containsAll(['HZ-TUN-01', 'HZ-URB-01', 'HZ-RES-01']));
        expect(assessment.isFallbackVerifiedClean, isTrue);
        expect(
          assessment.fallbackDistanceKm,
          greaterThan(assessment.originalDistanceKm),
        );
        expect(assessment.detourDeltaKm, greaterThan(0.0));
      },
    );

    test('CLASS_4 restricts tunnels only and leaves urban core and reservoir direct', () {
      final assessment = HazmatRepositoryImpl.evaluateRoute(
        route: rt201,
        stops: rt201Stops,
        hazmatClass: HazmatClass.class4,
        allZones: seededZones,
      );

      final hitIds = assessment.violations.map((v) => v.zone.id).toSet();
      expect(hitIds, {'HZ-TUN-01'});
      expect(assessment.isFallbackVerifiedClean, isTrue);
    });

    test('CLASS_8 corrosive restricts water reservoirs only', () {
      final assessment = HazmatRepositoryImpl.evaluateRoute(
        route: rt201,
        stops: rt201Stops,
        hazmatClass: HazmatClass.class8,
        allZones: seededZones,
      );

      final hitIds = assessment.violations.map((v) => v.zone.id).toSet();
      expect(hitIds, {'HZ-RES-01'});
      expect(assessment.isFallbackVerifiedClean, isTrue);
    });

    test(
      'Fallback envelope detour handles zone with empty bypass waypoints',
      () {
        const customZone = HazmatRestrictionZone(
          id: 'HZ-CUSTOM-01',
          name: 'Emergency Reservoir Dam',
          zoneType: RestrictionZoneType.waterReservoir,
          description: 'No preconfigured bypass corridor',
          polygon: [
            GeoPoint(31.4000, 74.2000),
            GeoPoint(31.4200, 74.2000),
            GeoPoint(31.4200, 74.2200),
            GeoPoint(31.4000, 74.2200),
          ],
          restrictedClasses: [HazmatClass.class1],
          bypassCorridorName: 'Computed Perimeter Detour',
          bypassWaypoints: [],
        );

        const directRoute = RoutePlan(
          id: 'RT-CUST',
          name: 'Dam Crossing Test Route',
          vehicleId: 'VH-101',
          originName: 'West Gate',
          originLat: 31.4100,
          originLng: 74.1800,
          destinationName: 'East Gate',
          destinationLat: 31.4100,
          destinationLng: 74.2400,
          totalDistanceKm: 6.0,
          optimizedDistanceKm: 6.0,
          fuelSavedLiters: 0.0,
          minutesSaved: 0,
          isOptimized: false,
          status: 'ACTIVE',
        );

        final assessment = HazmatRepositoryImpl.evaluateRoute(
          route: directRoute,
          stops: const [],
          hazmatClass: HazmatClass.class1,
          allZones: const [customZone],
        );

        expect(assessment.violations.length, 1);
        expect(assessment.isFallbackVerifiedClean, isTrue);
        expect(assessment.fallbackWaypoints.length, greaterThan(2));
      },
    );

    test('Clean highway route outside all zones reports compliant with zero detour', () {
      const cleanRoute = RoutePlan(
        id: 'RT-SAFE',
        name: 'Outer Ring Safe Corridor',
        vehicleId: 'VH-103',
        originName: 'Ring North',
        originLat: 31.6600,
        originLng: 74.4500,
        destinationName: 'Ring South',
        destinationLat: 31.3200,
        destinationLng: 74.4800,
        totalDistanceKm: 40.0,
        optimizedDistanceKm: 40.0,
        fuelSavedLiters: 0.0,
        minutesSaved: 0,
        isOptimized: true,
        status: 'ACTIVE',
      );

      final assessment = HazmatRepositoryImpl.evaluateRoute(
        route: cleanRoute,
        stops: const [],
        hazmatClass: HazmatClass.class1,
        allZones: seededZones,
      );

      expect(assessment.isCompliant, isTrue);
      expect(assessment.violations, isEmpty);
      expect(assessment.detourDeltaKm, 0.0);
      expect(assessment.isFallbackVerifiedClean, isTrue);
    });
  });

  group('HazmatRoutingCubit State Tests', () {
    late MockHazmatRepository mockRepo;
    late HazmatRoutingCubit cubit;

    setUp(() {
      mockRepo = MockHazmatRepository(zones: seededZones);
      cubit = HazmatRoutingCubit(hazmatRepository: mockRepo);
    });

    tearDown(() {
      cubit.close();
    });

    test(
      'loadAndAssess populates zones, violations, and default CLASS_3 tag',
      () async {
        await cubit.loadAndAssess(route: rt201, stops: rt201Stops);

        expect(cubit.state.status, HazmatRoutingStatus.loaded);
        expect(cubit.state.selectedClass, HazmatClass.class3);
        expect(cubit.state.allZones.length, 6);
        expect(cubit.state.assessment?.violations.length, 3);
        expect(cubit.state.assessment?.isFallbackVerifiedClean, isTrue);
      },
    );

    test(
      'selectHazmatClass updates persistence and recalculates bypasses',
      () async {
        await cubit.loadAndAssess(route: rt201, stops: rt201Stops);
        await cubit.selectHazmatClass(
          hazmatClass: HazmatClass.class9,
          route: rt201,
          stops: rt201Stops,
        );

        expect(cubit.state.selectedClass, HazmatClass.class9);
        expect(mockRepo.assignments[rt201.id], HazmatClass.class9);
        expect(cubit.state.assessment?.violations.length, 1);
        expect(cubit.state.statusMessage, contains('HAZMAT_CLASS_9'));
      },
    );

    test(
      'applyFallbackAndLogAudit persists audit entry and locks fallback flag',
      () async {
        await cubit.loadAndAssess(route: rt201, stops: rt201Stops);
        await cubit.applyFallbackAndLogAudit();

        expect(cubit.state.fallbackApplied, isTrue);
        expect(cubit.state.auditHistory.length, 1);
        expect(cubit.state.auditHistory.first.fallbackVerified, isTrue);
        expect(
          cubit.state.statusMessage,
          contains('Fallback highway bypass locked'),
        );
      },
    );

    test(
      'setZoneFilter filters restriction zones by type and handles errors',
      () async {
        await cubit.loadAndAssess(route: rt201, stops: rt201Stops);

        cubit.setZoneFilter(RestrictionZoneType.residentialTunnel);
        expect(cubit.state.filteredZones.length, 2);

        cubit.setZoneFilter(null);
        expect(cubit.state.filteredZones.length, 6);

        mockRepo.shouldThrow = true;
        await cubit.loadAndAssess(route: rt201, stops: rt201Stops);
        expect(cubit.state.status, HazmatRoutingStatus.error);
        expect(cubit.state.errorMessage, contains('Failed to evaluate HAZMAT'));
      },
    );
  });
}
