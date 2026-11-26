import '../repositories/i_dashboard_repository.dart';

class BlockSlotParams {
  const BlockSlotParams({
    required this.staffId,
    required this.startsAt,
    required this.endsAt,
    this.reason,
  });
  final String staffId;
  final DateTime startsAt;
  final DateTime endsAt;
  final String? reason;
}

class BlockSlot {
  BlockSlot(this._repository);
  final IDashboardRepository _repository;

  Future<void> call(BlockSlotParams params) => _repository.blockSlot(
    staffId: params.staffId,
    startsAt: params.startsAt,
    endsAt: params.endsAt,
    reason: params.reason,
  );
}
