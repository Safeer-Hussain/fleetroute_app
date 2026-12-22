import 'package:equatable/equatable.dart';

import 'hazmat_classification.dart';
import 'hazmat_restriction_zone.dart';

class HazmatZoneViolation extends Equatable {
  final HazmatRestrictionZone zone;
  final int segmentIndex;
  final String fromStopName;
  final String toStopName;
  final String reason;
  final List<GeoPoint> appliedBypassWaypoints;

  const HazmatZoneViolation({
    required this.zone,
    required this.segmentIndex,
    required this.fromStopName,
    required this.toStopName,
    required this.reason,
    required this.appliedBypassWaypoints,
  });

  @override
  List<Object?> get props => [
    zone,
    segmentIndex,
    fromStopName,
    toStopName,
    reason,
    appliedBypassWaypoints,
  ];
}

class HazmatRouteAssessment extends Equatable {
  final String routeId;
  final String routeName;
  final HazmatClass classification;
  final List<HazmatRestrictionZone> activeZones;
  final List<HazmatZoneViolation> violations;
  final List<GeoPoint> originalWaypoints;
  final List<GeoPoint> fallbackWaypoints;
  final double originalDistanceKm;
  final double fallbackDistanceKm;
  final List<String> appliedBypassCorridors;
  final bool isFallbackVerifiedClean;
  final String assessedAt;

  const HazmatRouteAssessment({
    required this.routeId,
    required this.routeName,
    required this.classification,
    required this.activeZones,
    required this.violations,
    required this.originalWaypoints,
    required this.fallbackWaypoints,
    required this.originalDistanceKm,
    required this.fallbackDistanceKm,
    required this.appliedBypassCorridors,
    required this.isFallbackVerifiedClean,
    required this.assessedAt,
  });

  bool get isCompliant => violations.isEmpty;

  String get routeTag => classification.tag;

  double get detourDeltaKm =>
      (fallbackDistanceKm - originalDistanceKm).clamp(0.0, double.infinity);

  bool get hasFallbackRoute =>
      violations.isNotEmpty && fallbackWaypoints.length >= 2;

  @override
  List<Object?> get props => [
    routeId,
    routeName,
    classification,
    activeZones,
    violations,
    originalWaypoints,
    fallbackWaypoints,
    originalDistanceKm,
    fallbackDistanceKm,
    appliedBypassCorridors,
    isFallbackVerifiedClean,
    assessedAt,
  ];
}
