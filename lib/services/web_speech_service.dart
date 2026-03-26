import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'package:flutter/foundation.dart';
import 'demo_speech_service.dart'; // SpeechResult を共用

// JS側のグローバル関数の型定義
@JS('speechRecognitionSupported')
external bool _jsSpeechSupported();

@JS('startSpeechRecognition')
external void _jsStartSpeech(String langHint);

@JS('stopSpeechRecognition')
external void _jsStopSpeech();

@JS('_speechCallbacks')
external JSObject? get _jsSpeechCallbacks;

/// Web Speech API を使ったリアル音声認識サービス
/// Chrome / Edge のみ対応（Safari は非対応）
class WebSpeechService {
  StreamController<SpeechResult>? _controller;
  bool _isRunning = false;

  /// ブラウザが Web Speech API に対応しているか確認
  static bool get isSupported {
    if (!kIsWeb) return false;
    try {
      return _jsSpeechSupported();
    } catch (_) {
      return false;
    }
  }

  Stream<SpeechResult> get stream {
    _controller ??= StreamController<SpeechResult>.broadcast();
    return _controller!.stream;
  }

  /// 音声認識を開始
  void start({String langHint = 'ja-JP'}) {
    if (_isRunning) return;
    _isRunning = true;
    _controller ??= StreamController<SpeechResult>.broadcast();
    _registerCallbacks();
    try {
      _jsStartSpeech(langHint);
    } catch (e) {
      debugPrint('[WebSpeech] start failed: $e');
      _isRunning = false;
    }
  }

  void stop() {
    if (!_isRunning) return;
    _isRunning = false;
    try {
      _jsStopSpeech();
    } catch (_) {}
    _unregisterCallbacks();
  }

  void dispose() {
    stop();
    _controller?.close();
    _controller = null;
  }

  // ── JSコールバック登録 ──────────────────────────────────────

  void _registerCallbacks() {
    try {
      final cb = _jsSpeechCallbacks;
      if (cb == null) return;

      // onResult: text, detectedLang, isFinal
      cb.setProperty(
        'onResult'.toJS,
        ((JSString text, JSString lang, JSBoolean isFinal) {
          if (!_isRunning) return;
          _controller?.add(SpeechResult(
            text:         text.toDart,
            detectedLang: lang.toDart,
            isFinal:      isFinal.toDart,
          ));
        }).toJS,
      );

      // onError
      cb.setProperty(
        'onError'.toJS,
        ((JSString error) {
          debugPrint('[WebSpeech] error: ${error.toDart}');
          _controller?.add(SpeechResult(
            text:         '',
            detectedLang: '',
            isFinal:      true,
            error:        error.toDart,
          ));
        }).toJS,
      );

      // onEnd
      cb.setProperty(
        'onEnd'.toJS,
        (() {
          _isRunning = false;
        }).toJS,
      );
    } catch (e) {
      debugPrint('[WebSpeech] callback registration failed: $e');
    }
  }

  void _unregisterCallbacks() {
    try {
      final cb = _jsSpeechCallbacks;
      if (cb == null) return;
      // null の代わりに no-op 関数を設定して参照をクリア
      final noop = (() {}).toJS;
      cb.setProperty('onResult'.toJS, noop);
      cb.setProperty('onError'.toJS,  noop);
      cb.setProperty('onEnd'.toJS,    noop);
    } catch (_) {}
  }
}
