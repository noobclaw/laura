import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../dictation.dart';
import '../dictation_controller.dart';
import '../dictation_engine.dart';
import '../dictation_language.dart';
import '../note.dart';
import '../whisper_engine.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import '../ui_common.dart';
import 'home_screen.dart' show engineShort;
import 'paywall_screen.dart';
import 'prefs_screen.dart';

/// Settings in the required order: Pro → Language → Privacy → app controls
/// (how it works, export, engine, dictation language) → Rate → Restore →
/// About.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store, required this.controller});
  final NoteStore store;
  final DictationController controller;

  Future<void> _pickLanguage(BuildContext context, String? current) async {
    final c = DsColors.of(context);
    const system = '_system';
    final chosen = await dsSheet<String>(
      context,
      title: tr(zh: '语言', en: 'Language'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        for (final code in <String?>[null, ...AppLanguage.choices])
          DsRow(
            title: AppLanguage.label(code),
            onTap: () => Navigator.pop(ctx, code ?? system),
            trailing: code == current ? Icon(Icons.check, color: c.accent) : null,
          ),
      ]),
    );
    if (chosen == null) return;
    await AppLanguage.set(chosen == system ? null : chosen);
  }

  /// Free export: the three newest notes, after saying so; Pro: all of them.
  Future<void> _export(BuildContext context) async {
    if (store.notes.isEmpty) {
      dsToast(context, tr(zh: '还没有笔记可以导出', en: 'No notes to export yet'), long: true);
      return;
    }
    if (!store.pro && store.notes.length > 3) {
      final c = DsColors.of(context);
      final go = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr(zh: '免费版导出最近 3 条', en: 'Free export: 3 newest notes')),
          content: Text(tr(
            zh: '免费版一次导出最近 3 条笔记，Pro 一次导出全部 ${store.notes.length} 条。',
            en: 'The free plan exports the 3 newest notes. Pro exports all ${store.notes.length} at once.',
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr(zh: '取消', en: 'Cancel'), style: sys(16, FontWeight.w500, color: c.muted))),
            TextButton(onPressed: () => Navigator.pop(ctx, 'pro'), child: Text(tr(zh: '了解 Pro', en: 'See Pro'))),
            TextButton(onPressed: () => Navigator.pop(ctx, 'three'), child: Text(tr(zh: '导出 3 条', en: 'Export 3'))),
          ],
        ),
      );
      if (!context.mounted || go == null) return;
      if (go == 'pro') {
        await showPaywall(context);
        return;
      }
    }
    final notes = store.pro ? store.notes : store.notes.take(3).toList();
    final all = notes.map((n) => '## ${n.title}\n${formatFullStamp(n.createdAt)}\n\n${n.text}').join('\n\n---\n\n');
    if (!context.mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(ShareParams(
      text: all,
      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget icon(IconData i) => Icon(i, color: c.ink, size: 24);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '设置', en: 'Settings')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([store, controller, DictationEnginePref.current, DictationLanguage.override]),
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            children: [
              _ProCard(store: store),
              const SizedBox(height: 6),
              ValueListenableBuilder<String?>(
                valueListenable: AppLanguage.override,
                builder: (context, code, _) => DsRow(
                  title: tr(zh: '语言', en: 'Language'),
                  subtitle: AppLanguage.label(code),
                  trailing: icon(Icons.language),
                  onTap: () => _pickLanguage(context, code),
                ),
              ),
              DsRow(
                title: tr(zh: '隐私政策', en: 'Privacy policy'),
                subtitle: tr(zh: '数据只留在这台手机上', en: 'Your data stays on this device'),
                trailing: icon(Icons.lock_outline),
                onTap: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy'), Branding.privacyPolicy),
              ),
              DsRow(
                title: tr(zh: '离线听写是怎么做到的', en: 'How offline dictation works'),
                subtitle: tr(zh: '录音从不上传', en: 'Audio is never uploaded'),
                trailing: icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HowItWorksScreen())),
              ),
              DsRow(
                title: tr(zh: '导出全部笔记', en: 'Export all notes'),
                subtitle: tr(zh: '${store.notes.length} 条笔记 · 文本导出', en: '${store.notes.length} ${store.notes.length == 1 ? 'note' : 'notes'} · text export'),
                trailing: icon(Icons.chevron_right),
                onTap: () => _export(context),
              ),
              DsRow(
                title: tr(zh: '转写引擎', en: 'Transcription engine'),
                subtitle: _engineStatus(),
                trailing: icon(Icons.chevron_right),
                onTap: () => openPrefs(context, controller),
              ),
              DsRow(
                title: tr(zh: '听写语言', en: 'Dictation language'),
                subtitle: DictationLanguage.currentLabel(),
                trailing: icon(Icons.chevron_right),
                onTap: () => openPrefs(context, controller),
              ),
              DsRow(
                title: tr(zh: '给我们评分', en: 'Rate this app'),
                trailing: icon(Icons.star_outline),
                // Opens the App Store review page; no reward, no fake stars.
                onTap: () => InAppReview.instance.openStoreListing(appStoreId: Branding.appStoreId),
              ),
              DsRow(
                title: tr(zh: '恢复购买', en: 'Restore purchases'),
                subtitle: store.pro ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked') : null,
                trailing: icon(Icons.restore),
                onTap: () => PurchaseService.instance.restore(),
              ),
              DsRow(
                title: tr(zh: '关于', en: 'About'),
                subtitle: tr(zh: '${Branding.appName} · 版本 ${Branding.version}', en: '${Branding.appName} · Version ${Branding.version}'),
                trailing: icon(Icons.info_outline),
                onTap: () => openTextPage(context, tr(zh: '关于', en: 'About'), Branding.aboutText),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The engine plus whether it can run right now, so the promise in the
  /// store listing is checkable from inside the app.
  String _engineStatus() {
    final e = DictationEnginePref.current.value;
    if (e == DictationEngine.whisper) {
      return tr(zh: '${engineShort(e)} · 内置 ${WhisperEngine.modelSizeMb} MB 模型', en: '${engineShort(e)} · bundled ${WhisperEngine.modelSizeMb} MB model');
    }
    final caps = controller.capabilities;
    final state = caps == null
        ? tr(zh: '检测中', en: 'checking')
        : caps.ready
            ? tr(zh: '可用', en: 'ready')
            : tr(zh: '当前语言未就绪', en: 'not ready for this language');
    return tr(zh: '系统设备端 · $state', en: 'System on-device · $state');
  }
}

class _ProCard extends StatelessWidget {
  const _ProCard({required this.store});
  final NoteStore store;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.card),
        border: Border.all(color: c.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('EchoJot Pro', style: display(30, FontWeight.w500, color: c.ink))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
            child: store.pro
                ? Text(tr(zh: '已解锁', en: 'Unlocked'), style: sys(14, FontWeight.w700, color: c.accent))
                : ProPriceText(fallback: r'$4.99', style: sys(14, FontWeight.w700, color: c.accent, tabular: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          store.pro
              ? tr(zh: '笔记不限数量，可以整本导出。谢谢支持。', en: 'Unlimited notes and full export. Thank you.')
              : tr(zh: '笔记不限数量，所有文字一次导出。', en: 'Unlimited notes and export all your writing.'),
          style: sys(16, FontWeight.w400, height: 22, color: c.muted),
        ),
        if (!store.pro)
          Transform.translate(
            offset: const Offset(-6, 0),
            child: DsLink(label: tr(zh: '了解 Pro', en: 'Explore Pro'), trailingIcon: Icons.chevron_right, onPressed: () => showPaywall(context)),
          )
        else
          const SizedBox(height: 8),
      ]),
    );
  }
}

