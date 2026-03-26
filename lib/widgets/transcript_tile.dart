import 'package:flutter/material.dart';
import '../models/transcript_entry.dart';
import '../models/language_model.dart';

class TranscriptTile extends StatefulWidget {
  final TranscriptEntry entry;
  final bool isPartial;
  final bool isFirst;

  const TranscriptTile({
    super.key,
    required this.entry,
    this.isPartial = false,
    this.isFirst = false,
  });

  @override
  State<TranscriptTile> createState() => _TranscriptTileState();
}

class _TranscriptTileState extends State<TranscriptTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut));
    _fadeCtrl.forward();
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sourceLang = LanguageOption.fromCode(widget.entry.detectedLang);
    final targetLang = LanguageOption.fromCode(widget.entry.translatedLang);

    return FadeTransition(
      opacity: _fadeAnim,
      child: SlideTransition(
        position: _slideAnim,
        child: Opacity(
          opacity: widget.isPartial ? 0.65 : 1.0,
          child: Container(
            margin: const EdgeInsets.only(bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.isFirst)
                  Container(
                    height: 1,
                    color: Colors.grey.shade100,
                    margin: const EdgeInsets.only(bottom: 24),
                  ),

                // 原文（検出言語）
                _TextBlock(
                  langOption: sourceLang,
                  text: widget.entry.originalText,
                  isPrimary: true,
                  isPartial: widget.isPartial,
                  showPulse: widget.isPartial,
                ),

                const SizedBox(height: 14),

                // 翻訳文
                _TextBlock(
                  langOption: targetLang,
                  text: widget.entry.translatedText,
                  isPrimary: false,
                  isPartial: widget.isPartial,
                  showPulse: false,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TextBlock extends StatelessWidget {
  final LanguageOption langOption;
  final String text;
  final bool isPrimary;
  final bool isPartial;
  final bool showPulse;

  const _TextBlock({
    required this.langOption,
    required this.text,
    required this.isPrimary,
    required this.isPartial,
    required this.showPulse,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 言語ラベル行
        Row(
          children: [
            Text(langOption.flag, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 5),
            Text(
              langOption.nativeName,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade400,
                letterSpacing: 0.6,
              ),
            ),
            if (showPulse) ...[
              const SizedBox(width: 8),
              _PulsingDot(),
            ],
          ],
        ),
        const SizedBox(height: 5),
        // テキスト本文
        Text(
          text,
          style: TextStyle(
            fontSize: isPrimary ? 21 : 17,
            fontWeight:
                isPrimary ? FontWeight.w400 : FontWeight.w300,
            color: isPrimary ? Colors.black87 : Colors.black45,
            height: 1.55,
            letterSpacing: isPrimary ? 0.2 : 0.1,
          ),
        ),
      ],
    );
  }
}

// 点滅する録音中インジケーター
class _PulsingDot extends StatefulWidget {
  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.2, end: 1.0).animate(_ctrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Opacity(
        opacity: _anim.value,
        child: Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: Colors.red.shade400,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}
