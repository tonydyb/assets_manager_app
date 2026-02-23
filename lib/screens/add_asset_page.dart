import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_database.dart';
import '../data/database_provider.dart';
import '../i18n.dart';
import '../widgets/app_scaffold.dart';

class AddAssetPage extends StatefulWidget {
  const AddAssetPage({super.key});

  @override
  State<AddAssetPage> createState() => _AddAssetPageState();
}

class _AddAssetPageState extends State<AddAssetPage> {
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _dateController = TextEditingController();
  int? _typeId;
  String _currency = 'USD';
  List<AssetType> _types = [];
  bool _loading = false;
  String _language = 'en-US';

  @override
  void initState() {
    super.initState();
    _dateController.text = DateTime.now().toIso8601String().split('T').first;
    _loadLanguage();
    _loadTypes();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  Future<void> _loadLanguage() async {
    final settings = await DatabaseProvider.instance.getSettingsMap();
    setState(() => _language = settings['app.language'] ?? 'en-US');
  }

  Future<void> _loadTypes() async {
    final db = DatabaseProvider.instance;
    final types = await db.getAssetTypes();
    setState(() {
      _types = types;
      if (_typeId == null && types.isNotEmpty) {
        _typeId = types.first.id;
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_dateController.text) ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) {
      setState(() {
        _dateController.text = picked.toIso8601String().split('T').first;
      });
    }
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    setState(() => _loading = true);
    try {
      await DatabaseProvider.instance.addAsset(
        date: _dateController.text.trim(),
        typeId: _typeId,
        name: name,
        amount: amount,
        currency: _currency,
      );
      if (!mounted) return;
      _showMessage(t(_language, 'assetSaved'));
      Navigator.of(context).pop();
    } catch (err) {
      _showMessage(t(_language, 'assetSaveFailed', params: {'error': err.toString()}));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: t(_language, 'addAsset'),
      children: [
        TextField(
          controller: _dateController,
          readOnly: true,
          decoration: InputDecoration(labelText: t(_language, 'date')),
          onTap: _pickDate,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          value: _typeId,
          decoration: InputDecoration(labelText: t(_language, 'type')),
          items: _types
              .map(
                (type) => DropdownMenuItem(
                  value: type.id,
                  child: Text(type.name),
                ),
              )
              .toList(),
          onChanged: (value) => setState(() => _typeId = value),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _nameController,
          decoration: InputDecoration(labelText: t(_language, 'name')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amountController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: t(_language, 'amount')),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _currency,
          decoration: InputDecoration(labelText: t(_language, 'currency')),
          items: const [
            DropdownMenuItem(value: 'JPY', child: Text('JPY')),
            DropdownMenuItem(value: 'CNY', child: Text('CNY')),
            DropdownMenuItem(value: 'USD', child: Text('USD')),
          ],
          onChanged: (value) => setState(() => _currency = value ?? 'USD'),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _loading ? null : _save,
          child: _loading
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(t(_language, 'save')),
        ),
      ],
    );
  }
}
