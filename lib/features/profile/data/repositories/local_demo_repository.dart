import 'dart:convert';

import '../datasources/local_demo_data_source.dart';
import '../../domain/entities/demo_state.dart';
import '../../domain/repositories/demo_repository.dart';

class LocalDemoRepository implements DemoRepository {
  LocalDemoRepository({LocalDemoDataSource? dataSource})
    : _dataSource = dataSource ?? LocalDemoDataSource();

  final LocalDemoDataSource _dataSource;

  @override
  Future<DemoState?> load() async {
    final raw = await _dataSource.read();
    if (raw == null) return null;
    try {
      return DemoState.fromJson(
        Map<String, Object?>.from(jsonDecode(raw) as Map),
      );
    } on FormatException {
      await _dataSource.clear();
      return null;
    } on TypeError {
      await _dataSource.clear();
      return null;
    }
  }

  @override
  Future<void> save(DemoState value) async {
    await _dataSource.write(jsonEncode(value.toJson()));
  }

  @override
  Future<void> clear() async {
    await _dataSource.clear();
  }
}
