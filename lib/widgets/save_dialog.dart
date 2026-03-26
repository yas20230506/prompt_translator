import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../models/save_settings.dart';
import '../providers/translator_provider.dart';

/// 停止後に表示する保存ダイアログ
/// ユーザーが何を保存するか選んで「保存」ボタンを押した時にのみ保存する
Future<void> showSaveDialog({
  required BuildContext context,
  required TranslatorProvider provider,
}) async {
  // 会話内容がなければ何もしない
  if (provider.entries.isEmpty) { return; }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _SaveDialogSheet(provider: provider),
  );
}

class _SaveDialogSheet extends StatefulWidget {
  final TranslatorProvider provider;
  const _SaveDialogSheet({required this.provider});

  @override
  State<_SaveDialogSheet> createState() => _SaveDialogSheetState();
}

class _SaveDialogSheetState extends State<_SaveDialogSheet> {
  late bool _audio;
  late bool _original;
  late bool _translated;
  SavePhase _phase = SavePhase.selecting;
  List<SavedItem> _results = [];

  @override
  void initState() {
    super.initState();
    // 設定の初期値を引き継ぐ
    final s = widget.provider.saveSettings;
    _audio = s.saveAudio;
    _original = s.saveOriginalText;
    _translated = s.saveTranslatedText;
  }

  bool get _nothingSelected => !_audio && !_original && !_translated;

  Future<void> _executeSave() async {
    if (_nothingSelected) { return; }
    setState(() {
      _phase = SavePhase.saving;
    });

    final settings = SaveSettings(
      saveAudio: _audio,
      saveOriginalText: _original,
      saveTranslatedText: _translated,
    );

    // 設定を更新（次回デフォルト値として使用）
    widget.provider.updateSaveSettings(settings);

    // 実際の保存処理（Providerから List<SavedItem> を受け取る）
    final List<SavedItem> results =
        await widget.provider.executeSave(settings);
    if (mounted) {
      setState(() {
        _phase = SavePhase.done;
        _results = results;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        left: 24,
        right: 24,
        top: 20,
      ),
      child: _phase == SavePhase.done
          ? _buildDoneView()
          : _phase == SavePhase.saving
              ? _buildSavingView()
              : _buildSelectView(),
    );
  }

  // ─── 選択画面 ────────────────────────────────────────────────
  Widget _buildSelectView() {
    final entryCount = widget.provider.entries.length;
    final durSec = widget.provider.sessionDurationSeconds;
    final mm = (durSec ~/ 60).toString().padLeft(2, '0');
    final ss = (durSec % 60).toString().padLeft(2, '0');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ハンドル
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 18),

        // タイトル
        Row(
          children: [
            const Icon(Icons.save_outlined, size: 20, color: Colors.black87),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('セッションを保存',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87)),
            ),
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Icon(Icons.close, size: 20, color: Colors.grey.shade400),
            ),
          ],
        ),
        const SizedBox(height: 4),

        // セッション情報
        Text(
          '$entryCount件の会話  •  録音時間 $mm:$ss',
          style:
              TextStyle(fontSize: 12, color: Colors.grey.shade400),
        ),
        const SizedBox(height: 20),

        // 保存項目選択
        _SaveToggle(
          icon: Icons.mic,
          title: '音声ファイル',
          subtitle: 'recording_${widget.provider.sessionId}.wav',
          value: _audio,
          onChanged: (v) => setState(() => _audio = v),
        ),
        const SizedBox(height: 10),
        _SaveToggle(
          icon: Icons.text_snippet_outlined,
          title: '原文テキスト',
          subtitle: 'original_${widget.provider.sessionId}.txt',
          value: _original,
          onChanged: (v) => setState(() => _original = v),
        ),
        const SizedBox(height: 10),
        _SaveToggle(
          icon: Icons.translate,
          title: '翻訳テキスト',
          subtitle: 'translated_${widget.provider.sessionId}.txt',
          value: _translated,
          onChanged: (v) => setState(() => _translated = v),
        ),

        const SizedBox(height: 20),

        // 保存先
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              Icon(Icons.folder_outlined,
                  size: 14, color: Colors.grey.shade500),
              const SizedBox(width: 6),
              Text(
                _saveDirLabel,
                style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade500,
                    fontFamily: 'monospace'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ボタン行
        Row(
          children: [
            // 保存しないで閉じる
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.black54,
                  side: BorderSide(color: Colors.grey.shade300),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('保存しない',
                    style: TextStyle(fontSize: 13)),
              ),
            ),
            const SizedBox(width: 10),
            // 保存実行
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: _nothingSelected ? null : _executeSave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade200,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.download_outlined, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      _nothingSelected ? '項目を選択してください' : '保存する',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ─── 保存中 ──────────────────────────────────────────────────
  Widget _buildSavingView() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Colors.black87, strokeWidth: 2),
          SizedBox(height: 20),
          Text('保存中…',
              style: TextStyle(fontSize: 14, color: Colors.black54)),
        ],
      ),
    );
  }

  // ─── 完了 ────────────────────────────────────────────────────
  Widget _buildDoneView() {
    final allOk = _results.every((r) => r.success);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: allOk ? Colors.green.shade50 : Colors.red.shade50,
              shape: BoxShape.circle,
            ),
            child: Icon(
              allOk ? Icons.check_circle_outline : Icons.error_outline,
              size: 28,
              color: allOk ? Colors.green.shade600 : Colors.red.shade500,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            allOk ? '保存完了' : '一部の保存に失敗しました',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: allOk ? Colors.black87 : Colors.red.shade700,
            ),
          ),
        ),
        const SizedBox(height: 20),
        ..._results.map((r) => _ResultRow(item: r)),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
            elevation: 0,
          ),
          child: const Text('閉じる',
              style:
                  TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  String get _saveDirLabel {
    if (kIsWeb) {
      return 'ブラウザのダウンロードフォルダ';
    }
    return 'Documents/PromptTranslator/';
  }
}

enum SavePhase { selecting, saving, done }

class _SaveToggle extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SaveToggle({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: value ? Colors.black : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: value ? Colors.black : Colors.grey.shade300,
            width: value ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: value
                    ? Colors.white.withValues(alpha: 0.15)
                    : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon,
                  size: 17,
                  color: value ? Colors.white70 : Colors.grey.shade400),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: value
                              ? Colors.white
                              : Colors.black87)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 10,
                      fontFamily: 'monospace',
                      color: value
                          ? Colors.white54
                          : Colors.grey.shade400,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(
              value
                  ? Icons.check_circle
                  : Icons.radio_button_unchecked,
              size: 18,
              color: value ? Colors.white : Colors.grey.shade300,
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  final SavedItem item;
  const _ResultRow({required this.item});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(
            item.success
                ? Icons.check_circle_outline
                : Icons.error_outline,
            size: 16,
            color: item.success
                ? Colors.green.shade500
                : Colors.red.shade500,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              item.filename,
              style: const TextStyle(
                  fontSize: 12,
                  fontFamily: 'monospace',
                  color: Colors.black87),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (!item.success && item.error != null)
            Text(item.error!,
                style:
                    TextStyle(fontSize: 10, color: Colors.red.shade400)),
        ],
      ),
    );
  }
}


