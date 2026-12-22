import '../entities/hazmat_classification.dart';
import '../entities/hazmat_restriction_zone.dart';
import '../entities/hazmat_route_assessment.dart';
import '../entities/route_plan.dart';
import '../entities/waybill_stop.dart';

abstract class HazmatRepository {
  Future<List<HazmatRestrictionZone>> getAllRestrictionZones();

  Future<HazmatClass> getRouteHazmatClass(String routeId);

  Future<void> saveRouteHazmatClass(String routeId, HazmatClass hazmatClass);

  Future<HazmatRouteAssessment> evaluateAndRouteHazmat({
    required RoutePlan route,
    required List<WaybillStop> stops,
    required HazmatClass hazmatClass,
  });

  Future<void> logComplianceAudit(HazmatRouteAssessment assessment);

  Future<List<HazmatAuditEntry>> getComplianceAuditHistory(String routeId);
}
