import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/translator_provider.dart';
import '../widgets/transcript_tile.dart';
import '../widgets/save_dialog.dart';
import '../models/language_model.dart';
import 'settings_screen.dart';
import 'api_key_screen.dart';

class TranslatorScreen extends StatefulWidget {
  const TranslatorScreen({super.key});

  @override
  State<TranslatorScreen> createState() => _TranslatorScreenState();
}

class _TranslatorScreenState extends State<TranslatorScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _userScrolling = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.userScrollDirection.name != 'idle') {
      _userScrolling = true;
      final max = _scrollController.position.maxScrollExtent;
      if (_scrollController.offset >= max - 80) {
        _userScrolling = false;
      }
    }
  }

  void _scrollToBottom() {
    if (_userScrolling) { return; }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients &&
          _scrollController.position.maxScrollExtent > 0) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TranslatorProvider>();
    _scrollToBottom();

    // エラーがあればSnackBarで表示（一度だけ）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showErrorIfAny(context, provider);
    });

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context, provider),
            _buildLangPairBar(provider),
            // 録音中インジケーター
            if (provider.isListening) _buildRecordingIndicator(provider),
            // 停止後・会話あり → 保存ボタンバー
            if (!provider.isListening && provider.hasContent)
              _buildSaveBar(context, provider),
            Expanded(child: _buildBody(provider)),
            _buildBottomBar(provider),
          ],
        ),
      ),
    );
  }

  void _showErrorIfAny(BuildContext context, TranslatorProvider provider) {
    final err = provider.speechError ?? provider.translationError;
    if (err == null || err.isEmpty) return;
    provider.clearErrors();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.warning_amber_rounded,
                color: Colors.white, size: 16),
            const SizedBox(width: 8),
            Expanded(child: Text(err,
                style: const TextStyle(fontSize: 13))),
          ],
        ),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  // ─── ヘッダー ────────────────────────────────────────────────
  Widget _buildHeader(BuildContext context, TranslatorProvider provider) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.shade100)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Prompt Translator',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                    letterSpacing: -0.3,
                  ),
                ),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: provider.isLiveMode
                            ? Colors.green.shade100
                            : Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        provider.isLiveMode ? 'LIVE' : 'DEMO',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: provider.isLiveMode
                              ? Colors.green.shade700
                              : Colors.orange.shade600,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      provider.isLiveMode
                          ? 'Web Speech + Google翻訳'
                          : '自動言語検出',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade400,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (provider.isListening)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding:
                  const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _LiveDot(),
                  const SizedBox(width: 4),
                  Text('LIVE',
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.red.shade500,
                          letterSpacing: 0.8)),
                ],
              ),
            ),
          // APIキー設定（戻り時にモードを再チェック）
          IconButton(
            onPressed: () async {
              final prov = context.read<TranslatorProvider>();
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ApiKeyScreen()));
              await prov.refreshMode();
            },
            icon: Icon(
              provider.isLiveMode
                  ? Icons.vpn_key
                  : Icons.vpn_key_outlined,
              size: 19,
            ),
            color: provider.isLiveMode
                ? Colors.green.shade500
                : Colors.grey.shade400,
            tooltip: provider.isLiveMode
                ? 'APIキー設定済み（タップで変更）'
                : 'APIキーを設定してLIVEモードに切替',
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(),
          ),
          IconButton(
            onPressed: provider.clearHistory,
            icon: const Icon(Icons.delete_outline, size: 19),
            color: Colors.grey.shade400,
            tooltip: '履歴をクリア',
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(),
          ),
          const SizedBox(width: 2),
          IconButton(
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SettingsScreen())),
            icon: const Icon(Icons.tune, size: 19),
            color: Colors.grey.shade400,
            tooltip: '設定',
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  // ─── 言語ペアバー ─────────────────────────────────────────────
  Widget _buildLangPairBar(TranslatorProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
      color: Colors.grey.shade50,
      child: Row(
        children: [
          Text('翻訳ペア',
              style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade400,
                  fontWeight: FontWeight.w500)),
          const SizedBox(width: 10),
          _LangChip(lang: provider.langA, filled: true),
          const SizedBox(width: 6),
          Icon(Icons.swap_horiz, size: 16, color: Colors.grey.shade400),
          const SizedBox(width: 6),
          _LangChip(lang: provider.langB, filled: false),
          const Spacer(),
          GestureDetector(
            onTap: provider.swapLanguages,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swap_vert,
                      size: 13, color: Colors.grey.shade500),
                  const SizedBox(width: 3),
                  Text('入替',
                      style: TextStyle(
                          fontSize: 11, color: Colors.grey.shade600)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── 録音中インジケーター ─────────────────────────────────────
  Widget _buildRecordingIndicator(TranslatorProvider provider) {
    final s = provider.saveSettings;
    final items = <String>[];
    if (s.saveAudio) { items.add('🎙 音声'); }
    if (s.saveOriginalText) { items.add('📄 原文'); }
    if (s.saveTranslatedText) { items.add('📄 翻訳'); }

    // 経過時間
    final sec = provider.sessionDurationSeconds;
    final mm = (sec ~/ 60).toString().padLeft(2, '0');
    final ss = (sec % 60).toString().padLeft(2, '0');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.black,
      child: Row(
        children: [
          Icon(Icons.fiber_manual_record,
              size: 10, color: Colors.red.shade400),
          const SizedBox(width: 6),
          Text(
            '録音中  $mm:$ss',
            style: const TextStyle(
                fontSize: 12,
                color: Colors.white70,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.3),
          ),
          const Spacer(),
          if (items.isEmpty)
            Text('保存なし',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade500))
          else
            Text(
              items.join('  '),
              style:
                  const TextStyle(fontSize: 11, color: Colors.white54),
            ),
        ],
      ),
    );
  }

  // ─── 停止後の保存バー（手動保存ボタン）────────────────────────
  Widget _buildSaveBar(BuildContext context, TranslatorProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.grey.shade50,
      child: Row(
        children: [
          Icon(Icons.save_outlined, size: 15, color: Colors.grey.shade500),
          const SizedBox(width: 8),
          Text(
            '${provider.entries.length}件の会話',
            style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade500,
                fontWeight: FontWeight.w500),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => showSaveDialog(context: context, provider: provider),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.download_outlined,
                      size: 13, color: Colors.white),
                  SizedBox(width: 5),
                  Text('保存する',
                      style: TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── メインコンテンツ ──────────────────────────────────────────
  Widget _buildBody(TranslatorProvider provider) {
    final entries = provider.entries;
    final partial = provider.partialEntry;
    final hasContent = entries.isNotEmpty || partial != null;

    if (!hasContent) {
      return _buildEmptyState(provider);
    }

    return Stack(
      children: [
        ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          itemCount: entries.length + (partial != null ? 1 : 0),
          itemBuilder: (context, index) {
            if (index < entries.length) {
              return TranscriptTile(
                entry: entries[index],
                isFirst: index == 0,
              );
            } else {
              return TranscriptTile(
                entry: partial!,
                isPartial: true,
                isFirst: entries.isEmpty,
              );
            }
          },
        ),
        if (_userScrolling)
          Positioned(
            bottom: 12,
            right: 16,
            child: GestureDetector(
              onTap: () {
                setState(() => _userScrolling = false);
                _scrollToBottom();
              },
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(Icons.keyboard_double_arrow_down,
                    color: Colors.white, size: 18),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState(TranslatorProvider provider) {
    if (provider.isListening) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _WaveAnimation(),
            const SizedBox(height: 20),
            Text('会話を聞いています…',
                style:
                    TextStyle(fontSize: 15, color: Colors.grey.shade400)),
            const SizedBox(height: 6),
            Text('言語を自動検出して翻訳します',
                style:
                    TextStyle(fontSize: 12, color: Colors.grey.shade300)),
          ],
        ),
      );
    }
    final s = provider.saveSettings;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.translate, size: 44, color: Colors.grey.shade200),
          const SizedBox(height: 16),
          Text('下のボタンを押して開始',
              style:
                  TextStyle(fontSize: 15, color: Colors.grey.shade400)),
          const SizedBox(height: 6),
          Text(
            provider.isLiveMode
                ? 'マイクに向かって話してください'
                : '日本語・英語を自動検出して翻訳',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade300),
          ),
          const SizedBox(height: 12),
          // DEMOモードのとき → APIキー設定を促す
          if (!provider.isLiveMode)
            GestureDetector(
              onTap: () async {
                final prov = context.read<TranslatorProvider>();
                await Navigator.push(context,
                    MaterialPageRoute(
                        builder: (_) => const ApiKeyScreen()));
                await prov.refreshMode();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.vpn_key_outlined,
                        size: 13, color: Colors.green.shade600),
                    const SizedBox(width: 5),
                    Text('APIキーを設定してLIVEモードに',
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.green.shade700,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          // 保存設定サマリー
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  s.hasAnySave ? Icons.save_outlined : Icons.no_encryption_outlined,
                  size: 14,
                  color: s.hasAnySave
                      ? Colors.grey.shade500
                      : Colors.orange.shade400,
                ),
                const SizedBox(width: 7),
                Text(
                  s.hasAnySave
                      ? _saveSummary(s)
                      : '保存なし（プライベートモード）',
                  style: TextStyle(
                    fontSize: 11,
                    color: s.hasAnySave
                        ? Colors.grey.shade500
                        : Colors.orange.shade500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _saveSummary(saveSettings) {
    final parts = <String>[];
    if (saveSettings.saveAudio) { parts.add('音声'); }
    if (saveSettings.saveOriginalText) { parts.add('原文'); }
    if (saveSettings.saveTranslatedText) { parts.add('翻訳'); }
    return '保存: ${parts.join('・')}';
  }

  // ─── ボトムバー ────────────────────────────────────────────────
  Widget _buildBottomBar(TranslatorProvider provider) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade100)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _ToggleChip(
            icon: _userScrolling
                ? Icons.pause_rounded
                : Icons.vertical_align_bottom,
            label: _userScrolling ? '一時停止中' : '自動スクロール',
            active: !_userScrolling,
            onTap: () => setState(() => _userScrolling = !_userScrolling),
          ),
          const SizedBox(width: 20),
          _MainButton(
            isListening: provider.isListening,
            onTap: provider.toggleListening,
          ),
          const SizedBox(width: 20),
          _DetectedLangBadge(provider: provider),
        ],
      ),
    );
  }
}

