import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../dictation.dart';
import '../dictation_controller.dart';
import '../dictation_engine.dart';
import '../dictation_language.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';

Future<void> openLanguageHelp(BuildContext context, DictationController controller) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => LanguageHelpScreen(controller: controller)));

/// The system engine has no offline recognition for the chosen language.
/// EchoJot never falls back to online recognition: it says how to add the
/// language, lets the user check again, or switch to the bundled Whisper.
class LanguageHelpScreen extends StatelessWidget {
  const LanguageHelpScreen({super.key, required this.controller});
  final DictationController controller;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final lang = DictationLanguage.label(controller.language);
    final ios = DictationService.needsSpeechPermission;
    final steps = ios
        ? [
            tr(zh: '打开「设置 → 通用 → 键盘」。', en: 'Open Settings → General → Keyboard.'),
            tr(zh: '打开「启用听写」，并在「听写语言」里选上$lang。', en: 'Turn on Enable Dictation and select $lang under Dictation Languages.'),
            tr(zh: '等 iOS 准备好离线语言，回到这里点「再检查一次」。', en: 'Let iOS finish preparing the offline language, then come back and check again.'),
          ]
        : [
            tr(zh: '打开「系统设置 → 系统 → 语言与输入法」。', en: 'Open Settings → System → Languages & input.'),
            tr(zh: '在「设备端语音识别」里下载$lang。', en: 'Download $lang under On-device speech recognition.'),
            tr(zh: '下载完成后回到这里点「再检查一次」。', en: 'When it has downloaded, come back and check again.'),
          ];
    Future<void> check() async {
      await controller.probe();
      if (!context.mounted) return;
      if (controller.capabilities?.ready == true) {
        dsToast(context, tr(zh: '$lang 已就绪', en: '$lang is ready'));
        Navigator.of(context).pop();
      } else {
        dsToast(context, tr(zh: '$lang 还没就绪', en: '$lang is still not ready'), long: true);
      }
    }

    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '语言还没就绪', en: 'Language not ready')),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              children: [
                Text(tr(zh: '系统设备端 · $lang', en: 'System on-device · $lang'), style: sys(14, FontWeight.w400, color: c.muted)),
                const SizedBox(height: 14),
                Text(tr(zh: '这台手机上还不能离线识别$lang。', en: '$lang isn’t available offline on this device.'),
                    style: display(40, FontWeight.w500, height: 46, color: c.ink)),
                const SizedBox(height: 24),
                Container(height: 1, color: c.line),
                const SizedBox(height: 22),
                Text(tr(zh: '添加系统语言', en: 'Add the system language'), style: display(24, FontWeight.w400, color: c.ink)),
                const SizedBox(height: 10),
                for (var i = 0; i < steps.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 22, child: Text('${i + 1}', style: display(18, FontWeight.w400, color: c.muted))),
                      Expanded(child: Text(steps[i], style: sys(15, FontWeight.w400, height: 21, color: c.ink))),
                    ]),
                  ),
                const SizedBox(height: 24),
                DsNote(
                  text: tr(zh: 'EchoJot 不会改用联网识别。已有的笔记都在。', en: 'EchoJot will not switch to online recognition. Your existing notes are safe.'),
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: DsLink(
                    label: tr(zh: '打开系统设置', en: 'Open speech settings'),
                    trailingIcon: Icons.chevron_right,
                    onPressed: controller.openSystemSettings,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
            child: Column(children: [
              DsButton(secondary: true, label: tr(zh: '再检查一次', en: 'Check again'), icon: Icons.refresh, onPressed: check),
              const SizedBox(height: 10),
              DsButton(
                label: tr(zh: '改用 Whisper 离线', en: 'Use Whisper offline instead'),
                onPressed: () async {
                  await DictationEnginePref.set(DictationEngine.whisper);
                  if (!context.mounted) return;
                  dsToast(context, tr(zh: '已切换到 Whisper 离线：停止说话后开始转写。', en: 'Switched to Whisper offline: transcription starts when you stop.'));
                  Navigator.of(context).pop();
                },
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
