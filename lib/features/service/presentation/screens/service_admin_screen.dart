import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../domain/entities/service_entity.dart';
import '../bloc/service_admin_cubit.dart';
import '../widgets/service_form_dialog.dart';

/// Panelin "Hizmetler" bölümü. [ServiceAdminCubit] üstten sağlanır; üst çubuk
/// ve menü panel kabuğundadır.
class ServiceAdminScreen extends StatelessWidget {
  const ServiceAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ServiceAdminCubit, ServiceAdminState>(
      listener: (context, state) {
        if (state is ServiceAdminLoaded && state.message != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message!),
              backgroundColor: AppColors.statusCancelled,
            ),
          );
        }
      },
      builder: (context, state) {
        return switch (state) {
          ServiceAdminLoading() => const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          ServiceAdminError(:final message) => _LoadError(message: message),
          ServiceAdminLoaded(:final services, :final busy) =>
            _ServiceList(services: services, busy: busy),
        };
      },
    );
  }
}

void _openForm(BuildContext context, [ServiceEntity? service]) {
  final cubit = context.read<ServiceAdminCubit>();
  showDialog<void>(
    context: context,
    // Kayıt sürerken dışarı dokunmak girilenleri kaybettirmesin.
    barrierDismissible: false,
    builder: (_) => ServiceFormDialog(
      service: service,
      onSave: (draft) => service == null
          ? cubit.create(draft)
          : cubit.update(service.id, draft),
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline,
                color: AppColors.statusCancelled, size: 48),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => context.read<ServiceAdminCubit>().load(),
              child: const Text(AppStrings.retry),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceList extends StatelessWidget {
  const _ServiceList({required this.services, required this.busy});
  final List<ServiceEntity> services;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 4,
          child: busy
              ? const LinearProgressIndicator(color: AppColors.primary)
              : null,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: ElevatedButton.icon(
            onPressed: busy ? null : () => _openForm(context),
            icon: const Icon(Icons.add),
            label: const Text(AppStrings.addService),
          ),
        ),
        Expanded(
          child: services.isEmpty
              ? const Center(
                  child: Text(
                    AppStrings.noServices,
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: services.length,
                  itemBuilder: (context, index) => _ServiceTile(
                    key: ValueKey(services[index].id),
                    service: services[index],
                    busy: busy,
                    isFirst: index == 0,
                    isLast: index == services.length - 1,
                  ),
                ),
        ),
      ],
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
    super.key,
    required this.service,
    required this.busy,
    required this.isFirst,
    required this.isLast,
  });

  final ServiceEntity service;
  final bool busy;
  final bool isFirst;
  final bool isLast;

  String get _summary {
    final whole = service.price == service.price.roundToDouble();
    final price = service.price
        .toStringAsFixed(whole ? 0 : 2)
        .replaceAll('.', ',');
    final apprentice = service.apprenticeDurationMinutes;
    final split = service.assignedRole == ServiceRole.both && apprentice != null
        ? ' (çırak $apprentice + usta ${service.masterDurationMinutes})'
        : '';
    return '$price ₺ · ${service.formattedDuration}$split · '
        '${service.assignedRole.label}';
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ServiceAdminCubit>();

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            service.name,
            style: TextStyle(
              color: service.isActive
                  ? AppColors.textPrimary
                  : AppColors.textMuted,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _summary,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
          // Dar ekranda düğmeler alt satıra geçer.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Switch(
                    value: service.isActive,
                    onChanged: busy
                        ? null
                        : (value) =>
                            cubit.setActive(service.id, isActive: value),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    service.isActive
                        ? AppStrings.active
                        : AppStrings.inactive,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: AppStrings.moveUp,
                    icon: const Icon(Icons.arrow_upward),
                    onPressed: busy || isFirst
                        ? null
                        : () => cubit.move(service.id, -1),
                  ),
                  IconButton(
                    tooltip: AppStrings.moveDown,
                    icon: const Icon(Icons.arrow_downward),
                    onPressed: busy || isLast
                        ? null
                        : () => cubit.move(service.id, 1),
                  ),
                  IconButton(
                    tooltip: AppStrings.editService,
                    icon: const Icon(Icons.edit_outlined),
                    onPressed:
                        busy ? null : () => _openForm(context, service),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
