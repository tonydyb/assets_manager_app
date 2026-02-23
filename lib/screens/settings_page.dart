import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../data/database_provider.dart';
import '../i18n.dart';
import '../widgets/app_scaffold.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _ttlController = TextEditingController();
  String _language = 'en-US';
  String _displayCurrency = 'USD';
  bool _saving = false;
  String _message = '';

  final _rateControllers = {
    'CNY->JPY': TextEditingController(),
    'USD->JPY': TextEditingController(),
    'USD->CNY': TextEditingController(),
  };

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _ttlController.dispose();
    for (final c in _rateControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final db = DatabaseProvider.instance;
    final settings = await db.getSettingsMap();
    final rates = await db.getExchangeRates();

    setState(() {
      _language = settings['app.language'] ?? 'en-US';
      _displayCurrency = settings['app.display_currency'] ?? 'USD';
      _ttlController.text = settings['fx.cache_ttl_days'] ?? '90';

      for (final entry in _rateControllers.entries) {
        entry.value.text = '';
      }
      for (final r in rates) {
        final key = '${r.baseCurrency}->${r.quoteCurrency}';
        if (_rateControllers.containsKey(key)) {
          _rateControllers[key]!.text = r.rate.toString();
        }
      }
    });
  }

  Future<void> _saveSettings() async {
    setState(() => _saving = true);
    try {
      final db = DatabaseProvider.instance;
      await db.setSetting('app.language', _language);
      await db.setSetting('app.display_currency', _displayCurrency);
      await db.setSetting('fx.cache_ttl_days', _ttlController.text.trim());
      _setMessage(t(_language, 'settingsSaved'));
    } catch (err) {
      _setMessage(t(_language, 'settingsSaveFailed', params: {'error': err.toString()}));
    } finally {
      setState(() => _saving = false);
    }
  }

  Future<void> _saveRates() async {
    setState(() => _saving = true);
    try {
      final db = DatabaseProvider.instance;
      for (final entry in _rateControllers.entries) {
        final parts = entry.key.split('->');
        final value = double.tryParse(entry.value.text.trim());
        if (parts.length != 2 || value == null || value <= 0) continue;
        await db.upsertExchangeRate(base: parts[0], quote: parts[1], rate: value);
      }
      _setMessage(t(_language, 'ratesSaved'));
    } catch (err) {
      _setMessage(t(_language, 'ratesSaveFailed', params: {'error': err.toString()}));
    } finally {
      setState(() => _saving = false);
    }
  }

  void _setMessage(String message) {
    setState(() => _message = message);
    if (message.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: t(_language, 'settings'),
      children: [
        DropdownButtonFormField<String>(
          value: _language,
          decoration: InputDecoration(labelText: t(_language, 'language')),
          items: const [
            DropdownMenuItem(value: 'en-US', child: Text('English (en-US)')),
            DropdownMenuItem(value: 'zh-CN', child: Text('简体中文 (zh-CN)')),
            DropdownMenuItem(value: 'ja-JP', child: Text('日本語 (ja-JP)')),
          ],
          onChanged: (value) => setState(() => _language = value ?? 'en-US'),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _displayCurrency,
          decoration: InputDecoration(labelText: t(_language, 'displayCurrency')),
          items: const [
            DropdownMenuItem(value: 'USD', child: Text('USD')),
            DropdownMenuItem(value: 'JPY', child: Text('JPY')),
            DropdownMenuItem(value: 'CNY', child: Text('CNY')),
          ],
          onChanged: (value) => setState(() => _displayCurrency = value ?? 'USD'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _ttlController,
          keyboardType: const TextInputType.numberWithOptions(decimal: false),
          decoration: InputDecoration(labelText: t(_language, 'fxCacheTtlDays')),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _saving ? null : _saveSettings,
          child: Text(t(_language, 'saveSettings')),
        ),
        const SizedBox(height: 20),
        Text(t(_language, 'exchangeRatesManual'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        _RateRow(label: t(_language, 'rateCnyJpy'), controller: _rateControllers['CNY->JPY']!),
        _RateRow(label: t(_language, 'rateUsdJpy'), controller: _rateControllers['USD->JPY']!),
        _RateRow(label: t(_language, 'rateUsdCny'), controller: _rateControllers['USD->CNY']!),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _saving ? null : _saveRates,
          child: Text(t(_language, 'saveRates')),
        ),
        if (_message.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(_message),
        ],
      ],
    );
  }
}

class _RateRow extends StatelessWidget {
  const _RateRow({required this.label, required this.controller});

  final String label;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
      ),
    );
  }
}
