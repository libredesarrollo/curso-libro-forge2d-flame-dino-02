class GroundSensorState {
  int _contacts = 0;

  bool get onGround => _contacts > 0;

  void addContact() => _contacts++;

  void removeContact() {
    if (_contacts > 0) {
      _contacts--;
    }
  }

  void reset() => _contacts = 0;
}