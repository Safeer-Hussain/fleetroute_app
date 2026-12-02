import 'package:equatable/equatable.dart';

import '../../../domain/entities/depot_hub.dart';
import '../../../domain/entities/load_balance_recommendation.dart';

enum LoadBalancerStatus { initial, loading, loaded, applying, error }

class LoadBalancerState extends Equatable {
  final LoadBalancerStatus status;
  final FleetLoadBalanceSummary? summary;
  final DepotLoadStatus? filterStatus;
  final String? statusMessage;
  final String? errorMessage;

  const LoadBalancerState({
    this.status = LoadBalancerStatus.initial,
    this.summary,
    this.filterStatus,
    this.statusMessage,
    this.errorMessage,
  });

  List<DepotHub> get filteredDepots {
    final depots = summary?.depots ?? const <DepotHub>[];
    if (filterStatus == null) return depots;
    return depots.where((d) => d.loadStatus == filterStatus).toList();
  }

  LoadBalancerState copyWith({
    LoadBalancerStatus? status,
    FleetLoadBalanceSummary? summary,
    DepotLoadStatus? filterStatus,
    bool clearFilter = false,
    String? statusMessage,
    bool clearStatusMessage = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return LoadBalancerState(
      status: status ?? this.status,
      summary: summary ?? this.summary,
      filterStatus: clearFilter ? null : (filterStatus ?? this.filterStatus),
      statusMessage: clearStatusMessage
          ? null
          : (statusMessage ?? this.statusMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    status,
    summary,
    filterStatus,
    statusMessage,
    errorMessage,
  ];
}
