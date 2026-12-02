import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/injection_container.dart' as di;
import '../../core/utils/app_feedback.dart';
import '../../domain/entities/depot_hub.dart';
import '../../domain/entities/load_balance_recommendation.dart';
import 'cubit/load_balancer_cubit.dart';
import 'cubit/load_balancer_state.dart';

class LoadBalancerView extends StatelessWidget {
  final LoadBalancerCubit? cubit;

  const LoadBalancerView({super.key, this.cubit});

  static Future<void> show(BuildContext context) {
    return Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const LoadBalancerView()));
  }

  @override
  Widget build(BuildContext context) {
    if (cubit != null) {
      return BlocProvider<LoadBalancerCubit>.value(
        value: cubit!..loadBalancingPlan(),
        child: const _LoadBalancerContent(),
      );
    }

    return BlocProvider<LoadBalancerCubit>(
      create: (_) => di.sl<LoadBalancerCubit>()..loadBalancingPlan(),
      child: const _LoadBalancerContent(),
    );
  }
}

class _LoadBalancerContent extends StatelessWidget {
  const _LoadBalancerContent();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return BlocConsumer<LoadBalancerCubit, LoadBalancerState>(
      listener: (context, state) {
        if (state.statusMessage != null) {
          AppFeedback.showSuccess(context, state.statusMessage!);
          context.read<LoadBalancerCubit>().clearStatusMessage();
        } else if (state.errorMessage != null) {
          AppFeedback.showError(context, state.errorMessage!);
        }
      },
      builder: (context, state) {
        final summary = state.summary;
        final hasAllocations = summary?.hasRecommendations ?? false;

        return Scaffold(
          backgroundColor: colorScheme.surface,
          appBar: AppBar(
            toolbarHeight: isLandscape ? 36 : 48,
            backgroundColor: colorScheme.surfaceContainer,
            elevation: 0,
            title: Text(
              isLandscape
                  ? 'Fleet Load Balancer'
                  : 'Multi-Depot Fleet Load Balancer',
              style: TextStyle(
                fontSize: isLandscape ? 12 : 14,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                icon: Icon(
                  Icons.restart_alt,
                  size: isLandscape ? 18 : 20,
                  color: colorScheme.onSurface,
                ),
                tooltip: 'Reset Depots to Baseline',
                onPressed: state.status == LoadBalancerStatus.loading
                    ? null
                    : () => context.read<LoadBalancerCubit>().resetBaseline(),
              ),
            ],
          ),
          floatingActionButton: hasAllocations
              ? FloatingActionButton.extended(
                  heroTag: 'fab_load_balancer_rebalance_all',
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                  icon: state.status == LoadBalancerStatus.applying
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colorScheme.onPrimary,
                          ),
                        )
                      : const Icon(Icons.sync_alt, size: 18),
                  label: Text(
                    state.status == LoadBalancerStatus.applying
                        ? 'Rebalancing...'
                        : 'Rebalance Fleet (${summary!.totalTrucksRebalanced})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: state.status == LoadBalancerStatus.applying
                      ? null
                      : () => context
                            .read<LoadBalancerCubit>()
                            .applyAllRecommendations(),
                )
              : null,
          body: state.status == LoadBalancerStatus.loading && summary == null
              ? Center(
                  child: CircularProgressIndicator(color: colorScheme.primary),
                )
              : summary == null
              ? Center(
                  child: Text(
                    'No depot capacity data available.',
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                  ),
                )
              : isLandscape
              ? _LandscapeLayout(summary: summary, state: state)
              : _PortraitLayout(summary: summary, state: state),
        );
      },
    );
  }
}

class _PortraitLayout extends StatelessWidget {
  final FleetLoadBalanceSummary summary;
  final LoadBalancerState state;

  const _PortraitLayout({required this.summary, required this.state});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _KpiSummaryCard(summary: summary),
          const SizedBox(height: 14),
          _AllocationsSection(summary: summary, state: state),
          const SizedBox(height: 16),
          _DepotsSection(state: state),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

class _LandscapeLayout extends StatelessWidget {
  final FleetLoadBalanceSummary summary;
  final LoadBalancerState state;

