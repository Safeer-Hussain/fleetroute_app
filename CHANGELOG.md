# Changelog

All notable changes to the FleetRoute platform will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.4+5] - 2026-12-22

### Added
- **Hazardous Materials (HAZMAT) Freight Route Restrictions Engine (Sprint 6)**:
  - Route classification tags `HAZMAT_CLASS_1` through `HAZMAT_CLASS_9` with placard codes and per-class restriction rules across residential tunnels, water reservoirs, and congested urban cores.
  - SQLite persistence tables `hazmat_restriction_zones`, `route_hazmat_assignments`, and `hazmat_compliance_audits` seeded with 6 avoidance polygon geofences across Lahore freight corridors (Kalma Underpass Tunnel, Mall Road Tunnel, Liberty-Model Town Urban Core, Walled City-Shahdara Core, BRB-Lahore Aquifer Reservoir, and Ravi Riverbed Wellfield).
  - Pure geometric spatial engine implementing ray-casting point-in-polygon checks, orientation-based segment intersection tests, designated highway bypass corridor selection, escalating bounding-box perimeter fallback routing, and end-to-end clean-path verification.
  - Interactive `HazmatRestrictionsView` with custom offline avoidance-polygon & fallback-detour schematic canvas (`CustomPainter`), class selector chips, zone-type filter registry, audit history log, and two-pane 800x360 landscape viewport safety.
  - Integrated into `AdaptiveScaffold` AppBar, `RouteOptimizerView` summary card, and `SettingsView`.
  - Automated test coverage: 12 unit tests in `test/unit/hazmat_routing_cubit_test.dart` and 4 widget tests in `test/widget/hazmat_restrictions_widget_test.dart` (95 total tests passing).

## [1.0.3+4] - 2026-12-02

### Added
- **Multi-Depot Fleet Load Balancing Calculator (Sprint 5)**:
  - SQLite persistence tables `freight_depots` and `load_balance_transfers` seeded with 5 enterprise freight terminals across West M-2 Gateway, South Sundar Industrial Hub, North N-5 Shahdara Plaza, Kot Lakhpat Dry Port, and Eastern Ring Cold Terminal.
  - Spatial deadhead reduction optimization solver pairing oversaturated depots (surplus idle trucks) with high-demand terminals (pending waybill deficit) sorted by road-adjusted Haversine distance (`1.25x` tortuosity factor).
  - Real-time metrics computing truck-to-waybill availability ratio per terminal, network balance score improvement (`currentBalanceScorePct` vs `projectedBalanceScorePct`), deadhead kilometer savings, and diesel fuel savings (`0.35 L/km`).
  - Interactive `LoadBalancerView` with master-detail 800x360 landscape viewport safety, terminal filter chips (`All`, `Surplus`, `High Demand`, `Balanced`), atomic single-transfer (`Execute Transfer`) and bulk fleet rebalancing (`Rebalance Fleet`) actions, baseline reset, and interactive idle-truck / pending-waybill steppers.
  - Navigation integration across `AdaptiveScaffold` AppBar, `RouteOptimizerView` summary card, and `SettingsView`.
  - Automated test coverage: 12 unit tests in `test/unit/load_balancer_cubit_test.dart` and 4 widget tests in `test/widget/load_balancer_widget_test.dart`.

## [1.0.2+3] - 2026-11-21

### Added
- **Fuel Station Lowest-Price Dynamic Route Finder (Sprint 4)**:
  - SQLite persistence table `fuel_stations` seeded with 7 verified commercial highway fuel depots along major freight corridors (M-2 Motorway, Grand Trunk Road N-5, Multan Road, Ring Road, Sundar-Raiwind Corridor).
  - Spatial corridor matching engine calculating perpendicular detour distance and distance along route using Haversine projection algorithms.
  - Dynamic fuel cost savings engine comparing station prices against regional market baseline (Rs. 278.00/L), calculating price deltas and total savings scaled across planned bunkering volumes (150L - 450L).
  - 1-tap route waypoint injection (`injectFuelStopWaypoint`) seamlessly inserting refueling stops into active `waybill_stops` manifests in SQLite and updating stop sequences.
  - Interactive `FuelFinderSheet` modal bottom sheet featuring recommended station hero card, volume and corridor tolerance filters, mapped depot cards with amenities tags, and landscape 360dp height viewport safety.
  - Integrated `RouteOptimizerView` summary card displaying lowest price depot recommendations, price delta badges, and instant sheet triggers.
  - Comprehensive test suite: 8 unit tests in `test/unit/fuel_finder_cubit_test.dart` and 4 widget tests in `test/widget/fuel_finder_widget_test.dart` (63 total repository tests passing cleanly).

## [1.0.1+2] - 2026-11-18

### Added
- **Cold-Chain Temperature Excursion Alert Log & Audit Exporter (Sprint 3)**:
  - SQLite persistence table `temperature_excursions` with duration tracking and severity classification (`WARNING`, `CRITICAL`, `NOMINAL`).
  - Automated threshold breach detection triggering when reefer temperatures exceed -15.0°C for more than 5 minutes (300 seconds).
  - Pharmaceutical GDP (Good Distribution Practice) compliant RFC 4180 CSV export report generator.
  - Dedicated `ColdChainAuditView` dashboard featuring compliance metrics, filter toggles, auditor breach acknowledgment workflow, and 800x360 landscape safety.
  - Telematics radar map integration with direct excursion audit log navigation when inspecting refrigerated vans.
  - Automated test coverage including 8 unit tests in `test/unit/cold_chain_cubit_test.dart` and 4 widget tests in `test/widget/cold_chain_widget_test.dart`.
- GitHub Actions automated release pipeline (`.github/workflows/release.yml`) for building and publishing release APK artifacts.

## [1.0.0+1] - 2026-11-17

### Added
- **Toll & Border Customs Fee Estimator (Sprint 2)**:
  - Automated highway toll and provincial customs barrier spatial intersection engine.
  - Axle-indexed tariff calculation across 2-axle, 3-axle, and 4-axle+ heavy semi trucks with 5% electronic M-Tag discount.
  - Interactive `TollBreakdownSheet` modal bottom sheet and route optimizer summary card.
- **Driver HOS Fatigue & Rest Stop Timer (Sprint 1)**:
  - Federal Hours of Service driving clock (max 11h) and mandatory 30-min break countdown timers.
  - Nearest freight rest stop discovery and duty status state transitions.
- **Initial FleetRoute Architecture**:
  - Offline-first SQLite spatial manifest and vehicle telematics engine.
  - Native Android/iOS OBD-II CAN-bus bridge and streaming telemetry.
  - Electronic Proof of Delivery (ePOD) with SVG signature capture.
  - On-Device AI Dispatch Copilot chat interface.
