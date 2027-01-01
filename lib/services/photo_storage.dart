import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:image/image.dart' as img;

/// Uploads vehicle photos to Firebase Storage and hands back a public URL.
///
/// Photos live under `cars/<carId>/<timestamp>-<name>` so that every listing
/// owns a folder — deleting a listing can then sweep its images with a single
/// `ref('cars/<carId>').listAll()` call instead of tracking URLs by hand.
///
/// Storage rules (see `storage.rules`) allow world reads and admin-only
/// writes, mirroring the Firestore rules for the `cars` collection.
class PhotoStorage {
  PhotoStorage({FirebaseStorage? storage})
      : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  /// Largest upload we accept, in bytes. Firebase Storage has no client-side
  /// limit by default, so a 40 MB phone photo would happily upload and then
  /// blow up the listing card. 5 MB covers a normal phone camera shot.
  static const int maxBytes = 5 * 1024 * 1024;

  /// Extensions we are willing to store. Anything else is rejected before the
  /// upload starts so we never pay for a transfer we would delete anyway.
  static const Set<String> allowedExtensions = <String>{
    'jpg',
    'jpeg',
    'png',
    'webp',
  };

  /// Throws [PhotoStorageException] with a user-facing message on any failure.
  Future<String> uploadCarPhoto({
    required String carId,
    required Uint8List bytes,
    required String fileName,
  }) async {
    final ext = _extensionOf(fileName);
    if (!allowedExtensions.contains(ext)) {
      throw PhotoStorageException(
        'Unsupported image type ".$ext". Use JPG, PNG or WebP.',
      );
    }
    if (bytes.isEmpty) {
      throw const PhotoStorageException('That file is empty.');
    }

    // Phone cameras routinely produce 8–15 MB shots, and on web `image_picker`
    // ignores its downscale options entirely — so shrink anything oversized
    // here rather than rejecting it in front of the admin.
    var payload = bytes;
    var payloadExt = ext;
    if (payload.length > maxBytes) {
      final shrunk = compressToFit(payload);
      if (shrunk == null) {
        throw PhotoStorageException(
          'Image is too large (${_mb(bytes.length)} MB) and could not be '
          'compressed. Maximum is ${_mb(maxBytes)} MB.',
        );
      }
      payload = shrunk;
      payloadExt = 'jpg';
    }

    final ref = _storage.ref().child(
          'cars/$carId/${DateTime.now().millisecondsSinceEpoch}.$payloadExt',
        );

    try {
      final task = await ref.putData(
        payload,
        SettableMetadata(
          contentType: _contentTypeFor(payloadExt),
          // Listing photos are public marketing assets; a long cache keeps
          // them off the network on repeat views.
          cacheControl: 'public, max-age=604800',
        ),
      );
      return await task.ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw PhotoStorageException(_messageFor(e));
    }
  }

  /// Uploads a carousel banner photo and returns its public URL.
  ///
  /// Banners live under `banners/<bannerId>/` so deleting a banner can sweep
  /// its image with the same `listAll()` trick listings use. Shares the
  /// extension check and size compression with [uploadCarPhoto].
  Future<String> uploadBannerPhoto({
    required String bannerId,
    required Uint8List bytes,
    required String fileName,
  }) async {
    final ext = _extensionOf(fileName);
    if (!allowedExtensions.contains(ext)) {
      throw PhotoStorageException(
        'Unsupported image type ".$ext". Use JPG, PNG or WebP.',
      );
    }
    if (bytes.isEmpty) {
      throw const PhotoStorageException('That file is empty.');
    }

    var payload = bytes;
    var payloadExt = ext;
    if (payload.length > maxBytes) {
      final shrunk = compressToFit(payload);
      if (shrunk == null) {
        throw PhotoStorageException(
          'Image is too large (${_mb(bytes.length)} MB) and could not be '
          'compressed. Maximum is ${_mb(maxBytes)} MB.',
        );
      }
      payload = shrunk;
      payloadExt = 'jpg';
    }

    final ref = _storage.ref().child(
          'banners/$bannerId/${DateTime.now().millisecondsSinceEpoch}.$payloadExt',
        );

    try {
      final task = await ref.putData(
        payload,
        SettableMetadata(
          contentType: _contentTypeFor(payloadExt),
          cacheControl: 'public, max-age=604800',
        ),
      );
      return await task.ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw PhotoStorageException(_messageFor(e));
    }
  }

  /// Removes every photo stored for [bannerId]. Best-effort, like
  /// [deleteCarPhotos] — a failure must not block deleting the banner.
  Future<int> deleteBannerPhotos(String bannerId) async {
    try {
      final listing = await _storage.ref().child('banners/$bannerId').listAll();
      for (final item in listing.items) {
        await item.delete();
      }
      return listing.items.length;
    } catch (_) {
      return 0;
    }
  }

  /// Removes every photo stored for [carId]. Called when a listing is deleted
  /// so orphaned images do not accumulate (and keep costing storage).
  ///
  /// Best-effort: a failure here must not block deleting the listing itself,
  /// so errors are swallowed and reported through the return value.
  Future<int> deleteCarPhotos(String carId) async {
    try {
      final listing = await _storage.ref().child('cars/$carId').listAll();
      for (final item in listing.items) {
        await item.delete();
      }
      return listing.items.length;
    } catch (_) {
      return 0;
    }
  }

  /// Shrinks [bytes] until it fits under [maxBytes], or returns null if the
  /// image cannot be decoded.
  ///
  /// Tries progressively smaller dimensions and JPEG qualities. A listing card
  /// renders at ~110 px tall, so 1600 px on the long edge is already generous;
  /// the loop only goes lower when the source is genuinely huge.
  static Uint8List? compressToFit(Uint8List bytes, {int? limit}) {
    final cap = limit ?? maxBytes;
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;

    // Never upscale — a small image stays as it is.
    var longest = decoded.width > decoded.height
        ? decoded.width
        : decoded.height;
    if (longest > 1600) longest = 1600;

    for (var edge = longest; edge >= 400; edge = (edge * 0.75).round()) {
      final resized = (decoded.width > edge || decoded.height > edge)
          ? img.copyResize(
              decoded,
              width: decoded.width >= decoded.height ? edge : null,
              height: decoded.height > decoded.width ? edge : null,
              interpolation: img.Interpolation.average,
            )
          : decoded;
      for (final quality in const <int>[85, 75, 65, 55]) {
        final out = img.encodeJpg(resized, quality: quality);
        if (out.length <= cap) return out;
      }
    }
    return null;
  }

  static String _extensionOf(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return '';
    return fileName.substring(dot + 1).toLowerCase();
  }

  static String _contentTypeFor(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }

  static String _mb(int bytes) =>
      (bytes / (1024 * 1024)).toStringAsFixed(1);

  static String _messageFor(FirebaseException e) {
    switch (e.code) {
      case 'unauthorized':
      case 'permission-denied':
        return 'You do not have permission to upload photos.';
      case 'canceled':
        return 'Upload cancelled.';
      case 'quota-exceeded':
        return 'Storage quota exceeded.';
      case 'retry-limit-exceeded':
        return 'Upload timed out. Check your connection and try again.';
      default:
        return e.message ?? 'Upload failed (${e.code}).';
    }
  }
}

class PhotoStorageException implements Exception {
  const PhotoStorageException(this.message);
  final String message;

  @override
  String toString() => message;
}