  const _LandscapeLayout({required this.summary, required this.state});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 5,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _KpiSummaryCard(summary: summary),
                const SizedBox(height: 12),
                _AllocationsSection(summary: summary, state: state),
                const SizedBox(height: 72),
              ],
            ),
          ),
        ),
        VerticalDivider(width: 1, color: colorScheme.outlineVariant),
        Expanded(
          flex: 5,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DepotsSection(state: state),
                const SizedBox(height: 72),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _KpiSummaryCard extends StatelessWidget {
  final FleetLoadBalanceSummary summary;

  const _KpiSummaryCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isBalanced = !summary.hasRecommendations;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.hub, color: colorScheme.primary, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Network Balance & Deadhead KPI',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isBalanced
                      ? colorScheme.secondaryContainer
                      : colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isBalanced ? 'NETWORK OPTIMAL' : 'REBALANCE READY',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: isBalanced
                        ? colorScheme.onSecondaryContainer
                        : colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MetricBox(
                  label: 'Balance Score',
                  value: isBalanced
                      ? '${summary.currentBalanceScorePct.toStringAsFixed(0)}%'
                      : '${summary.currentBalanceScorePct.toStringAsFixed(0)}% -> ${summary.projectedBalanceScorePct.toStringAsFixed(0)}%',
                  icon: Icons.balance,
                  accentColor: colorScheme.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricBox(
                  label: 'Deadhead Saved',
                  value:
                      '${summary.totalDeadheadReductionKm.toStringAsFixed(1)} km',
                  icon: Icons.trending_down,
                  accentColor: colorScheme.secondary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricBox(
                  label: 'Diesel Saved',
                  value: '${summary.totalFuelSavedLiters.toStringAsFixed(1)} L',
                  icon: Icons.local_gas_station,
                  accentColor: colorScheme.tertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  'Idle Fleet: ${summary.totalIdleTrucks} Trucks',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
                Text(
                  'Pending Waybills: ${summary.totalPendingWaybills}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  'Moves Applied: ${summary.executedTransfersCount}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricBox extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;

  const _MetricBox({
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: accentColor),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            label,
            style: TextStyle(fontSize: 9, color: colorScheme.onSurfaceVariant),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _AllocationsSection extends StatelessWidget {
  final FleetLoadBalanceSummary summary;
  final LoadBalancerState state;

  const _AllocationsSection({required this.summary, required this.state});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Automated Redistribution Plan (${summary.allocations.length})',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Min-Deadhead Solver',
              style: TextStyle(
                fontSize: 10,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (summary.allocations.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colorScheme.secondaryContainer.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: colorScheme.secondary.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_outline,
                  color: colorScheme.secondary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'All high-demand terminals have sufficient vehicles assigned or no idle surplus transfers remain.',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          ...summary.allocations.map(
            (alloc) => _AllocationCard(
              allocation: alloc,
              isBusy: state.status == LoadBalancerStatus.applying,
            ),
          ),
      ],
    );
  }
}

class _AllocationCard extends StatelessWidget {
  final LoadBalanceAllocation allocation;
  final bool isBusy;

  const _AllocationCard({required this.allocation, required this.isBusy});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'MOVE ${allocation.trucksToRelocate} TRUCKS',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${allocation.transferDistanceKm.toStringAsFixed(1)} km transfer corridor',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '-${allocation.deadheadReductionKm.toStringAsFixed(1)} km',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  allocation.sourceDepotName,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Icon(
                  Icons.arrow_forward,
                  size: 16,
                  color: colorScheme.primary,
                ),
              ),
              Expanded(
                child: Text(
                  allocation.targetDepotName,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Deadhead: ${allocation.optimizedDeadheadKm.toStringAsFixed(0)} km vs ${allocation.baselineDeadheadKm.toStringAsFixed(0)} km baseline',
                  style: TextStyle(
                    fontSize: 10,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.local_shipping_outlined, size: 14),
                label: const Text(
                  'Execute Transfer',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
                onPressed: isBusy
                    ? null
                    : () => context.read<LoadBalancerCubit>().applyAllocation(
                        allocation,
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DepotsSection extends StatelessWidget {
  final LoadBalancerState state;

  const _DepotsSection({required this.state});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final depots = state.filteredDepots;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Depot Availability vs Pending Waybill Ratio (${depots.length})',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _buildFilterChip(context, 'All', null, state, colorScheme),
            _buildFilterChip(
              context,
              'Surplus',
              DepotLoadStatus.surplus,
              state,
              colorScheme,
            ),
            _buildFilterChip(
              context,
              'High Demand',
              DepotLoadStatus.deficit,
              state,
              colorScheme,
            ),
            _buildFilterChip(
              context,
              'Balanced',
              DepotLoadStatus.balanced,
              state,
              colorScheme,
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...depots.map((depot) => _DepotStatusCard(depot: depot)),
      ],
    );
  }

  Widget _buildFilterChip(
    BuildContext context,
    String label,
    DepotLoadStatus? statusFilter,
    LoadBalancerState state,
    ColorScheme colorScheme,
  ) {
    final isSelected = state.filterStatus == statusFilter;

    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      labelStyle: TextStyle(
        fontSize: 10,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? colorScheme.onPrimary : colorScheme.onSurface,
      ),
      selectedColor: colorScheme.primary,
      backgroundColor: colorScheme.surfaceContainerHighest,
      onSelected: (_) =>
          context.read<LoadBalancerCubit>().setFilter(statusFilter),
    );
  }
}

class _DepotStatusCard extends StatelessWidget {
  final DepotHub depot;

  const _DepotStatusCard({required this.depot});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    Color statusBg;
    Color statusFg;
    switch (depot.loadStatus) {
      case DepotLoadStatus.surplus:
        statusBg = colorScheme.primaryContainer;
        statusFg = colorScheme.onPrimaryContainer;
        break;
      case DepotLoadStatus.deficit:
        statusBg = colorScheme.errorContainer;
        statusFg = colorScheme.onErrorContainer;
        break;
      case DepotLoadStatus.balanced:
        statusBg = colorScheme.secondaryContainer;
        statusFg = colorScheme.onSecondaryContainer;
        break;
    }

    final deltaStr = depot.netTruckBalance > 0
        ? '+${depot.netTruckBalance}'
        : '${depot.netTruckBalance}';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      depot.name,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${depot.id} · ${depot.region}',
                      style: TextStyle(
                        fontSize: 10,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${depot.loadStatus.label} ($deltaStr)',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: statusFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Truck-to-Waybill Ratio: ${depot.formattedRatio}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Cap: ${depot.totalBayCapacity} bays',
                style: TextStyle(
                  fontSize: 10,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: depot.coverageRatioClamped,
              minHeight: 6,
              backgroundColor: colorScheme.surfaceContainerHighest,
              color: depot.loadStatus == DepotLoadStatus.deficit
                  ? colorScheme.error
                  : depot.loadStatus == DepotLoadStatus.surplus
                  ? colorScheme.primary
                  : colorScheme.secondary,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _StepperControl(
                  key: Key('stepper_trucks_${depot.id}'),
                  label: 'Idle Trucks',
                  value: depot.availableIdleTrucks,
                  onDecrement: depot.availableIdleTrucks > 0
                      ? () =>
                            context.read<LoadBalancerCubit>().updateDepotDemand(
                              depotId: depot.id,
                              availableIdleTrucks:
                                  depot.availableIdleTrucks - 1,
                              pendingWaybills: depot.pendingWaybills,
                            )
                      : null,
                  onIncrement: () =>
                      context.read<LoadBalancerCubit>().updateDepotDemand(
                        depotId: depot.id,
                        availableIdleTrucks: depot.availableIdleTrucks + 1,
                        pendingWaybills: depot.pendingWaybills,
                      ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StepperControl(
                  key: Key('stepper_waybills_${depot.id}'),
                  label: 'Waybills',
                  value: depot.pendingWaybills,
                  onDecrement: depot.pendingWaybills > 0
                      ? () =>
                            context.read<LoadBalancerCubit>().updateDepotDemand(
                              depotId: depot.id,
                              availableIdleTrucks: depot.availableIdleTrucks,
                              pendingWaybills: depot.pendingWaybills - 1,
                            )
                      : null,
                  onIncrement: () =>
                      context.read<LoadBalancerCubit>().updateDepotDemand(
                        depotId: depot.id,
                        availableIdleTrucks: depot.availableIdleTrucks,
                        pendingWaybills: depot.pendingWaybills + 1,
                      ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepperControl extends StatelessWidget {
  final String label;
  final int value;
  final VoidCallback? onDecrement;
  final VoidCallback onIncrement;

  const _StepperControl({
    super.key,
    required this.label,
    required this.value,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 9,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '$value',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: onDecrement,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.remove_circle_outline,
                    size: 16,
                    color: onDecrement == null
                        ? colorScheme.outlineVariant
                        : colorScheme.onSurface,
                  ),
                ),
              ),
              InkWell(
                onTap: onIncrement,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.add_circle_outline,
                    size: 16,
                    color: colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
