import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Monthly instalment estimate for a listing.
///
/// Ghanaian buyers usually ask "how much a month?" before they ask the price,
/// so showing the monthly figure next to the sticker price changes the
/// conversation. The maths is a standard amortising loan:
///
///   payment = P * r / (1 - (1 + r)^-n)
///
/// where `P` is the amount financed, `r` the monthly rate and `n` the number
/// of months. A zero rate degenerates to `P / n`.
///
/// This is an estimate, not a credit offer — the widget says so, and the
/// deposit/term controls are local state so nothing is persisted.

/// Monthly instalment in minor units for [principalMinor] over [months] at
/// [annualRatePercent] per annum. Returns null when there is nothing to
/// finance or the inputs are degenerate.
///
/// Exposed at top level so the maths can be unit-tested without pumping the
/// widget.
int? monthlyInstalmentMinor({
  required int principalMinor,
  required int months,
  required double annualRatePercent,
}) {
  if (principalMinor <= 0 || months <= 0) return null;
  final r = annualRatePercent / 100 / 12;
  if (r == 0) return (principalMinor / months).round();
  final factor = 1 - _pow(1 + r, -months);
  if (factor <= 0) return null;
  return (principalMinor * r / factor).round();
}

/// `math.pow` for doubles without importing `dart:math` for one call.
double _pow(double base, int exp) {
  var result = 1.0;
  final negative = exp < 0;
  var e = exp.abs();
  while (e > 0) {
    if (e & 1 == 1) result *= base;
    base *= base;
    e >>= 1;
  }
  return negative ? 1 / result : result;
}

class FinanceCalculator extends StatefulWidget {
  const FinanceCalculator({
    super.key,
    required this.priceMinor,
    this.currency = 'GHS',
  });

  /// Price in minor units (pesewas), as stored on [Car.priceMinor].
  final int? priceMinor;

  /// Currency prefix shown before every amount.
  final String currency;

  @override
  State<FinanceCalculator> createState() => _FinanceCalculatorState();
}

class _FinanceCalculatorState extends State<FinanceCalculator> {
  /// Deposit as a fraction of the price. 20% is the common Ghanaian dealer
  /// default and keeps the monthly figure realistic.
  double _depositFraction = 0.20;

  /// Repayment term in months.
  int _months = 36;

  /// Annual interest rate, percent.
  static const double _annualRatePercent = 24;

  static const List<int> _terms = <int>[12, 24, 36, 48, 60];

  /// Slider divisions for the deposit control (0% to 70% in 5% steps).
  static const int _depositDivisions = 14;

  /// Amount financed after the deposit, in minor units.
  int get _principalMinor {
    final price = widget.priceMinor ?? 0;
    return (price * (1 - _depositFraction)).round();
  }

  /// Monthly payment in minor units, or null when there is nothing to finance.
  int? get _monthlyMinor => monthlyInstalmentMinor(
        principalMinor: _principalMinor,
        months: _months,
        annualRatePercent: _annualRatePercent,
      );

  /// Formats minor units as `GHS 4,200` (no pesewas — instalments are quoted
  /// in whole cedis).
  String _money(int minor) {
    final whole = (minor / 100).round();
    final digits = whole.toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return '${widget.currency} $buf';
  }

  @override
  Widget build(BuildContext context) {
    // Nothing to calculate for a listing with no parsed price.
    if ((widget.priceMinor ?? 0) <= 0) return const SizedBox.shrink();

    final monthly = _monthlyMinor;
    final depositMinor =
        ((widget.priceMinor ?? 0) * _depositFraction).round();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.calculate_outlined,
                  color: AppColors.brand, size: 20),
              SizedBox(width: 8),
              Text(
                'Instalment estimate',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (monthly != null) ...[
            Text(
              _money(monthly),
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: AppColors.brand,
              ),
            ),
            const Text(
              'per month',
              style: TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
            const SizedBox(height: 14),
          ],
          _label('Deposit (${(_depositFraction * 100).round()}%)'),
          Slider(
            value: _depositFraction,
            min: 0,
            max: 0.7,
            divisions: _depositDivisions,
            activeColor: AppColors.brand,
            label: '${(_depositFraction * 100).round()}%',
            onChanged: (v) => setState(() => _depositFraction = v),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _money(depositMinor),
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
              Text(
                'Financing ${_money(_principalMinor)}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _label('Term'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in _terms)
                ChoiceChip(
                  label: Text('${m}mo'),
                  selected: _months == m,
                  onSelected: (_) => setState(() => _months = m),
                  selectedColor: AppColors.brand,
                  backgroundColor: AppColors.background,
                  labelStyle: TextStyle(
                    color: _months == m
                        ? AppColors.textPrimary
                        : AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                  side: const BorderSide(color: Colors.white12),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Estimate at $_annualRatePercent% p.a. over $_months months. '
            'Not a credit offer — ask us for the current terms.',
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textFaint,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) => Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.textMuted,
        ),
      );
}