// ─── 小ウィジェット群 ──────────────────────────────────────────────

class _LangChip extends StatelessWidget {
  final LanguageOption lang;
  final bool filled;

  const _LangChip({required this.lang, required this.filled});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: filled ? Colors.black : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: filled ? null : Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(lang.flag, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 5),
          Text(lang.nativeName,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: filled ? Colors.white : Colors.black87)),
        ],
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ToggleChip(
      {required this.icon,
      required this.label,
      required this.active,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: active ? Colors.grey.shade100 : Colors.orange.shade50,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: active ? Colors.grey.shade200 : Colors.orange.shade200),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 13,
                color: active
                    ? Colors.grey.shade500
                    : Colors.orange.shade500),
            const SizedBox(width: 4),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: active
                        ? Colors.grey.shade500
                        : Colors.orange.shade500)),
          ],
        ),
      ),
    );
  }
}

class _MainButton extends StatelessWidget {
  final bool isListening;
  final VoidCallback onTap;

  const _MainButton({required this.isListening, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: 62,
        height: 62,
        decoration: BoxDecoration(
          color: isListening ? Colors.red.shade700 : Colors.black,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: (isListening ? Colors.red : Colors.black)
                  .withValues(alpha: isListening ? 0.3 : 0.15),
              blurRadius: isListening ? 14 : 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Icon(
          isListening ? Icons.stop_rounded : Icons.mic,
          color: Colors.white,
          size: 27,
        ),
      ),
    );
  }
}

