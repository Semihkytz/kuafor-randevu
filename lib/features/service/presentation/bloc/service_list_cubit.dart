import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/service_entity.dart';
import '../../domain/usecases/get_services.dart';

sealed class ServiceListState extends Equatable {
  const ServiceListState();
  @override List<Object?> get props => [];
}

final class ServiceListLoading extends ServiceListState {
  const ServiceListLoading();
}

final class ServiceListLoaded extends ServiceListState {
  const ServiceListLoaded(this.services);
  final List<ServiceEntity> services;
  @override List<Object?> get props => [services];
}

final class ServiceListError extends ServiceListState {
  const ServiceListError();
}

/// Müşteri tarafında bir salonun hizmet listesi.
class ServiceListCubit extends Cubit<ServiceListState> {
  ServiceListCubit(this._getServices, this.salonId)
      : super(const ServiceListLoading());

  final GetServices _getServices;
  final String salonId;

  Future<void> load() async {
    emit(const ServiceListLoading());
    try {
      final services = await _getServices(salonId);
      if (!isClosed) emit(ServiceListLoaded(services));
    } catch (_) {
      if (!isClosed) emit(const ServiceListError());
    }
  }
}
