import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection_container.dart';
import '../../../admin/presentation/bloc/admin_access_cubit.dart';
import '../../../admin/presentation/screens/admin_shell.dart';
import '../../../admin/presentation/widgets/admin_panel_button.dart';
import '../../../appointment/domain/entities/appointment_entity.dart';
import '../bloc/dashboard_bloc.dart';
import '../widgets/appointment_card.dart';
import '../widgets/block_slot_dialog.dart';

class MasterDashboardScreen extends StatelessWidget {
  const MasterDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<DashboardBloc>()..add(const DashboardLoaded()),
      child: const _DashboardView(),
    );
  }
}

class _DashboardView extends StatelessWidget {
  const _DashboardView();

  @override
  Widget build(BuildContext context) {
    final today = DateFormat('d MMMM y, EEEE', 'tr_TR').format(DateTime.now());

    return Scaffold(
      backgroundColor: AppColors.bgDark,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/'),
        ),
        title: Column(
          children: [
            const Text('Günlük Akış'),
            Text(
              today,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
        actions: [
          BlocProvider(
            create: (_) => sl<AdminAccessCubit>()..check(),
            child: AdminPanelButton(
              onPressed: () => context.go(AdminSection.home.path),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_outlined),
            onPressed: () =>
                context.read<DashboardBloc>().add(const DashboardRefreshed()),
            tooltip: 'Yenile',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: AppStrings.logout,
            onPressed: () => sl<SupabaseClient>().auth.signOut(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showBlockSlotDialog(context),
        backgroundColor: AppColors.statusCancelled,
        icon: const Icon(Icons.block, color: Colors.white),
        label: const Text(
          AppStrings.blockSlot,
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: BlocBuilder<DashboardBloc, DashboardState>(
        builder: (context, state) {
          if (state is DashboardLoading) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          if (state is DashboardNoSalon) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add_business_outlined,
                        color: AppColors.primary, size: 56),
                    const SizedBox(height: 16),
                    const Text(
                      AppStrings.noSalonYet,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => context.go('/salon-kur'),
                      icon: const Icon(Icons.storefront),
                      label: const Text(AppStrings.setupSalon),
                    ),
                  ],
                ),
              ),
            );
          }

          if (state is DashboardError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline,
                      color: AppColors.statusCancelled, size: 48),
                  const SizedBox(height: 12),
                  Text(state.message,
                      style:
                          const TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => context
                        .read<DashboardBloc>()
                        .add(const DashboardLoaded()),
                    child: const Text(AppStrings.retry),
                  ),
                ],
              ),
            );
          }

          if (state is! DashboardData) return const SizedBox.shrink();

          final appointments = state.appointments;

          if (appointments.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.event_available_outlined,
                      color: AppColors.textMuted, size: 64),
                  const SizedBox(height: 16),
                  Text(
                    AppStrings.noAppointments,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            );
          }

          return Column(
            children: [
              // Stats bar
              _StatsBar(appointments: appointments),
              const Divider(height: 1),
              // Appointments list
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 80),
                  itemCount: appointments.length,
                  itemBuilder: (context, index) {
                    final appointment = appointments[index];
                    return AppointmentCard(
                      appointment: appointment,
                      onComplete: () => context.read<DashboardBloc>().add(
                        AppointmentStatusUpdated(
                          appointmentId: appointment.id,
                          status: AppointmentStatus.completed,
                        ),
                      ),
                      onCancel: () => _confirmCancel(context, appointment),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmCancel(
    BuildContext context,
    AppointmentEntity appointment,
  ) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        title: const Text('Randevuyu İptal Et?',
            style: TextStyle(color: AppColors.textPrimary)),
        content: Text(
          '${appointment.customerName} müşterisinin randevusu iptal edilecek.',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Vazgeç',
                style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              context.read<DashboardBloc>().add(
                AppointmentStatusUpdated(
                  appointmentId: appointment.id,
                  status: AppointmentStatus.cancelled,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.statusCancelled,
            ),
            child: const Text('İptal Et', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showBlockSlotDialog(BuildContext context) async {
    final state = context.read<DashboardBloc>().state;
    if (state is! DashboardData) return;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => BlockSlotDialog(staffId: state.staff.id),
    );

    if (result != null && context.mounted) {
      context.read<DashboardBloc>().add(
        SlotBlocked(
          staffId: result['staffId'] as String,
          startsAt: result['startsAt'] as DateTime,
          reason: result['reason'] as String?,
        ),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('30 dk dolu işaretlendi.'),
          backgroundColor: AppColors.statusCancelled,
        ),
      );
    }
  }
}

class _StatsBar extends StatelessWidget {
  const _StatsBar({required this.appointments});
  final List<AppointmentEntity> appointments;

  @override
  Widget build(BuildContext context) {
    final total = appointments.length;
    final completed = appointments
        .where((a) => a.status == AppointmentStatus.completed)
        .length;
    final pending = appointments
        .where((a) =>
            a.status == AppointmentStatus.pending ||
            a.status == AppointmentStatus.confirmed)
        .length;
    final totalRevenue = appointments
        .where((a) => a.status == AppointmentStatus.completed)
        .fold<double>(0, (sum, a) => sum + a.totalPrice);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      color: AppColors.bgCard,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _StatItem(label: 'Toplam', value: total.toString(), color: AppColors.textPrimary),
          _StatItem(label: 'Tamamlandı', value: completed.toString(), color: AppColors.statusCompleted),
          _StatItem(label: 'Bekliyor', value: pending.toString(), color: AppColors.statusPending),
          _StatItem(
            label: 'Ciro',
            value: '${totalRevenue.toStringAsFixed(0)} ₺',
            color: AppColors.primary,
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
        ),
      ],
    );
  }
}
