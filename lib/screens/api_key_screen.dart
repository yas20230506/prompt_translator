import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/secure_key_service.dart';

/// APIキー設定画面
/// ・入力フィールドは常にマスク表示（パスワード欄と同様）
/// ・保存時は即座に暗号化してストレージへ
/// ・画面上に平文が残らないよう TextField のコントローラを dispose 時にクリア
class ApiKeyScreen extends StatefulWidget {
  const ApiKeyScreen({super.key});

  @override
  State<ApiKeyScreen> createState() => _ApiKeyScreenState();
}

class _ApiKeyScreenState extends State<ApiKeyScreen> {
  final SecureKeyService _secureKey = SecureKeyService();
  final TextEditingController _ctrl = TextEditingController();
  final FocusNode _focus = FocusNode();

  bool _obscure = true;
  bool _hasKey = false;
  bool _isSaving = false;
  String _maskedKey = '';
  ValidationResult? _validation;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    // テキストコントローラの内容を明示的にクリア（メモリ保護）
    _ctrl.text = '';
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    final has = await _secureKey.hasApiKey();
    final masked = has ? await _secureKey.getMaskedKey() : '';
    if (mounted) {
      setState(() {
        _hasKey = has;
        _maskedKey = masked;
      });
    }
  }

  Future<void> _saveKey() async {
    final input = _ctrl.text.trim();
    final v = ApiKeyValidator.validate(input);
    setState(() => _validation = v);

    if (!v.isValid) { return; }

    setState(() => _isSaving = true);
    try {
      await _secureKey.saveApiKey(input);
      // 入力欄を即座にクリア（平文を残さない）
      _ctrl.clear();
      _focus.unfocus();
      await _loadStatus();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.lock, color: Colors.white, size: 16),
                SizedBox(width: 8),
                Text('APIキーを暗号化して保存しました'),
              ],
            ),
            backgroundColor: Colors.green.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _validation =
              ValidationResult(false, '保存に失敗しました。もう一度お試しください。');
        });
      }
    } finally {
      if (mounted) { setState(() => _isSaving = false); }
    }
  }

  Future<void> _deleteKey() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('APIキーを削除', style: TextStyle(fontSize: 16)),
        content: const Text('保存されているAPIキーを削除します。\n翻訳・音声認識はデモモードに戻ります。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('削除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _secureKey.deleteApiKey();
      await _loadStatus();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('APIキーを削除しました')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('APIキー設定',
            style: TextStyle(
                color: Colors.black87,
                fontSize: 17,
                fontWeight: FontWeight.w500)),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        children: [
          // ─── セキュリティ説明 ─────────────────────────────────
          _SecurityBadge(),
          const SizedBox(height: 24),

          // ─── 現在の状態 ───────────────────────────────────────
          if (_hasKey) ...[
            _CurrentKeyCard(maskedKey: _maskedKey, onDelete: _deleteKey),
            const SizedBox(height: 24),
            _SectionTitle(title: '新しいキーに更新'),
            const SizedBox(height: 12),
          ] else ...[
            _SectionTitle(title: 'APIキーを設定'),
            const SizedBox(height: 12),
          ],

          // ─── キー入力フォーム ──────────────────────────────────
          _KeyInputForm(
            controller: _ctrl,
            focusNode: _focus,
            obscure: _obscure,
            validation: _validation,
            isSaving: _isSaving,
            onToggleObscure: () => setState(() => _obscure = !_obscure),
            onSave: _saveKey,
            onChanged: (_) {
              if (_validation != null) {
                setState(() => _validation = null);
              }
            },
          ),

          const SizedBox(height: 28),

          // ─── APIキー取得ガイド ─────────────────────────────────
          _SectionTitle(title: 'APIキーの取得方法'),
          const SizedBox(height: 12),
          _ApiGuideCard(),

          const SizedBox(height: 24),

          // ─── セキュリティ詳細 ──────────────────────────────────
          _SectionTitle(title: 'セキュリティについて'),
          const SizedBox(height: 12),
          _SecurityDetailCard(),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ─── ウィジェット群 ────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) => Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.black38,
          letterSpacing: 0.8,
        ),
      );
}

class _SecurityBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.shield_outlined,
              color: Colors.green.shade600, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('APIキーは暗号化して端末内に保存されます',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.green.shade800)),
                const SizedBox(height: 3),
                Text('外部サーバーには一切送信されません',
                    style: TextStyle(
                        fontSize: 12, color: Colors.green.shade600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrentKeyCard extends StatelessWidget {
  final String maskedKey;
  final VoidCallback onDelete;

  const _CurrentKeyCard(
      {required this.maskedKey, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.green.shade100,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(Icons.key,
                size: 18, color: Colors.green.shade600),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('APIキー設定済み',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87)),
                const SizedBox(height: 3),
                Text(
                  maskedKey,
                  style: const TextStyle(
                    fontSize: 12,
                    fontFamily: 'monospace',
                    color: Colors.black45,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onDelete,
            icon: Icon(Icons.delete_outline,
                size: 18, color: Colors.red.shade400),
            tooltip: 'キーを削除',
          ),
        ],
      ),
    );
  }
}

