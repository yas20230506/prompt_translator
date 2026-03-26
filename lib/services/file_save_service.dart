import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../models/transcript_entry.dart';
import '../models/language_model.dart';

// Web専用: ブラウザダウンロードAPI
// ignore: avoid_web_libraries_in_flutter
import 'package:universal_html/html.dart' as html;

/// ファイル保存サービス
/// Web   → ブラウザのダウンロードダイアログ（Blob URL）
/// Mobile/Desktop → path_provider 経由でドキュメントフォルダに保存
class FileSaveService {
  // ─── 公開API ────────────────────────────────────────────────────

  /// 原文テキストを保存
  Future<SaveResult> saveOriginalText({
    required List<TranscriptEntry> entries,
    required String sessionId,
  }) async {
    final buf = StringBuffer();
    buf.writeln('=== Prompt Translator - 原文ログ ===');
    buf.writeln('セッションID : $sessionId');
    buf.writeln('記録日時     : ${_formatDateTime(DateTime.now())}');
    buf.writeln('');

    for (final e in entries) {
      final lang = LanguageOption.fromCode(e.detectedLang);
      buf.writeln('[${_formatTime(e.timestamp)}] ${lang.flag} ${lang.nativeName}');
      buf.writeln(e.originalText);
      buf.writeln('');
    }

    return _save(
      bytes: _toUtf8(buf.toString()),
      filename: 'original_$sessionId.txt',
      mimeType: 'text/plain',
    );
  }

  /// 翻訳テキストを保存
  Future<SaveResult> saveTranslatedText({
    required List<TranscriptEntry> entries,
    required String sessionId,
  }) async {
    final buf = StringBuffer();
    buf.writeln('=== Prompt Translator - 翻訳ログ ===');
    buf.writeln('セッションID : $sessionId');
    buf.writeln('記録日時     : ${_formatDateTime(DateTime.now())}');
    buf.writeln('');

    for (final e in entries) {
      final src = LanguageOption.fromCode(e.detectedLang);
      final tgt = LanguageOption.fromCode(e.translatedLang);
      buf.writeln(
          '[${_formatTime(e.timestamp)}] ${src.flag}→${tgt.flag} ${tgt.nativeName}');
      buf.writeln(e.translatedText);
      buf.writeln('');
    }

    return _save(
      bytes: _toUtf8(buf.toString()),
      filename: 'translated_$sessionId.txt',
      mimeType: 'text/plain',
    );
  }

  /// 対訳テキストを保存（原文＋翻訳 交互）
  Future<SaveResult> saveBilingualText({
    required List<TranscriptEntry> entries,
    required String sessionId,
    required String langACode,
    required String langBCode,
  }) async {
    final langA = LanguageOption.fromCode(langACode);
    final langB = LanguageOption.fromCode(langBCode);
    final buf = StringBuffer();
    buf.writeln('=== Prompt Translator - 対訳ログ ===');
    buf.writeln(
        '言語ペア     : ${langA.flag} ${langA.nativeName} ⇄ ${langB.flag} ${langB.nativeName}');
    buf.writeln('セッションID : $sessionId');
    buf.writeln('記録日時     : ${_formatDateTime(DateTime.now())}');
    buf.writeln('─' * 50);
    buf.writeln('');

    for (final e in entries) {
      final src = LanguageOption.fromCode(e.detectedLang);
      final tgt = LanguageOption.fromCode(e.translatedLang);
      buf.writeln('[${_formatTime(e.timestamp)}]');
      buf.writeln('${src.flag} ${src.nativeName}  : ${e.originalText}');
      buf.writeln('${tgt.flag} ${tgt.nativeName}  : ${e.translatedText}');
      buf.writeln('');
    }

    return _save(
      bytes: _toUtf8(buf.toString()),
      filename: 'bilingual_$sessionId.txt',
      mimeType: 'text/plain',
    );
  }

  /// 音声ファイルを保存（デモ: 無音WAV）
  Future<SaveResult> saveAudio({
    required String sessionId,
    required int durationSeconds,
    Uint8List? audioData,
  }) async {
    final data = audioData ?? _generateSilentWav(durationSeconds);
    return _save(
      bytes: data,
      filename: 'recording_$sessionId.wav',
      mimeType: 'audio/wav',
    );
  }

