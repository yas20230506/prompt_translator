class TranscriptEntry {
  final String id;
  final String originalText;
  final String translatedText;
  final String detectedLang;   // 自動検出された元言語
  final String translatedLang; // 翻訳先言語
  final DateTime timestamp;
  final bool isPartial;

  TranscriptEntry({
    required this.id,
    required this.originalText,
    required this.translatedText,
    required this.detectedLang,
    required this.translatedLang,
    required this.timestamp,
    this.isPartial = false,
  });

  TranscriptEntry copyWith({
    String? originalText,
    String? translatedText,
    String? detectedLang,
    String? translatedLang,
    bool? isPartial,
  }) {
    return TranscriptEntry(
      id: id,
      originalText: originalText ?? this.originalText,
      translatedText: translatedText ?? this.translatedText,
      detectedLang: detectedLang ?? this.detectedLang,
      translatedLang: translatedLang ?? this.translatedLang,
      timestamp: timestamp,
      isPartial: isPartial ?? this.isPartial,
    );
  }
}
