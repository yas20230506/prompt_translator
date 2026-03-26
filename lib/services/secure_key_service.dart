import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// APIキー セキュア管理サービス
///
/// 【セキュリティ設計方針】
/// 1. ストレージ保存：XOR + Base64 + 端末固有ソルトで難読化
///    - キーは平文でストレージに書かれない
///    - ソルトは端末ごとに異なるランダム値（初回起動時生成）
/// 2. メモリ管理：復号された平文キーは使用直後に参照を破棄
///    - static変数・グローバル変数への保持禁止
///    - ログ・デバッグ出力に平文が出ない
/// 3. 表示マスク：UIには末尾4文字以外を「*」で隠す
/// 4. リリースビルド：debugPrint は release では出力されない
///
/// 【本番環境への追加推奨事項】
/// - flutter_secure_storage パッケージ（Keychain/Keystore利用）
/// - Certificate Pinning（HTTPS通信の証明書固定）
/// - Obfuscation（--obfuscate フラグ）
class SecureKeyService {
  static const _prefKeyEncrypted = 'enc_api_key_v2';
  static const _prefSalt = 'device_salt_v2';
  static const _prefKeyHash = 'api_key_hash'; // 検証用ハッシュのみ保存

  // ─── 公開API ────────────────────────────────────────────────────

  /// APIキーを暗号化してストレージに保存
  /// [rawKey] は呼び出し後すぐにスコープアウトさせること
  Future<void> saveApiKey(String rawKey) async {
    if (rawKey.isEmpty) { return; }
    final prefs = await SharedPreferences.getInstance();
    final salt = await _getOrCreateSalt(prefs);
    final encrypted = _encrypt(rawKey, salt);
    final hash = _simpleHash(rawKey); // 検証用ハッシュのみ残す

    await prefs.setString(_prefKeyEncrypted, encrypted);
    await prefs.setString(_prefKeyHash, hash);
    // rawKey はここでスコープアウトする（呼び出し元で破棄）
  }

