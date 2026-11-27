import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../shared/widgets/load_error.dart';
import '../../domain/entities/owner_salon.dart';
import '../bloc/owner_salon_cubit.dart';
import '../widgets/salon_form.dart';

/// "Salonunu kur": giriş yapmış, salonu olmayan berber. [OwnerSalonCubit]
/// ister. Salon kurulunca ya da zaten varsa [onDone] ile panele geçilir.
class SalonSetupScreen extends StatelessWidget {
  const SalonSetupScreen({
    super.key,
    required this.onDone,
    required this.onBack,
  });

  final VoidCallback onDone;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      appBar: AppBar(
        leading: BackButton(onPressed: onBack),
        title: const Text(AppStrings.setupTitle),
      ),
      body: BlocConsumer<OwnerSalonCubit, OwnerSalonState>(
        listenWhen: (a, b) => a.messageId != b.messageId,
        listener: (context, state) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.message!)));
          if (state.registeredSlug != null) onDone();
        },
        builder: (context, state) {
          final cubit = context.read<OwnerSalonCubit>();
          if (state.loading) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }
          if (state.failed) {
            return LoadError(
              message: AppStrings.salonLoadFailed,
              onRetry: cubit.load,
            );
          }
          if (state.salon != null && state.registeredSlug == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.storefront,
                        color: AppColors.primary, size: 56),
                    const SizedBox(height: 16),
                    const Text(
                      AppStrings.salonAlreadyHas,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: onDone,
                      child: const Text(AppStrings.goToPanel),
                    ),
                  ],
                ),
              ),
            );
          }
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      AppStrings.setupHint,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    SalonForm(
                      setup: true,
                      initial: const SalonDraft(name: ''),
                      location: state.effectiveLocation,
                      locating: state.locating,
                      saving: state.saving,
                      submitLabel: AppStrings.createSalon,
                      onLocate: cubit.locate,
                      onSubmit: cubit.register,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
