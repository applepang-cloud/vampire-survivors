// 런 밖 영구 진행(모드 해금) 저장 — VS의 모드 해금 방식.
// 웹은 localStorage, 그 외(테스트/데스크톱)는 인메모리 스텁.
// (shared_preferences 플러그인은 Windows 심링크 요구로 회피)
import 'meta_stub.dart' if (dart.library.js_interop) 'meta_web.dart' as impl;

class MetaProgress {
  bool hyperUnlocked = false; // 25분 스테이지 보스 처치
  bool turboUnlocked = false; // 한 판에서 레벨 30 도달
  bool endlessUnlocked = false; // 30분 생존 클리어

  static MetaProgress load() {
    final m = MetaProgress();
    try {
      m.hyperUnlocked = impl.read('meta.hyper') == '1';
      m.turboUnlocked = impl.read('meta.turbo') == '1';
      m.endlessUnlocked = impl.read('meta.endless') == '1';
    } catch (_) {}
    return m;
  }

  void save() {
    try {
      impl.write('meta.hyper', hyperUnlocked ? '1' : '0');
      impl.write('meta.turbo', turboUnlocked ? '1' : '0');
      impl.write('meta.endless', endlessUnlocked ? '1' : '0');
    } catch (_) {}
  }
}