class _DetectedLangBadge extends StatelessWidget {
  final TranslatorProvider provider;

  const _DetectedLangBadge({required this.provider});

  @override
  Widget build(BuildContext context) {
    final detected = provider.lastDetectedLang;
    final isListening = provider.isListening;

    if (!isListening || detected.isEmpty) {
      return SizedBox(
        width: 72,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.language, size: 16, color: Colors.grey.shade300),
            const SizedBox(height: 2),
            Text('自動検出',
                style:
                    TextStyle(fontSize: 10, color: Colors.grey.shade300)),
          ],
        ),
      );
    }

    final lang = LanguageOption.fromCode(detected);
    final targetCode = detected == provider.langA.code
        ? provider.langB.code
        : provider.langA.code;
    final targetLang = LanguageOption.fromCode(targetCode);

    return SizedBox(
      width: 72,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(lang.flag, style: const TextStyle(fontSize: 14)),
              const SizedBox(width: 2),
              Icon(Icons.arrow_forward,
                  size: 10, color: Colors.grey.shade400),
              const SizedBox(width: 2),
              Text(targetLang.flag,
                  style: const TextStyle(fontSize: 14)),
            ],
          ),
          const SizedBox(height: 2),
          Text('検出中',
              style:
                  TextStyle(fontSize: 10, color: Colors.grey.shade400)),
        ],
      ),
    );
  }
}

// ─── アニメーション ──────────────────────────────────────────────

class _LiveDot extends StatefulWidget {
  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Opacity(
        opacity: 0.35 + _ctrl.value * 0.65,
        child: Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
              color: Colors.red.shade500, shape: BoxShape.circle),
        ),
      ),
    );
  }
}

class _WaveAnimation extends StatefulWidget {
  @override
  State<_WaveAnimation> createState() => _WaveAnimationState();
}

class _WaveAnimationState extends State<_WaveAnimation>
    with TickerProviderStateMixin {
  final List<AnimationController> _ctrls = [];
  final List<Animation<double>> _anims = [];

  @override
  void initState() {
    super.initState();
    for (int i = 0; i < 5; i++) {
      final ctrl = AnimationController(
          vsync: this, duration: Duration(milliseconds: 550 + i * 90))
        ..repeat(reverse: true);
      _ctrls.add(ctrl);
      _anims.add(Tween<double>(begin: 3, end: 22).animate(
          CurvedAnimation(parent: ctrl, curve: Curves.easeInOut)));
    }
    for (int i = 0; i < _ctrls.length; i++) {
      Future.delayed(Duration(milliseconds: i * 70), () {
        if (mounted) { _ctrls[i].forward(); }
      });
    }
  }

  @override
  void dispose() {
    for (final c in _ctrls) { c.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (i) {
        return AnimatedBuilder(
          animation: _anims[i],
          builder: (_, __) => Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: 4,
            height: _anims[i].value,
            decoration: BoxDecoration(
              color: Colors.grey.shade400,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        );
      }),
    );
  }
}
