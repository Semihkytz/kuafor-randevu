import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_strings.dart';
import '../bloc/admin_access_cubit.dart';

/// Günlük akış üst çubuğundaki panel düğmesi. Yalnızca yöneticiye görünür;
/// yetki sorgulanamazsa da gizli kalır. [AdminAccessCubit] üstten sağlanır.
class AdminPanelButton extends StatelessWidget {
  const AdminPanelButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AdminAccessCubit, AdminAccessState>(
      builder: (context, state) {
        if (state is! AdminAccessGranted) return const SizedBox.shrink();
        return IconButton(
          icon: const Icon(Icons.settings_outlined),
          tooltip: AppStrings.adminPanel,
          onPressed: onPressed,
        );
      },
    );
  }
}
