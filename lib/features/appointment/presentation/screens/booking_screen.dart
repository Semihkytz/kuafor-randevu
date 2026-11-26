import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection_container.dart';
import '../../../service/data/repositories/service_repository_impl.dart';
import '../../../service/domain/entities/service_entity.dart';
import '../../../staff/domain/entities/staff_entity.dart';
import '../bloc/appointment_bloc.dart';
import '../widgets/service_selector.dart';
import '../widgets/slot_grid.dart';

class BookingScreen extends StatelessWidget {
  const BookingScreen({super.key, this.preselectedServiceId});
  final String? preselectedServiceId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<AppointmentBloc>(),
      child: _BookingView(preselectedServiceId: preselectedServiceId),
    );
  }
}

class _BookingView extends StatefulWidget {
  const _BookingView({this.preselectedServiceId});
  final String? preselectedServiceId;

  @override
  State<_BookingView> createState() => _BookingViewState();
}

class _BookingViewState extends State<_BookingView> {
  List<ServiceEntity> _services = [];
  DateTime _focusedDay = DateTime.now();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  static final _master = const StaffEntity(
    id: 'a1b2c3d4-0000-0000-0000-000000000001',
    name: 'Ahmet Usta',
    role: StaffRole.master,
    workingStart: '09:00',
    workingEnd: '20:00',
  );

  static final _apprentice = const StaffEntity(
    id: 'a1b2c3d4-0000-0000-0000-000000000002',
    name: 'Mehmet Çırak',
    role: StaffRole.apprentice,
    workingStart: '09:00',
    workingEnd: '20:00',
  );

  @override
  void initState() {
    super.initState();
    _loadServices();
  }

  Future<void> _loadServices() async {
    try {
      final repo = ServiceRepositoryImpl(Supabase.instance.client);
      final services = await repo.getServices();
      setState(() => _services = services.cast<ServiceEntity>());
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AppointmentBloc, AppointmentState>(
      listener: (context, state) {
        if (state is AppointmentFailure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: AppColors.statusCancelled,
            ),
          );
        }
      },
      builder: (context, state) {
        if (state is AppointmentSuccess) {
          return _SuccessScreen(
            customerName: state.appointment.customerName,
            serviceName: state.appointment.serviceName,
            startsAt: state.appointment.startsAt,
          );
        }

        final inProgress = state is AppointmentInProgress
            ? state
            : const AppointmentInProgress();
        final step = inProgress.step;

        return Scaffold(
          backgroundColor: AppColors.bgDark,
          appBar: AppBar(
            leading: BackButton(
              onPressed: () {
                if (step > 0 && state is AppointmentInProgress) {
                  // Go back a step
                  context.read<AppointmentBloc>().add(const AppointmentReset());
                } else {
                  context.pop();
                }
              },
            ),
            title: Text(_stepTitle(step)),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(4),
              child: LinearProgressIndicator(
                value: (step + 1) / 5,
                backgroundColor: AppColors.divider,
                color: AppColors.primary,
              ),
            ),
          ),
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: KeyedSubtree(
              key: ValueKey(step),
              child: _buildStep(context, state, inProgress),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStep(
    BuildContext context,
    AppointmentState state,
    AppointmentInProgress inProgress,
  ) {
    switch (inProgress.step) {
      case 0:
        return ServiceSelector(
          services: _services,
          selected: inProgress.service,
          onSelect: (svc) =>
              context.read<AppointmentBloc>().add(ServiceSelected(svc)),
        );

      case 1:
        return _DatePickerStep(
          focusedDay: _focusedDay,
          onDaySelected: (day) {
            setState(() => _focusedDay = day);
            context.read<AppointmentBloc>().add(DateSelected(day));
          },
        );

      case 2:
        return inProgress.slotsLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary))
            : SlotGrid(
                slots: inProgress.slots,
                selected: inProgress.slot,
                onSlotSelected: (slot) =>
                    context.read<AppointmentBloc>().add(SlotSelected(slot)),
              );

      case 3:
        return _CustomerInfoStep(
          nameController: _nameController,
          phoneController: _phoneController,
          onNext: () {
            final name = _nameController.text.trim();
            if (name.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Lütfen adınızı girin')),
              );
              return;
            }
            context.read<AppointmentBloc>().add(CustomerInfoSubmitted(
              name: name,
              phone: _phoneController.text.trim().isEmpty
                  ? null
                  : _phoneController.text.trim(),
            ));
          },
        );

      case 4:
        return _ConfirmStep(
          state: inProgress,
          onConfirm: () {
            context.read<AppointmentBloc>().add(AppointmentSubmitted(
              master: _master,
              apprentice: inProgress.service?.assignedRole != ServiceRole.master
                  ? _apprentice
                  : null,
            ));
          },
          isSubmitting: state is AppointmentSubmitting,
        );

      default:
        return const SizedBox.shrink();
    }
  }

  String _stepTitle(int step) {
    switch (step) {
      case 0: return AppStrings.selectService;
      case 1: return AppStrings.selectDate;
      case 2: return AppStrings.selectTime;
      case 3: return AppStrings.yourInfo;
      case 4: return AppStrings.confirm;
      default: return AppStrings.bookAppointment;
    }
  }
}

