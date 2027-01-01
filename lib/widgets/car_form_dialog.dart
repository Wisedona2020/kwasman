import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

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
  late final TextEditingController _description;
  late final TextEditingController _whatsapp;
  late final TextEditingController _make;
  late final TextEditingController _model;
  late final TextEditingController _bodyType;
  late final TextEditingController _transmission;
  late final TextEditingController _fuel;
  late String _condition;

  /// Shop section this listing belongs to.
  late String _category;

  /// Current photo reference: either a bundled asset path or a Storage URL.
  late String _imageAsset;

  /// Extra gallery photos beyond the cover, in display order.
  late List<String> _imageAssets;

  /// True once the vehicle is sold. Sold listings stay in Firestore so their
  /// enquiry history survives, but are hidden from shoppers.
  late bool _sold;

  /// True when the vehicle is offered for rent. Drives the Rentals tile's
  /// picker, so only cars actually available to rent are listed there.
  late bool _forRent;

  /// Bytes of a photo the admin just picked, held until the listing is saved.
  /// Uploading before submit would leave orphaned files behind on Cancel.
  Uint8List? _pendingBytes;
  String? _pendingName;

  /// Extra photos picked in this session, uploaded on save alongside the cover.
  final List<Uint8List> _pendingExtraBytes = <Uint8List>[];
  final List<String> _pendingExtraNames = <String>[];

  bool _uploading = false;
  String? _photoError;

  static const List<String> _conditions = <String>[
    'New',
    'Used',
    'Certified Pre-Owned',
  ];

  /// Cover photo plus gallery photos. Eight is enough to show a car from
  /// every angle without turning the detail page into a slideshow.
  static const int _maxGalleryPhotos = 8;

  @override
  void initState() {
    super.initState();
    final c = widget.existing;
    _name = TextEditingController(text: c?.name ?? '');
    _price = TextEditingController(text: c?.price ?? '');
    // Empty means "no photo yet" — [CarImage] renders the coming-soon
    // placeholder. Previously this defaulted to a bundled 1x1 JPEG, which
    // showed as a blank grey box until the admin picked a real photo.
    _imageAsset = c?.imageAsset ?? '';
    _imageAssets = List<String>.of(c?.imageAssets ?? const <String>[]);
    _sold = c?.sold ?? false;
    _forRent = c?.forRent ?? false;
    _year = TextEditingController(text: c?.year?.toString() ?? '');
    _mileage = TextEditingController(text: c?.mileage ?? '');
    _description = TextEditingController(text: c?.description ?? '');
    _whatsapp = TextEditingController(text: c?.whatsappMessage ?? '');
    _make = TextEditingController(text: c?.make ?? '');
    _model = TextEditingController(text: c?.model ?? '');
    _bodyType = TextEditingController(text: c?.bodyType ?? '');
    _transmission = TextEditingController(text: c?.transmission ?? '');
    _fuel = TextEditingController(text: c?.fuel ?? '');
    _condition = c?.condition ?? 'Used';
    // A listing saved with a category that is no longer in [kCategories]
    // (e.g. a renamed section) would make the dropdown throw, because its
    // value must match one of the items. Fall back to the default instead.
    final saved = c?.category ?? kDefaultCategory;
    _category = kCategories.contains(saved) ? saved : kDefaultCategory;
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _year.dispose();
    _mileage.dispose();
    _description.dispose();
    _whatsapp.dispose();
    _make.dispose();
    _model.dispose();
    _bodyType.dispose();
    _transmission.dispose();
    _fuel.dispose();
    super.dispose();
  }

  /// Ensures the runtime permission the picker needs is granted.
  ///
  /// Declaring READ_EXTERNAL_STORAGE in the manifest is not enough: it is a
  /// dangerous permission, so on API 23-32 it must be requested at runtime or
  /// the picker opens and immediately returns nothing. Android 13+ uses the
  /// system photo picker, which needs no permission, so we only ask on older
  /// releases. Returns true when it is safe to open the picker.
  Future<bool> _ensurePhotoPermission(ImageSource source) async {
    if (kIsWeb) return true;
    // The camera path needs CAMERA; the gallery path needs storage access.
    final permission =
        source == ImageSource.camera ? Permission.camera : Permission.photos;
    var status = await permission.status;
    if (status.isGranted || status.isLimited) return true;
    status = await permission.request();
    if (status.isGranted || status.isLimited) return true;
    if (!mounted) return false;
    setState(() => _photoError = status.isPermanentlyDenied
        ? 'Photo access is blocked. Enable it for Kwasman Links in '
            'Settings > Apps > Permissions.'
        : 'Photo access was denied, so no image could be chosen.');
    return false;
  }

  /// Returns a filename that always carries a supported extension.
  ///
  /// On web, `image_picker` hands back a `XFile` whose `name` can be a bare
  /// blob identifier (e.g. `image_picker_abc123`) with no extension, which
  /// [PhotoStorage] would reject as an unsupported type. We sniff the magic
  /// bytes and append the matching extension so web picks upload like native.
  static String _safeName(XFile picked) {
    final name = picked.name;
    final dot = name.lastIndexOf('.');
    final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    if (PhotoStorage.allowedExtensions.contains(ext)) return name;
    final sniffed = _sniffExtension(picked.mimeType);
    return '$name.$sniffed';
  }

  /// Maps a MIME type (or, failing that, the default) to a file extension.
  static String _sniffExtension(String? mimeType) {
    switch (mimeType) {
      case 'image/png':
        return 'png';
      case 'image/webp':
        return 'webp';
      default:
        return 'jpg';
    }
  }

  /// Lets the admin choose a photo from the gallery or camera. The bytes are
  /// held in memory and only uploaded when the form is submitted.
  Future<void> _pickPhoto(ImageSource source) async {
    setState(() => _photoError = null);
    if (!await _ensurePhotoPermission(source)) return;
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
        _pendingName = _safeName(picked);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _photoError = 'Could not read that image: $e');
    }
  }

  /// Picks one more gallery photo (beyond the cover). Held in memory until
  /// save, same as the cover, so Cancel leaves no orphaned files.
  Future<void> _pickExtraPhoto() async {
    setState(() => _photoError = null);
    if (_imageAssets.length + _pendingExtraBytes.length >= _maxGalleryPhotos) {
      setState(() => _photoError =
          'A listing can hold up to $_maxGalleryPhotos photos.');
      return;
    }
    if (!await _ensurePhotoPermission(ImageSource.gallery)) return;
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pendingExtraBytes.add(bytes);
        _pendingExtraNames.add(_safeName(picked));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _photoError = 'Could not read that image: $e');
    }
  }

  /// Removes a gallery photo — either a saved URL or one picked this session.
  void _removeExtraPhoto(int index) {
    setState(() {
      if (index < _imageAssets.length) {
        _imageAssets.removeAt(index);
      } else {
        final pendingIndex = index - _imageAssets.length;
        if (pendingIndex >= 0 && pendingIndex < _pendingExtraBytes.length) {
          _pendingExtraBytes.removeAt(pendingIndex);
          _pendingExtraNames.removeAt(pendingIndex);
        }
      }
    });
  }

  Future<void> _submit() async {
    if (_uploading) return;
    if (!_formKey.currentState!.validate()) return;

    final name = _name.text.trim();
    final existing = widget.existing;
    // Preserve the id on edit; derive a stable slug on create.
    final id = existing?.id ?? CarRepository.slugFor(name);

    // Vehicle attributes are only collected for the Cars section.
    final isCar = _category == kDefaultCategory;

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

    // Upload any gallery photos picked this session, in order. A failure here
    // aborts the save so the listing never lands with a half-uploaded gallery.
    final uploadedExtras = <String>[];
    if (_pendingExtraBytes.isNotEmpty) {
      if (mounted) setState(() => _uploading = true);
      try {
        for (var i = 0; i < _pendingExtraBytes.length; i++) {
          uploadedExtras.add(await _storage.uploadCarPhoto(
            carId: id,
            bytes: _pendingExtraBytes[i],
            fileName: _pendingExtraNames[i],
          ));
        }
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
      imageAssets: [..._imageAssets, ...uploadedExtras],
      sold: _sold,
      forRent: _forRent,
      // Preserve the original write time when editing; stamp now when the
      // listing is first created so "Newest first" has something to sort on.
      createdAt: widget.existing?.createdAt ??
          DateTime.now().millisecondsSinceEpoch,
      whatsappMessage: _whatsapp.text.trim().isEmpty
          ? 'Hello I am interested in $name'
          : _whatsapp.text.trim(),
      // Vehicle attributes are only collected for the Cars section, so a
      // listing moved to another section must not keep stale car data from
      // a previous edit — a perfume with a mileage reads as a bug.
      year: isCar ? int.tryParse(_year.text.trim()) : null,
      condition: _condition,
      category: _category,
      description: _optional(_description),
      mileage: isCar && _mileage.text.trim().isNotEmpty
          ? _mileage.text.trim()
          : null,
      make: isCar ? _optional(_make) : null,
      model: isCar ? _optional(_model) : null,
      bodyType: isCar ? _optional(_bodyType) : null,
      transmission: isCar ? _optional(_transmission) : null,
      fuel: isCar ? _optional(_fuel) : null,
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
                const SizedBox(height: 8),
                // Category comes first: it decides which of the fields below
                // are relevant, so picking it before typing anything else
                // keeps the form short for perfumes, clothes and phones.
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  dropdownColor: AppColors.surface,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final c in kCategories)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) =>
                      setState(() => _category = v ?? kDefaultCategory),
                ),
                const SizedBox(height: 8),
                // Free text for every section: this is what shoppers type
                // into the search box, so it is the main way a product gets
                // found by something other than its name.
                _field(_description, 'Description',
                    hint: 'Colour, size, storage, condition notes...'),
                _photoPicker(),
                _galleryPicker(),
                // Vehicle attributes only make sense for the Cars section.
                // They are optional everywhere, so hiding them for other
                // categories loses no data — it just stops the admin being
                // asked for a car's mileage when adding a perfume.
                if (_category == kDefaultCategory) ...[
                  _field(_year, 'Year', keyboard: TextInputType.number),
                  _field(_mileage, 'Mileage', hint: '48,000 km'),
                  // Structured attributes: these are what the search box and
                  // the price/condition filters match against, so filling
                  // them in makes the listing findable.
                  _field(_make, 'Make', hint: 'Toyota'),
                  _field(_model, 'Model', hint: 'Corolla'),
                  _field(_bodyType, 'Body type', hint: 'Sedan'),
                  _field(_transmission, 'Transmission', hint: 'Automatic'),
                  _field(_fuel, 'Fuel', hint: 'Petrol'),
                ],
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
                const SizedBox(height: 8),
                // Sold listings stay in Firestore so their enquiry history
                // survives, but are hidden from shoppers.
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _sold,
                  onChanged: (v) => setState(() => _sold = v),
                  title: const Text('Mark as sold'),
                  subtitle: const Text(
                    'Hidden from shoppers, kept for your records.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                // Rentable cars appear in the Rentals picker, so a shopper can
                // tap the exact vehicle they want instead of a generic message.
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _forRent,
                  onChanged: (v) => setState(() => _forRent = v),
                  title: const Text('Available for rent'),
                  subtitle: const Text(
                    'Shown in the Rentals list on the home screen.',
                    style: TextStyle(fontSize: 12),
                  ),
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
            const Padding(
              padding: EdgeInsets.only(top: 6),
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

  /// Extra gallery photos beyond the cover: a horizontal strip of thumbnails
  /// with a remove button each, plus an "Add photo" tile.
  Widget _galleryPicker() {
    final total = _imageAssets.length + _pendingExtraBytes.length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'More photos ($total/$_maxGalleryPhotos)',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 76,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (var i = 0; i < _imageAssets.length; i++)
                  _galleryThumb(
                    index: i,
                    child: Image.network(
                      _imageAssets[i],
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const ColoredBox(
                        color: AppColors.background,
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: AppColors.textFaint,
                        ),
                      ),
                    ),
                  ),
                for (var i = 0; i < _pendingExtraBytes.length; i++)
                  _galleryThumb(
                    index: _imageAssets.length + i,
                    child: Image.memory(
                      _pendingExtraBytes[i],
                      fit: BoxFit.cover,
                    ),
                  ),
                if (total < _maxGalleryPhotos)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      onTap: _uploading ? null : _pickExtraPhoto,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.textFaint),
                        ),
                        child: const Icon(
                          Icons.add_photo_alternate_outlined,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// One gallery thumbnail with a remove badge in its corner.
  Widget _galleryThumb({required int index, required Widget child}) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(width: 76, height: 76, child: child),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: GestureDetector(
              onTap: _uploading ? null : () => _removeExtraPhoto(index),
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(2),
                child: const Icon(
                  Icons.close,
                  size: 14,
                  color: Colors.white,
                ),
              ),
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
