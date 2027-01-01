import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Banner;
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/banner.dart';
import '../models/car.dart';
import '../services/banner_repository.dart';
import '../services/photo_storage.dart';
import '../theme/app_theme.dart';

/// Editor for one carousel slide: photo, title, subtitle, listing link and
/// visibility. Pops the finished [Banner] on save, or null on cancel.
///
/// The picked photo is held in memory and uploaded only on Save, so cancelling
/// leaves no orphaned file in Storage.
class BannerEditorDialog extends StatefulWidget {
  const BannerEditorDialog({
    super.key,
    required this.existing,
    required this.cars,
    required this.storage,
  });

  final Banner? existing;
  final List<Car> cars;
  final PhotoStorage storage;

  @override
  State<BannerEditorDialog> createState() => _BannerEditorDialogState();
}

class _BannerEditorDialogState extends State<BannerEditorDialog> {
  final _picker = ImagePicker();
  late final TextEditingController _title;
  late final TextEditingController _subtitle;
  String? _linkCarId;
  bool _active = true;

  Uint8List? _pendingBytes;
  String? _pendingName;
  String? _photoError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final b = widget.existing;
    _title = TextEditingController(text: b?.title ?? '');
    _subtitle = TextEditingController(text: b?.subtitle ?? '');
    _linkCarId = b?.linkCarId;
    _active = b?.active ?? true;
  }

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    super.dispose();
  }

  Future<bool> _ensurePhotoPermission(ImageSource source) async {
    if (kIsWeb) return true;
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

  /// Returns a filename that always carries a supported extension, since on
  /// web `image_picker` can hand back a bare blob id with no extension.
  static String _safeName(XFile picked) {
    final name = picked.name;
    final dot = name.lastIndexOf('.');
    final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    if (PhotoStorage.allowedExtensions.contains(ext)) return name;
    final sniffed = picked.mimeType == 'image/png'
        ? 'png'
        : picked.mimeType == 'image/webp'
            ? 'webp'
            : 'jpg';
    return '$name.$sniffed';
  }

  Future<void> _pickPhoto(ImageSource source) async {
    setState(() => _photoError = null);
    if (!await _ensurePhotoPermission(source)) return;
    try {
      final picked = await _picker.pickImage(
        source: source,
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

  Future<void> _save() async {
    final existing = widget.existing;
    final hasPhoto = _pendingBytes != null ||
        (existing != null && existing.imageUrl.isNotEmpty);
    if (!hasPhoto) {
      setState(() => _photoError = 'Choose a photo for this slide.');
      return;
    }
    setState(() {
      _saving = true;
      _photoError = null;
    });

    final id = existing?.id ?? BannerRepository.newId();
    var imageUrl = existing?.imageUrl ?? '';
    try {
      if (_pendingBytes != null) {
        imageUrl = await widget.storage.uploadBannerPhoto(
          bannerId: id,
          bytes: _pendingBytes!,
          fileName: _pendingName ?? 'banner.jpg',
        );
      }
    } on PhotoStorageException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _photoError = e.message;
      });
      return;
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _photoError = 'Upload failed: $e';
      });
      return;
    }

    if (!mounted) return;
    Navigator.pop(
      context,
      Banner(
        id: id,
        imageUrl: imageUrl,
        title: _title.text.trim(),
        subtitle: _subtitle.text.trim(),
        linkCarId: _linkCarId,
        order: existing?.order ?? 0,
        active: _active,
        createdAt:
            existing?.createdAt ?? DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final previewUrl = existing?.imageUrl ?? '';
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(existing == null ? 'Add slide' : 'Edit slide'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 130,
                child: _pendingBytes != null
                    ? Image.memory(_pendingBytes!, fit: BoxFit.cover)
                    : previewUrl.isEmpty
                        ? Container(
                            color: AppColors.background,
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.add_photo_alternate_outlined,
                              color: AppColors.textFaint,
                              size: 40,
                            ),
                          )
                        : Image.network(
                            previewUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: AppColors.background,
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.image_not_supported_outlined,
                                color: AppColors.textFaint,
                                size: 40,
                              ),
                            ),
                          ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _saving
                        ? null
                        : () => _pickPhoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: const Text('Gallery'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed:
                        _saving ? null : () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    label: const Text('Camera'),
                  ),
                ),
              ],
            ),
            if (_photoError != null) ...[
              const SizedBox(height: 8),
              Text(
                _photoError!,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.redAccent,
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              enabled: !_saving,
              decoration: const InputDecoration(
                labelText: 'Title (optional)',
                hintText: 'e.g. New arrivals this week',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _subtitle,
              enabled: !_saving,
              decoration: const InputDecoration(
                labelText: 'Subtitle (optional)',
                hintText: 'e.g. Up to 20% off',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              initialValue: _linkCarId,
              decoration: const InputDecoration(
                labelText: 'Open listing when tapped',
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('No link'),
                ),
                ...widget.cars.map(
                  (car) => DropdownMenuItem<String?>(
                    value: car.id,
                    child: Text(
                      car.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _linkCarId = value),
            ),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _active,
              onChanged:
                  _saving ? null : (v) => setState(() => _active = v),
              title: const Text('Show on home screen'),
              subtitle: Text(
                _active
                    ? 'Visible to shoppers'
                    : 'Hidden — staged but not published',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}
