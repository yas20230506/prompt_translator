/// 保存設定モデル
class SaveSettings {
  /// 音声録音を保存するか
  final bool saveAudio;

  /// テキスト（原文）を保存するか
  final bool saveOriginalText;

  /// テキスト（翻訳文）を保存するか
  final bool saveTranslatedText;

  const SaveSettings({
    this.saveAudio = true,
    this.saveOriginalText = true,
    this.saveTranslatedText = true,
  });

  /// 何も保存しない設定
  static const SaveSettings none = SaveSettings(
    saveAudio: false,
    saveOriginalText: false,
    saveTranslatedText: false,
  );

  /// デフォルト（全て保存）
  static const SaveSettings defaultSettings = SaveSettings(
    saveAudio: true,
    saveOriginalText: true,
    saveTranslatedText: true,
  );

  /// 何かひとつでも保存するか
  bool get hasAnySave => saveAudio || saveOriginalText || saveTranslatedText;

  SaveSettings copyWith({
    bool? saveAudio,
    bool? saveOriginalText,
    bool? saveTranslatedText,
  }) {
    return SaveSettings(
      saveAudio: saveAudio ?? this.saveAudio,
      saveOriginalText: saveOriginalText ?? this.saveOriginalText,
      saveTranslatedText: saveTranslatedText ?? this.saveTranslatedText,
    );
  }

  Map<String, dynamic> toJson() => {
        'saveAudio': saveAudio,
        'saveOriginalText': saveOriginalText,
        'saveTranslatedText': saveTranslatedText,
      };

  factory SaveSettings.fromJson(Map<String, dynamic> json) => SaveSettings(
        saveAudio: json['saveAudio'] as bool? ?? true,
        saveOriginalText: json['saveOriginalText'] as bool? ?? true,
        saveTranslatedText: json['saveTranslatedText'] as bool? ?? true,
      );
}