// ── Step Widgets ──────────────────────────────────────────────────────────────

class _DatePickerStep extends StatelessWidget {
  const _DatePickerStep({
    required this.focusedDay,
    required this.onDaySelected,
  });

  final DateTime focusedDay;
  final void Function(DateTime) onDaySelected;

  @override
  Widget build(BuildContext context) {
    return TableCalendar(
      firstDay: DateTime.now(),
      lastDay: DateTime.now().add(const Duration(days: 60)),
      focusedDay: focusedDay,
      calendarStyle: const CalendarStyle(
        todayDecoration: BoxDecoration(
          color: AppColors.primaryDark,
          shape: BoxShape.circle,
        ),
        selectedDecoration: BoxDecoration(
          color: AppColors.primary,
          shape: BoxShape.circle,
        ),
        defaultTextStyle: TextStyle(color: AppColors.textPrimary),
        weekendTextStyle: TextStyle(color: AppColors.textSecondary),
        outsideTextStyle: TextStyle(color: AppColors.textMuted),
        todayTextStyle: TextStyle(color: Colors.white),
        selectedTextStyle: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
      ),
      headerStyle: const HeaderStyle(
        formatButtonVisible: false,
        titleTextStyle: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
        leftChevronIcon: Icon(Icons.chevron_left, color: AppColors.textSecondary),
        rightChevronIcon: Icon(Icons.chevron_right, color: AppColors.textSecondary),
      ),
      daysOfWeekStyle: const DaysOfWeekStyle(
        weekdayStyle: TextStyle(color: AppColors.textMuted),
        weekendStyle: TextStyle(color: AppColors.textMuted),
      ),
      enabledDayPredicate: (day) => day.isAfter(
        DateTime.now().subtract(const Duration(days: 1)),
      ),
      onDaySelected: (selectedDay, focused) => onDaySelected(selectedDay),
    );
  }
}

class _CustomerInfoStep extends StatelessWidget {
  const _CustomerInfoStep({
    required this.nameController,
    required this.phoneController,
    required this.onNext,
  });

  final TextEditingController nameController;
  final TextEditingController phoneController;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppStrings.yourInfo,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 24),
          TextFormField(
            controller: nameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: AppStrings.name,
              hintText: 'Adınız Soyadınız',
              prefixIcon: Icon(Icons.person_outline),
            ),
            style: const TextStyle(color: AppColors.textPrimary),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: AppStrings.phone,
              hintText: '05xx xxx xx xx',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
            style: const TextStyle(color: AppColors.textPrimary),
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: onNext,
            child: const Text('Devam Et'),
          ),
        ],
      ),
    );
  }
}

class _ConfirmStep extends StatelessWidget {
  const _ConfirmStep({
    required this.state,
    required this.onConfirm,
    required this.isSubmitting,
  });

  final AppointmentInProgress state;
  final VoidCallback onConfirm;
  final bool isSubmitting;

  @override
  Widget build(BuildContext context) {
    final formatter = DateFormat('d MMMM y, HH:mm', 'tr_TR');
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Özet', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 24),
          _SummaryRow(label: 'Müşteri', value: state.customerName ?? ''),
          if (state.customerPhone != null)
            _SummaryRow(label: 'Telefon', value: state.customerPhone!),
          _SummaryRow(label: 'Hizmet', value: state.service?.name ?? ''),
          _SummaryRow(
            label: 'Tarih & Saat',
            value: state.slot != null
                ? formatter.format(state.slot!.startTime)
                : '',
          ),
          _SummaryRow(
            label: 'Süre',
            value: state.service?.formattedDuration ?? '',
          ),
          _SummaryRow(
            label: 'Ücret',
            value: state.service?.formattedPrice ?? '',
            highlight: true,
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: isSubmitting ? null : onConfirm,
            child: isSubmitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.black,
                    ),
                  )
                : const Text(AppStrings.bookAppointment),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textSecondary)),
          Text(
            value,
            style: TextStyle(
              color: highlight ? AppColors.primary : AppColors.textPrimary,
              fontWeight: highlight ? FontWeight.bold : FontWeight.normal,
              fontSize: highlight ? 16 : 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _SuccessScreen extends StatelessWidget {
  const _SuccessScreen({
    required this.customerName,
    required this.serviceName,
    required this.startsAt,
  });

  final String customerName;
  final String serviceName;
  final DateTime startsAt;

  @override
  Widget build(BuildContext context) {
    final formatter = DateFormat('d MMMM y, HH:mm', 'tr_TR');
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.check_circle_outline,
                  color: AppColors.statusCompleted,
                  size: 80,
                ),
                const SizedBox(height: 24),
                Text(
                  AppStrings.bookingSuccess,
                  style: Theme.of(context).textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  '$customerName, $serviceName randevunuz\n${formatter.format(startsAt)} tarihinde alındı.',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 48),
                ElevatedButton(
                  onPressed: () => context.go('/'),
                  child: const Text(AppStrings.goToHome),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
