import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/language_model.dart';
import '../models/transcript_entry.dart';
import '../models/save_settings.dart';
import '../services/demo_speech_service.dart';
import '../services/web_speech_service.dart';
import '../services/translation_service.dart';
import '../services/language_detector.dart';
import '../services/file_save_service.dart';
import '../services/secure_key_service.dart';

enum AppState { idle, listening }

/// アプリの動作モード
enum AppMode {
  demo,    // APIキーなし・デモデータ
  live,    // Web Speech API + Google Translation API
}

// 外部からの参照用（save_dialog.dart と共用）
class SavedItem {
  final String filename;
  final bool success;
  final String? error;
  const SavedItem({
    required this.filename,
    required this.success,
    this.error,
  });
}

class TranslatorProvider extends ChangeNotifier {
  // ── サービス ──────────────────────────────────────────────────
  final DemoSpeechService _demoSpeech = DemoSpeechService();
  final WebSpeechService  _webSpeech  = WebSpeechService();
  final TranslationService _translation = TranslationService();
  final FileSaveService    _fileSave   = FileSaveService();
  final SecureKeyService   _secureKey  = SecureKeyService();

  // ── 状態 ─────────────────────────────────────────────────────
  AppState _appState  = AppState.idle;
  AppMode  _appMode   = AppMode.demo;
  List<TranscriptEntry> _entries = [];
  StreamSubscription<SpeechResult>? _speechSub;

  // ── 言語設定 ─────────────────────────────────────────────────
  LanguageOption _langA = LanguageOption.supportedLanguages[0]; // 日本語
  LanguageOption _langB = LanguageOption.supportedLanguages[1]; // 英語

  // ── 保存設定 ─────────────────────────────────────────────────
  SaveSettings _saveSettings = SaveSettings.defaultSettings;

  // ── セッション管理 ────────────────────────────────────────────
  String _sessionId = FileSaveService.generateSessionId();
  int    _sessionDurationSeconds = 0;
  Timer? _durationTimer;

  // ── partial 処理 ──────────────────────────────────────────────
  TranscriptEntry? _partialEntry;
  bool   _isTranslating   = false;
  String _lastDetectedLang = '';

  // ── エラー通知 ────────────────────────────────────────────────
  String? _speechError;
  String? _translationError;

  // ── ゲッター ─────────────────────────────────────────────────
  AppState get appState   => _appState;
  AppMode  get appMode    => _appMode;
  bool     get isLiveMode => _appMode == AppMode.live;
  bool     get isDemo     => _appMode == AppMode.demo;

  List<TranscriptEntry> get entries      => _entries;
  TranscriptEntry?      get partialEntry => _partialEntry;
  LanguageOption        get langA        => _langA;
  LanguageOption        get langB        => _langB;
  SaveSettings          get saveSettings => _saveSettings;
  bool                  get isListening  => _appState == AppState.listening;
  String                get lastDetectedLang => _lastDetectedLang;
  String                get sessionId    => _sessionId;
  int                   get sessionDurationSeconds => _sessionDurationSeconds;
  bool                  get hasContent   => _entries.isNotEmpty;
  String?               get speechError  => _speechError;
  String?               get translationError => _translationError;

  /// Web Speech API がブラウザでサポートされているか
  bool get webSpeechSupported => WebSpeechService.isSupported;

  TranslatorProvider() {
    _loadSettings();
  }

  // ── 設定読み込み・保存 ────────────────────────────────────────

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _saveSettings = SaveSettings(
        saveAudio:          prefs.getBool('saveAudio')          ?? true,
        saveOriginalText:   prefs.getBool('saveOriginalText')   ?? true,
        saveTranslatedText: prefs.getBool('saveTranslatedText') ?? true,
      );
      final langACode = prefs.getString('langA') ?? 'ja';
      final langBCode = prefs.getString('langB') ?? 'en';
      _langA = LanguageOption.fromCode(langACode);
      _langB = LanguageOption.fromCode(langBCode);

