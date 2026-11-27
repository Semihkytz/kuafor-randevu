import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../shared/widgets/load_error.dart';
import '../../domain/entities/owner_salon.dart';
import '../bloc/owner_salon_cubit.dart';
import '../widgets/salon_form.dart';

/// Panelin "Salon" bölümü: yayın durumu, başvuru ve salon bilgileri.
/// [OwnerSalonCubit] ister.
class SalonSettingsScreen extends StatelessWidget {
  const SalonSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<OwnerSalonCubit, OwnerSalonState>(
      listenWhen: (a, b) => a.messageId != b.messageId,
      listener: (context, state) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(state.message!)));
      },
      builder: (context, state) {
        final cubit = context.read<OwnerSalonCubit>();
        if (state.loading) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }
        final salon = state.salon;
        if (state.failed || salon == null) {
          return LoadError(
            message: AppStrings.salonLoadFailed,
            onRetry: cubit.load,
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _StatusCard(
              salon: salon,
              busy: state.saving,
              onRequest: cubit.requestPublish,
            ),
            const SizedBox(height: 16),
            SalonForm(
              // Kayıttan sonra form yeni değerlerle kurulsun.
              key: ValueKey(salon),
              initial: salon.toDraft(),
              location: state.effectiveLocation,
              locating: state.locating,
              saving: state.saving,
              submitLabel: AppStrings.save,
              onLocate: cubit.locate,
              onSubmit: cubit.save,
            ),
          ],
        );
      },
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.salon,
    required this.busy,
    required this.onRequest,
  });

  final OwnerSalon salon;
  final bool busy;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (salon.status) {
      SalonPublishStatus.draft =>
        (AppStrings.statusDraft, AppColors.textMuted, Icons.edit_note),
      SalonPublishStatus.pending =>
        (AppStrings.statusPending, AppColors.statusPending, Icons.hourglass_top),
      SalonPublishStatus.published =>
        (AppStrings.statusPublished, AppColors.statusCompleted, Icons.public),
    };

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(color: color, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '/s/${salon.salon.slug}',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
            if (salon.status == SalonPublishStatus.draft) ...[
              const SizedBox(height: 8),
              const Text(
                AppStrings.publishNeeds,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: busy ? null : onRequest,
                icon: const Icon(Icons.send, size: 18),
                label: const Text(AppStrings.requestPublish),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