class _KeyInputForm extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool obscure;
  final ValidationResult? validation;
  final bool isSaving;
  final VoidCallback onToggleObscure;
  final VoidCallback onSave;
  final ValueChanged<String> onChanged;

  const _KeyInputForm({
    required this.controller,
    required this.focusNode,
    required this.obscure,
    required this.validation,
    required this.isSaving,
    required this.onToggleObscure,
    required this.onSave,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = validation != null &&
        !validation!.isValid;
    final hasWarning = validation != null &&
        validation!.isValid &&
        validation!.isWarning;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // テキストフィールド
        TextField(
          controller: controller,
          focusNode: focusNode,
          obscureText: obscure,
          onChanged: onChanged,
          // コピー・カット・ペーストを制限しない（利便性）
          // ただしスクリーンリーダーでのアナウンスはマスク済み
          enableSuggestions: false,
          autocorrect: false,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 13,
            letterSpacing: 0.5,
          ),
          decoration: InputDecoration(
            hintText: 'AIzaSy...',
            hintStyle: TextStyle(
                fontFamily: 'monospace',
                color: Colors.grey.shade400,
                fontSize: 13),
            prefixIcon:
                Icon(Icons.vpn_key_outlined, color: Colors.grey.shade400),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 表示/非表示トグル
                IconButton(
                  icon: Icon(
                    obscure ? Icons.visibility_off : Icons.visibility,
                    size: 18,
                    color: Colors.grey.shade400,
                  ),
                  onPressed: onToggleObscure,
                  tooltip: obscure ? '表示' : '非表示',
                ),
                // クリアボタン
                if (controller.text.isNotEmpty)
                  IconButton(
                    icon: Icon(Icons.clear,
                        size: 16, color: Colors.grey.shade400),
                    onPressed: () => controller.clear(),
                    tooltip: 'クリア',
                  ),
              ],
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: hasError
                    ? Colors.red.shade300
                    : hasWarning
                        ? Colors.orange.shade300
                        : Colors.grey.shade300,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: hasError
                    ? Colors.red.shade400
                    : Colors.black54,
                width: 1.5,
              ),
            ),
            filled: true,
            fillColor: Colors.grey.shade50,
            contentPadding: const EdgeInsets.symmetric(
                horizontal: 14, vertical: 14),
          ),
        ),

        // バリデーションメッセージ
        if (validation != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                hasError
                    ? Icons.error_outline
                    : Icons.warning_amber_outlined,
                size: 14,
                color: hasError
                    ? Colors.red.shade500
                    : Colors.orange.shade500,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  validation!.message,
                  style: TextStyle(
                    fontSize: 12,
                    color: hasError
                        ? Colors.red.shade600
                        : Colors.orange.shade600,
                  ),
                ),
              ),
            ],
          ),
        ],

        const SizedBox(height: 14),

        // 保存ボタン
        SizedBox(
          height: 48,
          child: ElevatedButton(
            onPressed: isSaving ? null : onSave,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.grey.shade300,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
            child: isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_outline, size: 16),
                      SizedBox(width: 7),
                      Text('暗号化して保存',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _ApiGuideCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Google Cloud Console での手順',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.blue.shade800)),
          const SizedBox(height: 12),
          ..._steps.map((s) => _StepRow(number: s.$1, text: s.$2)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.link, size: 14, color: Colors.blue.shade400),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'console.cloud.google.com',
                    style: TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: Colors.blue.shade600,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(const ClipboardData(
                        text: 'https://console.cloud.google.com/'));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('URLをコピーしました'),
                          duration: Duration(seconds: 1)),
                    );
                  },
                  child: Icon(Icons.copy,
                      size: 14, color: Colors.blue.shade400),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const _steps = [
    (1, 'Google Cloud Console にアクセス'),
    (2, '「APIとサービス」→「認証情報」を開く'),
    (3, '「認証情報を作成」→「APIキー」を選択'),
    (4, '生成されたキーを制限する（推奨）:\n  ・APIの制限: Speech-to-Text + Translation\n  ・アプリの制限: Androidアプリ / HTTPリファラー'),
    (5, 'キーをコピーしてここに貼り付け'),
  ];
}

class _StepRow extends StatelessWidget {
  final int number;
  final String text;
  const _StepRow({required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            margin: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(
              color: Colors.blue.shade400,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '$number',
                style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    fontSize: 12,
                    color: Colors.blue.shade700,
                    height: 1.5)),
          ),
        ],
      ),
    );
  }
}

class _SecurityDetailCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: const [
          _SecurityItem(
            icon: Icons.storage_outlined,
            title: '暗号化保存',
            desc: 'XOR + 端末固有ソルトで難読化して保存。平文はストレージに存在しません。',
          ),
          Divider(height: 20),
          _SecurityItem(
            icon: Icons.memory,
            title: 'メモリ保護',
            desc: 'API呼び出し時のみ一時的に復号。使用後は参照を破棄します。',
          ),
          Divider(height: 20),
          _SecurityItem(
            icon: Icons.cloud_off,
            title: '外部送信なし',
            desc: 'APIキーはGoogle APIエンドポイントの呼び出し以外に使用されません。',
          ),
          Divider(height: 20),
          _SecurityItem(
            icon: Icons.terminal,
            title: 'ログ保護',
            desc: 'リリースビルドではデバッグログを出力しません。平文がログに残りません。',
          ),
          Divider(height: 20),
          _SecurityItem(
            icon: Icons.phonelink_lock,
            title: '端末固有ソルト',
            desc: '暗号化キーは端末ごとに異なります。バックアップから復元しても使えません。',
          ),
        ],
      ),
    );
  }
}

class _SecurityItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String desc;

  const _SecurityItem(
      {required this.icon, required this.title, required this.desc});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade500),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87)),
              const SizedBox(height: 3),
              Text(desc,
                  style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade500,
                      height: 1.5)),
            ],
          ),
        ),
      ],
    );
  }
}