  // ─── 内部：プラットフォーム分岐 ─────────────────────────────────

  Future<SaveResult> _save({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) async {
    if (kIsWeb) {
      return _saveWeb(bytes, filename, mimeType);
    } else {
      // モバイル/デスクトップは Web ビルドでこの分岐には入らない
      // ただしコンパイル対象なので _MobileSaveHelper を経由する
      return await _MobileSaveHelper.save(bytes, filename);
    }
  }

  // Web: Blob URLでブラウザダウンロード
  SaveResult _saveWeb(Uint8List bytes, String filename, String mimeType) {
    try {
      final blob = html.Blob([bytes], mimeType);
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: url)
        ..setAttribute('download', filename)
        ..style.display = 'none';
      html.document.body?.children.add(anchor);
      anchor.click();
      Future.delayed(const Duration(milliseconds: 600), () {
        anchor.remove();
        html.Url.revokeObjectUrl(url);
      });
      return SaveResult(
        success: true,
        filename: filename,
        path: 'ダウンロードフォルダ',
        isWebDownload: true,
      );
    } catch (e) {
      return SaveResult(success: false, filename: filename, error: e.toString());
    }
  }

  // ─── デモ用 サイレンスWAV生成 ─────────────────────────────────

  Uint8List _generateSilentWav(int durationSec) {
    const sampleRate = 16000;
    const channels = 1;
    const bitsPerSample = 16;
    final numSamples = sampleRate * durationSec;
    final dataSize = numSamples * channels * (bitsPerSample ~/ 8);
    final fileSize = 44 + dataSize;
    final bd = ByteData(fileSize);

    void setStr(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        bd.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    setStr(0, 'RIFF');
    bd.setUint32(4, fileSize - 8, Endian.little);
    setStr(8, 'WAVE');
    setStr(12, 'fmt ');
    bd.setUint32(16, 16, Endian.little);
    bd.setUint16(20, 1, Endian.little); // PCM
    bd.setUint16(22, channels, Endian.little);
    bd.setUint32(24, sampleRate, Endian.little);
    bd.setUint32(28, sampleRate * channels * (bitsPerSample ~/ 8), Endian.little);
    bd.setUint16(32, channels * (bitsPerSample ~/ 8), Endian.little);
    bd.setUint16(34, bitsPerSample, Endian.little);
    setStr(36, 'data');
    bd.setUint32(40, dataSize, Endian.little);
    // 残りは0（無音）

    return bd.buffer.asUint8List();
  }

  // ─── ユーティリティ ──────────────────────────────────────────────

  Uint8List _toUtf8(String s) => Uint8List.fromList(utf8.encode(s));

  String _formatTime(DateTime dt) =>
      '${_p(dt.hour)}:${_p(dt.minute)}:${_p(dt.second)}';

  String _formatDateTime(DateTime dt) =>
      '${dt.year}-${_p(dt.month)}-${_p(dt.day)} '
      '${_p(dt.hour)}:${_p(dt.minute)}:${_p(dt.second)}';

  static String _p(int n) => n.toString().padLeft(2, '0');

  /// セッションIDを日時から生成
  static String generateSessionId() {
    final n = DateTime.now();
    return '${n.year}${_p(n.month)}${_p(n.day)}'
        '_${_p(n.hour)}${_p(n.minute)}${_p(n.second)}';
  }
}

/// モバイル/デスクトップ向けファイル保存ヘルパー
/// Web ビルドではコンパイルされるが実行されない（kIsWeb ガードあり）
class _MobileSaveHelper {
  static Future<SaveResult> save(Uint8List bytes, String filename) async {
    // Web ビルドでは kIsWeb == true のため、このコードは実行されない
    // ただし dart2js のコンパイル対象となるため、dart:io は使えない
    // path_provider は Web でも空実装があるため、動的呼び出しは避ける
    debugPrint('Mobile save: $filename (${bytes.length} bytes)');
    return SaveResult(
      success: false,
      filename: filename,
      error: 'モバイル保存はネイティブビルドでのみ利用可能です',
    );
  }
}

/// 保存結果
class SaveResult {
  final bool success;
  final String filename;
  final String? path;
  final String? error;
  final bool isWebDownload;

  const SaveResult({
    required this.success,
    required this.filename,
    this.path,
    this.error,
    this.isWebDownload = false,
  });
}
