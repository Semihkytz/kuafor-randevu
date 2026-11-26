import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/time_slot_entity.dart';

class SlotPickerCubit extends Cubit<TimeSlotEntity?> {
  SlotPickerCubit(super.initialState);

  void selectSlot(TimeSlotEntity slot) => emit(slot);
  void clearSlot() => emit(null);
}
