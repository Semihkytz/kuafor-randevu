import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/utils/turkish_phone.dart';
import '../../../../shared/widgets/load_error.dart';
import '../../../service/domain/entities/service_entity.dart';
import '../../../service/presentation/bloc/service_list_cubit.dart';
import '../bloc/appointment_bloc.dart';
import '../widgets/service_selector.dart';
import '../widgets/slot_grid.dart';

class BookingScreen extends StatelessWidget {
  const BookingScreen({
    super.key,
    required this.salonId,
    required this.homePath,
    this.styleName,
    this.initialDate,
  });

  final String salonId;

  /// Takvimde önceden seçili gün (listedeki ilk boş saatin günü).
  final DateTime? initialDate;

  /// Salon sayfası: ilk adımdan geri ve randevu sonrası dönülür.
  final String homePath;

  /// Katalogdan seçilen model.
  final String? styleName;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) =>
              sl<AppointmentBloc>(
            param1: salonId,
            param2: (styleName: styleName, date: initialDate),
          ),
        ),
        BlocProvider(
          create: (_) => sl<ServiceListCubit>(param1: salonId)..load(),
        ),
      ],
      child: BookingView(
        onExit: () =>
            context.canPop() ? context.pop() : context.go(homePath),
        onDone: () => context.go(homePath),
      ),
    );
  }
}

/// Randevu adımları. [AppointmentBloc] ve [ServiceListCubit] ister.
class BookingView extends StatefulWidget {
  const BookingView({super.key, required this.onExit, required this.onDone});

  final VoidCallback onExit;
  final VoidCallback onDone;

  @override
  State<BookingView> createState() => _BookingViewState();
}

class _BookingViewState extends State<BookingView> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _goBack(AppointmentInProgress state) {
    if (state.step == 0) {
      widget.onExit();
    } else {
      context.read<AppointmentBloc>().add(const StepBack());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AppointmentBloc, AppointmentState>(
      listenWhen: (previous, current) =>
          current is AppointmentInProgress &&
          current.errorMessage != null &&
          (previous is! AppointmentInProgress ||
              previous.errorMessage != current.errorMessage),
      listener: (context, state) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text((state as AppointmentInProgress).errorMessage!),
              backgroundColor: AppColors.statusCancelled,
            ),
          );
      },
      builder: (context, state) {
        if (state is AppointmentSuccess) {
          return _SuccessScreen(
            customerName: state.appointment.customerName,
            serviceName: state.appointment.serviceName,
            startsAt: state.appointment.startsAt,
            onDone: widget.onDone,
          );
        }

        final inProgress = state as AppointmentInProgress;
        final step = inProgress.step;

        // Cihazın geri hareketi de ekrandaki düğme gibi bir adım geri gider.
        return PopScope(
          canPop: step == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _goBack(inProgress);
          },
          child: Scaffold(
            backgroundColor: AppColors.bgDark,
            appBar: AppBar(
              leading: BackButton(onPressed: () => _goBack(inProgress)),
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
                child: _buildStep(context, inProgress),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStep(BuildContext context, AppointmentInProgress state) {
    final bloc = context.read<AppointmentBloc>();
    switch (state.step) {
      case 0:
        return _ServiceStep(
          selected: state.service,
          onSelect: (service) => bloc.add(ServiceSelected(service)),
        );

      case 1:
        return _DatePickerStep(
          selectedDay: state.date,
          onDaySelected: (day) => bloc.add(DateSelected(day)),
        );

      case 2:
        if (state.slotsLoading) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }
        if (state.slots.isEmpty && state.errorMessage != null) {
          return LoadError(
            message: state.errorMessage!,
            onRetry: () => bloc.add(DateSelected(state.date!)),
          );
        }
        return SlotGrid(
          slots: state.slots,
          selected: state.slot,
          onSlotSelected: (slot) => bloc.add(SlotSelected(slot)),
        );

      case 3:
        return _CustomerInfoStep(
          nameController: _nameController,
          phoneController: _phoneController,
          onNext: () {
            final name = _nameController.text.trim();
            // Telefon zorunlu: sahte / toplu randevuya karşı sunucu telefon
            // başına sınır uygular.
            final phone = TurkishPhone.normalize(_phoneController.text);
            final problem = name.length < 2
                ? AppStrings.nameRequired
                : phone == null
                    ? AppStrings.phoneInvalid
                    : null;
            if (problem != null) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(problem)));
              return;
            }
            bloc.add(CustomerInfoSubmitted(name: name, phone: phone));
          },
        );

      default:
        return _ConfirmStep(
          state: state,
          onConfirm: () => bloc.add(const AppointmentSubmitted()),
        );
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

class _ServiceStep extends StatelessWidget {
  const _ServiceStep({required this.selected, required this.onSelect});

  final ServiceEntity? selected;
  final void Function(ServiceEntity) onSelect;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ServiceListCubit, ServiceListState>(
      builder: (context, state) => switch (state) {
        ServiceListLoading() => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
        ServiceListError() => LoadError(
            message: AppStrings.servicesFailed,
            onRetry: () => context.read<ServiceListCubit>().load(),
          ),
        ServiceListLoaded(:final services) when services.isEmpty =>
          const Center(
            child: Text(
              AppStrings.noBookableServices,
              style: TextStyle(color: AppColors.textMuted),
            ),
          ),
        ServiceListLoaded(:final services) => ServiceSelector(
            services: services,
            selected: selected,
            onSelect: onSelect,
          ),
      },
    );
  }
}

