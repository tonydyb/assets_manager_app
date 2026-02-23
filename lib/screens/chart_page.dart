import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../data/database_provider.dart';
import '../i18n.dart';
import '../widgets/app_scaffold.dart';

class ChartPage extends StatelessWidget {
  const ChartPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: t(Localizations.localeOf(context).toLanguageTag(), 'chart'),
      children: [
        StreamBuilder<Map<String, String>>(
          stream: DatabaseProvider.instance.watchSettingsMap(),
          builder: (context, settingsSnapshot) {
            final settings = settingsSnapshot.data ?? {};
            final language = settings['app.language'] ?? 'en-US';
            final displayCurrency = settings['app.display_currency'] ?? 'USD';

            return StreamBuilder<List<Asset>>(
              stream: DatabaseProvider.instance.watchAssets(),
              builder: (context, snapshot) {
                final allItems = snapshot.data ?? [];
                final byDate = <String, List<Asset>>{};
                for (final row in allItems) {
                  final date = row.date;
                  if (date.isEmpty) continue;
                  byDate.putIfAbsent(date, () => []).add(row);
                }

                return StreamBuilder<List<ExchangeRate>>(
                  stream: DatabaseProvider.instance.watchExchangeRates(),
                  builder: (context, rateSnapshot) {
                    final rates = rateSnapshot.data ?? [];
                    final chartItems = byDate.entries.map((entry) {
                      final total = entry.value.fold<double>(
                        0,
                        (sum, row) =>
                            sum +
                            _convertToDisplayCurrency(
                              amount: row.amount ?? 0,
                              currency: row.currency,
                              displayCurrency: displayCurrency,
                              rates: rates,
                            ),
                      );
                      return _ChartItem(label: entry.key, value: total);
                    }).toList()
                      ..sort((a, b) => a.label.compareTo(b.label));

                    if (chartItems.isEmpty) {
                      return Text(t(language, 'chartEmpty'));
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _BarChart(items: chartItems, language: language, currency: displayCurrency),
                      ],
                    );
                  },
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _ChartItem {
  const _ChartItem({required this.label, required this.value});

  final String label;
  final double value;
}

class _BarChart extends StatelessWidget {
  const _BarChart({
    required this.items,
    required this.language,
    required this.currency,
  });

  final List<_ChartItem> items;
  final String language;
  final String currency;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 200,
      width: double.infinity,
      child: CustomPaint(
        painter: _BarChartPainter(
          items: items,
          color: Theme.of(context).colorScheme.primary,
          textColor: Theme.of(context).colorScheme.onSurface,
          language: language,
          currency: currency,
        ),
      ),
    );
  }
}

class _BarChartPainter extends CustomPainter {
  _BarChartPainter({
    required this.items,
    required this.color,
    required this.textColor,
    required this.language,
    required this.currency,
  });

  final List<_ChartItem> items;
  final Color color;
  final Color textColor;
  final String language;
  final String currency;

  @override
  void paint(Canvas canvas, Size size) {
    if (items.isEmpty) return;
    final maxValue = items.map((e) => e.value).fold<double>(0, (a, b) => a > b ? a : b);
    final barWidth = size.width / (items.length * 1.8);
    final gap = barWidth * 0.8;
    final baseLine = size.height - 28;
    final paint = Paint()..color = color;
    final labelStyle = TextStyle(color: textColor, fontSize: 10);

    for (var i = 0; i < items.length; i++) {
      final value = items[i].value;
      final height = maxValue == 0 ? 0.0 : (value / maxValue) * (baseLine - 12);
      final x = i * (barWidth + gap);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, baseLine - height, barWidth, height),
        const Radius.circular(4),
      );
      canvas.drawRRect(rect, paint);

      final valueText = '${formatAmount(language, value.round())} $currency';
      final valueSpan = TextSpan(text: valueText, style: labelStyle);
      final valuePainter = TextPainter(
        text: valueSpan,
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: barWidth + gap);
      valuePainter.paint(
        canvas,
        Offset(x - (valuePainter.width - barWidth) / 2, baseLine - height - 14),
      );

      final dateSpan = TextSpan(text: items[i].label, style: labelStyle);
      final datePainter = TextPainter(
        text: dateSpan,
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: barWidth + gap);
      datePainter.paint(
        canvas,
        Offset(x - (datePainter.width - barWidth) / 2, baseLine + 4),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) {
    return oldDelegate.items != items || oldDelegate.color != color;
  }
}

double _convertToDisplayCurrency({
  required double amount,
  required String? currency,
  required String displayCurrency,
  required List<ExchangeRate> rates,
}) {
  final from = (currency ?? displayCurrency).toUpperCase();
  final to = displayCurrency.toUpperCase();
  if (from == to) return amount;

  final direct = rates.firstWhere(
    (r) => r.baseCurrency.toUpperCase() == from && r.quoteCurrency.toUpperCase() == to,
    orElse: () => ExchangeRate(
      id: -1,
      baseCurrency: '',
      quoteCurrency: '',
      rate: 0,
      source: '',
      updatedAt: '',
    ),
  );
  if (direct.id != -1 && direct.rate > 0) {
    return amount * direct.rate;
  }

  final inverse = rates.firstWhere(
    (r) => r.baseCurrency.toUpperCase() == to && r.quoteCurrency.toUpperCase() == from,
    orElse: () => ExchangeRate(
      id: -1,
      baseCurrency: '',
      quoteCurrency: '',
      rate: 0,
      source: '',
      updatedAt: '',
    ),
  );
  if (inverse.id != -1 && inverse.rate > 0) {
    return amount / inverse.rate;
  }
  return 0;
}
