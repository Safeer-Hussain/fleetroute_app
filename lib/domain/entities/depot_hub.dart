import 'package:equatable/equatable.dart';

enum DepotLoadStatus {
  surplus,
  balanced,
  deficit;

  String get label {
    switch (this) {
      case DepotLoadStatus.surplus:
        return 'SURPLUS';
      case DepotLoadStatus.balanced:
        return 'BALANCED';
      case DepotLoadStatus.deficit:
        return 'HIGH DEMAND';
    }
  }
}

class DepotHub extends Equatable {
  final String id;
  final String name;
  final String region;
  final double latitude;
  final double longitude;
  final int totalBayCapacity;
  final int availableIdleTrucks;
  final int pendingWaybills;
  final double baselineDeadheadKmPerRebalance;

  const DepotHub({
    required this.id,
    required this.name,
    required this.region,
    required this.latitude,
    required this.longitude,
    required this.totalBayCapacity,
    required this.availableIdleTrucks,
    required this.pendingWaybills,
    required this.baselineDeadheadKmPerRebalance,
  });

  /// Vehicle availability vs pending waybill ratio.
  double get truckToWaybillRatio {
    if (pendingWaybills <= 0) {
      return availableIdleTrucks > 0 ? availableIdleTrucks.toDouble() : 1.0;
    }
    return availableIdleTrucks / pendingWaybills;
  }

  /// Positive indicates excess idle trucks; negative indicates truck deficit.
  int get netTruckBalance => availableIdleTrucks - pendingWaybills;

  DepotLoadStatus get loadStatus {
    if (netTruckBalance > 0) return DepotLoadStatus.surplus;
    if (netTruckBalance < 0) return DepotLoadStatus.deficit;
    return DepotLoadStatus.balanced;
  }

  double get coverageRatioClamped => truckToWaybillRatio.clamp(0.0, 2.0) / 2.0;

  String get formattedRatio {
    if (pendingWaybills <= 0) {
      return availableIdleTrucks > 0 ? '$availableIdleTrucks:0 Idle' : '1.00:1';
    }
    return '${truckToWaybillRatio.toStringAsFixed(2)}:1';
  }

  DepotHub copyWith({
    String? id,
    String? name,
    String? region,
    double? latitude,
    double? longitude,
    int? totalBayCapacity,
    int? availableIdleTrucks,
    int? pendingWaybills,
    double? baselineDeadheadKmPerRebalance,
  }) {
    return DepotHub(
      id: id ?? this.id,
      name: name ?? this.name,
      region: region ?? this.region,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      totalBayCapacity: totalBayCapacity ?? this.totalBayCapacity,
      availableIdleTrucks: availableIdleTrucks ?? this.availableIdleTrucks,
      pendingWaybills: pendingWaybills ?? this.pendingWaybills,
      baselineDeadheadKmPerRebalance:
          baselineDeadheadKmPerRebalance ?? this.baselineDeadheadKmPerRebalance,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    region,
    latitude,
    longitude,
    totalBayCapacity,
    availableIdleTrucks,
    pendingWaybills,
    baselineDeadheadKmPerRebalance,
  ];
}
