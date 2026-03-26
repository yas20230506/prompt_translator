/// デモモード用翻訳サービス
/// Google Cloud Translation API の構造に対応した設計
/// APIキー設定後はコメントアウトされたAPI呼び出しに切り替え可能
class DemoTranslationService {
  // 日本語 → 英語
  static const Map<String, String> _jaToEn = {
    'こんにちは、本日はよろしくお願いします。':
        'Hello, it\'s a pleasure to work with you today.',
    '早速ですが、先月の売上結果についてご報告いたします。':
        'Let me get straight to the point and report on last month\'s sales results.',
    '前年同月比で約二十パーセントの増加を達成しました。':
        'We achieved approximately a 20% increase compared to the same month last year.',
    '主にオンラインチャンネルの強化と、新規顧客の獲得によるものです。':
        'This was mainly due to strengthening our online channels and acquiring new customers.',
    '来期はアジア太平洋地域への展開を重点的に進める予定です。':
        'Next quarter, we plan to focus on expanding into the Asia-Pacific region.',
    'はい、現地パートナーの紹介などご協力いただけると幸いです。':
        'Yes, we would greatly appreciate any help with local partner introductions.',
    'ありがとうございます。それでは次回のミーティングの日程を調整しましょう。':
        'Thank you. Let\'s arrange the schedule for our next meeting.',
    '来週の火曜日の午前十時ですね。問題ありません。':
        'Next Tuesday at 10 AM, that works perfectly for me.',
  };

  // 英語 → 日本語
  static const Map<String, String> _enToJa = {
    'Nice to meet you too. Thank you for joining us today.':
        'こちらこそ、はじめまして。本日はご参加いただきありがとうございます。',
    'Great, we are very interested in hearing about the results.':
        'ぜひ、結果についてお聞かせください。大変興味があります。',
    'That\'s impressive! What was the main driver of that growth?':
        '素晴らしいですね！その成長の主な要因は何でしたか？',
    'I see. And what are your plans for the next quarter?':
        'なるほど。来期のご計画はどのようにお考えですか？',
    'That sounds like a solid strategy. Do you need any support from our side?':
        'しっかりとした戦略ですね。私どもからのサポートは何か必要でしょうか？',
    'Absolutely, we can definitely help with partner introductions.':
        'もちろんです。パートナーの紹介については喜んでお手伝いします。',
    'Sure. How about next Tuesday at ten in the morning?':
        'もちろんです。来週の火曜日の午前十時はいかがでしょうか？',
    'Perfect. I will send you a calendar invite right away.':
        '完璧です。すぐにカレンダーの招待状をお送りします。',
  };

  /// 翻訳を実行する（デモモード）
  /// sourceLang: 検出された言語、targetLang: 翻訳先言語
  Future<String> translate({
    required String text,
    required String sourceLang,
    required String targetLang,
  }) async {
    // APIレイテンシシミュレート（200〜400ms）
    await Future.delayed(const Duration(milliseconds: 280));

    if (sourceLang == 'ja' && targetLang == 'en') {
      return _jaToEn[text] ?? _buildFallback(text, 'en');
    } else if (sourceLang == 'en' && targetLang == 'ja') {
      return _enToJa[text] ?? _buildFallback(text, 'ja');
    }
    return _buildFallback(text, targetLang);
  }

  String _buildFallback(String text, String targetLang) {
    switch (targetLang) {
      case 'en': return '[EN] $text';
      case 'ja': return '【日本語】$text';
      case 'zh': return '【中文】$text';
      case 'ko': return '【한국어】$text';
      case 'es': return '[ES] $text';
      case 'fr': return '[FR] $text';
      case 'de': return '[DE] $text';
      case 'ru': return '[RU] $text';
      default:   return '[$targetLang] $text';
    }
  }

  // ---- 本番モード（Google Cloud Translation API） ----
  // APIキー取得後はこちらを使用：
  //
  // Future<String> translateWithApi({
  //   required String text,
  //   required String sourceLang,
  //   required String targetLang,
  //   required String apiKey,
  // }) async {
  //   final url = Uri.parse(
  //     'https://translation.googleapis.com/language/translate/v2'
  //     '?key=$apiKey',
  //   );
  //   final response = await http.post(
  //     url,
  //     headers: {'Content-Type': 'application/json'},
  //     body: jsonEncode({
  //       'q': text,
  //       'source': sourceLang,
  //       'target': targetLang,
  //       'format': 'text',
  //     }),
  //   );
  //   if (response.statusCode == 200) {
  //     final data = jsonDecode(response.body);
  //     return data['data']['translations'][0]['translatedText'] as String;
  //   }
  //   throw Exception('Translation failed: ${response.statusCode}');
  // }
}
