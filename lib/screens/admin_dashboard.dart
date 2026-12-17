import 'package:flutter/material.dart';

import '../models/car.dart';
import '../services/car_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/car_form_dialog.dart';

/// Admin-only screen for managing vehicle listings (create / read / update /
/// delete). Access is gated by [AdminService] before this screen is pushed.
class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key, required this.repository});

  final CarRepository repository;

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  late Future<List<Car>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => setState(() => _future = widget.repository.fetchCars());

  Future<void> _create() async {
    final car = await showCarFormDialog(context);
    if (car == null) return;
    await widget.repository.addCar(car);
    if (!mounted) return;
    _reload();
    _toast('Added "${car.name}".');
  }

  Future<void> _edit(Car car) async {
    final updated = await showCarFormDialog(context, existing: car);
    if (updated == null) return;
    await widget.repository.updateCar(updated);
    if (!mounted) return;
    _reload();
    _toast('Updated "${updated.name}".');
  }

  Future<void> _delete(Car car) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete listing?'),
        content: Text('"${car.name}" will be removed permanently.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.repository.deleteCar(car.id);
    if (!mounted) return;
    _reload();
    _toast('Deleted "${car.name}".');
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Manage Listings',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        backgroundColor: AppColors.brand,
        foregroundColor: AppColors.textPrimary,
        icon: const Icon(Icons.add),
        label: const Text('Add car'),
      ),
      body: FutureBuilder<List<Car>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return _message('Could not load listings.\n${snap.error}');
          }
          final cars = snap.data ?? const <Car>[];
          if (cars.isEmpty) {
            return _message('No listings yet. Tap "Add car" to create one.');
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
            itemCount: cars.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => _row(cars[i]),
          );
        },
      ),
    );
  }

  Widget _message(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted),
          ),
        ),
      );

  Widget _row(Car car) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              car.imageAsset,
              width: 64,
              height: 48,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 64,
                height: 48,
                color: AppColors.background,
                child: const Icon(Icons.directions_car,
                    color: AppColors.textFaint),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  car.name,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  car.price,
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit, color: AppColors.textMuted),
            tooltip: 'Edit ${car.name}',
            onPressed: () => _edit(car),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            tooltip: 'Delete ${car.name}',
            onPressed: () => _delete(car),
          ),
        ],
      ),
    );
  }
}
