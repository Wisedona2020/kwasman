import 'package:flutter/material.dart';

import '../data/sample_data.dart';
import '../models/car.dart';
import '../services/whatsapp.dart';
import '../theme/app_theme.dart';
import 'action_button.dart';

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
        color: AppColors.surface,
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
                color: AppColors.background,
                alignment: Alignment.center,
                child: const Icon(
                  Icons.directions_car_outlined,
                  color: AppColors.textFaint,
                  size: 40,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            car.name,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Price: ${car.price}',
            style: const TextStyle(color: AppColors.textMuted),
          ),
          const SizedBox(height: 6),
          ActionButton(
            label: 'View Details',
            color: AppColors.brand,
            icon: Icons.info_outline,
            onPressed: () => _showDetails(context),
          ),
          const SizedBox(height: 6),
          ActionButton(
            label: 'Chat on WhatsApp',
            color: AppColors.whatsapp,
            icon: Icons.chat_bubble_outline,
            onPressed: () => openWhatsApp(context, car.whatsappMessage),
          ),
        ],
      ),
    );
  }

  void _showDetails(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          car.name,
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow('Price', car.price),
            if (car.year != null) _detailRow('Year', '${car.year}'),
            _detailRow('Condition', car.condition),
            if (car.mileage != null) _detailRow('Mileage', car.mileage!),
            const SizedBox(height: 12),
            Text(
              'Contact ${BusinessInfo.phonePrimary} for full details.',
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ],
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

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
