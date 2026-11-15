import '../entities/demo_state.dart';

abstract interface class DemoRepository {
  Future<DemoState?> load();
  Future<void> save(DemoState value);
  Future<void> clear();
}
