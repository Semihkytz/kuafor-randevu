import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../shared/widgets/load_error.dart';
import '../../domain/entities/salon_entity.dart';
import '../../domain/repositories/i_salon_repository.dart';

/// Adresteki salon kimliğini çözer; salon bulunmadan [builder] çalışmaz.
class SalonGate extends StatefulWidget {
  const SalonGate({
    super.key,
    required this.slug,
    required this.repository,
    required this.onDiscover,
    required this.builder,
  });

  final String slug;
  final ISalonRepository repository;

  /// Salon bulunamayınca listeye dönüş.
  final VoidCallback onDiscover;
  final Widget Function(BuildContext, SalonEntity) builder;

  @override
  State<SalonGate> createState() => _SalonGateState();
}

class _SalonGateState extends State<SalonGate> {
  late Future<SalonEntity?> _salon;

  @override
  void initState() {
    super.initState();
    _salon = widget.repository.getSalon(widget.slug);
  }

  @override
  void didUpdateWidget(SalonGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.slug != widget.slug) {
      _salon = widget.repository.getSalon(widget.slug);
    }
  }

  void _retry() => setState(() {
        _salon = widget.repository.getSalon(widget.slug);
      });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<SalonEntity?>(
      future: _salon,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          );
        }
        if (snapshot.hasError) {
          return _page(LoadError(
            message: AppStrings.salonsFailed,
            onRetry: _retry,
          ));
        }
        final salon = snapshot.data;
        if (salon == null) {
          return _page(const Center(
            child: Text(
              AppStrings.salonNotFound,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ));
        }
        // Salon değişince alt ağaç baştan kurulur (eski veriler kalmasın).
        return KeyedSubtree(
          key: ValueKey(salon.id),
          child: widget.builder(context, salon),
        );
      },
    );
  }

  Widget _page(Widget body) => Scaffold(
        backgroundColor: AppColors.bgDark,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: AppStrings.findBarber,
            onPressed: widget.onDiscover,
          ),
        ),
        body: body,
      );
}