      // APIキーの有無でモードを決定
      await _detectAndSetMode();
      notifyListeners();
    } catch (e) {
      debugPrint('Settings load error: $e');
    }
  }

  Future<void> _persistSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('saveAudio',          _saveSettings.saveAudio);
      await prefs.setBool('saveOriginalText',   _saveSettings.saveOriginalText);
      await prefs.setBool('saveTranslatedText', _saveSettings.saveTranslatedText);
      await prefs.setString('langA', _langA.code);
      await prefs.setString('langB', _langB.code);
    } catch (e) {
      debugPrint('Settings persist error: $e');
    }
  }

  // ── モード制御 ────────────────────────────────────────────────

  /// APIキーの有無 + ブラウザ対応を確認してモードを設定
  Future<void> _detectAndSetMode() async {
    final hasKey = await _secureKey.hasApiKey();
    final hasSpeech = WebSpeechService.isSupported;

    if (hasKey && hasSpeech) {
      _appMode = AppMode.live;
    } else {
      _appMode = AppMode.demo;
    }
  }

  /// APIキー設定後に呼び出してモードを更新する
  Future<void> refreshMode() async {
    await _detectAndSetMode();
    notifyListeners();
  }

  // ── 設定変更 ──────────────────────────────────────────────────

  void updateSaveSettings(SaveSettings s) {
    _saveSettings = s;
    _persistSettings();
    notifyListeners();
  }

  void setLangA(LanguageOption lang) {
    if (lang.code == _langB.code) { _langB = _langA; }
    _langA = lang;
    _persistSettings();
    notifyListeners();
  }

  void setLangB(LanguageOption lang) {
    if (lang.code == _langA.code) { _langA = _langB; }
    _langB = lang;
    _persistSettings();
    notifyListeners();
  }

  void swapLanguages() {
    final tmp = _langA;
    _langA = _langB;
    _langB = tmp;
    _persistSettings();
    notifyListeners();
  }

  void clearErrors() {
    _speechError = null;
    _translationError = null;
    notifyListeners();
  }

  // ── セッション開始・停止 ──────────────────────────────────────

  Future<void> startListening() async {
    if (_appState == AppState.listening) return;

    // モードを再チェック（APIキーが新たに設定された場合に対応）
    await _detectAndSetMode();

    _appState = AppState.listening;
    _sessionId = FileSaveService.generateSessionId();
    _sessionDurationSeconds = 0;
    _speechError = null;
    _translationError = null;

    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _sessionDurationSeconds++;
      notifyListeners();
    });

    if (_appMode == AppMode.live) {
      _startLiveSpeech();
    } else {
      _startDemoSpeech();
    }

    notifyListeners();
  }

  void _startDemoSpeech() {
    _speechSub = _demoSpeech.stream.listen(_onSpeechResult);
    _demoSpeech.start();
  }

  void _startLiveSpeech() {
    // Chrome/Edge の認識言語は langA を優先（日本語が多い場合 ja-JP）
    final langHint = _toSpeechLang(_langA.code);
    _speechSub = _webSpeech.stream.listen(_onSpeechResult);
    _webSpeech.start(langHint: langHint);
  }

  /// アプリ内コード → SpeechRecognition 言語タグ
  String _toSpeechLang(String code) {
    const map = {
      'ja': 'ja-JP',
      'en': 'en-US',
      'zh': 'zh-CN',
      'ko': 'ko-KR',
      'es': 'es-ES',
      'fr': 'fr-FR',
      'de': 'de-DE',
      'pt': 'pt-BR',
      'it': 'it-IT',
      'ru': 'ru-RU',
      'ar': 'ar-SA',
      'th': 'th-TH',
      'vi': 'vi-VN',
      'id': 'id-ID',
    };
    return map[code] ?? 'ja-JP';
  }

  /// 停止のみ。保存は行わない
  void stopListening() {
    if (_appState != AppState.listening) return;
    _appState = AppState.idle;
    _durationTimer?.cancel();
    _speechSub?.cancel();

    if (_appMode == AppMode.live) {
      _webSpeech.stop();
    } else {
      _demoSpeech.stop();
    }

    _partialEntry = null;
    notifyListeners();
  }

  void toggleListening() {
    if (_appState == AppState.listening) {
      stopListening();
    } else {
      startListening();
    }
  }

  void clearHistory() {
    _entries = [];
    _partialEntry = null;
    notifyListeners();
  }

  // ── 手動保存 ─────────────────────────────────────────────────

  Future<List<SavedItem>> executeSave(SaveSettings settings) async {
    final results = <SavedItem>[];

    if (settings.saveAudio) {
      final r = await _fileSave.saveAudio(
        sessionId: _sessionId,
        durationSeconds: _sessionDurationSeconds,
      );
      results.add(SavedItem(
        filename: r.filename,
        success:  r.success,
        error:    r.error,
      ));
    }

    if (settings.saveOriginalText) {
      final r = await _fileSave.saveOriginalText(
        entries:   _entries,
        sessionId: _sessionId,
      );
      results.add(SavedItem(
        filename: r.filename,
        success:  r.success,
        error:    r.error,
      ));
    }

    if (settings.saveTranslatedText) {
      final r = await _fileSave.saveTranslatedText(
        entries:   _entries,
        sessionId: _sessionId,
      );
      results.add(SavedItem(
        filename: r.filename,
        success:  r.success,
        error:    r.error,
      ));
    }

    return results;
  }

  // ── 音声認識イベント処理 ──────────────────────────────────────

  void _onSpeechResult(SpeechResult result) {
    // エラー処理
    if (result.hasError) {
      _speechError = _userFriendlySpeechError(result.error!);
      notifyListeners();
      return;
    }
    if (result.text.isEmpty) return;

    if (result.isFinal) {
      _handleFinalResult(result);
    } else {
      _handlePartialResult(result);
    }
  }

  void _handlePartialResult(SpeechResult result) {
    final detected = result.detectedLang.isNotEmpty
        ? result.detectedLang
        : LanguageDetector.detectLanguage(result.text);
    final target = _resolveTargetLang(detected);
    final id = _partialEntry?.id ?? _generateId();

    _partialEntry = TranscriptEntry(
      id:             id,
      originalText:   result.text,
      translatedText: _partialEntry?.translatedText ?? '…',
      detectedLang:   detected,
      translatedLang: target,
      timestamp:      DateTime.now(),
      isPartial:      true,
    );
    _lastDetectedLang = detected;
    notifyListeners();
  }

  Future<void> _handleFinalResult(SpeechResult result) async {
    final detected = result.detectedLang.isNotEmpty
        ? result.detectedLang
        : LanguageDetector.detectLanguage(result.text);
    final target = _resolveTargetLang(detected);
    final id = _partialEntry?.id ?? _generateId();

    _partialEntry = TranscriptEntry(
      id:             id,
      originalText:   result.text,
      translatedText: '翻訳中…',
      detectedLang:   detected,
      translatedLang: target,
      timestamp:      DateTime.now(),
      isPartial:      false,
    );
    _lastDetectedLang = detected;
    notifyListeners();

    if (!_isTranslating) {
      _isTranslating = true;
      try {
        // APIキーを安全に取得して翻訳
        TranslationResult? translationResult;

        if (_appMode == AppMode.live) {
          translationResult = await _secureKey.useApiKey((key) async {
            return _translation.translate(
              text:       result.text,
              sourceLang: detected,
              targetLang: target,
              apiKey:     key,
            );
          });
        }

        // LIVEモードで失敗した場合 or DEMOモード
        translationResult ??= await _translation.translate(
          text:       result.text,
          sourceLang: detected,
          targetLang: target,
          apiKey:     null,
        );

        if (translationResult.hasError) {
          _translationError = translationResult.error;
          notifyListeners();
        }

        final translatedText = translationResult.success
            ? translationResult.translatedText
            : '[翻訳エラー] ${result.text}';

        final finalEntry = TranscriptEntry(
          id:             id,
          originalText:   result.text,
          translatedText: translatedText,
          detectedLang:   detected,
          translatedLang: target,
          timestamp:      DateTime.now(),
          isPartial:      false,
        );
        _entries.add(finalEntry);
        _partialEntry = null;
        notifyListeners();
      } catch (e) {
        debugPrint('Translation error: $e');
      } finally {
        _isTranslating = false;
      }
    }
  }

  String _resolveTargetLang(String detected) {
    if (detected == _langA.code) return _langB.code;
    if (detected == _langB.code) return _langA.code;
    return _langA.code;
  }

  String _generateId() =>
      '${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(9999)}';

  String _userFriendlySpeechError(String error) {
    if (error.contains('not-allowed') || error.contains('permission')) {
      return 'マイクの使用が許可されていません。ブラウザの設定を確認してください。';
    }
    if (error.contains('network')) {
      return '音声認識にはインターネット接続が必要です。';
    }
    if (error.contains('aborted')) return '';
    return '音声認識エラー: $error';
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _speechSub?.cancel();
    _demoSpeech.dispose();
    _webSpeech.dispose();
    super.dispose();
  }
}
