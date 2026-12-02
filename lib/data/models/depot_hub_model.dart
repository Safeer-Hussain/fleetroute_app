import '../../domain/entities/depot_hub.dart';

class DepotHubModel extends DepotHub {
  const DepotHubModel({
    required super.id,
    required super.name,
    required super.region,
    required super.latitude,
    required super.longitude,
    required super.totalBayCapacity,
    required super.availableIdleTrucks,
    required super.pendingWaybills,
    required super.baselineDeadheadKmPerRebalance,
  });

  factory DepotHubModel.fromMap(Map<String, dynamic> map) {
    return DepotHubModel(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      region: map['region'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      totalBayCapacity: (map['total_bay_capacity'] as num?)?.toInt() ?? 0,
      availableIdleTrucks: (map['available_idle_trucks'] as num?)?.toInt() ?? 0,
      pendingWaybills: (map['pending_waybills'] as num?)?.toInt() ?? 0,
      baselineDeadheadKmPerRebalance:
          (map['baseline_deadhead_km'] as num?)?.toDouble() ?? 45.0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'region': region,
      'latitude': latitude,
      'longitude': longitude,
      'total_bay_capacity': totalBayCapacity,
      'available_idle_trucks': availableIdleTrucks,
      'pending_waybills': pendingWaybills,
      'baseline_deadhead_km': baselineDeadheadKmPerRebalance,
    };
  }

  factory DepotHubModel.fromEntity(DepotHub entity) {
    return DepotHubModel(
      id: entity.id,
      name: entity.name,
      region: entity.region,
      latitude: entity.latitude,
      longitude: entity.longitude,
      totalBayCapacity: entity.totalBayCapacity,
      availableIdleTrucks: entity.availableIdleTrucks,
      pendingWaybills: entity.pendingWaybills,
      baselineDeadheadKmPerRebalance: entity.baselineDeadheadKmPerRebalance,
    );
  }
}
