import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/hazmat_classification.dart';
import '../../../domain/entities/hazmat_restriction_zone.dart';
import '../../../domain/entities/route_plan.dart';
import '../../../domain/entities/waybill_stop.dart';
import '../../../domain/repositories/hazmat_repository.dart';
import 'hazmat_routing_state.dart';

class HazmatRoutingCubit extends Cubit<HazmatRoutingState> {
  final HazmatRepository hazmatRepository;

  HazmatRoutingCubit({required this.hazmatRepository})
    : super(const HazmatRoutingState());

  Future<void> loadAndAssess({
    required RoutePlan route,
    required List<WaybillStop> stops,
  }) async {
    emit(
      state.copyWith(
        status: HazmatRoutingStatus.loading,
        clearError: true,
        clearStatusMessage: true,
      ),
    );
    try {
      final assignedClass = await hazmatRepository.getRouteHazmatClass(
        route.id,
      );
      final zones = await hazmatRepository.getAllRestrictionZones();
      final assessment = await hazmatRepository.evaluateAndRouteHazmat(
        route: route,
        stops: stops,
        hazmatClass: assignedClass,
      );
      final audits = await hazmatRepository.getComplianceAuditHistory(route.id);

      emit(
        state.copyWith(
          status: HazmatRoutingStatus.loaded,
          selectedClass: assignedClass,
          allZones: List.unmodifiable(zones),
          assessment: assessment,
          auditHistory: List.unmodifiable(audits),
          fallbackApplied: false,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: HazmatRoutingStatus.error,
          errorMessage: 'Failed to evaluate HAZMAT corridor: ${e.toString()}',
        ),
      );
    }
  }

  Future<void> selectHazmatClass({
    required HazmatClass hazmatClass,
    required RoutePlan route,
    required List<WaybillStop> stops,
  }) async {
    emit(
      state.copyWith(
        status: HazmatRoutingStatus.loading,
        selectedClass: hazmatClass,
        fallbackApplied: false,
        clearError: true,
        clearStatusMessage: true,
      ),
    );
    try {
      final zones = state.allZones.isNotEmpty
          ? state.allZones
          : await hazmatRepository.getAllRestrictionZones();
      final assessment = await hazmatRepository.evaluateAndRouteHazmat(
        route: route,
        stops: stops,
        hazmatClass: hazmatClass,
      );
      final audits = await hazmatRepository.getComplianceAuditHistory(route.id);

      emit(
        state.copyWith(
          status: HazmatRoutingStatus.loaded,
          selectedClass: hazmatClass,
          allZones: List.unmodifiable(zones),
          assessment: assessment,
          auditHistory: List.unmodifiable(audits),
          fallbackApplied: false,
          statusMessage: assessment.isCompliant
              ? '${hazmatClass.tag} active: route clears all restricted zones.'
              : '${hazmatClass.tag} active: ${assessment.violations.length} restricted zone(s) bypassed via fallback highway.',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: HazmatRoutingStatus.error,
          errorMessage: 'HAZMAT reclassification failed: ${e.toString()}',
        ),
      );
    }
  }

  Future<void> applyFallbackAndLogAudit() async {
    final assessment = state.assessment;
    if (assessment == null) return;

    emit(
      state.copyWith(
        status: HazmatRoutingStatus.loggingAudit,
        clearError: true,
        clearStatusMessage: true,
      ),
    );

    try {
      await hazmatRepository.logComplianceAudit(assessment);
      final audits = await hazmatRepository.getComplianceAuditHistory(
        assessment.routeId,
      );
      emit(
        state.copyWith(
          status: HazmatRoutingStatus.loaded,
          auditHistory: List.unmodifiable(audits),
          fallbackApplied: true,
          statusMessage: assessment.isCompliant
              ? 'Compliance audit logged for ${assessment.routeTag}.'
              : 'Fallback highway bypass locked & logged (+${assessment.detourDeltaKm.toStringAsFixed(1)} km detour).',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: HazmatRoutingStatus.error,
          errorMessage: 'Unable to log HAZMAT audit: ${e.toString()}',
        ),
      );
    }
  }

  void setZoneFilter(RestrictionZoneType? filter) {
    if (filter == null) {
      emit(state.copyWith(clearZoneFilter: true));
    } else {
      emit(state.copyWith(zoneTypeFilter: filter));
    }
  }

  void clearStatusMessage() {
    emit(state.copyWith(clearStatusMessage: true));
  }
}
