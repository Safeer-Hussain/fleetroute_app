import 'package:fleetroute_app/core/database/app_database.dart';
import 'package:fleetroute_app/core/theme/app_theme.dart';
import 'package:fleetroute_app/data/models/hazmat_restriction_zone_model.dart';
import 'package:fleetroute_app/data/repositories/hazmat_repository_impl.dart';
import 'package:fleetroute_app/domain/entities/hazmat_classification.dart';
import 'package:fleetroute_app/domain/entities/hazmat_restriction_zone.dart';
import 'package:fleetroute_app/domain/entities/hazmat_route_assessment.dart';
import 'package:fleetroute_app/domain/entities/route_plan.dart';
import 'package:fleetroute_app/domain/entities/waybill_stop.dart';
import 'package:fleetroute_app/domain/repositories/hazmat_repository.dart';
import 'package:fleetroute_app/presentation/hazmat/cubit/hazmat_routing_cubit.dart';
import 'package:fleetroute_app/presentation/hazmat/hazmat_restrictions_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class WidgetMockHazmatRepository implements HazmatRepository {
  final List<HazmatRestrictionZone> zones = AppDatabase.defaultHazmatZoneSeeds()
      .map((row) => HazmatRestrictionZoneModel.fromMap(row))
      .toList();
  final Map<String, HazmatClass> assignments = {};
  final List<HazmatAuditEntry> audits = [];

  @override
  Future<List<HazmatRestrictionZone>> getAllRestrictionZones() async => zones;

  @override
  Future<HazmatClass> getRouteHazmatClass(String routeId) async =>
      assignments[routeId] ?? HazmatClass.class3;

  @override
  Future<void> saveRouteHazmatClass(
    String routeId,
    HazmatClass hazmatClass,
  ) async {
    assignments[routeId] = hazmatClass;
  }

  @override
  Future<HazmatRouteAssessment> evaluateAndRouteHazmat({
    required RoutePlan route,
    required List<WaybillStop> stops,
    required HazmatClass hazmatClass,
  }) async {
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
  ) async => audits.where((a) => a.routeId == routeId).toList();
}

void main() {
  group('HazmatRestrictionsView Widget Tests', () {
    late WidgetMockHazmatRepository mockRepo;
    late HazmatRoutingCubit cubit;

    final route = HazmatRestrictionsView.defaultCorridorRoute();
    final stops = HazmatRestrictionsView.defaultCorridorStops();

    setUp(() {
      mockRepo = WidgetMockHazmatRepository();
      cubit = HazmatRoutingCubit(hazmatRepository: mockRepo);
    });

    tearDown(() {
      cubit.close();
    });

    Widget buildApp() {
      return MaterialApp(
        theme: AppTheme.darkTheme,
        home: HazmatRestrictionsView(route: route, stops: stops, cubit: cubit),
      );
    }

    testWidgets(
      'Renders HAZMAT header, class chips, geofence map, and bypassed violations',
      (tester) async {
        tester.view.physicalSize = const Size(420, 920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        expect(find.text('HAZMAT Route Restrictions Engine'), findsOneWidget);
        expect(find.text('HAZMAT_CLASS_3'), findsOneWidget);
        expect(find.text('BYPASS REQUIRED'), findsOneWidget);
        expect(
          find.text('Restricted Corridors & Fallback Detours (3)'),
          findsOneWidget,
        );
        expect(find.text('Apply Fallback Highway'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Selecting HAZMAT_CLASS_8 chip reclassifies route to reservoir-only restriction',
      (tester) async {
        tester.view.physicalSize = const Size(420, 920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        final class8Chip = find.byKey(const Key('chip_HAZMAT_CLASS_8'));
        await tester.ensureVisible(class8Chip);
        await tester.tap(class8Chip);
        await tester.pumpAndSettle();

        expect(cubit.state.selectedClass, HazmatClass.class8);
        expect(find.text('HAZMAT_CLASS_8'), findsOneWidget);
        expect(
          find.text('Restricted Corridors & Fallback Detours (1)'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Tapping Apply Fallback Highway logs audit and locks fallback route',
      (tester) async {
        tester.view.physicalSize = const Size(420, 920);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        await tester.tap(find.text('Apply Fallback Highway'));
        await tester.pumpAndSettle();

        expect(mockRepo.audits.length, 1);
        expect(find.text('Fallback Bypass Verified'), findsOneWidget);
        expect(find.text('FALLBACK LOCKED'), findsOneWidget);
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

        expect(find.text('HAZMAT Route Engine'), findsOneWidget);
        expect(
          find.text('Avoidance Polygon Geofence & Detour Map'),
          findsOneWidget,
        );
        expect(find.text('Avoidance Polygon Geofences (6)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
