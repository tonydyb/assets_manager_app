import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../data/database_provider.dart';
import '../i18n.dart';
import '../routes.dart';
import '../widgets/app_scaffold.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: t(Localizations.localeOf(context).toLanguageTag(), 'dashboard'),
      children: [
        StreamBuilder<Map<String, String>>(
          stream: DatabaseProvider.instance.watchSettingsMap(),
          builder: (context, settingsSnapshot) {
            final settings = settingsSnapshot.data ?? {};
            final language = settings['app.language'] ?? 'en-US';
            final displayCurrency = settings['app.display_currency'] ?? 'USD';

            return StreamBuilder<List<AssetWithType>>(
              stream: DatabaseProvider.instance.watchAssetsWithType(),
              builder: (context, snapshot) {
                final allItems = snapshot.data ?? [];
                DateTime? latestDate;
                for (final row in allItems) {
                  final parsed = DateTime.tryParse(row.asset.date);
                  if (parsed == null) continue;
                  if (latestDate == null || parsed.isAfter(latestDate!)) {
                    latestDate = parsed;
                  }
                }
                final items = latestDate == null
                    ? <AssetWithType>[]
                    : allItems.where((row) {
                        final parsed = DateTime.tryParse(row.asset.date);
                        if (parsed == null) return false;
                        return parsed.year == latestDate!.year &&
                            parsed.month == latestDate!.month &&
                            parsed.day == latestDate!.day;
                      }).toList();

                return StreamBuilder<List<ExchangeRate>>(
                  stream: DatabaseProvider.instance.watchExchangeRates(),
                  builder: (context, rateSnapshot) {
                    final rates = rateSnapshot.data ?? [];
                    double total = 0;
                    for (final row in items) {
                      total += _convertToDisplayCurrency(
                        amount: row.asset.amount ?? 0,
                        currency: row.asset.currency,
                        displayCurrency: displayCurrency,
                        rates: rates,
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t(language, 'totalAsset'), style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text('${formatAmount(language, total.round())} $displayCurrency'),
                        const SizedBox(height: 16),
                        Text(t(language, 'latestAssets'), style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 8),
                        ...items.map(
                          (row) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(row.asset.name ?? ''),
                            subtitle: Text('${row.asset.date} • ${row.type?.name ?? ''}'),
                            trailing: Text('${formatAmount(language, row.asset.amount ?? 0)} ${row.asset.currency ?? ''}'),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(t(language, 'navigation'), style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            _NavButton(label: t(language, 'assets'), route: AppRoutes.assets),
                            _NavButton(label: t(language, 'addAsset'), route: AppRoutes.addAsset),
                            _NavButton(label: t(language, 'chart'), route: AppRoutes.chart),
                            _NavButton(label: t(language, 'assetTypes'), route: AppRoutes.assetTypes),
                            _NavButton(label: t(language, 'settings'), route: AppRoutes.settings),
                          ],
                        ),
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
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.label, required this.route});

  final String label;
  final String route;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: () => Navigator.of(context).pushNamed(route),
      child: Text(label),
    );
  }
}
