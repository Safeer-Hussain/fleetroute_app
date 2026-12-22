import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/injection_container.dart' as di;
import '../../core/utils/app_feedback.dart';
import '../../domain/entities/hazmat_classification.dart';
import '../../domain/entities/hazmat_restriction_zone.dart';
import '../../domain/entities/hazmat_route_assessment.dart';
import '../../domain/entities/route_plan.dart';
import '../../domain/entities/waybill_stop.dart';
import 'cubit/hazmat_routing_cubit.dart';
import 'cubit/hazmat_routing_state.dart';

class HazmatRestrictionsView extends StatelessWidget {
  final RoutePlan route;
  final List<WaybillStop> stops;
  final HazmatRoutingCubit? cubit;

  const HazmatRestrictionsView({
    super.key,
    required this.route,
    required this.stops,
    this.cubit,
  });

  static Future<void> show({
    required BuildContext context,
    required RoutePlan route,
    required List<WaybillStop> stops,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HazmatRestrictionsView(route: route, stops: stops),
      ),
    );
  }

  static RoutePlan defaultCorridorRoute() => const RoutePlan(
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

  static List<WaybillStop> defaultCorridorStops() => const [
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

  @override
  Widget build(BuildContext context) {
    if (cubit != null) {
      return BlocProvider<HazmatRoutingCubit>.value(
        value: cubit!..loadAndAssess(route: route, stops: stops),
        child: _HazmatContent(route: route, stops: stops),
      );
    }

    return BlocProvider<HazmatRoutingCubit>(
      create: (_) =>
          di.sl<HazmatRoutingCubit>()
            ..loadAndAssess(route: route, stops: stops),
      child: _HazmatContent(route: route, stops: stops),
    );
  }
}

class _HazmatContent extends StatelessWidget {
  final RoutePlan route;
  final List<WaybillStop> stops;

  const _HazmatContent({required this.route, required this.stops});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return BlocConsumer<HazmatRoutingCubit, HazmatRoutingState>(
      listener: (context, state) {
        if (state.statusMessage != null) {
          AppFeedback.showSuccess(context, state.statusMessage!);
          context.read<HazmatRoutingCubit>().clearStatusMessage();
        } else if (state.errorMessage != null) {
          AppFeedback.showError(context, state.errorMessage!);
        }
      },
      builder: (context, state) {
        final assessment = state.assessment;

        return Scaffold(
          backgroundColor: colorScheme.surface,
          appBar: AppBar(
            toolbarHeight: isLandscape ? 36 : 48,
            backgroundColor: colorScheme.surfaceContainer,
            elevation: 0,
            title: Text(
              isLandscape
                  ? 'HAZMAT Route Engine'
                  : 'HAZMAT Route Restrictions Engine',
              style: TextStyle(
                fontSize: isLandscape ? 12 : 14,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      state.selectedClass.tag,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          floatingActionButton: assessment != null
              ? FloatingActionButton.extended(
                  heroTag: 'fab_hazmat_apply_fallback',
                  backgroundColor: state.fallbackApplied
                      ? colorScheme.secondary
                      : colorScheme.primary,
                  foregroundColor: state.fallbackApplied
                      ? colorScheme.onSecondary
                      : colorScheme.onPrimary,
                  icon: state.status == HazmatRoutingStatus.loggingAudit
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colorScheme.onPrimary,
                          ),
                        )
                      : Icon(
                          state.fallbackApplied
                              ? Icons.verified
                              : Icons.alt_route,
                          size: 18,
                        ),
                  label: Text(
                    state.fallbackApplied
                        ? 'Fallback Bypass Verified'
                        : assessment.isCompliant
                        ? 'Log Compliance Audit'
                        : 'Apply Fallback Highway',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: state.status == HazmatRoutingStatus.loggingAudit
                      ? null
                      : () => context
                            .read<HazmatRoutingCubit>()
                            .applyFallbackAndLogAudit(),
                )
              : null,
          body:
              state.status == HazmatRoutingStatus.loading && assessment == null
              ? Center(
                  child: CircularProgressIndicator(color: colorScheme.primary),
                )
              : assessment == null
              ? Center(
                  child: Text(
                    'Unable to assess HAZMAT corridor restrictions.',
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                  ),
                )
              : isLandscape
              ? _LandscapeLayout(
                  route: route,
                  stops: stops,
                  assessment: assessment,
                  state: state,
                )
              : _PortraitLayout(
                  route: route,
                  stops: stops,
                  assessment: assessment,
                  state: state,
                ),
        );
      },
    );
  }
}

class _PortraitLayout extends StatelessWidget {
  final RoutePlan route;
  final List<WaybillStop> stops;
  final HazmatRouteAssessment assessment;
  final HazmatRoutingState state;

  const _PortraitLayout({
    required this.route,
    required this.stops,
    required this.assessment,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ComplianceSummaryCard(assessment: assessment, state: state),
          const SizedBox(height: 12),
          _ClassificationSelectorCard(route: route, stops: stops, state: state),
          const SizedBox(height: 12),
          _GeofenceSchematicCard(assessment: assessment),
          const SizedBox(height: 14),
          _ViolationsSection(assessment: assessment),
          const SizedBox(height: 14),
          _ZonesRegistrySection(state: state),
          if (state.auditHistory.isNotEmpty) ...[
            const SizedBox(height: 14),
            _AuditHistorySection(entries: state.auditHistory),
          ],
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

class _LandscapeLayout extends StatelessWidget {
  final RoutePlan route;
  final List<WaybillStop> stops;
  final HazmatRouteAssessment assessment;
  final HazmatRoutingState state;

  const _LandscapeLayout({
    required this.route,
    required this.stops,
    required this.assessment,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 5,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ComplianceSummaryCard(assessment: assessment, state: state),
                const SizedBox(height: 10),
                _ClassificationSelectorCard(
                  route: route,
                  stops: stops,
                  state: state,
                ),
                const SizedBox(height: 10),
                _GeofenceSchematicCard(assessment: assessment),
                const SizedBox(height: 72),
              ],
            ),
          ),
        ),
        VerticalDivider(width: 1, color: colorScheme.outlineVariant),
        Expanded(
          flex: 5,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ViolationsSection(assessment: assessment),
                const SizedBox(height: 12),
                _ZonesRegistrySection(state: state),
                if (state.auditHistory.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _AuditHistorySection(entries: state.auditHistory),
                ],
                const SizedBox(height: 72),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ComplianceSummaryCard extends StatelessWidget {
  final HazmatRouteAssessment assessment;
  final HazmatRoutingState state;

  const _ComplianceSummaryCard({required this.assessment, required this.state});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final badgeBg = state.fallbackApplied
        ? colorScheme.secondaryContainer
        : assessment.isCompliant
        ? colorScheme.secondaryContainer
        : colorScheme.errorContainer;
    final badgeFg = state.fallbackApplied
        ? colorScheme.onSecondaryContainer
        : assessment.isCompliant
        ? colorScheme.onSecondaryContainer
        : colorScheme.onErrorContainer;
    final badgeLabel = state.fallbackApplied
        ? 'FALLBACK LOCKED'
        : assessment.isCompliant
        ? 'ROUTE COMPLIANT'
        : 'BYPASS REQUIRED';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      color: colorScheme.primary,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        assessment.routeName,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: 'Violations',
                  value: '${assessment.violations.length}',
                  icon: Icons.gpp_maybe_outlined,
                  accentColor: assessment.violations.isEmpty
                      ? colorScheme.secondary
                      : colorScheme.error,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricTile(
                  label: 'Detour Delta',
                  value: '+${assessment.detourDeltaKm.toStringAsFixed(1)} km',
                  icon: Icons.alt_route,
                  accentColor: colorScheme.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricTile(
                  label: 'Bypass Check',
                  value: assessment.isFallbackVerifiedClean
                      ? 'CLEAN'
                      : 'REVIEW',
                  icon: Icons.verified_user_outlined,
                  accentColor: assessment.isFallbackVerifiedClean
                      ? colorScheme.secondary
                      : colorScheme.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  'Direct: ${assessment.originalDistanceKm.toStringAsFixed(1)} km',
                  style: TextStyle(
                    fontSize: 10,
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Fallback: ${assessment.fallbackDistanceKm.toStringAsFixed(1)} km',
                  style: TextStyle(
                    fontSize: 10,
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  assessment.classification.restrictionSummary,
                  style: TextStyle(
                    fontSize: 10,
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: accentColor),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            label,
            style: TextStyle(fontSize: 9, color: colorScheme.onSurfaceVariant),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _ClassificationSelectorCard extends StatelessWidget {
  final RoutePlan route;
  final List<WaybillStop> stops;
  final HazmatRoutingState state;

  const _ClassificationSelectorCard({
    required this.route,
    required this.stops,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final selected = state.selectedClass;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_fire_department_outlined,
                size: 16,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Route HAZMAT Classification Tag (UN Class 1-9)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Placard ${selected.placardCode} · ${selected.title}',
            style: TextStyle(fontSize: 10, color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: HazmatClass.values.map((hazmatClass) {
              final isSelected = hazmatClass == selected;
              return ChoiceChip(
                key: Key('chip_${hazmatClass.tag}'),
                label: Text(hazmatClass.shortLabel),
                selected: isSelected,
                labelStyle: TextStyle(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? colorScheme.onPrimary
                      : colorScheme.onSurface,
                ),
                selectedColor: colorScheme.primary,
                backgroundColor: colorScheme.surfaceContainerHighest,
                visualDensity: VisualDensity.compact,
                onSelected: (_) =>
                    context.read<HazmatRoutingCubit>().selectHazmatClass(
                      hazmatClass: hazmatClass,
                      route: route,
                      stops: stops,
                    ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _GeofenceSchematicCard extends StatelessWidget {
  final HazmatRouteAssessment assessment;

  const _GeofenceSchematicCard({required this.assessment});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Avoidance Polygon Geofence & Detour Map',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${assessment.activeZones.length} active zones',
                style: TextStyle(
                  fontSize: 10,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            height: 170,
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: CustomPaint(
                painter: _HazmatCorridorPainter(
                  assessment: assessment,
                  restrictedColor: colorScheme.error,
                  reservoirColor: colorScheme.tertiary,
                  urbanColor: colorScheme.secondary,
                  fallbackColor: colorScheme.primary,
                  gridColor: colorScheme.outlineVariant,
                  nodeColor: colorScheme.onSurface,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              _LegendDot(color: colorScheme.error, label: 'Original Route'),
              _LegendDot(color: colorScheme.primary, label: 'Fallback Bypass'),
              _LegendDot(color: colorScheme.error, label: 'Tunnel'),
              _LegendDot(color: colorScheme.tertiary, label: 'Reservoir'),
              _LegendDot(color: colorScheme.secondary, label: 'Urban Core'),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 9, color: colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _HazmatCorridorPainter extends CustomPainter {
  final HazmatRouteAssessment assessment;
  final Color restrictedColor;
  final Color reservoirColor;
  final Color urbanColor;
  final Color fallbackColor;
  final Color gridColor;
  final Color nodeColor;

  const _HazmatCorridorPainter({
    required this.assessment,
    required this.restrictedColor,
    required this.reservoirColor,
    required this.urbanColor,
    required this.fallbackColor,
    required this.gridColor,
    required this.nodeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final allPoints = <GeoPoint>[
      ...assessment.originalWaypoints,
      ...assessment.fallbackWaypoints,
      for (final z in assessment.activeZones) ...z.polygon,
    ];
    if (allPoints.isEmpty) return;

    double minLat = double.infinity;
    double maxLat = -double.infinity;
    double minLng = double.infinity;
    double maxLng = -double.infinity;
    for (final pt in allPoints) {
      minLat = math.min(minLat, pt.latitude);
      maxLat = math.max(maxLat, pt.latitude);
      minLng = math.min(minLng, pt.longitude);
      maxLng = math.max(maxLng, pt.longitude);
    }

    final latSpan = math.max(maxLat - minLat, 0.02);
    final lngSpan = math.max(maxLng - minLng, 0.02);
    const pad = 18.0;

    Offset toOffset(GeoPoint p) {
      final nx = (p.longitude - minLng) / lngSpan;
      final ny = 1.0 - ((p.latitude - minLat) / latSpan);
      return Offset(
        pad + nx * (size.width - pad * 2),
        pad + ny * (size.height - pad * 2),
      );
    }

    // Subtle schematic grid
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.45)
      ..strokeWidth = 0.8;
    for (int i = 1; i < 4; i++) {
      final y = size.height * i / 4;
      final x = size.width * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    // Restricted geofence polygons
    for (final zone in assessment.activeZones) {
      if (zone.polygon.length < 3) continue;
      final Color zoneColor;
      switch (zone.zoneType) {
        case RestrictionZoneType.residentialTunnel:
          zoneColor = restrictedColor;
          break;
        case RestrictionZoneType.waterReservoir:
          zoneColor = reservoirColor;
          break;
        case RestrictionZoneType.congestedUrbanCore:
          zoneColor = urbanColor;
          break;
      }

      final polyPath = Path();
      final first = toOffset(zone.polygon.first);
      polyPath.moveTo(first.dx, first.dy);
      for (int i = 1; i < zone.polygon.length; i++) {
        final o = toOffset(zone.polygon[i]);
        polyPath.lineTo(o.dx, o.dy);
      }
      polyPath.close();

      canvas.drawPath(
        polyPath,
        Paint()
          ..color = zoneColor.withValues(alpha: 0.22)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        polyPath,
        Paint()
          ..color = zoneColor.withValues(alpha: 0.85)
          ..strokeWidth = 1.4
          ..style = PaintingStyle.stroke,
      );
    }

    // Original route (error color)
    if (assessment.originalWaypoints.length >= 2) {
      final origPath = Path();
      final start = toOffset(assessment.originalWaypoints.first);
      origPath.moveTo(start.dx, start.dy);
      for (int i = 1; i < assessment.originalWaypoints.length; i++) {
        final o = toOffset(assessment.originalWaypoints[i]);
        origPath.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(
        origPath,
        Paint()
          ..color = restrictedColor.withValues(alpha: 0.75)
          ..strokeWidth = 2.0
          ..style = PaintingStyle.stroke,
      );
    }

    // Fallback highway bypass route (primary color)
    if (assessment.fallbackWaypoints.length >= 2) {
      final bypassPath = Path();
      final start = toOffset(assessment.fallbackWaypoints.first);
      bypassPath.moveTo(start.dx, start.dy);
      for (int i = 1; i < assessment.fallbackWaypoints.length; i++) {
        final o = toOffset(assessment.fallbackWaypoints[i]);
        bypassPath.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(
        bypassPath,
        Paint()
          ..color = fallbackColor
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
    }

    // Original stop nodes
    final nodePaint = Paint()..color = nodeColor;
    for (final pt in assessment.originalWaypoints) {
      canvas.drawCircle(toOffset(pt), 3.6, nodePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _HazmatCorridorPainter oldDelegate) {
    return oldDelegate.assessment != assessment;
  }
}

class _ViolationsSection extends StatelessWidget {
  final HazmatRouteAssessment assessment;

  const _ViolationsSection({required this.assessment});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Restricted Corridors & Fallback Detours (${assessment.violations.length})',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              assessment.isFallbackVerifiedClean ? 'Verified Safe' : 'Pending',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: assessment.isFallbackVerifiedClean
                    ? colorScheme.secondary
                    : colorScheme.error,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (assessment.violations.isEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.secondaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: colorScheme.secondary.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_outline,
                  color: colorScheme.secondary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'No restricted tunnels, reservoirs, or urban cores intersect this route for ${assessment.routeTag}.',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          ...assessment.violations.map((v) => _ViolationCard(violation: v)),
      ],
    );
  }
}

class _ViolationCard extends StatelessWidget {
  final HazmatZoneViolation violation;

  const _ViolationCard({required this.violation});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.error.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  violation.zone.zoneType.label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onErrorContainer,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Segment ${violation.segmentIndex + 1}',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            violation.zone.name,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${violation.fromStopName} -> ${violation.toStopName}',
            style: TextStyle(fontSize: 10, color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              children: [
                Icon(Icons.alt_route, size: 14, color: colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Fallback: ${violation.zone.bypassCorridorName} (${violation.appliedBypassWaypoints.length} waypoints)',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ZonesRegistrySection extends StatelessWidget {
  final HazmatRoutingState state;

  const _ZonesRegistrySection({required this.state});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final zones = state.filteredZones;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Avoidance Polygon Geofences (${zones.length})',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _filterChip(context, 'All', null, colorScheme),
            _filterChip(
              context,
              'Tunnels',
              RestrictionZoneType.residentialTunnel,
              colorScheme,
            ),
            _filterChip(
              context,
              'Reservoirs',
              RestrictionZoneType.waterReservoir,
              colorScheme,
            ),
            _filterChip(
              context,
              'Urban Cores',
              RestrictionZoneType.congestedUrbanCore,
              colorScheme,
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...zones.map(
          (z) => _ZoneCard(
            zone: z,
            isRestrictedNow: z.isRestrictedFor(state.selectedClass),
          ),
        ),
      ],
    );
  }

  Widget _filterChip(
    BuildContext context,
    String label,
    RestrictionZoneType? type,
    ColorScheme colorScheme,
  ) {
    final isSelected = state.zoneTypeFilter == type;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      labelStyle: TextStyle(
        fontSize: 10,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? colorScheme.onPrimary : colorScheme.onSurface,
      ),
      selectedColor: colorScheme.primary,
      backgroundColor: colorScheme.surfaceContainerHighest,
      visualDensity: VisualDensity.compact,
      onSelected: (_) => context.read<HazmatRoutingCubit>().setZoneFilter(type),
    );
  }
}

class _ZoneCard extends StatelessWidget {
  final HazmatRestrictionZone zone;
  final bool isRestrictedNow;

  const _ZoneCard({required this.zone, required this.isRestrictedNow});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isRestrictedNow
              ? colorScheme.primary.withValues(alpha: 0.4)
              : colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  zone.name,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isRestrictedNow
                      ? colorScheme.errorContainer
                      : colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  isRestrictedNow ? 'RESTRICTED' : 'CLEARED',
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    color: isRestrictedNow
                        ? colorScheme.onErrorContainer
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${zone.id} · ${zone.zoneType.label} · ${zone.polygon.length}-vertex polygon',
            style: TextStyle(fontSize: 10, color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(
            zone.description,
            style: TextStyle(fontSize: 10, color: colorScheme.onSurface),
          ),
          const SizedBox(height: 4),
          Text(
            'Bypass Corridor: ${zone.bypassCorridorName}',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AuditHistorySection extends StatelessWidget {
  final List<HazmatAuditEntry> entries;

  const _AuditHistorySection({required this.entries});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Compliance Audit History (${entries.length})',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        ...entries.take(5).map((entry) {
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Row(
              children: [
                Icon(
                  entry.fallbackVerified
                      ? Icons.verified_outlined
                      : Icons.warning_amber_outlined,
                  size: 16,
                  color: entry.fallbackVerified
                      ? colorScheme.secondary
                      : colorScheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${entry.hazmatClass.tag} · ${entry.violationsCount} zone(s) · +${entry.detourDeltaKm.toStringAsFixed(1)} km',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        entry.bypassSummary,
                        style: TextStyle(
                          fontSize: 9.5,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
