import 'package:equatable/equatable.dart';

import 'hazmat_classification.dart';

class GeoPoint extends Equatable {
  final double latitude;
  final double longitude;

  const GeoPoint(this.latitude, this.longitude);

  Map<String, double> toMap() => {'lat': latitude, 'lng': longitude};

  factory GeoPoint.fromMap(Map<String, dynamic> map) {
    return GeoPoint(
      (map['lat'] as num?)?.toDouble() ?? 0.0,
      (map['lng'] as num?)?.toDouble() ?? 0.0,
    );
  }

  @override
  List<Object?> get props => [latitude, longitude];
}

enum RestrictionZoneType {
  residentialTunnel('RESIDENTIAL_TUNNEL', 'Residential Tunnel'),
  waterReservoir('WATER_RESERVOIR', 'Water Reservoir'),
  congestedUrbanCore('CONGESTED_URBAN_CORE', 'Congested Urban Core');

  final String dbValue;
  final String label;

  const RestrictionZoneType(this.dbValue, this.label);

  static RestrictionZoneType fromDbValue(String? value) {
    switch (value?.toUpperCase()) {
      case 'RESIDENTIAL_TUNNEL':
        return RestrictionZoneType.residentialTunnel;
      case 'WATER_RESERVOIR':
        return RestrictionZoneType.waterReservoir;
      case 'CONGESTED_URBAN_CORE':
      default:
        return RestrictionZoneType.congestedUrbanCore;
    }
  }
}

class HazmatRestrictionZone extends Equatable {
  final String id;
  final String name;
  final RestrictionZoneType zoneType;
  final String description;
  final List<GeoPoint> polygon;
  final List<HazmatClass> restrictedClasses;
  final String bypassCorridorName;
  final List<GeoPoint> bypassWaypoints;

  const HazmatRestrictionZone({
    required this.id,
    required this.name,
    required this.zoneType,
    required this.description,
    required this.polygon,
    required this.restrictedClasses,
    required this.bypassCorridorName,
    required this.bypassWaypoints,
  });

  bool isRestrictedFor(HazmatClass hazmatClass) {
    if (restrictedClasses.contains(hazmatClass)) return true;
    switch (zoneType) {
      case RestrictionZoneType.residentialTunnel:
        return hazmatClass.restrictsTunnels;
      case RestrictionZoneType.waterReservoir:
        return hazmatClass.restrictsReservoirs;
      case RestrictionZoneType.congestedUrbanCore:
        return hazmatClass.restrictsUrbanCores;
    }
  }

  GeoPoint get centroid {
    if (polygon.isEmpty) return const GeoPoint(0.0, 0.0);
    double sumLat = 0.0;
    double sumLng = 0.0;
    for (final pt in polygon) {
      sumLat += pt.latitude;
      sumLng += pt.longitude;
    }
    return GeoPoint(sumLat / polygon.length, sumLng / polygon.length);
  }

  @override
  List<Object?> get props => [
    id,
    name,
    zoneType,
    description,
    polygon,
    restrictedClasses,
    bypassCorridorName,
    bypassWaypoints,
  ];
}
