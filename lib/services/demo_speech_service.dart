import 'dart:async';
import 'dart:math';

/// デモモード用の音声認識シミュレーションサービス
/// 日本語と英語の話者が交互に発言するリアルな会話をシミュレートします
class DemoSpeechService {
  StreamController<SpeechResult>? _controller;
  Timer? _timer;
  Timer? _partialTimer;
  int _scriptIndex = 0;
  int _charIndex = 0;
  bool _isRunning = false;

  // デモ用会話スクリプト（日本語・英語が自然に混在）
  // langCode: 実際にその人が話している言語
  static const List<_DemoLine> _conversationScript = [
    _DemoLine(lang: 'ja', text: 'こんにちは、本日はよろしくお願いします。'),
    _DemoLine(lang: 'en', text: 'Nice to meet you too. Thank you for joining us today.'),
    _DemoLine(lang: 'ja', text: '早速ですが、先月の売上結果についてご報告いたします。'),
    _DemoLine(lang: 'en', text: 'Great, we are very interested in hearing about the results.'),
    _DemoLine(lang: 'ja', text: '前年同月比で約二十パーセントの増加を達成しました。'),
    _DemoLine(lang: 'en', text: 'That\'s impressive! What was the main driver of that growth?'),
    _DemoLine(lang: 'ja', text: '主にオンラインチャンネルの強化と、新規顧客の獲得によるものです。'),
    _DemoLine(lang: 'en', text: 'I see. And what are your plans for the next quarter?'),
    _DemoLine(lang: 'ja', text: '来期はアジア太平洋地域への展開を重点的に進める予定です。'),
    _DemoLine(lang: 'en', text: 'That sounds like a solid strategy. Do you need any support from our side?'),
    _DemoLine(lang: 'ja', text: 'はい、現地パートナーの紹介などご協力いただけると幸いです。'),
    _DemoLine(lang: 'en', text: 'Absolutely, we can definitely help with partner introductions.'),
    _DemoLine(lang: 'ja', text: 'ありがとうございます。それでは次回のミーティングの日程を調整しましょう。'),
    _DemoLine(lang: 'en', text: 'Sure. How about next Tuesday at ten in the morning?'),
    _DemoLine(lang: 'ja', text: '来週の火曜日の午前十時ですね。問題ありません。'),
    _DemoLine(lang: 'en', text: 'Perfect. I will send you a calendar invite right away.'),
  ];

  Stream<SpeechResult> get stream {
    _controller = StreamController<SpeechResult>.broadcast();
    return _controller!.stream;
  }

  void start() {
    if (_isRunning) return;
    _isRunning = true;
    _scriptIndex = 0;
    _charIndex = 0;
    _scheduleNextLine();
  }

  void stop() {
    _isRunning = false;
    _timer?.cancel();
    _partialTimer?.cancel();
  }

  void reset() {
    stop();
    _scriptIndex = 0;
    _charIndex = 0;
  }

  void dispose() {
    stop();
    _controller?.close();
  }

  void _scheduleNextLine() {
    if (!_isRunning) return;
    if (_scriptIndex >= _conversationScript.length) {
      // 会話ループ
      _scriptIndex = 0;
    }

    final line = _conversationScript[_scriptIndex];
    _charIndex = 0;
    _emitPartials(line);
  }

  void _emitPartials(_DemoLine line) {
    if (!_isRunning) return;
    final random = Random();
    // 日本語は1文字ずつゆっくり、英語は少し速く
    final charDelay = line.lang == 'ja'
        ? 75 + random.nextInt(50)
        : 45 + random.nextInt(35);

    void sendNextChar() {
      if (!_isRunning) return;
      if (_charIndex < line.text.length) {
        _charIndex++;
        final partial = line.text.substring(0, _charIndex);
        _controller?.add(SpeechResult(
          text: partial,
          detectedLang: line.lang,
          isFinal: false,
        ));
        _partialTimer =
            Timer(Duration(milliseconds: charDelay), sendNextChar);
      } else {
        // 文章完了 → final送信
        _controller?.add(SpeechResult(
          text: line.text,
          detectedLang: line.lang,
          isFinal: true,
        ));
        _scriptIndex++;

        // 話者交代の間（1.8〜3.5秒）
        final pauseMs = 1800 + random.nextInt(1700);
        _timer =
            Timer(Duration(milliseconds: pauseMs), _scheduleNextLine);
      }
    }

    sendNextChar();
  }
}

class SpeechResult {
  final String text;
  final String detectedLang; // 検出された言語コード
  final bool isFinal;
  final String? error;       // エラーメッセージ（エラー時のみ）

  const SpeechResult({
    required this.text,
    required this.detectedLang,
    required this.isFinal,
    this.error,
  });

  bool get hasError => error != null && error!.isNotEmpty;
}

class _DemoLine {
  final String lang;
  final String text;
  const _DemoLine({required this.lang, required this.text});
}
