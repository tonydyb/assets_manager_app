import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_database.dart';
import '../data/database_provider.dart';
import '../i18n.dart';
import '../widgets/app_scaffold.dart';

class AssetsPage extends StatefulWidget {
  const AssetsPage({super.key});

  @override
  State<AssetsPage> createState() => _AssetsPageState();
}

class _AssetsPageState extends State<AssetsPage> {
  List<AssetWithType> _items = [];
  List<AssetType> _types = [];
  String _language = 'en-US';
  int _page = 1;
  static const _pageSize = 10;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = DatabaseProvider.instance;
    final settings = await db.getSettingsMap();
    final items = await db.getAssetsWithType();
    final types = await db.getAssetTypes();
    setState(() {
      _language = settings['app.language'] ?? 'en-US';
      _items = items;
      _types = types;
      if (_page > _totalPages) _page = _totalPages;
    });
  }

  int get _totalPages => (_items.length / _pageSize).ceil().clamp(1, 9999);

  List<AssetWithType> get _pagedItems {
    final start = (_page - 1) * _pageSize;
    final end = start + _pageSize;
    return _items.sublist(start, end > _items.length ? _items.length : end);
  }

  Future<void> _deleteAssetRow(AssetWithType row) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t(_language, 'delete')),
        content: Text('${t(_language, 'name')}: ${row.asset.name ?? ''}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(t(_language, 'cancel'))),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(t(_language, 'delete'))),
        ],
      ),
    );
    if (confirm != true) return;

    await DatabaseProvider.instance.deleteAsset(row.asset.id);
    await _load();
  }

  Future<void> _editAsset(AssetWithType row) async {
    final dateController = TextEditingController(text: row.asset.date);
    final nameController = TextEditingController(text: row.asset.name ?? '');
    final amountValue = row.asset.amount ?? 0;
    final amountController = TextEditingController(
      text: amountValue == amountValue.roundToDouble()
          ? amountValue.toInt().toString()
          : amountValue.toString(),
    );
    String currency = row.asset.currency ?? 'USD';
    int? typeId = row.asset.typeId;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t(_language, 'edit')),
        content: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                controller: dateController,
                readOnly: true,
                decoration: InputDecoration(labelText: t(_language, 'date')),
                onTap: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.tryParse(dateController.text) ?? now,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(now.year + 10),
                  );
                  if (picked != null) {
                    dateController.text = picked.toIso8601String().split('T').first;
                  }
                },
              ),
              DropdownButtonFormField<int>(
                value: typeId,
                decoration: InputDecoration(labelText: t(_language, 'type')),
                items: _types
                    .map((t) => DropdownMenuItem(value: t.id, child: Text(t.name)))
                    .toList(),
                onChanged: (value) => typeId = value,
              ),
              TextField(
                controller: nameController,
                autofocus: true,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(labelText: t(_language, 'name')),
              ),
              TextField(
                controller: amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(labelText: t(_language, 'amount')),
              ),
              DropdownButtonFormField<String>(
                value: currency,
                decoration: InputDecoration(labelText: t(_language, 'currency')),
                items: const [
                  DropdownMenuItem(value: 'JPY', child: Text('JPY')),
                  DropdownMenuItem(value: 'CNY', child: Text('CNY')),
                  DropdownMenuItem(value: 'USD', child: Text('USD')),
                ],
                onChanged: (value) => currency = value ?? 'USD',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(t(_language, 'cancel'))),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(t(_language, 'save'))),
        ],
      ),
    );

    if (saved == true) {
      final amount = double.tryParse(amountController.text.trim()) ?? 0;
      await DatabaseProvider.instance.updateAsset(
        id: row.asset.id,
        date: dateController.text.trim(),
        typeId: typeId,
        name: nameController.text.trim(),
        amount: amount,
        currency: currency,
      );
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: t(_language, 'assets'),
      children: [
        if (_items.isEmpty)
          Text(t(_language, 'assetsEmpty'))
        else
          Column(
            children: _pagedItems
                .map(
                  (row) => Card(
                    child: ListTile(
                      title: Text(row.asset.name ?? ''),
                      subtitle: Text('${row.asset.date} • ${row.type?.name ?? ''}'),
                      trailing: Text('${formatAmount(_language, row.asset.amount ?? 0)} ${row.asset.currency ?? ''}'),
                      onTap: () => _editAsset(row),
                      leading: IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () => _deleteAssetRow(row),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: _page <= 1
                  ? null
                  : () => setState(() => _page = (_page - 1).clamp(1, _totalPages)),
              child: Text(t(_language, 'prev')),
            ),
            Text('${t(_language, 'page')} $_page / $_totalPages'),
            TextButton(
              onPressed: _page >= _totalPages
                  ? null
                  : () => setState(() => _page = (_page + 1).clamp(1, _totalPages)),
              child: Text(t(_language, 'next')),
            ),
          ],
        ),
      ],
    );
  }
}
