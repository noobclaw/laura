import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../dictation.dart';
import '../dictation_controller.dart';
import '../dictation_engine.dart';
import '../dictation_language.dart';
import '../whisper_engine.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'language_help_screen.dart';

Future<void> openPrefs(BuildContext context, DictationController controller) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PrefsScreen(controller: controller)));

/// Dictation engine and dictation language, chosen together and applied with
/// one button. The dictation language is independent of the app language.
class PrefsScreen extends StatefulWidget {
  const PrefsScreen({super.key, required this.controller});
  final DictationController controller;

  @override
  State<PrefsScreen> createState() => _PrefsScreenState();
}

class _PrefsScreenState extends State<PrefsScreen> {
  late DictationEngine _engine = DictationEnginePref.current.value;
  late String? _tag = DictationLanguage.override.value;

  DictationController get ctl => widget.controller;

  String get _effective => _tag ?? DictationLanguage.effectiveTag;

  /// What we honestly know about a language on the system engine: the probe
  /// covers the language it was run for, Android also lists installed packs.
  bool? _systemReady(String tag) {
    final caps = ctl.capabilities;
    if (caps == null) return null;
    final installed = caps.installedLanguages.map((e) => e.toLowerCase()).toList();
    if (installed.isNotEmpty) {
      final t = tag.toLowerCase();
      return installed.any((i) => i == t || i.startsWith(t.split('-').first));
    }
    if (tag.toLowerCase() == ctl.language.toLowerCase()) return caps.ready;
    return null;
  }

  String _langStatus(String tag) {
    if (_engine == DictationEngine.whisper) return tr(zh: '内置模型支持', en: 'Included in the bundled model');
    return switch (_systemReady(tag)) {
      true => tr(zh: '本机可用', en: 'Available on this device'),
      false => tr(zh: '系统还没装这个语言', en: 'System pack not installed'),
      null => tr(zh: '选用后检测', en: 'Checked when you choose it'),
    };
  }

  Future<void> _apply() async {
    await DictationEnginePref.set(_engine);
    await DictationLanguage.set(_tag);
    ctl.setLanguage(DictationLanguage.effectiveTag);
    await ctl.probe();
    if (!mounted) return;
    final notReady = _engine == DictationEngine.system && ctl.capabilities?.ready != true;
    if (notReady) {
      await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => LanguageHelpScreen(controller: ctl)));
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget engineCard(DictationEngine e, String title, String lead, String body) {
      final sel = _engine == e;
      final ready = _systemReady(_effective);
      final badge = !sel
          ? null
          : e == DictationEngine.whisper
              ? tr(zh: '已选 · 内置模型，无需下载', en: 'Selected · bundled, no download')
              : ready == false
                  ? tr(zh: '已选 · ${DictationLanguage.label(_effective)} 未就绪', en: 'Selected · ${DictationLanguage.label(_effective)} not ready')
                  : ready == true
                      ? tr(zh: '已选 · ${DictationLanguage.label(_effective)} 可用', en: 'Selected · ${DictationLanguage.label(_effective)} available')
                      : tr(zh: '已选', en: 'Selected');
      return Semantics(
        selected: sel,
        button: true,
        child: GestureDetector(
          onTap: () => setState(() => _engine = e),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.only(bottom: 16),
            padding: EdgeInsets.all(sel ? 21 : 22),
            decoration: BoxDecoration(
              color: c.paper,
              borderRadius: BorderRadius.circular(DsRadius.card),
              border: Border.all(color: sel ? c.accent : c.line, width: sel ? 2 : 1),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(title, style: display(26, FontWeight.w500, color: c.ink))),
                if (sel) Icon(Icons.check, color: c.accent, size: 28),
              ]),
              const SizedBox(height: 12),
              Text(lead, style: sys(17, FontWeight.w400, color: c.ink)),
              const SizedBox(height: 10),
              Text(body, style: sys(14, FontWeight.w400, height: 20, color: c.muted)),
              if (badge != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
                  child: Text(badge, style: sys(13, FontWeight.w600, color: c.accent)),
                ),
              ],
            ]),
          ),
        ),
      );
    }

    Widget langRow(String? tag, String title) {
      final sel = _tag == tag;
      return DsRow(
        title: title,
        subtitle: tag == null
            ? tr(zh: '跟随 App 语言，否则跟随系统（现在是 ${DictationLanguage.label(DictationLanguage.effectiveTag)}）',
                en: 'Follows the app language, else the system (now ${DictationLanguage.label(DictationLanguage.effectiveTag)})')
            : _langStatus(tag),
        trailing: sel ? Icon(Icons.check, color: c.ink) : null,
        onTap: () => setState(() => _tag = tag),
      );
    }

    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '听写偏好', en: 'Dictation preferences')),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              children: [
                Text(tr(zh: '听写引擎', en: 'Dictation engine'), style: display(36, FontWeight.w500, color: c.ink)),
                const SizedBox(height: 22),
                engineCard(
                  DictationEngine.system,
                  tr(zh: '系统设备端', en: 'System on-device'),
                  tr(zh: '边说边出字。', en: 'Text appears while you speak.'),
                  DictationService.needsSpeechPermission
                      ? tr(zh: '实时听写，需要 iOS 已有该语言的离线听写。声音不出这台手机。', en: 'Fast live dictation. Requires the language’s offline dictation in iOS. Audio stays on this device.')
                      : tr(zh: '实时听写，需要系统装有该语言的设备端语言包。声音不出这台手机。', en: 'Fast live dictation. Requires an installed language pack. Audio stays on this device.'),
                ),
                engineCard(
                  DictationEngine.whisper,
                  tr(zh: 'Whisper 离线', en: 'Whisper offline'),
                  tr(zh: '停止后转写。', en: 'Transcribes after you stop.'),
                  tr(
                    zh: '支持的语言更多。${WhisperEngine.modelSizeMb} MB 的模型随应用安装，不需要系统语言包，也不下载任何东西。',
                    en: 'Broader language support. The ${WhisperEngine.modelSizeMb} MB model is bundled with the app. No system pack or download required.',
                  ),
                ),
                const SizedBox(height: 14),
                Text(tr(zh: '听写语言', en: 'Dictation language'), style: display(26, FontWeight.w500, color: c.ink)),
                const SizedBox(height: 8),
                langRow(null, tr(zh: '自动', en: 'Automatic')),
                for (final (tag, label) in DictationLanguage.choices) langRow(tag, label),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
            child: DsButton(label: tr(zh: '使用这些设置', en: 'Use these preferences'), onPressed: _apply),
          ),
        ]),
      ),
    );
  }
}
