// No-op audio implementation for non-web platforms (tests, desktop).
bool _muted = false;

void init() {}
void sfx(String name) {}
void speak(String text) {}
void startBgm() {}
void stopBgm() {}
bool get muted => _muted;
void setMuted(bool value) => _muted = value;