class _DatePickerStep extends StatelessWidget {
  const _DatePickerStep({
    required this.selectedDay,
    required this.onDaySelected,
  });

  final DateTime? selectedDay;
  final void Function(DateTime) onDaySelected;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final lastDay = today.add(const Duration(days: 60));
    final selected = selectedDay;

    return SingleChildScrollView(
      child: TableCalendar(
        locale: 'tr_TR',
        startingDayOfWeek: StartingDayOfWeek.monday,
        availableCalendarFormats: const {CalendarFormat.month: 'Ay'},
        firstDay: today,
        lastDay: lastDay,
        focusedDay: selected == null || selected.isBefore(today)
            ? today
            : selected,
        selectedDayPredicate: (day) =>
            selected != null && isSameDay(day, selected),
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
          selectedTextStyle:
              TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        headerStyle: const HeaderStyle(
          formatButtonVisible: false,
          titleTextStyle: TextStyle(
              color: AppColors.textPrimary, fontWeight: FontWeight.bold),
          leftChevronIcon:
              Icon(Icons.chevron_left, color: AppColors.textSecondary),
          rightChevronIcon:
              Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ),
        daysOfWeekStyle: const DaysOfWeekStyle(
          weekdayStyle: TextStyle(color: AppColors.textMuted),
          weekendStyle: TextStyle(color: AppColors.textMuted),
        ),
        onDaySelected: (day, _) => onDaySelected(day),
      ),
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
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: AppStrings.name,
              hintText: 'Adınız Soyadınız',
              prefixIcon: Icon(Icons.person_outline),
              counterText: '',
            ),
            style: const TextStyle(color: AppColors.textPrimary),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: phoneController,
            keyboardType: TextInputType.phone,
            maxLength: 20,
            decoration: const InputDecoration(
              labelText: AppStrings.phone,
              hintText: '05xx xxx xx xx',
              prefixIcon: Icon(Icons.phone_outlined),
              counterText: '',
            ),
            style: const TextStyle(color: AppColors.textPrimary),
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: onNext,
            child: const Text(AppStrings.proceed),
          ),
        ],
      ),
    );
  }
}

class _ConfirmStep extends StatelessWidget {
  const _ConfirmStep({required this.state, required this.onConfirm});

  final AppointmentInProgress state;
  final VoidCallback onConfirm;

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
            _SummaryRow(
              label: 'Telefon',
              value: TurkishPhone.format(state.customerPhone!),
            ),
          _SummaryRow(label: 'Hizmet', value: state.service?.name ?? ''),
          if (state.styleName != null)
            _SummaryRow(label: AppStrings.style, value: state.styleName!),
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
            onPressed: state.isSubmitting ? null : onConfirm,
            child: state.isSubmitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: highlight ? AppColors.primary : AppColors.textPrimary,
                fontWeight: highlight ? FontWeight.bold : FontWeight.normal,
                fontSize: highlight ? 16 : 14,
              ),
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
    required this.onDone,
  });

  final String customerName;
  final String serviceName;
  final DateTime startsAt;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final formatter = DateFormat('d MMMM y, HH:mm', 'tr_TR');
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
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
                  onPressed: onDone,
                  child: const Text(AppStrings.backToSalon),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
