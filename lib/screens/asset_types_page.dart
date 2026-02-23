import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../data/database_provider.dart';
import '../i18n.dart';
import '../widgets/app_scaffold.dart';

class AssetTypesPage extends StatefulWidget {
  const AssetTypesPage({super.key});

  @override
  State<AssetTypesPage> createState() => _AssetTypesPageState();
}

class _AssetTypesPageState extends State<AssetTypesPage> {
  final _controller = TextEditingController();
  List<AssetType> _types = [];
  bool _loading = false;
  String _language = 'en-US';

  @override
  void initState() {
    super.initState();
    _loadLanguage();
    _loadTypes();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadTypes() async {
    final db = DatabaseProvider.instance;
    final types = await db.getAssetTypes();
    setState(() => _types = types);
  }

  Future<void> _loadLanguage() async {
    final settings = await DatabaseProvider.instance.getSettingsMap();
    setState(() => _language = settings['app.language'] ?? 'en-US');
  }

  Future<void> _addType() async {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    setState(() => _loading = true);
    try {
      await DatabaseProvider.instance.addAssetType(name);
      _controller.clear();
      await _loadTypes();
    } catch (err) {
      _showMessage(err.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _deleteType(AssetType type) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t(_language, 'deleteTypeTitle')),
        content: Text(t(_language, 'deleteTypeBody', params: {'name': type.name})),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(t(_language, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(t(_language, 'delete')),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await DatabaseProvider.instance.deleteAssetType(type.id);
      await _loadTypes();
    } catch (err) {
      _showMessage(err.toString());
    }
  }

  Future<void> _editType(AssetType type) async {
    final controller = TextEditingController(text: type.name);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t(_language, 'editTypeTitle')),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(labelText: t(_language, 'typeName')),
          autofocus: true,
          textInputAction: TextInputAction.done,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(t(_language, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(t(_language, 'save')),
          ),
        ],
      ),
    );
    if (saved != true) return;

    final name = controller.text.trim();
    if (name.isEmpty) return;
    try {
      await DatabaseProvider.instance.updateAssetType(type.id, name);
      await _loadTypes();
    } catch (err) {
      _showMessage(err.toString());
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
      title: t(_language, 'assetTypes'),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                decoration: InputDecoration(labelText: t(_language, 'newTypeName')),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: _loading ? null : _addType,
              child: Text(t(_language, 'add')),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_types.isEmpty)
          Text(t(_language, 'typesEmpty'))
        else
          Column(
            children: _types
                .map(
                  (type) => Card(
                    child: ListTile(
                      title: Text(type.name),
                      trailing: Wrap(
                        spacing: 8,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => _editType(type),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () => _deleteType(type),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }
}
