import 'package:flutter/material.dart';

import '../data/sample_data.dart';
import '../models/car.dart';
import '../services/auth_service.dart';
import '../services/whatsapp.dart';
import '../theme/app_theme.dart';
import '../widgets/account_button.dart';
import '../widgets/action_button.dart';
import '../widgets/banner_carousel.dart';
import '../widgets/car_card.dart';
import '../widgets/services_grid.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final AuthService _authService = AuthService();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Car> get _visibleCars =>
      sampleCars.where((c) => c.matches(_query)).toList(growable: false);

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final cars = _visibleCars;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          BusinessInfo.name,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        actions: [AccountButton(authService: _authService)],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const BannerCarousel(assets: bannerAssets),
          _searchField(),
          _sectionTitle('Featured Cars'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: cars.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'No vehicles match your search.',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    ),
                  )
                : Column(
                    children: [for (final car in cars) CarCard(car: car)],
                  ),
          ),
          _sectionTitle('Our Services'),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 15),
            child: ServicesGrid(),
          ),
          _sectionTitle('Contact'),
          _contactSection(),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _searchField() {
    return Padding(
      padding: const EdgeInsets.all(15),
      child: TextField(
        controller: _searchController,
        onChanged: (v) => setState(() => _query = v),
        textInputAction: TextInputAction.search,
        style: const TextStyle(color: Colors.black87),
        decoration: InputDecoration(
          hintText: 'Search vehicle...',
          hintStyle: const TextStyle(color: Colors.black45),
          prefixIcon: const Icon(Icons.search, color: Colors.black45),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.clear, color: Colors.black45),
                  tooltip: 'Clear search',
                  onPressed: _clearSearch,
                ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 15, 15, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _contactSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '📞 ${BusinessInfo.phonePrimary} / ${BusinessInfo.phoneSecondary}',
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '📍 ${BusinessInfo.address}',
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 12),
          ActionButton(
            label: 'Chat Business on WhatsApp',
            color: AppColors.whatsapp,
            icon: Icons.chat_bubble_outline,
            onPressed: () =>
                openWhatsApp(context, 'Hello Kwasman Links Ventures'),
          ),
        ],
      ),
    );
  }
}
