/// 言語自動検出サービス
/// デモモード：文字種パターンで判定
/// 本番モード：Google Cloud Translation API の detectLanguage エンドポイントを使用
class LanguageDetector {
  // ---- デモモード（文字種ベース判定） ----

  /// テキストから使用言語を推定する
  /// 実際のAPIでは Google Cloud Translation detectLanguage を使う
  static String detectLanguage(String text) {
    if (text.isEmpty) return 'ja';

    // 日本語文字カウント（ひらがな・カタカナ・漢字）
    int jaCount = 0;
    // アラビア文字
    int arCount = 0;
    // タイ文字
    int thCount = 0;
    // ハングル
    int koCount = 0;
    // CJK統合漢字（中国語も含む）
    int cjkCount = 0;
    // ラテン文字系
    int latinCount = 0;
    // キリル文字
    int cyrilCount = 0;

    for (final rune in text.runes) {
      if (rune >= 0x3040 && rune <= 0x309F) {
        jaCount++; // ひらがな
      } else if (rune >= 0x30A0 && rune <= 0x30FF) {
        jaCount++; // カタカナ
      } else if (rune >= 0x4E00 && rune <= 0x9FFF) {
        cjkCount++; // CJK統合漢字
      } else if (rune >= 0xAC00 && rune <= 0xD7AF) {
        koCount++; // ハングル
      } else if (rune >= 0x0600 && rune <= 0x06FF) {
        arCount++; // アラビア文字
      } else if (rune >= 0x0E00 && rune <= 0x0E7F) {
        thCount++; // タイ文字
      } else if (rune >= 0x0400 && rune <= 0x04FF) {
        cyrilCount++; // キリル文字
      } else if ((rune >= 0x0041 && rune <= 0x005A) ||
          (rune >= 0x0061 && rune <= 0x007A) ||
          (rune >= 0x00C0 && rune <= 0x024F)) {
        latinCount++; // ラテン文字（基本+拡張）
      }
    }

    final total = text.runes.length;
    if (total == 0) return 'ja';

    // 判定ロジック
    if (jaCount > 0) return 'ja'; // ひらがな/カタカナがあれば日本語確定
    if (koCount / total > 0.2) return 'ko';
    if (arCount / total > 0.2) return 'ar';
    if (thCount / total > 0.2) return 'th';
    if (cyrilCount / total > 0.2) return 'ru';
    if (cjkCount / total > 0.3) return 'zh'; // 漢字のみなら中国語と推定
    if (latinCount / total > 0.3) return 'en'; // ラテン文字ならデフォルト英語

    return 'ja'; // fallback
  }

  // ---- 本番モード（Google Cloud Translation API） ----
  // APIキー取得後に以下を実装：
  //
  // static Future<String> detectLanguageWithApi(
  //   String text, {
  //   required String apiKey,
  // }) async {
  //   final url = Uri.parse(
  //     'https://translation.googleapis.com/language/translate/v2/detect'
  //     '?key=$apiKey',
  //   );
  //   final response = await http.post(
  //     url,
  //     headers: {'Content-Type': 'application/json'},
  //     body: jsonEncode({'q': text}),
  //   );
  //   if (response.statusCode == 200) {
  //     final data = jsonDecode(response.body);
  //     return data['data']['detections'][0][0]['language'] as String;
  //   }
  //   return 'ja';
  // }
}
