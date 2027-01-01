import 'package:material_ui/material_ui.dart';

import '../models/site_settings.dart';
import '../theme/app_theme.dart';

/// Admin dialog for editing the business links stored at `settings/contact`.
///
/// Returns the edited [SiteSettings] on save, or null if cancelled.
Future<SiteSettings?> showSettingsDialog(
  BuildContext context, {
  required SiteSettings initial,
}) {
  return showDialog<SiteSettings>(
    context: context,
    builder: (_) => _SettingsDialog(initial: initial),
  );
}

class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog({required this.initial});

  final SiteSettings initial;

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  late final TextEditingController _whatsapp;
  late final TextEditingController _phonePrimary;
  late final TextEditingController _phoneSecondary;
  late final TextEditingController _address;
  late final TextEditingController _facebook;
  late final TextEditingController _instagram;
  late final TextEditingController _tiktok;
  late final TextEditingController _x;
  late final TextEditingController _youtube;

  @override
  void initState() {
    super.initState();
    _whatsapp = TextEditingController(text: widget.initial.whatsappNumber);
    _phonePrimary = TextEditingController(text: widget.initial.phonePrimary);
    _phoneSecondary =
        TextEditingController(text: widget.initial.phoneSecondary);
    _address = TextEditingController(text: widget.initial.address);
    _facebook = TextEditingController(text: widget.initial.facebookUrl);
    _instagram = TextEditingController(text: widget.initial.instagramUrl);
    _tiktok = TextEditingController(text: widget.initial.tiktokUrl);
    _x = TextEditingController(text: widget.initial.xUrl);
    _youtube = TextEditingController(text: widget.initial.youtubeUrl);
  }

  @override
  void dispose() {
    _whatsapp.dispose();
    _phonePrimary.dispose();
    _phoneSecondary.dispose();
    _address.dispose();
    _facebook.dispose();
    _instagram.dispose();
    _tiktok.dispose();
    _x.dispose();
    _youtube.dispose();
    super.dispose();
  }

  /// Strips everything but digits — wa.me requires the international format
  /// with no `+`, spaces or dashes.
  String _digitsOnly(String v) => v.replaceAll(RegExp(r'[^0-9]'), '');

  void _save() {
    final number = _digitsOnly(_whatsapp.text);
    if (number.isNotEmpty && number.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('WhatsApp number looks too short.'),
        ),
      );
      return;
    }
    Navigator.pop(
      context,
      SiteSettings(
        whatsappNumber: number.isEmpty ? null : number,
        phonePrimary:
            _phonePrimary.text.trim().isEmpty ? null : _phonePrimary.text.trim(),
        phoneSecondary: _phoneSecondary.text.trim().isEmpty
            ? null
            : _phoneSecondary.text.trim(),
        address: _address.text.trim().isEmpty ? null : _address.text.trim(),
        facebookUrl: _facebook.text.trim().isEmpty ? null : _facebook.text.trim(),
        instagramUrl:
            _instagram.text.trim().isEmpty ? null : _instagram.text.trim(),
        tiktokUrl: _tiktok.text.trim().isEmpty ? null : _tiktok.text.trim(),
        xUrl: _x.text.trim().isEmpty ? null : _x.text.trim(),
        youtubeUrl: _youtube.text.trim().isEmpty ? null : _youtube.text.trim(),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String hint, {
    TextInputType keyboard = TextInputType.url,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        style: const TextStyle(color: Colors.black87),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.black38),
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text(
        'Business Links',
        style: TextStyle(color: AppColors.textPrimary),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field(
              _whatsapp,
              'WhatsApp number',
              'e.g. 233244244216',
              keyboard: TextInputType.phone,
            ),
            _field(
              _phonePrimary,
              'Primary phone',
              'e.g. 0244244216',
              keyboard: TextInputType.phone,
            ),
            _field(
              _phoneSecondary,
              'Secondary phone',
              'e.g. 0277226038',
              keyboard: TextInputType.phone,
            ),
            _field(_address, 'Shop address', 'e.g. Awoshie, Nii Bortey Junction'),
            _field(_facebook, 'Facebook URL', 'https://facebook.com/...'),
            _field(_instagram, 'Instagram URL', 'https://instagram.com/...'),
            _field(_tiktok, 'TikTok URL', 'https://tiktok.com/@...'),
            _field(_x, 'X (Twitter) URL', 'https://x.com/...'),
            _field(_youtube, 'YouTube URL', 'https://youtube.com/...'),
            const Text(
              'Leave a field blank to hide that link.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
