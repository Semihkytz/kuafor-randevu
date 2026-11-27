import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../domain/entities/service_draft.dart';
import '../../domain/entities/service_entity.dart';
import '../../domain/services/service_form_validator.dart';

/// Hizmet ekleme / düzenleme penceresi.
class ServiceFormDialog extends StatefulWidget {
  const ServiceFormDialog({super.key, this.service, required this.onSave});

  /// `null` ise yeni hizmet.
  final ServiceEntity? service;

  /// Başarılıysa `null` döner ve pencere kapanır; değilse mesaj gösterilir.
  final Future<String?> Function(ServiceDraft draft) onSave;

  @override
  State<ServiceFormDialog> createState() => _ServiceFormDialogState();
}

class _ServiceFormDialogState extends State<ServiceFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.service?.name);
  late final _description =
      TextEditingController(text: widget.service?.description);
  late final _price =
      TextEditingController(text: _priceText(widget.service?.price));
  late final _duration = TextEditingController(
    text: widget.service?.durationMinutes.toString(),
  );
  late final _apprenticeDuration = TextEditingController(
    text: widget.service?.apprenticeDurationMinutes?.toString(),
  );
  late ServiceRole _role = widget.service?.assignedRole ?? ServiceRole.master;
  bool _saving = false;
  String? _error;

  /// Kuruşlar yuvarlanmaz: düzenleyip kaydetmek fiyatı değiştirmemeli.
  static String? _priceText(double? price) {
    if (price == null) return null;
    final whole = price == price.roundToDouble();
    return price.toStringAsFixed(whole ? 0 : 2).replaceAll('.', ',');
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _duration.dispose();
    _apprenticeDuration.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    final description = _description.text.trim();
    final error = await widget.onSave(
      ServiceDraft(
        name: _name.text.trim(),
        description: description.isEmpty ? null : description,
        price: ServiceFormValidator.parsePrice(_price.text)!,
        durationMinutes: ServiceFormValidator.parseMinutes(_duration.text)!,
        assignedRole: _role,
        apprenticeDurationMinutes: _role == ServiceRole.both
            ? ServiceFormValidator.parseMinutes(_apprenticeDuration.text)
            : null,
      ),
    );

    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.bgCard,
      title: Text(
        widget.service == null
            ? AppStrings.addService
            : AppStrings.editService,
        style: const TextStyle(color: AppColors.textPrimary),
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 4),
                TextFormField(
                  key: const Key('service-name'),
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: AppStrings.serviceName,
                  ),
                  validator: ServiceFormValidator.name,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('service-description'),
                  controller: _description,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: AppStrings.serviceDescription,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('service-price'),
                  controller: _price,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: AppStrings.price,
                    suffixText: '₺',
                    helperText: AppStrings.priceChangeNote,
                    helperMaxLines: 2,
                  ),
                  validator: ServiceFormValidator.price,
                ),
                const SizedBox(height: 12),
                // Wrap: dar telefonda seçenekler alt satıra geçer.
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final role in ServiceRole.values)
                      ChoiceChip(
                        label: Text(role.label),
                        selected: _role == role,
                        labelStyle: TextStyle(
                          color: _role == role
                              ? Colors.black
                              : AppColors.textSecondary,
                        ),
                        onSelected: (_) => setState(() => _role = role),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('service-duration'),
                  controller: _duration,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: AppStrings.totalDuration,
                    suffixText: AppStrings.minutes,
                  ),
                  validator: ServiceFormValidator.duration,
                ),
                if (_role == ServiceRole.both) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('service-apprentice-duration'),
                    controller: _apprenticeDuration,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: AppStrings.apprenticeDuration,
                      suffixText: AppStrings.minutes,
                      helperText: AppStrings.apprenticeDurationNote,
                      helperMaxLines: 2,
                    ),
                    validator: (value) =>
                        ServiceFormValidator.apprenticeDuration(
                      value,
                      role: _role,
                      totalInput: _duration.text,
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.statusCancelled,
                      fontSize: 13,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text(
            AppStrings.cancel,
            style: TextStyle(color: AppColors.textMuted),
          ),
        ),
        TextButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text(AppStrings.save),
        ),
      ],
    );
  }
}
