import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../domain/entities/owner_salon.dart';
import '../../domain/entities/salon_entity.dart';
import '../../domain/services/salon_form_validator.dart';

/// Salon bilgileri formu. Kurulumda ([setup]) usta adı ve mesai de sorulur.
class SalonForm extends StatefulWidget {
  const SalonForm({
    super.key,
    required this.initial,
    required this.location,
    required this.locating,
    required this.saving,
    required this.submitLabel,
    required this.onLocate,
    required this.onSubmit,
    this.setup = false,
  });

  final SalonDraft initial;

  /// Formda gösterilen konum (alınan ya da kayıtlı).
  final GeoPoint? location;
  final bool locating;
  final bool saving;
  final String submitLabel;
  final VoidCallback onLocate;
  final ValueChanged<SalonDraft> onSubmit;
  final bool setup;

  @override
  State<SalonForm> createState() => _SalonFormState();
}

class _SalonFormState extends State<SalonForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial.name);
  late final _owner = TextEditingController(text: widget.initial.ownerName);
  late final _city = TextEditingController(text: widget.initial.city);
  late final _district = TextEditingController(text: widget.initial.district);
  late final _address = TextEditingController(text: widget.initial.address);
  late final _phone = TextEditingController(text: widget.initial.phone);
  late final _start = TextEditingController(text: widget.initial.workingStart);
  late final _end = TextEditingController(text: widget.initial.workingEnd);

  @override
  void dispose() {
    for (final c in [_name, _owner, _city, _district, _address, _phone,
                     _start, _end]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    widget.onSubmit(SalonDraft(
      name: _name.text,
      ownerName: _owner.text,
      city: _city.text,
      district: _district.text,
      address: _address.text,
      phone: _phone.text,
      location: widget.location,
      workingStart: _start.text,
      workingEnd: _end.text,
    ));
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    final location = widget.location;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: AppStrings.salonName),
            validator: SalonFormValidator.salonName,
          ),
          if (widget.setup) ...[
            gap,
            TextFormField(
              controller: _owner,
              textCapitalization: TextCapitalization.words,
              decoration:
                  const InputDecoration(labelText: AppStrings.ownerName),
              validator: SalonFormValidator.ownerName,
            ),
          ],
          gap,
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _city,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: AppStrings.city),
                  validator: SalonFormValidator.place,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _district,
                  textCapitalization: TextCapitalization.words,
                  decoration:
                      const InputDecoration(labelText: AppStrings.district),
                  validator: SalonFormValidator.place,
                ),
              ),
            ],
          ),
          gap,
          TextFormField(
            controller: _address,
            maxLines: 2,
            decoration: const InputDecoration(labelText: AppStrings.address),
            validator: SalonFormValidator.address,
          ),
          gap,
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration:
                const InputDecoration(labelText: AppStrings.salonPhone),
            validator: SalonFormValidator.phone,
          ),
          if (widget.setup) ...[
            gap,
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _start,
                    keyboardType: TextInputType.datetime,
                    decoration:
                        const InputDecoration(labelText: AppStrings.workStart),
                    validator: SalonFormValidator.time,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _end,
                    keyboardType: TextInputType.datetime,
                    decoration:
                        const InputDecoration(labelText: AppStrings.workEnd),
                    validator: (v) =>
                        SalonFormValidator.workingEnd(_start.text, v),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Text(AppStrings.salonLocation,
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            location == null
                ? AppStrings.locationMissing
                : '${AppStrings.locationSet}: '
                    '${location.latitude.toStringAsFixed(5)}, '
                    '${location.longitude.toStringAsFixed(5)}',
            style: TextStyle(
              color: location == null
                  ? AppColors.statusPending
                  : AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: widget.locating ? null : widget.onLocate,
            icon: widget.locating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location, size: 18),
            label: const Text(AppStrings.useCurrentLocation),
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.bgDark,
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: widget.saving ? null : _submit,
            child: widget.saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(widget.submitLabel),
          ),
        ],
      ),
    );
  }
}
