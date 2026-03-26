import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'demo_translation_service.dart';

/// 翻訳サービス
/// APIキーあり → Google Cloud Translation API を使用
/// APIキーなし → DemoTranslationService にフォールバック
class TranslationService {
  final DemoTranslationService _demo = DemoTranslationService();

  /// テキストを翻訳する
  /// [apiKey] が null/空の場合はデモモードで動作
  Future<TranslationResult> translate({
    required String text,
    required String sourceLang,
    required String targetLang,
    String? apiKey,
  }) async {
    if (text.trim().isEmpty) {
      return TranslationResult(translatedText: '', isDemo: true);
    }

    // APIキーがあれば本番モード
    if (apiKey != null && apiKey.isNotEmpty) {
      return _translateWithGoogle(
        text: text,
        sourceLang: sourceLang,
        targetLang: targetLang,
        apiKey: apiKey,
      );
    }

    // デモモード
    final result = await _demo.translate(
      text: text,
      sourceLang: sourceLang,
      targetLang: targetLang,
    );
    return TranslationResult(translatedText: result, isDemo: true);
  }

  /// Google Cloud Translation API v2 を使った翻訳
  Future<TranslationResult> _translateWithGoogle({
    required String text,
    required String sourceLang,
    required String targetLang,
    required String apiKey,
  }) async {
    // BCP-47言語コードに変換
    final src = _toBcp47(sourceLang);
    final tgt = _toBcp47(targetLang);

    final uri = Uri.parse(
      'https://translation.googleapis.com/language/translate/v2'
      '?key=$apiKey',
    );

    try {
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json; charset=utf-8'},
            body: jsonEncode({
              'q': text,
              'source': src,
              'target': tgt,
              'format': 'text',
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final translations =
            data['data']['translations'] as List<dynamic>;
        final translated =
            translations[0]['translatedText'] as String;
        // HTMLエンティティのデコード（&amp; → & など）
        return TranslationResult(
          translatedText: _decodeHtmlEntities(translated),
          isDemo: false,
        );
      } else {
        // エラーレスポンスのパース
        final errBody = jsonDecode(response.body) as Map<String, dynamic>;
        final errMsg = (errBody['error'] as Map?)?['message'] as String? ??
            'HTTP ${response.statusCode}';
        debugPrint('[Translation] API error: $errMsg');
        return TranslationResult(
          translatedText: '',
          isDemo: false,
          error: _userFriendlyError(response.statusCode, errMsg),
        );
      }
    } on http.ClientException catch (e) {
      debugPrint('[Translation] network error: $e');
      return TranslationResult(
        translatedText: '',
        isDemo: false,
        error: 'ネットワークエラー。接続を確認してください。',
      );
    } catch (e) {
      debugPrint('[Translation] unexpected error: $e');
      return TranslationResult(
        translatedText: '',
        isDemo: false,
        error: '翻訳エラーが発生しました。',
      );
    }
  }

  // ── ユーティリティ ────────────────────────────────────────────

  /// アプリ内言語コード → BCP-47
  String _toBcp47(String code) {
    const map = {
      'ja': 'ja',
      'en': 'en',
      'zh': 'zh-CN',
      'ko': 'ko',
      'es': 'es',
      'fr': 'fr',
      'de': 'de',
      'pt': 'pt',
      'it': 'it',
      'ru': 'ru',
      'ar': 'ar',
      'th': 'th',
      'vi': 'vi',
      'id': 'id',
    };
    return map[code] ?? code;
  }

  /// HTMLエンティティデコード
  String _decodeHtmlEntities(String text) {
    return text
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&nbsp;', ' ');
  }

  /// ユーザー向けエラーメッセージ
  String _userFriendlyError(int statusCode, String detail) {
    switch (statusCode) {
      case 400:
        return 'APIキーまたはリクエストが無効です。';
      case 403:
        return 'APIキーが無効か、Translation APIが有効化されていません。\nGoogle Cloud Consoleで確認してください。';
      case 429:
        return '翻訳リクエストが多すぎます。しばらく待ってください。';
      case 500:
      case 503:
        return 'Googleサーバーエラーです。しばらく待ってください。';
      default:
        return '翻訳エラー ($statusCode): $detail';
    }
  }
}

/// 翻訳結果
class TranslationResult {
  final String translatedText;
  final bool isDemo;
  final String? error;

  const TranslationResult({
    required this.translatedText,
    required this.isDemo,
    this.error,
  });

  bool get hasError => error != null;
  bool get success => !hasError && translatedText.isNotEmpty;
}
