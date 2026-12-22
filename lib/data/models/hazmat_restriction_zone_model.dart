import 'dart:convert';

import '../../domain/entities/hazmat_classification.dart';
import '../../domain/entities/hazmat_restriction_zone.dart';

class HazmatRestrictionZoneModel extends HazmatRestrictionZone {
  const HazmatRestrictionZoneModel({
    required super.id,
    required super.name,
    required super.zoneType,
    required super.description,
    required super.polygon,
    required super.restrictedClasses,
    required super.bypassCorridorName,
    required super.bypassWaypoints,
  });

  factory HazmatRestrictionZoneModel.fromMap(Map<String, dynamic> map) {
    final polygon = _decodePoints(map['polygon_json'] as String?);
    final bypassWaypoints = _decodePoints(
      map['bypass_waypoints_json'] as String?,
    );
    final restrictedClasses = _decodeClasses(
      map['restricted_classes_json'] as String?,
    );

    return HazmatRestrictionZoneModel(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      zoneType: RestrictionZoneType.fromDbValue(map['zone_type'] as String?),
      description: map['description'] as String? ?? '',
      polygon: polygon,
      restrictedClasses: restrictedClasses,
      bypassCorridorName: map['bypass_corridor_name'] as String? ?? '',
      bypassWaypoints: bypassWaypoints,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'zone_type': zoneType.dbValue,
      'description': description,
      'polygon_json': jsonEncode(polygon.map((p) => p.toMap()).toList()),
      'restricted_classes_json': jsonEncode(
        restrictedClasses.map((c) => c.tag).toList(),
      ),
      'bypass_corridor_name': bypassCorridorName,
      'bypass_waypoints_json': jsonEncode(
        bypassWaypoints.map((p) => p.toMap()).toList(),
      ),
    };
  }

  static List<GeoPoint> _decodePoints(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((m) => GeoPoint.fromMap(Map<String, dynamic>.from(m)))
            .toList();
      }
    } catch (_) {
      return const [];
    }
    return const [];
  }

  static List<HazmatClass> _decodeClasses(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .map((item) => HazmatClass.fromTag(item.toString()))
            .toList();
      }
    } catch (_) {
      return const [];
    }
    return const [];
  }
}
