import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/site_settings.dart';
import '../theme/app_theme.dart';

/// Row of social-media buttons built from the admin-configured [settings].
///
/// Renders nothing when no link is configured, so the contact section stays
/// clean until the admin fills something in.
class SocialLinks extends StatelessWidget {
  const SocialLinks({super.key, required this.settings});

  final SiteSettings settings;

  static const Map<String, IconData> _icons = <String, IconData>{
    'Facebook': Icons.facebook,
    'Instagram': Icons.camera_alt_outlined,
    'TikTok': Icons.music_note_outlined,
    'X': Icons.alternate_email,
    'YouTube': Icons.play_circle_outline,
  };

  Future<void> _open(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = Uri.tryParse(url);
    if (uri == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('That link is not valid.')),
      );
      return;
    }
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Could not open the link.')),
        );
      }
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final links = settings.socialLinks;
    if (links.isEmpty) return const SizedBox.shrink();

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final link in links)
          OutlinedButton.icon(
            onPressed: () => _open(context, link.url),
            icon: Icon(
              _icons[link.label] ?? Icons.link,
              size: 18,
              color: AppColors.textPrimary,
            ),
            label: Text(
              link.label,
              style: const TextStyle(color: AppColors.textPrimary),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.brand),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
          ),
      ],
    );
  }
}
