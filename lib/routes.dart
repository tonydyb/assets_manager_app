import 'screens/add_asset_page.dart';
import 'screens/asset_types_page.dart';
import 'screens/assets_page.dart';
import 'screens/chart_page.dart';
import 'screens/dashboard_page.dart';
import 'screens/settings_page.dart';

class AppRoutes {
  static const dashboard = '/';
  static const assets = '/assets';
  static const addAsset = '/add-asset';
  static const assetTypes = '/asset-types';
  static const chart = '/chart';
  static const settings = '/settings';

  static final map = {
    dashboard: (context) => const DashboardPage(),
    assets: (context) => const AssetsPage(),
    addAsset: (context) => const AddAssetPage(),
    assetTypes: (context) => const AssetTypesPage(),
    chart: (context) => const ChartPage(),
    settings: (context) => const SettingsPage(),
  };
}
