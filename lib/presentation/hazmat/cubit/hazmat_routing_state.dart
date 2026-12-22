import 'package:equatable/equatable.dart';

import '../../../domain/entities/hazmat_classification.dart';
import '../../../domain/entities/hazmat_restriction_zone.dart';
import '../../../domain/entities/hazmat_route_assessment.dart';

enum HazmatRoutingStatus { initial, loading, loaded, loggingAudit, error }

class HazmatRoutingState extends Equatable {
  final HazmatRoutingStatus status;
  final HazmatClass selectedClass;
  final List<HazmatRestrictionZone> allZones;
  final HazmatRouteAssessment? assessment;
  final List<HazmatAuditEntry> auditHistory;
  final RestrictionZoneType? zoneTypeFilter;
  final bool fallbackApplied;
  final String? statusMessage;
  final String? errorMessage;

  const HazmatRoutingState({
    this.status = HazmatRoutingStatus.initial,
    this.selectedClass = HazmatClass.class3,
    this.allZones = const [],
    this.assessment,
    this.auditHistory = const [],
    this.zoneTypeFilter,
    this.fallbackApplied = false,
    this.statusMessage,
    this.errorMessage,
  });

  List<HazmatRestrictionZone> get filteredZones {
    if (zoneTypeFilter == null) return allZones;
    return allZones.where((z) => z.zoneType == zoneTypeFilter).toList();
  }

  HazmatRoutingState copyWith({
    HazmatRoutingStatus? status,
    HazmatClass? selectedClass,
    List<HazmatRestrictionZone>? allZones,
    HazmatRouteAssessment? assessment,
    List<HazmatAuditEntry>? auditHistory,
    RestrictionZoneType? zoneTypeFilter,
    bool clearZoneFilter = false,
    bool? fallbackApplied,
    String? statusMessage,
    bool clearStatusMessage = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return HazmatRoutingState(
      status: status ?? this.status,
      selectedClass: selectedClass ?? this.selectedClass,
      allZones: allZones ?? this.allZones,
      assessment: assessment ?? this.assessment,
      auditHistory: auditHistory ?? this.auditHistory,
      zoneTypeFilter: clearZoneFilter
          ? null
          : (zoneTypeFilter ?? this.zoneTypeFilter),
      fallbackApplied: fallbackApplied ?? this.fallbackApplied,
      statusMessage: clearStatusMessage
          ? null
          : (statusMessage ?? this.statusMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    status,
    selectedClass,
    allZones,
    assessment,
    auditHistory,
    zoneTypeFilter,
    fallbackApplied,
    statusMessage,
    errorMessage,
  ];
}
