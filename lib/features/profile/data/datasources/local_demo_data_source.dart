import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/config/demo_config.dart';

class LocalDemoDataSource {
  static const _key = DemoConfig.localStorageKey;

  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(_key);

  Future<void> write(String value) async {
    await (await SharedPreferences.getInstance()).setString(_key, value);
  }

  Future<void> clear() async {
    await (await SharedPreferences.getInstance()).remove(_key);
  }
}
