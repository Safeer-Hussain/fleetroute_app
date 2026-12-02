import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/depot_hub.dart';
import '../../../domain/entities/load_balance_recommendation.dart';
import '../../../domain/repositories/load_balancer_repository.dart';
import 'load_balancer_state.dart';

class LoadBalancerCubit extends Cubit<LoadBalancerState> {
  final LoadBalancerRepository loadBalancerRepository;

  LoadBalancerCubit({required this.loadBalancerRepository})
    : super(const LoadBalancerState());

  Future<void> loadBalancingPlan() async {
    emit(
      state.copyWith(
        status: LoadBalancerStatus.loading,
        clearError: true,
        clearStatusMessage: true,
      ),
    );
    try {
      final summary = await loadBalancerRepository.calculateLoadBalancingPlan();
      emit(state.copyWith(status: LoadBalancerStatus.loaded, summary: summary));
    } catch (e) {
      emit(
        state.copyWith(
          status: LoadBalancerStatus.error,
          errorMessage: 'Failed to compute load balance plan: ${e.toString()}',
        ),
      );
    }
  }

  void setFilter(DepotLoadStatus? filter) {
    if (filter == null) {
      emit(state.copyWith(clearFilter: true));
    } else {
      emit(state.copyWith(filterStatus: filter));
    }
  }

  Future<void> applyAllocation(LoadBalanceAllocation allocation) async {
    emit(
      state.copyWith(
        status: LoadBalancerStatus.applying,
        clearError: true,
        clearStatusMessage: true,
      ),
    );
    try {
      final updated = await loadBalancerRepository.applyAllocationTransfer(
        allocation: allocation,
      );
      emit(
        state.copyWith(
          status: LoadBalancerStatus.loaded,
          summary: updated,
          statusMessage:
              'Relocated ${allocation.trucksToRelocate} truck(s) from ${allocation.sourceDepotName} to ${allocation.targetDepotName} (-${allocation.deadheadReductionKm.toStringAsFixed(1)} km deadhead).',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: LoadBalancerStatus.error,
          errorMessage: 'Transfer execution failed: ${e.toString()}',
        ),
      );
    }
  }

  Future<void> applyAllRecommendations() async {
    emit(
      state.copyWith(
        status: LoadBalancerStatus.applying,
        clearError: true,
        clearStatusMessage: true,
      ),
    );
    try {
      final previous = state.summary;
      final updated = await loadBalancerRepository.applyAllRecommendations();
      final moved = previous?.totalTrucksRebalanced ?? 0;
      final savedKm = previous?.totalDeadheadReductionKm ?? 0.0;

      emit(
        state.copyWith(
          status: LoadBalancerStatus.loaded,
          summary: updated,
          statusMessage: moved > 0
              ? 'Applied all transfers: $moved trucks rebalanced (${savedKm.toStringAsFixed(1)} km deadhead saved).'
              : 'All depots are already optimally balanced.',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: LoadBalancerStatus.error,
          errorMessage: 'Bulk rebalance failed: ${e.toString()}',
        ),
      );
    }
  }

  Future<void> updateDepotDemand({
    required String depotId,
    required int availableIdleTrucks,
    required int pendingWaybills,
  }) async {
    try {
      final updated = await loadBalancerRepository.updateDepotCounts(
        depotId: depotId,
        availableIdleTrucks: availableIdleTrucks,
        pendingWaybills: pendingWaybills,
      );
      emit(state.copyWith(status: LoadBalancerStatus.loaded, summary: updated));
    } catch (e) {
      emit(
        state.copyWith(
          status: LoadBalancerStatus.error,
          errorMessage: 'Failed to update depot counts: ${e.toString()}',
        ),
      );
    }
  }

  Future<void> resetBaseline() async {
    emit(
      state.copyWith(
        status: LoadBalancerStatus.loading,
        clearError: true,
        clearStatusMessage: true,
      ),
    );
    try {
      final updated = await loadBalancerRepository.resetDepotsToBaseline();
      emit(
        state.copyWith(
          status: LoadBalancerStatus.loaded,
          summary: updated,
          clearFilter: true,
          statusMessage: 'Restored baseline terminal fleet allocations.',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: LoadBalancerStatus.error,
          errorMessage: 'Reset baseline failed: ${e.toString()}',
        ),
      );
    }
  }

  void clearStatusMessage() {
    emit(state.copyWith(clearStatusMessage: true));
  }
}
