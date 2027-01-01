/// A slide shown in the home-screen hero carousel.
///
/// Banners are admin-authored: the admin uploads a photo, optionally gives it
/// a title and a link to a listing, and orders it among the other slides.
/// When no banners exist the carousel falls back to deriving slides from
/// listings, so an unconfigured shop still has a working hero.
class Banner {
  const Banner({
    required this.id,
    required this.imageUrl,
    this.title = '',
    this.subtitle = '',
    this.linkCarId,
    this.order = 0,
    this.active = true,
    this.createdAt,
  });

  final String id;

  /// Public Storage URL of the slide photo.
  final String imageUrl;

  /// Optional headline drawn over the photo. Empty means no overlay text.
  final String title;

  /// Optional second line under [title].
  final String subtitle;

  /// When set, tapping the slide opens this listing. Null means the slide is
  /// not tappable (a pure promotional image).
  final String? linkCarId;

  /// Sort key, ascending. Lower numbers appear first.
  final int order;

  /// Inactive banners stay in Firestore but are hidden from shoppers, so the
  /// admin can stage a slide without publishing it.
  final bool active;

  /// When this banner was first written, in milliseconds since the epoch.
  final int? createdAt;

  factory Banner.fromMap(String id, Map<String, dynamic> map) => Banner(
        id: id,
        imageUrl: (map['imageUrl'] as String?)?.trim() ?? '',
        title: (map['title'] as String?)?.trim() ?? '',
        subtitle: (map['subtitle'] as String?)?.trim() ?? '',
        linkCarId: (map['linkCarId'] as String?)?.trim().isEmpty ?? true
            ? null
            : (map['linkCarId'] as String).trim(),
        order: (map['order'] as num?)?.toInt() ?? 0,
        // Older documents predate this field; absent means published.
        active: map['active'] != false,
        createdAt: (map['createdAt'] as num?)?.toInt(),
      );

  Map<String, dynamic> toMap() => <String, dynamic>{
        'imageUrl': imageUrl,
        'title': title,
        'subtitle': subtitle,
        'linkCarId': linkCarId,
        'order': order,
        'active': active,
        'createdAt': createdAt,
      };

  Banner copyWith({
    String? id,
    String? imageUrl,
    String? title,
    String? subtitle,
    String? linkCarId,
    bool clearLink = false,
    int? order,
    bool? active,
    int? createdAt,
  }) =>
      Banner(
        id: id ?? this.id,
        imageUrl: imageUrl ?? this.imageUrl,
        title: title ?? this.title,
        subtitle: subtitle ?? this.subtitle,
        linkCarId: clearLink ? null : (linkCarId ?? this.linkCarId),
        order: order ?? this.order,
        active: active ?? this.active,
        createdAt: createdAt ?? this.createdAt,
      );
}
