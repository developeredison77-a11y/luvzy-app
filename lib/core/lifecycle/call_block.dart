/// Whether the app forbids calls right now (the developer options gate is
/// up). Written by the gate's bloc, read by the calls module, so neither
/// imports the other.
class CallBlock {
  bool _blocked = false;

  bool get blocked => _blocked;

  void set(bool blocked) => _blocked = blocked;
}
