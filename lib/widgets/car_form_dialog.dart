import 'package:flutter/material.dart';

import '../models/car.dart';
import '../services/car_repository.dart';
import '../theme/app_theme.dart';

/// Shows a create/edit form. Returns the resulting [Car], or null if the user
/// cancelled. When [existing] is supplied the form is pre-filled and the id is
/// preserved so an edit never creates a duplicate document.
Future<Car?> showCarFormDialog(BuildContext context, {Car? existing}) {
  return showDialog<Car>(
    context: context,
    builder: (_) => _CarFormDialog(existing: existing),
  );
}

class _CarFormDialog extends StatefulWidget {
  const _CarFormDialog({this.existing});

  final Car? existing;

  @override
  State<_CarFormDialog> createState() => _CarFormDialogState();
}

class _CarFormDialogState extends State<_CarFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _price;
  late final TextEditingController _imageAsset;
  late final TextEditingController _year;
  late final TextEditingController _mileage;
  late final TextEditingController _whatsapp;
  late String _condition;

  static const List<String> _conditions = <String>[
    'New',
    'Used',
    'Certified Pre-Owned',
  ];

  @override
  void initState() {
    super.initState();
    final c = widget.existing;
    _name = TextEditingController(text: c?.name ?? '');
    _price = TextEditingController(text: c?.price ?? '');
    _imageAsset = TextEditingController(
      text: c?.imageAsset ?? 'assets/images/corolla.jpg',
    );
    _year = TextEditingController(text: c?.year?.toString() ?? '');
    _mileage = TextEditingController(text: c?.mileage ?? '');
    _whatsapp = TextEditingController(text: c?.whatsappMessage ?? '');
    _condition = c?.condition ?? 'Used';
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _imageAsset.dispose();
    _year.dispose();
    _mileage.dispose();
    _whatsapp.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final name = _name.text.trim();
    final existing = widget.existing;

    final car = Car(
      // Preserve the id on edit; derive a stable slug on create.
      id: existing?.id ?? CarRepository.slugFor(name),
      name: name,
      price: _price.text.trim(),
      imageAsset: _imageAsset.text.trim(),
      whatsappMessage: _whatsapp.text.trim().isEmpty
          ? 'Hello I am interested in $name'
          : _whatsapp.text.trim(),
      year: int.tryParse(_year.text.trim()),
      condition: _condition,
      mileage: _mileage.text.trim().isEmpty ? null : _mileage.text.trim(),
    );

    Navigator.pop(context, car);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;

    return AlertDialog(
      title: Text(isEdit ? 'Edit listing' : 'Add listing'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(_name, 'Name', required: true),
                _field(_price, 'Price', required: true, hint: 'GHS 120,000'),
                _field(_imageAsset, 'Image asset path', required: true),
                _field(_year, 'Year', keyboard: TextInputType.number),
                _field(_mileage, 'Mileage', hint: '48,000 km'),
                _field(_whatsapp, 'WhatsApp message',
                    hint: 'Hello I want ...'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _condition,
                  dropdownColor: AppColors.surface,
                  decoration: const InputDecoration(labelText: 'Condition'),
                  items: [
                    for (final c in _conditions)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() => _condition = v ?? 'Used'),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: AppColors.brand),
          child: Text(isEdit ? 'Save changes' : 'Add listing'),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    String? hint,
    TextInputType? keyboard,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboard,
        decoration: InputDecoration(labelText: label, hintText: hint),
        validator: (v) {
          if (required && (v == null || v.trim().isEmpty)) {
            return '$label is required';
          }
          return null;
        },
      ),
    );
  }
}
