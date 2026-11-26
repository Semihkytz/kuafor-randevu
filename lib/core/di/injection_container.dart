import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/appointment/data/datasources/appointment_datasource.dart';
import '../../features/appointment/data/repositories/appointment_repository_impl.dart';
import '../../features/appointment/domain/repositories/i_appointment_repository.dart';
import '../../features/appointment/domain/services/slot_calculator.dart';
import '../../features/appointment/domain/usecases/create_appointment.dart';
import '../../features/appointment/domain/usecases/get_available_slots.dart';
import '../../features/appointment/presentation/bloc/appointment_bloc.dart';
import '../../features/appointment/presentation/bloc/slot_picker_cubit.dart';
import '../../features/catalog/data/repositories/catalog_repository_impl.dart';
import '../../features/catalog/domain/repositories/i_catalog_repository.dart';
import '../../features/catalog/domain/usecases/get_catalog_items.dart';
import '../../features/catalog/presentation/bloc/catalog_cubit.dart';
import '../../features/dashboard/data/repositories/dashboard_repository_impl.dart';
import '../../features/dashboard/domain/repositories/i_dashboard_repository.dart';
import '../../features/dashboard/domain/usecases/block_slot.dart';
import '../../features/dashboard/domain/usecases/get_todays_appointments.dart';
import '../../features/dashboard/domain/usecases/update_appointment_status.dart';
import '../../features/dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../features/service/data/repositories/service_repository_impl.dart';
import '../../features/service/domain/repositories/i_service_repository.dart';
import '../../features/service/domain/usecases/get_services.dart';
import '../../features/staff/data/repositories/staff_repository_impl.dart';
import '../../features/staff/domain/repositories/i_staff_repository.dart';

final sl = GetIt.instance;

Future<void> initDependencies() async {
  final supabase = Supabase.instance.client;

  // ── External ──────────────────────────────────────────────────────
  sl.registerLazySingleton(() => supabase);

  // ── Data Sources ──────────────────────────────────────────────────
  sl.registerLazySingleton<AppointmentDataSource>(
    () => SupabaseAppointmentDataSource(sl()),
  );

  // ── Repositories ──────────────────────────────────────────────────
  sl.registerLazySingleton<IAppointmentRepository>(
    () => AppointmentRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<ICatalogRepository>(
    () => CatalogRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<IDashboardRepository>(
    () => DashboardRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<IServiceRepository>(
    () => ServiceRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<IStaffRepository>(
    () => StaffRepositoryImpl(sl()),
  );

  // ── Services ──────────────────────────────────────────────────────
  sl.registerLazySingleton(() => SlotCalculator());

  // ── Use Cases ─────────────────────────────────────────────────────
  sl.registerLazySingleton(() => GetAvailableSlots(sl(), sl()));
  sl.registerLazySingleton(() => CreateAppointment(sl()));
  sl.registerLazySingleton(() => GetCatalogItems(sl()));
  sl.registerLazySingleton(() => GetTodaysAppointments(sl()));
  sl.registerLazySingleton(() => UpdateAppointmentStatus(sl()));
  sl.registerLazySingleton(() => BlockSlot(sl()));
  sl.registerLazySingleton(() => GetServices(sl()));

  // ── BLoC / Cubit ──────────────────────────────────────────────────
  sl.registerFactory(() => AppointmentBloc(sl(), sl(), sl()));
  sl.registerFactory(() => SlotPickerCubit(sl()));
  sl.registerFactory(() => CatalogCubit(sl()));
  sl.registerFactory(() => DashboardBloc(sl(), sl(), sl(), sl()));
}
