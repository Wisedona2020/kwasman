/// Editable business links, managed from the admin dashboard and stored in
/// Firestore at `settings/contact`.
///
/// Every field is optional: a null/empty value means "not configured", and the
/// UI hides that link rather than rendering a dead button.
class SiteSettings {
  const SiteSettings({
    this.whatsappNumber,
    this.phonePrimary,
    this.phoneSecondary,
    this.address,
    this.facebookUrl,
    this.instagramUrl,
    this.tiktokUrl,
    this.xUrl,
    this.youtubeUrl,
  });

  /// International format, digits only (e.g. `233244244216`).
  final String? whatsappNumber;

  /// Display phone numbers, e.g. `0244244216`.
  final String? phonePrimary;
  final String? phoneSecondary;

  /// Shop address shown in the contact section and used for the map link.
  final String? address;

  final String? facebookUrl;
  final String? instagramUrl;
  final String? tiktokUrl;
  final String? xUrl;
  final String? youtubeUrl;

  static const SiteSettings empty = SiteSettings();

  factory SiteSettings.fromMap(Map<String, dynamic> map) => SiteSettings(
        whatsappNumber: _str(map['whatsappNumber']),
        phonePrimary: _str(map['phonePrimary']),
        phoneSecondary: _str(map['phoneSecondary']),
        address: _str(map['address']),
        facebookUrl: _str(map['facebookUrl']),
        instagramUrl: _str(map['instagramUrl']),
        tiktokUrl: _str(map['tiktokUrl']),
        xUrl: _str(map['xUrl']),
        youtubeUrl: _str(map['youtubeUrl']),
      );

  Map<String, dynamic> toMap() => <String, dynamic>{
        'whatsappNumber': whatsappNumber,
        'phonePrimary': phonePrimary,
        'phoneSecondary': phoneSecondary,
        'address': address,
        'facebookUrl': facebookUrl,
        'instagramUrl': instagramUrl,
        'tiktokUrl': tiktokUrl,
        'xUrl': xUrl,
        'youtubeUrl': youtubeUrl,
      };

  SiteSettings copyWith({
    String? whatsappNumber,
    String? phonePrimary,
    String? phoneSecondary,
    String? address,
    String? facebookUrl,
    String? instagramUrl,
    String? tiktokUrl,
    String? xUrl,
    String? youtubeUrl,
  }) =>
      SiteSettings(
        whatsappNumber: whatsappNumber ?? this.whatsappNumber,
        phonePrimary: phonePrimary ?? this.phonePrimary,
        phoneSecondary: phoneSecondary ?? this.phoneSecondary,
        address: address ?? this.address,
        facebookUrl: facebookUrl ?? this.facebookUrl,
        instagramUrl: instagramUrl ?? this.instagramUrl,
        tiktokUrl: tiktokUrl ?? this.tiktokUrl,
        xUrl: xUrl ?? this.xUrl,
        youtubeUrl: youtubeUrl ?? this.youtubeUrl,
      );

  /// Social links that are actually configured, in display order.
  List<({String label, String url})> get socialLinks => <({
        String label,
        String url
      })>[
        if (_has(facebookUrl)) (label: 'Facebook', url: facebookUrl!.trim()),
        if (_has(instagramUrl)) (label: 'Instagram', url: instagramUrl!.trim()),
        if (_has(tiktokUrl)) (label: 'TikTok', url: tiktokUrl!.trim()),
        if (_has(xUrl)) (label: 'X', url: xUrl!.trim()),
        if (_has(youtubeUrl)) (label: 'YouTube', url: youtubeUrl!.trim()),
      ];

  static bool _has(String? v) => v != null && v.trim().isNotEmpty;

  static String? _str(Object? v) {
    if (v is! String) return null;
    final t = v.trim();
    return t.isEmpty ? null : t;
  }
}
