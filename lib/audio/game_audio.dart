// Platform-agnostic audio entry point. Real synthesis runs on web; on the VM
// (tests / desktop) the stub no-ops so nothing breaks.
import 'audio_stub.dart' if (dart.library.js_interop) 'audio_web.dart' as impl;

class GameAudio {
  /// Must be called from a user gesture (e.g. the start button) so the browser
  /// allows audio playback.
  static void init() => impl.init();

  static void sfx(String name) => impl.sfx(name);

  static void startBgm() => impl.startBgm();
  static void stopBgm() => impl.stopBgm();

  static bool get muted => impl.muted;
  static set muted(bool value) => impl.setMuted(value);
}
