import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/language_model.dart';
import '../providers/translator_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TranslatorProvider>();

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
        title: const Text(
          '設定',
          style: TextStyle(
              color: Colors.black87,
              fontSize: 17,
              fontWeight: FontWeight.w500),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        children: [
          // ─── 自動検出バナー ──────────────────────────────────
          _InfoBanner(
            icon: Icons.auto_awesome,
            text: '自動言語検出モード\nどちらの話者が話しても自動検出し、設定した言語ペアで双方向翻訳します。',
          ),

          const SizedBox(height: 28),
          _SectionTitle(title: '翻訳言語ペア'),
          const SizedBox(height: 5),
          Text('この2言語間で自動的に双方向翻訳します',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade400)),
          const SizedBox(height: 14),
          _LanguageSelector(
            label: '言語 A',
            selected: provider.langA,
            onChanged: provider.setLangA,
            exclude: provider.langB.code,
          ),
          const SizedBox(height: 12),
          Center(
            child: GestureDetector(
              onTap: provider.swapLanguages,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Icon(Icons.swap_vert,
                    color: Colors.grey.shade600, size: 18),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _LanguageSelector(
            label: '言語 B',
            selected: provider.langB,
            onChanged: provider.setLangB,
            exclude: provider.langA.code,
          ),

          // ─── 保存設定 ─────────────────────────────────────────
          const SizedBox(height: 32),
          _SectionTitle(title: '記録・保存設定'),
          const SizedBox(height: 5),
          Text('オフにすると、アプリ終了後に会話内容はどこにも残りません',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade400)),
          const SizedBox(height: 14),

          _SaveOptionCard(
            icon: Icons.mic,
            title: '音声を録音・保存',
            subtitle: 'WAVファイルとして保存します',
            value: provider.saveSettings.saveAudio,
            onChanged: (v) => provider.updateSaveSettings(
              provider.saveSettings.copyWith(saveAudio: v),
            ),
          ),
          const SizedBox(height: 10),
          _SaveOptionCard(
            icon: Icons.text_snippet_outlined,
            title: '原文テキストを保存',
            subtitle: '話された言語のテキストをtxtファイルで保存',
            value: provider.saveSettings.saveOriginalText,
            onChanged: (v) => provider.updateSaveSettings(
              provider.saveSettings.copyWith(saveOriginalText: v),
            ),
          ),
          const SizedBox(height: 10),
          _SaveOptionCard(
            icon: Icons.translate,
            title: '翻訳テキストを保存',
            subtitle: '翻訳された言語のテキストをtxtファイルで保存',
            value: provider.saveSettings.saveTranslatedText,
            onChanged: (v) => provider.updateSaveSettings(
              provider.saveSettings.copyWith(saveTranslatedText: v),
            ),
          ),

          // 全オフ時の警告
          if (!provider.saveSettings.hasAnySave) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.privacy_tip_outlined,
                      color: Colors.orange.shade500, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'すべての保存がオフです。\nセッション終了後、会話内容はどこにも記録されません。',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.orange.shade700,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // ─── 保存場所の説明 ───────────────────────────────────
          const SizedBox(height: 24),
          _SectionTitle(title: '保存先'),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                _SaveLocationRow(
                  icon: Icons.phone_android,
                  platform: 'Android / iOS',
                  location: 'Documents/PromptTranslator/',
                ),
                const Divider(height: 20),
                _SaveLocationRow(
                  icon: Icons.desktop_windows,
                  platform: 'Windows / macOS',
                  location: 'Documents/PromptTranslator/',
                ),
                const Divider(height: 20),
                _SaveLocationRow(
                  icon: Icons.web,
                  platform: 'Web ブラウザ',
                  location: 'ブラウザのダウンロードフォルダ',
                ),
              ],
            ),
          ),

          // ─── デモモード ───────────────────────────────────────
          const SizedBox(height: 28),
          _SectionTitle(title: 'デモモード'),
          const SizedBox(height: 10),
          _InfoBanner(
            icon: Icons.info_outline,
            iconColor: Colors.blue.shade400,
            bgColor: Colors.blue.shade50,
            borderColor: Colors.blue.shade100,
            textColor: Colors.blue.shade600,
            text:
                'サンプルの日英会話を自動再生してシミュレートしています。\n\n実際の音声認識・翻訳には以下のAPIが必要です：\n• Google Cloud Speech-to-Text API\n• Google Cloud Translation API',
          ),

          // ─── アプリ情報 ───────────────────────────────────────
          const SizedBox(height: 28),
          _SectionTitle(title: 'アプリ情報'),
          const SizedBox(height: 10),
          _InfoRow(label: 'アプリ名', value: 'Prompt Translator'),
          _InfoRow(label: 'バージョン', value: '1.0.0'),
          _InfoRow(label: '翻訳エンジン', value: 'Google Cloud Translation'),
          _InfoRow(label: '音声認識', value: 'Google Cloud Speech-to-Text'),
          _InfoRow(label: '対応言語', value: '14言語'),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ─── 小ウィジェット群 ──────────────────────────────────────────────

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

class _InfoBanner extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? iconColor;
  final Color? bgColor;
  final Color? borderColor;
  final Color? textColor;

  const _InfoBanner({
    required this.icon,
    required this.text,
    this.iconColor,
    this.bgColor,
    this.borderColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor ?? Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor ?? Colors.grey.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: iconColor ?? Colors.black54),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                color: textColor ?? Colors.grey.shade600,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SaveOptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SaveOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: value ? Colors.black26 : Colors.grey.shade200,
          width: value ? 1.5 : 1,
        ),
      ),
      child: SwitchListTile(
        value: value,
        onChanged: onChanged,
        activeThumbColor: Colors.black87,
        dense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        secondary: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: value ? Colors.black : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon,
              size: 18, color: value ? Colors.white : Colors.grey.shade400),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: value ? Colors.black87 : Colors.grey.shade400,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            fontSize: 11,
            color: value ? Colors.black45 : Colors.grey.shade300,
          ),
        ),
      ),
    );
  }
}

class _SaveLocationRow extends StatelessWidget {
  final IconData icon;
  final String platform;
  final String location;

  const _SaveLocationRow({
    required this.icon,
    required this.platform,
    required this.location,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade500),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(platform,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.black54)),
              Text(location,
                  style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade400,
                      fontFamily: 'monospace')),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style:
                  const TextStyle(color: Colors.black45, fontSize: 13)),
          Text(value,
              style: const TextStyle(
                  color: Colors.black87,
                  fontSize: 13,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

class _LanguageSelector extends StatelessWidget {
  final String label;
  final LanguageOption selected;
  final Function(LanguageOption) onChanged;
  final String exclude;

  const _LanguageSelector({
    required this.label,
    required this.selected,
    required this.onChanged,
    required this.exclude,
  });

  @override
  Widget build(BuildContext context) {
    final available = LanguageOption.supportedLanguages
        .where((l) => l.code != exclude)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 12,
                color: Colors.black54,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 7),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(10),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: selected.code,
              isExpanded: true,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              borderRadius: BorderRadius.circular(10),
              items: available.map((lang) {
                return DropdownMenuItem<String>(
                  value: lang.code,
                  child: Row(
                    children: [
                      Text(lang.flag,
                          style: const TextStyle(fontSize: 20)),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(lang.nativeName,
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black87)),
                          Text(lang.name,
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.black38)),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (code) {
                if (code != null) {
                  onChanged(LanguageOption.fromCode(code));
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}
