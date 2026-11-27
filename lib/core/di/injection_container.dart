import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/admin/data/repositories/admin_access_repository_impl.dart';
import '../../features/admin/domain/repositories/i_admin_access_repository.dart';
import '../../features/admin/presentation/bloc/admin_access_cubit.dart';
import '../../features/appointment/data/datasources/appointment_datasource.dart';
import '../../features/appointment/data/repositories/appointment_repository_impl.dart';
import '../../features/appointment/domain/repositories/i_appointment_repository.dart';
import '../../features/appointment/domain/services/slot_calculator.dart';
import '../../features/appointment/domain/usecases/create_appointment.dart';
import '../../features/appointment/domain/usecases/get_available_slots.dart';
import '../../features/appointment/presentation/bloc/appointment_bloc.dart';
import '../../features/appointment/presentation/bloc/slot_picker_cubit.dart';
import '../../features/catalog/data/repositories/catalog_admin_repository_impl.dart';
import '../../features/catalog/data/repositories/catalog_repository_impl.dart';
import '../../features/catalog/domain/repositories/i_catalog_admin_repository.dart';
import '../../features/catalog/domain/repositories/i_catalog_repository.dart';
import '../../features/catalog/domain/usecases/get_catalog_items.dart';
import '../../features/catalog/presentation/bloc/catalog_admin_cubit.dart';
import '../../features/catalog/presentation/bloc/catalog_cubit.dart';
import '../../features/dashboard/data/repositories/dashboard_repository_impl.dart';
import '../../features/dashboard/domain/repositories/i_dashboard_repository.dart';
import '../../features/dashboard/domain/usecases/block_slot.dart';
import '../../features/dashboard/domain/usecases/get_todays_appointments.dart';
import '../../features/dashboard/domain/usecases/update_appointment_status.dart';
import '../../features/dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../features/salon/data/location/location_service.dart';
import '../../features/salon/data/repositories/owner_salon_repository_impl.dart';
import '../../features/salon/data/repositories/salon_repository_impl.dart';
import '../../features/salon/domain/repositories/i_owner_salon_repository.dart';
import '../../features/salon/domain/repositories/i_salon_repository.dart';
import '../../features/salon/domain/services/i_location_service.dart';
import '../../features/salon/presentation/bloc/owner_salon_cubit.dart';
import '../../features/salon/presentation/bloc/salon_discovery_cubit.dart';
import '../../features/service/presentation/bloc/service_list_cubit.dart';
import '../../features/service/data/repositories/service_admin_repository_impl.dart';
import '../../features/service/data/repositories/service_repository_impl.dart';
import '../../features/service/domain/repositories/i_service_admin_repository.dart';
import '../../features/service/domain/repositories/i_service_repository.dart';
import '../../features/service/domain/usecases/get_services.dart';
import '../../features/service/presentation/bloc/service_admin_cubit.dart';
import '../../features/staff/data/repositories/break_admin_repository_impl.dart';
import '../../features/staff/data/repositories/staff_admin_repository_impl.dart';
import '../../features/staff/data/repositories/staff_repository_impl.dart';
import '../../features/staff/domain/repositories/i_break_admin_repository.dart';
import '../../features/staff/domain/repositories/i_staff_admin_repository.dart';
import '../../features/staff/domain/repositories/i_staff_repository.dart';
import '../../features/staff/presentation/bloc/staff_admin_cubit.dart';
import '../../features/staff/presentation/bloc/staff_detail_cubit.dart';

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
  sl.registerLazySingleton<IAdminAccessRepository>(
    () => AdminAccessRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<ISalonRepository>(
    () => SalonRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<IOwnerSalonRepository>(
    () => OwnerSalonRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<IServiceAdminRepository>(
    () => ServiceAdminRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<IStaffAdminRepository>(
    () => StaffAdminRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<IBreakAdminRepository>(
    () => BreakAdminRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<ICatalogAdminRepository>(
    () => CatalogAdminRepositoryImpl(sl()),
  );

  // ── Services ──────────────────────────────────────────────────────
  sl.registerLazySingleton(() => SlotCalculator());
  sl.registerLazySingleton<ILocationService>(createLocationService);

  // ── Use Cases ─────────────────────────────────────────────────────
  sl.registerLazySingleton(() => GetAvailableSlots(sl()));
  sl.registerLazySingleton(() => CreateAppointment(sl()));
  sl.registerLazySingleton(() => GetCatalogItems(sl()));
  sl.registerLazySingleton(() => GetTodaysAppointments(sl()));
  sl.registerLazySingleton(() => UpdateAppointmentStatus(sl()));
  sl.registerLazySingleton(() => BlockSlot(sl()));
  sl.registerLazySingleton(() => GetServices(sl()));

  // ── BLoC / Cubit ──────────────────────────────────────────────────
  // param1: salon kimliği, param2: katalogdan seçilen model.
  sl.registerFactoryParam<AppointmentBloc, String, BookingPrefill?>(
    (salonId, prefill) => AppointmentBloc(
      sl(), sl(), sl(),
      salonId: salonId,
      styleName: prefill?.styleName,
      initialDate: prefill?.date,
    ),
  );
  sl.registerFactory(() => SlotPickerCubit(sl()));
  sl.registerFactoryParam<CatalogCubit, String, void>(
    (salonId, _) => CatalogCubit(sl(), salonId),
  );
  sl.registerFactoryParam<ServiceListCubit, String, void>(
    (salonId, _) => ServiceListCubit(sl(), salonId),
  );
  sl.registerFactory(() => SalonDiscoveryCubit(sl(), sl()));
  sl.registerFactory(() => OwnerSalonCubit(sl(), sl()));
  sl.registerFactory(() => DashboardBloc(sl(), sl(), sl(), sl()));
  sl.registerFactory(() => AdminAccessCubit(sl()));
  sl.registerFactory(() => ServiceAdminCubit(sl()));
  sl.registerFactory(() => StaffAdminCubit(sl()));
  sl.registerFactory(() => CatalogAdminCubit(sl()));
  sl.registerFactoryParam<StaffDetailCubit, String, void>(
    (staffId, _) => StaffDetailCubit(sl(), sl(), staffId),
  );
}
