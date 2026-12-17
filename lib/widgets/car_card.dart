import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/sample_data.dart';
import '../models/car.dart';

/// A single vehicle listing with "View Details" and WhatsApp actions.
class CarCard extends StatelessWidget {
  const CarCard({super.key, required this.car});

  final Car car;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              car.imageAsset,
              height: 140,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => Container(
                height: 140,
                color: const Color(0xFF0F172A),
                alignment: Alignment.center,
                child: const Icon(Icons.directions_car_outlined,
                    color: Colors.white38, size: 40),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            car.name,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Price: ${car.price}',
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 6),
          _ActionButton(
            label: 'View Details',
            color: const Color(0xFFF97316),
            onPressed: () => _showDetails(context),
          ),
          const SizedBox(height: 6),
          _ActionButton(
            label: 'Chat on WhatsApp',
            color: const Color(0xFF25D366),
            onPressed: () => _openWhatsApp(context),
          ),
        ],
      ),
    );
  }

  void _showDetails(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: Text(car.name, style: const TextStyle(color: Colors.white)),
        content: Text(
          'Price: ${car.price}\n\nContact ${BusinessInfo.phonePrimary} '
          'for full details.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _openWhatsApp(BuildContext context) async {
    final uri = BusinessInfo.whatsappUri(car.whatsappMessage);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) {
        messenger.showSnackBar(
          SnackBar(content: Text('Could not open WhatsApp: $uri')),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not open WhatsApp: $e')),
      );
    }
  }
}

/// Full-width button matching the original `.btn` styling.
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: Text(label, style: const TextStyle(fontSize: 15)),
      ),
    );
  }
}
// WhatsApp links are opened via url_launcher's launchUrl in _openWhatsApp.
