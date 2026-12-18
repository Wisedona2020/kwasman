import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/car.dart';
import '../services/car_repository.dart';
import '../services/photo_storage.dart';
import '../theme/app_theme.dart';
import 'car_image.dart';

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
  final _picker = ImagePicker();
  final _storage = PhotoStorage();

  late final TextEditingController _name;
  late final TextEditingController _price;
  late final TextEditingController _year;
  late final TextEditingController _mileage;
  late final TextEditingController _whatsapp;
  late final TextEditingController _make;
  late final TextEditingController _model;
  late final TextEditingController _bodyType;
  late final TextEditingController _transmission;
  late final TextEditingController _fuel;
  late String _condition;

  /// Current photo reference: either a bundled asset path or a Storage URL.
  late String _imageAsset;

  /// Bytes of a photo the admin just picked, held until the listing is saved.
  /// Uploading before submit would leave orphaned files behind on Cancel.
  Uint8List? _pendingBytes;
  String? _pendingName;

  bool _uploading = false;
  String? _photoError;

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
    _imageAsset = c?.imageAsset ?? 'assets/images/corolla.jpg';
    _year = TextEditingController(text: c?.year?.toString() ?? '');
    _mileage = TextEditingController(text: c?.mileage ?? '');
    _whatsapp = TextEditingController(text: c?.whatsappMessage ?? '');
    _make = TextEditingController(text: c?.make ?? '');
    _model = TextEditingController(text: c?.model ?? '');
    _bodyType = TextEditingController(text: c?.bodyType ?? '');
    _transmission = TextEditingController(text: c?.transmission ?? '');
    _fuel = TextEditingController(text: c?.fuel ?? '');
    _condition = c?.condition ?? 'Used';
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _year.dispose();
    _mileage.dispose();
    _whatsapp.dispose();
    _make.dispose();
    _model.dispose();
    _bodyType.dispose();
    _transmission.dispose();
    _fuel.dispose();
    super.dispose();
  }

  /// Lets the admin choose a photo from the gallery or camera. The bytes are
  /// held in memory and only uploaded when the form is submitted.
  Future<void> _pickPhoto(ImageSource source) async {
    setState(() => _photoError = null);
    // image_picker has no web implementation: pickImage() throws
    // UnimplementedError there, which would read as a broken form rather than
    // a missing feature. Say so instead.
    if (kIsWeb) {
      setState(() => _photoError =
          'Photo upload is not available on the web yet. '
          'Use the admin app on a phone, or paste an image URL.');
      return;
    }
    try {
      final picked = await _picker.pickImage(
        source: source,
        // Downscale on-device: a 12 MP phone photo is ~4 MB and would be
        // rejected by the size check, and is far larger than a card needs.
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (picked == null) return; // user cancelled the picker
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pendingBytes = bytes;
        _pendingName = picked.name;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _photoError = 'Could not read that image: $e');
    }
  }

  Future<void> _submit() async {
    if (_uploading) return;
    if (!_formKey.currentState!.validate()) return;

    final name = _name.text.trim();
    final existing = widget.existing;
    // Preserve the id on edit; derive a stable slug on create.
    final id = existing?.id ?? CarRepository.slugFor(name);

    var imageRef = _imageAsset;

    // Upload the newly picked photo now that we know the listing is real.
    if (_pendingBytes != null) {
      setState(() {
        _uploading = true;
        _photoError = null;
      });
      try {
        imageRef = await _storage.uploadCarPhoto(
          carId: id,
          bytes: _pendingBytes!,
          fileName: _pendingName ?? 'photo.jpg',
        );
      } on PhotoStorageException catch (e) {
        if (!mounted) return;
        setState(() {
          _uploading = false;
          _photoError = e.message;
        });
        return;
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _uploading = false;
          _photoError = 'Upload failed: $e';
        });
        return;
      }
    }

    if (!mounted) return;

    final car = Car(
      id: id,
      name: name,
      price: _price.text.trim(),
      imageAsset: imageRef,
      whatsappMessage: _whatsapp.text.trim().isEmpty
          ? 'Hello I am interested in $name'
          : _whatsapp.text.trim(),
      year: int.tryParse(_year.text.trim()),
      condition: _condition,
      mileage: _mileage.text.trim().isEmpty ? null : _mileage.text.trim(),
      make: _optional(_make),
      model: _optional(_model),
      bodyType: _optional(_bodyType),
      transmission: _optional(_transmission),
      fuel: _optional(_fuel),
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
                _photoPicker(),
                _field(_year, 'Year', keyboard: TextInputType.number),
                _field(_mileage, 'Mileage', hint: '48,000 km'),
                // Structured attributes: these are what the search box and
                // the price/condition filters match against, so filling them
                // in makes the listing findable.
                _field(_make, 'Make', hint: 'Toyota'),
                _field(_model, 'Model', hint: 'Corolla'),
                _field(_bodyType, 'Body type', hint: 'Sedan'),
                _field(_transmission, 'Transmission', hint: 'Automatic'),
                _field(_fuel, 'Fuel', hint: 'Petrol'),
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
          onPressed: _uploading ? null : _submit,
          style: FilledButton.styleFrom(backgroundColor: AppColors.brand),
          child: _uploading
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(isEdit ? 'Save changes' : 'Add listing'),
        ),
      ],
    );
  }

  /// Preview + source buttons. Shows the pending upload if one was picked,
  /// otherwise the listing's current photo (asset or Storage URL).
  Widget _photoPicker() {
    final pending = _pendingBytes;
    final existing = widget.existing;
    // On edit the listing already carries a photo; on create we only have one
    // once the admin picks it (the default asset path is a placeholder).
    final hasPhoto = pending != null || existing != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Photo',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 120,
              width: double.infinity,
              child: pending != null
                  ? Image.memory(pending, fit: BoxFit.cover)
                  : hasPhoto
                      ? CarImage(
                          car: existing!,
                          height: 120,
                          width: double.infinity,
                        )
                      : Container(
                          color: AppColors.background,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.add_photo_alternate_outlined,
                            color: AppColors.textFaint,
                            size: 32,
                          ),
                        ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _uploading
                      ? null
                      : () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Gallery'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _uploading
                      ? null
                      : () => _pickPhoto(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: const Text('Camera'),
                ),
              ),
            ],
          ),
          if (pending != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'New photo ready — it uploads when you save.',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
            ),
          if (_photoError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _photoError!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  /// Trimmed text, or null when the admin left the field blank — so an empty
  /// optional attribute is stored as absent rather than as `''`.
  static String? _optional(TextEditingController c) {
    final v = c.text.trim();
    return v.isEmpty ? null : v;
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
