import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/hazmat_classification.dart';
import '../../domain/entities/hazmat_restriction_zone.dart';
import '../../domain/entities/hazmat_route_assessment.dart';
import '../../domain/entities/route_plan.dart';
import '../../domain/entities/waybill_stop.dart';
import '../../domain/repositories/hazmat_repository.dart';
import '../models/hazmat_restriction_zone_model.dart';

class HazmatRepositoryImpl implements HazmatRepository {
  final AppDatabase database;

  static const double _eps = 1e-10;

  HazmatRepositoryImpl({required this.database});

  @override
  Future<List<HazmatRestrictionZone>> getAllRestrictionZones() async {
    final db = await database.database;
    final maps = await db.query(
      'hazmat_restriction_zones',
      orderBy: 'zone_type ASC, id ASC',
    );
    return maps.map((m) => HazmatRestrictionZoneModel.fromMap(m)).toList();
  }

  @override
  Future<HazmatClass> getRouteHazmatClass(String routeId) async {
    final db = await database.database;
    final rows = await db.query(
      'route_hazmat_assignments',
      where: 'route_id = ?',
      whereArgs: [routeId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return HazmatClass.class3;
    }
    return HazmatClass.fromTag(rows.first['hazmat_class'] as String?);
  }

  @override
  Future<void> saveRouteHazmatClass(
    String routeId,
    HazmatClass hazmatClass,
  ) async {
    final db = await database.database;
    await db.insert('route_hazmat_assignments', {
      'route_id': routeId,
      'hazmat_class': hazmatClass.tag,
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<HazmatRouteAssessment> evaluateAndRouteHazmat({
    required RoutePlan route,
    required List<WaybillStop> stops,
    required HazmatClass hazmatClass,
  }) async {
    final allZones = await getAllRestrictionZones();
    final assessment = evaluateRoute(
      route: route,
      stops: stops,
      hazmatClass: hazmatClass,
      allZones: allZones,
    );
    await saveRouteHazmatClass(route.id, hazmatClass);
    return assessment;
  }

  @override
  Future<void> logComplianceAudit(HazmatRouteAssessment assessment) async {
    final db = await database.database;
    final id = 'HZA-${DateTime.now().microsecondsSinceEpoch}';
    await db.insert('hazmat_compliance_audits', {
      'id': id,
      'route_id': assessment.routeId,
      'hazmat_class': assessment.classification.tag,
      'violations_count': assessment.violations.length,
      'detour_delta_km': assessment.detourDeltaKm,
      'fallback_verified': assessment.isFallbackVerifiedClean ? 1 : 0,
      'bypass_summary': assessment.appliedBypassCorridors.isEmpty
          ? 'Direct route compliant'
          : assessment.appliedBypassCorridors.join('; '),
      'assessed_at': assessment.assessedAt,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<List<HazmatAuditEntry>> getComplianceAuditHistory(
    String routeId,
  ) async {
    final db = await database.database;
    final rows = await db.query(
      'hazmat_compliance_audits',
      where: 'route_id = ?',
      whereArgs: [routeId],
      orderBy: 'assessed_at DESC',
      limit: 20,
    );
    return rows.map((row) {
      return HazmatAuditEntry(
        id: row['id'] as String? ?? '',
        routeId: row['route_id'] as String? ?? '',
        hazmatClass: HazmatClass.fromTag(row['hazmat_class'] as String?),
        violationsCount: (row['violations_count'] as num?)?.toInt() ?? 0,
        detourDeltaKm: (row['detour_delta_km'] as num?)?.toDouble() ?? 0.0,
        fallbackVerified: (row['fallback_verified'] as int? ?? 0) == 1,
        bypassSummary: row['bypass_summary'] as String? ?? '',
        assessedAt: row['assessed_at'] as String? ?? '',
      );
    }).toList();
  }

  /// Pure spatial engine evaluating a route against all active HAZMAT
  /// restriction polygons and computing verified fallback highway detours.
  static HazmatRouteAssessment evaluateRoute({
    required RoutePlan route,
    required List<WaybillStop> stops,
    required HazmatClass hazmatClass,
    required List<HazmatRestrictionZone> allZones,
    String? assessedAtOverride,
  }) {
    final activeZones = allZones
        .where((z) => z.isRestrictedFor(hazmatClass))
        .toList();

    final sortedStops = List<WaybillStop>.from(stops)
      ..sort((a, b) => a.sequenceOrder.compareTo(b.sequenceOrder));

    // Build ordered named waypoint chain, omitting duplicate adjacent coords.
    final namedWaypoints = <_NamedPoint>[
      _NamedPoint(
        route.originName.isEmpty ? 'Origin' : route.originName,
        GeoPoint(route.originLat, route.originLng),
      ),
    ];

    for (final stop in sortedStops) {
      final candidate = GeoPoint(stop.latitude, stop.longitude);
      if (!_isSamePoint(namedWaypoints.last.point, candidate)) {
        namedWaypoints.add(_NamedPoint(stop.stopName, candidate));
      }
    }

    final destination = GeoPoint(route.destinationLat, route.destinationLng);
    if (!_isSamePoint(namedWaypoints.last.point, destination)) {
      namedWaypoints.add(
        _NamedPoint(
          route.destinationName.isEmpty ? 'Destination' : route.destinationName,
          destination,
        ),
      );
    }

    final originalWaypoints = namedWaypoints.map((w) => w.point).toList();
    final originalDistanceKm = computePathDistanceKm(originalWaypoints);

    final fallbackWaypoints = <GeoPoint>[];
    if (namedWaypoints.isNotEmpty) {
      fallbackWaypoints.add(namedWaypoints.first.point);
    }

    final violations = <HazmatZoneViolation>[];
    final appliedCorridors = <String>{};

    for (int i = 0; i < namedWaypoints.length - 1; i++) {
      final start = namedWaypoints[i];
      final end = namedWaypoints[i + 1];

      final hitZones = activeZones
          .where(
            (zone) =>
                segmentIntersectsPolygon(start.point, end.point, zone.polygon),
          )
          .toList();

      if (hitZones.isEmpty) {
        fallbackWaypoints.add(end.point);
        continue;
      }

      // Attempt clean fallback detour using designated highway bypasses first,
      // then escalating bounding-box perimeter bypasses if needed.
      final detourMidpoints = _computeCleanDetour(
        start: start.point,
        end: end.point,
        hitZones: hitZones,
        allActiveZones: activeZones,
      );

      for (final pt in detourMidpoints) {
        if (!_isSamePoint(fallbackWaypoints.last, pt)) {
          fallbackWaypoints.add(pt);
        }
      }
      if (!_isSamePoint(fallbackWaypoints.last, end.point)) {
        fallbackWaypoints.add(end.point);
      }

      for (final zone in hitZones) {
        appliedCorridors.add(zone.bypassCorridorName);
        violations.add(
          HazmatZoneViolation(
            zone: zone,
            segmentIndex: i,
            fromStopName: start.name,
            toStopName: end.name,
            reason:
                '${hazmatClass.tag} prohibited in ${zone.zoneType.label}: ${zone.name}',
            appliedBypassWaypoints: List.unmodifiable(detourMidpoints),
          ),
        );
      }
    }

    final fallbackDistanceKm = computePathDistanceKm(fallbackWaypoints);
    final isClean = isPathClearOfZones(fallbackWaypoints, activeZones);

    return HazmatRouteAssessment(
      routeId: route.id,
      routeName: route.name,
      classification: hazmatClass,
      activeZones: List.unmodifiable(activeZones),
      violations: List.unmodifiable(violations),
      originalWaypoints: List.unmodifiable(originalWaypoints),
      fallbackWaypoints: List.unmodifiable(fallbackWaypoints),
      originalDistanceKm: originalDistanceKm,
      fallbackDistanceKm: fallbackDistanceKm,
      appliedBypassCorridors: List.unmodifiable(appliedCorridors.toList()),
      isFallbackVerifiedClean: isClean,
      assessedAt: assessedAtOverride ?? DateTime.now().toIso8601String(),
    );
  }

  static List<GeoPoint> _computeCleanDetour({
    required GeoPoint start,
    required GeoPoint end,
    required List<HazmatRestrictionZone> hitZones,
    required List<HazmatRestrictionZone> allActiveZones,
  }) {
    // 1. Try single-zone designated bypass corridor in forward or reverse order.
    for (final zone in hitZones) {
      if (zone.bypassWaypoints.isEmpty) continue;
      final forward = zone.bypassWaypoints;
      final reverse = zone.bypassWaypoints.reversed.toList();

      final forwardPath = <GeoPoint>[start, ...forward, end];
      final reversePath = <GeoPoint>[start, ...reverse, end];
      final forwardValid = isPathClearOfZones(forwardPath, allActiveZones);
      final reverseValid = isPathClearOfZones(reversePath, allActiveZones);

      if (forwardValid && reverseValid) {
        return computePathDistanceKm(forwardPath) <=
                computePathDistanceKm(reversePath)
            ? forward
            : reverse;
      } else if (forwardValid) {
        return forward;
      } else if (reverseValid) {
        return reverse;
      }
    }

    // 2. Fallback: compute bounding-box perimeter bypass around the combined
    // envelope of all intersected zones with escalating safety margins.
    for (final buffer in const [0.008, 0.016, 0.028, 0.045]) {
      final candidate = _buildEnvelopeDetour(
        start: start,
        end: end,
        zones: hitZones,
        allActiveZones: allActiveZones,
        bufferDeg: buffer,
      );
      if (candidate != null) return candidate;
    }

    // 3. Final fallback: return shortest designated bypass points.
    final primaryZone = hitZones.first;
    if (primaryZone.bypassWaypoints.isNotEmpty) {
      final f = primaryZone.bypassWaypoints;
      final r = f.reversed.toList();
      final fDist = computePathDistanceKm([start, ...f, end]);
      final rDist = computePathDistanceKm([start, ...r, end]);
      return fDist <= rDist ? f : r;
    }

    return const [];
  }

  static List<GeoPoint>? _buildEnvelopeDetour({
    required GeoPoint start,
    required GeoPoint end,
    required List<HazmatRestrictionZone> zones,
    required List<HazmatRestrictionZone> allActiveZones,
    required double bufferDeg,
  }) {
    double minLat = double.infinity;
    double maxLat = -double.infinity;
    double minLng = double.infinity;
    double maxLng = -double.infinity;

    for (final z in zones) {
      for (final p in z.polygon) {
        if (p.latitude < minLat) minLat = p.latitude;
        if (p.latitude > maxLat) maxLat = p.latitude;
        if (p.longitude < minLng) minLng = p.longitude;
        if (p.longitude > maxLng) maxLng = p.longitude;
      }
    }

    final sw = GeoPoint(minLat - bufferDeg, minLng - bufferDeg);
    final nw = GeoPoint(maxLat + bufferDeg, minLng - bufferDeg);
    final ne = GeoPoint(maxLat + bufferDeg, maxLng + bufferDeg);
    final se = GeoPoint(minLat - bufferDeg, maxLng + bufferDeg);

    final corners = [sw, nw, ne, se];
    final startIdx = _nearestCornerIndex(start, corners);
    final endIdx = _nearestCornerIndex(end, corners);

    final cw = _walkCorners(corners, startIdx, endIdx, clockwise: true);
    final ccw = _walkCorners(corners, startIdx, endIdx, clockwise: false);

    final cwPath = <GeoPoint>[start, ...cw, end];
    final ccwPath = <GeoPoint>[start, ...ccw, end];
    final cwValid = isPathClearOfZones(cwPath, allActiveZones);
    final ccwValid = isPathClearOfZones(ccwPath, allActiveZones);

    if (cwValid && ccwValid) {
      return computePathDistanceKm(cwPath) <= computePathDistanceKm(ccwPath)
          ? cw
          : ccw;
    } else if (cwValid) {
      return cw;
    } else if (ccwValid) {
      return ccw;
    }
    return null;
  }

  static int _nearestCornerIndex(GeoPoint pt, List<GeoPoint> corners) {
    int best = 0;
    double bestDist = double.infinity;
    for (int i = 0; i < corners.length; i++) {
      final d = _haversineKm(pt, corners[i]);
      if (d < bestDist) {
        bestDist = d;
        best = i;
      }
    }
    return best;
  }

  static List<GeoPoint> _walkCorners(
    List<GeoPoint> corners,
    int startIdx,
    int endIdx, {
    required bool clockwise,
  }) {
    final result = <GeoPoint>[corners[startIdx]];
    int current = startIdx;
    final step = clockwise ? 1 : -1;
    int guard = 0;
    while (current != endIdx && guard < corners.length) {
      current = (current + step + corners.length) % corners.length;
      result.add(corners[current]);
      guard++;
    }
    return result;
  }

  static bool isPathClearOfZones(
    List<GeoPoint> path,
    List<HazmatRestrictionZone> zones,
  ) {
    if (path.length < 2) return true;
    for (int i = 0; i < path.length - 1; i++) {
      for (final zone in zones) {
        if (segmentIntersectsPolygon(path[i], path[i + 1], zone.polygon)) {
          return false;
        }
      }
    }
    return true;
  }

  /// Ray-casting point-in-polygon check with boundary tolerance.
  static bool isPointInPolygon(GeoPoint point, List<GeoPoint> polygon) {
    if (polygon.length < 3) return false;

    final px = point.longitude;
    final py = point.latitude;

    bool inside = false;
    for (int i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final p1 = polygon[i];
      final p2 = polygon[j];

      if (_isPointOnSegment(point, p1, p2)) {
        return true;
      }

      final yi = p1.latitude;
      final yj = p2.latitude;
      final xi = p1.longitude;
      final xj = p2.longitude;

      final intersects =
          ((yi > py) != (yj > py)) &&
          (px <
              (xj - xi) * (py - yi) / ((yj - yi) == 0 ? _eps : (yj - yi)) + xi);
      if (intersects) inside = !inside;
    }

    return inside;
  }

  /// Checks whether segment A->B enters, crosses, or lies inside polygon.
  static bool segmentIntersectsPolygon(
    GeoPoint a,
    GeoPoint b,
    List<GeoPoint> polygon,
  ) {
    if (polygon.length < 3) return false;
    if (isPointInPolygon(a, polygon) || isPointInPolygon(b, polygon)) {
      return true;
    }

    for (int i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      if (segmentsIntersect(a, b, polygon[j], polygon[i])) {
        return true;
      }
    }
    return false;
  }

  /// Robust 2D orientation-based segment intersection test.
  static bool segmentsIntersect(
    GeoPoint p1,
    GeoPoint p2,
    GeoPoint p3,
    GeoPoint p4,
  ) {
    final o1 = _orientation(p1, p2, p3);
    final o2 = _orientation(p1, p2, p4);
    final o3 = _orientation(p3, p4, p1);
    final o4 = _orientation(p3, p4, p2);

    if (o1 != o2 && o3 != o4) return true;
    if (o1 == 0 && _isPointOnSegment(p3, p1, p2)) return true;
    if (o2 == 0 && _isPointOnSegment(p4, p1, p2)) return true;
    if (o3 == 0 && _isPointOnSegment(p1, p3, p4)) return true;
    if (o4 == 0 && _isPointOnSegment(p2, p3, p4)) return true;
    return false;
  }

  static int _orientation(GeoPoint a, GeoPoint b, GeoPoint c) {
    final val =
        (b.latitude - a.latitude) * (c.longitude - b.longitude) -
        (b.longitude - a.longitude) * (c.latitude - b.latitude);
    if (val.abs() < _eps) return 0;
    return val > 0 ? 1 : 2;
  }

  static bool _isPointOnSegment(GeoPoint p, GeoPoint a, GeoPoint b) {
    final cross =
        (p.latitude - a.latitude) * (b.longitude - a.longitude) -
        (p.longitude - a.longitude) * (b.latitude - a.latitude);
    if (cross.abs() > _eps) return false;
    return p.longitude >= math.min(a.longitude, b.longitude) - _eps &&
        p.longitude <= math.max(a.longitude, b.longitude) + _eps &&
        p.latitude >= math.min(a.latitude, b.latitude) - _eps &&
        p.latitude <= math.max(a.latitude, b.latitude) + _eps;
  }

  static bool _isSamePoint(GeoPoint a, GeoPoint b) {
    return (a.latitude - b.latitude).abs() < 1e-6 &&
        (a.longitude - b.longitude).abs() < 1e-6;
  }

  static double computePathDistanceKm(List<GeoPoint> waypoints) {
    if (waypoints.length < 2) return 0.0;
    double total = 0.0;
    for (int i = 0; i < waypoints.length - 1; i++) {
      total += _haversineKm(waypoints[i], waypoints[i + 1]);
    }
    return total;
  }

  static double _haversineKm(GeoPoint a, GeoPoint b) {
    const p = 0.017453292519943295;
    final hav =
        0.5 -
        math.cos((b.latitude - a.latitude) * p) / 2 +
        math.cos(a.latitude * p) *
            math.cos(b.latitude * p) *
            (1 - math.cos((b.longitude - a.longitude) * p)) /
            2;
    return 12742 * math.asin(math.sqrt(hav.clamp(0.0, 1.0)));
  }
}

class _NamedPoint {
  final String name;
  final GeoPoint point;

  const _NamedPoint(this.name, this.point);
}