/// The page that backs the privacy claim.
class HowItWorksScreen extends StatelessWidget {
  const HowItWorksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sections = <(IconData, String, String)>[
      (
        Icons.phone_android,
        tr(zh: '转写在你的手机上完成', en: 'Transcribed on your phone'),
        // Platform-split on purpose: naming the other platform inside the
        // app is an App Store rejection (guideline 2.3.10).
        DictationService.needsSpeechPermission
            ? tr(
                zh: '两种引擎,都只在本机运行:「设备端」把声音交给 iOS 内置的设备端语音识别,'
                    '边说边出字;「Whisper 离线」用随应用打包的 Whisper 语音模型'
                    '(约 ${WhisperEngine.modelSizeMb} MB,安装时已包含,不会下载),'
                    '在你停止后转写。听写从不联网——声音和文字都不出这台手机(只有购买与评分会用到 App Store)。',
                en: 'Two engines, both running only on this phone: "On-device" hands your speech to iOS\'s built-in on-device '
                    'recognition and types as you speak; "Whisper offline" uses a '
                    'Whisper speech model bundled inside the app (~'
                    '${WhisperEngine.modelSizeMb} MB, included at install, never '
                    'downloaded) and transcribes after you stop. Dictation never '
                    'goes online — neither audio nor text leaves this device '
                    '(only purchases and the rating link use the App Store).',
              )
            : tr(
                zh: '两种引擎,都只在本机运行:「设备端」把声音交给系统内置的「设备端语音识别」'
                    '(Android 12 及以上提供),边说边出字;「Whisper 离线」用随应用打包的 '
                    'Whisper 语音模型(约 ${WhisperEngine.modelSizeMb} MB,安装时已包含,'
                    '不会下载),在你停止后转写。应用没有网络权限——声音和文字都不出这台手机。',
                en: 'Two engines, both running only on this phone: "On-device" hands your speech to the system\'s built-in '
                    'on-device recognition (Android 12+) and types as you speak; '
                    '"Whisper offline" uses a Whisper speech model bundled inside '
                    'the app (~${WhisperEngine.modelSizeMb} MB, included at '
                    'install, never downloaded) and transcribes after you stop. '
                    'The app holds no network permission — neither audio nor text '
                    'leaves this device.',
              ),
      ),
      (
        Icons.mic_off_outlined,
        tr(zh: '录音怎么处理', en: 'What happens to the audio'),
        tr(
          zh: '系统识别只能边说边听、读不了文件,所以那条路完全不写音频。'
              'Whisper 需要一段完整的录音:录音以临时文件存在应用私有目录,'
              '转写一结束就删除,不会出现在任何相册或文件里。两条路都不会留下录音。',
          en: 'The system recognizer only listens live and cannot read a file, so '
              'that path writes no audio at all. Whisper needs the whole '
              'recording: it is held as a temporary file in the app\'s private '
              'folder and deleted the moment transcription ends — it never shows '
              'up in any gallery or file browser. Neither path keeps a recording.',
        ),
      ),
      (
        Icons.auto_fix_high_outlined,
        tr(zh: '标点从哪来', en: 'Where punctuation comes from'),
        tr(
          zh: '系统识别器通常不带标点,应用用本地规则给每句补句号、英文自动首字母大写;'
              'Whisper 自己会断句加标点。听错的地方在笔记页可以直接改。',
          en: 'System recognizers usually return no punctuation, so the app adds '
              'sentence endings locally and capitalises Latin sentences; Whisper '
              'punctuates by itself. Anything misheard can be fixed on the note '
              'screen.',
        ),
      ),
      (
        Icons.shield_outlined,
        tr(zh: '不可用时会明说,不偷偷联网', en: 'Honest when unavailable'),
        DictationService.needsSpeechPermission
            ? tr(
                zh: '如果 iOS 的离线听写没开启、或当前语言没有离线识别,应用会告诉你怎么处理,'
                    '并提供「改用 Whisper 离线」——绝不会为了「能用」改成联网识别。'
                    '系统识别的语种取决于 iOS 提供了哪些离线语言;Whisper 自带近百种语言。',
                en: 'If offline dictation is switched off, or the current language '
                    'has no offline recognition, the app tells you what to do and '
                    'offers "Use Whisper offline" — it never switches to online '
                    'recognition just to appear to work. The system engine\'s '
                    'languages are the offline ones iOS provides; Whisper brings '
                    '~100 languages of its own.',
              )
            : tr(
                zh: '如果系统里没装设备端语言包,应用会告诉你去哪里下载,并提供「改用 Whisper 离线」'
                    '——绝不会为了「能用」改成联网识别。系统识别的语种取决于系统装了哪些语言包;'
                    'Whisper 自带近百种语言。',
                en: 'If no on-device language pack is installed, the app tells you '
                    'where to get one and offers "Use Whisper offline" — it never '
                    'switches to online recognition just to appear to work. The '
                    'system engine\'s languages depend on the packs your system '
                    'has; Whisper brings ~100 languages of its own.',
              ),
      ),
      (
        Icons.code,
        tr(zh: '开源组件', en: 'Open-source components'),
        tr(
          zh: 'Whisper 引擎基于 whisper.cpp(MIT 许可)与 OpenAI Whisper 模型权重(MIT);'
              '音频格式处理使用 FFmpeg(LGPL v3)。这些组件同样只在本机运行。',
          en: 'The Whisper engine is built on whisper.cpp (MIT licence) and the '
              'OpenAI Whisper model weights (MIT); audio format handling uses '
              'FFmpeg (LGPL v3). These components, too, run only on this phone.',
        ),
      ),
    ];

    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '离线听写原理', en: 'How it works')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: [
            for (final (icon, lead, body) in sections)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 20),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.only(top: 4), child: Icon(icon, size: 22, color: c.accent)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(lead, style: display(22, FontWeight.w500, height: 28, color: c.ink)),
                      const SizedBox(height: 8),
                      Text(body, style: sys(15, FontWeight.w400, height: 22, color: c.ink)),
                    ]),
                  ),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}