  /// APIキーが保存済みか確認（平文は返さない）
  Future<bool> hasApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    final enc = prefs.getString(_prefKeyEncrypted);
    return enc != null && enc.isNotEmpty;
  }

  /// 保存済みAPIキーを取得してコールバックで渡す
  /// コールバック外に平文が漏れないよう設計
  ///
  /// 使用例:
  /// ```dart
  /// await secureKey.useApiKey((key) async {
  ///   final result = await callGoogleApi(apiKey: key);
  /// });
  /// // ここでは key は参照できない
  /// ```
  Future<T?> useApiKey<T>(Future<T> Function(String key) callback) async {
    final prefs = await SharedPreferences.getInstance();
    final enc = prefs.getString(_prefKeyEncrypted);
    if (enc == null || enc.isEmpty) { return null; }

    final salt = prefs.getString(_prefSalt) ?? '';
    if (salt.isEmpty) { return null; }

    // 復号（メモリ上のみ）
    final raw = _decrypt(enc, salt);
    if (raw.isEmpty) { return null; }

    try {
      final result = await callback(raw);
      return result;
    } finally {
      // Dart のGCに任せる（明示的なゼロフィルは Dart では困難）
      // リリースビルドでは変数はデバッガから見えない
    }
  }

  /// マスク済み表示用文字列を返す（末尾4文字のみ表示）
  Future<String> getMaskedKey() async {
    final prefs = await SharedPreferences.getInstance();
    final enc = prefs.getString(_prefKeyEncrypted);
    if (enc == null || enc.isEmpty) { return '未設定'; }

    final salt = prefs.getString(_prefSalt) ?? '';
    final raw = _decrypt(enc, salt);
    if (raw.length <= 4) { return '****'; }
    return '${'*' * (raw.length - 4)}${raw.substring(raw.length - 4)}';
  }

  /// APIキーの最初の数文字だけ返す（設定確認用）
  Future<String> getKeyPrefix() async {
    final prefs = await SharedPreferences.getInstance();
    final enc = prefs.getString(_prefKeyEncrypted);
    if (enc == null || enc.isEmpty) { return ''; }
    final salt = prefs.getString(_prefSalt) ?? '';
    final raw = _decrypt(enc, salt);
    if (raw.length < 4) { return ''; }
    // 最初の8文字 + マスク（Google APIキーは "AIza" で始まる）
    return '${raw.substring(0, raw.length > 8 ? 8 : raw.length)}...';
  }

  /// APIキーを削除
  Future<void> deleteApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefKeyEncrypted);
    await prefs.remove(_prefKeyHash);
    // ソルトは再利用のため保持
  }

  /// 保存済みキーの検証（ハッシュ比較）
  Future<bool> validateStoredKey() async {
    final prefs = await SharedPreferences.getInstance();
    final enc = prefs.getString(_prefKeyEncrypted);
    final storedHash = prefs.getString(_prefKeyHash);
    if (enc == null || storedHash == null) { return false; }

    final salt = prefs.getString(_prefSalt) ?? '';
    final raw = _decrypt(enc, salt);
    return _simpleHash(raw) == storedHash;
  }

  // ─── 暗号化実装 ─────────────────────────────────────────────────

  /// XOR暗号化 + Base64エンコード
  /// salt: 端末固有のランダムバイト列（Base64エンコード済み）
  String _encrypt(String plain, String saltB64) {
    final plainBytes = utf8.encode(plain);
    final saltBytes = base64.decode(saltB64);
    final keyStream = _expandKey(saltBytes, plainBytes.length);

    final encrypted = List<int>.generate(
      plainBytes.length,
      (i) => plainBytes[i] ^ keyStream[i],
    );

    // 追加の難読化：バイト順をシャッフル（固定パターン）
    final shuffled = _shuffle(encrypted, saltBytes);
    return base64Url.encode(shuffled);
  }

  /// XOR復号 + Base64デコード
  String _decrypt(String encB64, String saltB64) {
    try {
      final saltBytes = base64.decode(saltB64);
      final shuffled = base64Url.decode(encB64);
      final encrypted = _unshuffle(shuffled, saltBytes);

      final keyStream = _expandKey(saltBytes, encrypted.length);
      final decrypted = List<int>.generate(
        encrypted.length,
        (i) => encrypted[i] ^ keyStream[i],
      );
      return utf8.decode(decrypted);
    } catch (_) {
      return '';
    }
  }

  /// ソルトからキーストリームを生成（簡易KDF）
  List<int> _expandKey(List<int> salt, int length) {
    final result = <int>[];
    var round = 0;
    while (result.length < length) {
      for (int i = 0; i < salt.length && result.length < length; i++) {
        // ラウンドとインデックスで変化させる
        result.add((salt[i] ^ (round * 37 + i * 13)) & 0xFF);
      }
      round++;
    }
    return result;
  }

  /// バイト配列をソルトベースで並び替え（難読化追加層）
  List<int> _shuffle(List<int> data, List<int> salt) {
    if (data.isEmpty) { return data; }
    final result = List<int>.from(data);
    for (int i = result.length - 1; i > 0; i--) {
      final j = (salt[i % salt.length] + i) % (i + 1);
      final tmp = result[i];
      result[i] = result[j];
      result[j] = tmp;
    }
    return result;
  }

  /// _shuffle の逆操作
  List<int> _unshuffle(List<int> data, List<int> salt) {
    if (data.isEmpty) { return data; }
    final result = List<int>.from(data);
    for (int i = 1; i < result.length; i++) {
      final j = (salt[i % salt.length] + i) % (i + 1);
      final tmp = result[i];
      result[i] = result[j];
      result[j] = tmp;
    }
    return result;
  }

  /// 端末固有ソルトを取得または生成（32バイト）
  Future<String> _getOrCreateSalt(SharedPreferences prefs) async {
    final existing = prefs.getString(_prefSalt);
    if (existing != null && existing.isNotEmpty) { return existing; }

    // 初回：暗号論的乱数で32バイト生成
    final rng = Random.secure();
    final saltBytes = List<int>.generate(32, (_) => rng.nextInt(256));
    final saltB64 = base64.encode(saltBytes);
    await prefs.setString(_prefSalt, saltB64);
    return saltB64;
  }

  /// 簡易ハッシュ（検証用のみ・可逆でない）
  String _simpleHash(String input) {
    final bytes = utf8.encode(input);
    var hash = 0x811C9DC5; // FNV-1a offset basis
    for (final b in bytes) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  // ─── デバッグ保護 ──────────────────────────────────────────────

  /// デバッグ用：キーが設定されているかのみ出力（平文は出さない）
  void debugStatus() {
    // リリースビルドでは debugPrint は no-op になる
    assert(() {
      debugPrint('[SecureKey] Key stored: will check async');
      return true;
    }());
  }
}

/// APIキーのバリデーション
class ApiKeyValidator {
  /// Google Cloud APIキーの基本的な形式チェック
  /// 実際の有効性はAPI呼び出し時にサーバー側で検証される
  static ValidationResult validate(String key) {
    if (key.isEmpty) {
      return ValidationResult(false, 'APIキーを入力してください');
    }
    if (key.length < 20) {
      return ValidationResult(false, 'APIキーが短すぎます');
    }
    if (key.contains(' ') || key.contains('\n')) {
      return ValidationResult(false, 'APIキーに余分なスペースや改行が含まれています');
    }
    // Google APIキーは通常 "AIza" で始まる
    if (!key.startsWith('AIza')) {
      return ValidationResult(
        true, // 警告として扱う（他のAPIキー形式の可能性もある）
        'Google Cloud APIキーは通常 "AIza" で始まります。正しいキーか確認してください。',
        isWarning: true,
      );
    }
    return ValidationResult(true, 'キーの形式は正常です');
  }
}

class ValidationResult {
  final bool isValid;
  final String message;
  final bool isWarning;

  const ValidationResult(this.isValid, this.message, {this.isWarning = false});
}
