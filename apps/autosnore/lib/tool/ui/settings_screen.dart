import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../export.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'format.dart';
import 'paywall_screen.dart';

String howItWorksText() => tr(
            zh: '记录时,AutoSnore 通过麦克风持续测量声音的响度(不保存任何音频),'
                '当响度明显高于房间的背景噪音并持续一小段时间,就记为一次「鼾声/响声」事件。\n\n'
                '早晨你会看到:整夜的鼾声次数、鼾声指数(每小时次数)、鼾声占比、'
                '最响时刻,以及一条整夜事件时间线。规律出现的响声更可能是持续打鼾,'
                '零散的更像偶发环境噪音。\n\n'
                '全程离线:应用没有网络权限,声音只在你的手机上分析,'
                '数据不会上传到任何服务器。\n\n'
                '这是一个记录与自我观察工具,不用于任何医疗诊断。持续打鼾或呼吸暂停请咨询医生。',
            en: 'While recording, AutoSnore continuously measures how loud the '
                'sound is through the microphone (no audio is ever saved). When '
                'the loudness rises clearly above the room\'s background noise '
                'for a short while, it is logged as one snore / noise event.\n\n'
                'In the morning you see: the number of snore events, the snore '
                'index (events per hour), the share of the night spent snoring, '
                'the loudest moment, and a timeline of the events across the night. '
                'Rhythmic events are more likely real snoring; scattered ones '
                'are more likely occasional ambient noise.\n\n'
                'Fully offline: the app has no network permission, sound is '
                'analysed only on your phone, and nothing is uploaded to any '
                'server.\n\n'
                'This is a recording and self-observation tool, not for any '
                'medical diagnosis. See a doctor about persistent snoring or '
                'sleep apnea.',
          );

/// Settings in the required order: Pro → Language → Privacy → app controls
/// (sensitivity, how detection works, CSV) → Rate → Restore → About.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});
  final AutoSnoreStore store;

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

  Future<void> _csv(BuildContext context) async {
    if (!store.pro) {
      await showPaywall(context, store, reason: tr(zh: 'CSV 导出是 Pro 功能。', en: 'CSV export is part of Pro.'));
      if (!store.pro) return;
    }
    if (store.sessions.isEmpty) {
      if (context.mounted) dsToast(context, tr(zh: '还没有可以导出的夜晚。', en: 'No nights to export yet.'), long: true);
      return;
    }
    final ok = await shareTrendCsv(store.sessions.reversed.toList());
    if (!ok && context.mounted) dsToast(context, tr(zh: '导出失败,请重试。', en: 'Export failed. Please try again.'), long: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget icon(IconData i) => Icon(i, color: c.ink, size: 22);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '设置', en: 'Settings')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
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
              _Sensitivity(store: store),
              DsRow(
                title: tr(zh: '检测原理', en: 'How detection works'),
                subtitle: tr(zh: '在本机分析响度与事件', en: 'On-device loudness and event analysis'),
                trailing: icon(Icons.chevron_right),
                onTap: () => openTextPage(context, tr(zh: '检测原理', en: 'How detection works'), howItWorksText()),
              ),
              DsRow(
                title: tr(zh: '导出 CSV', en: 'Export CSV'),
                subtitle: tr(zh: 'Pro · 每晚一行摘要', en: 'Pro · one summary row per night'),
                trailing: icon(Icons.chevron_right),
                onTap: () => _csv(context),
              ),
              DsRow(
                title: tr(zh: '给我们评分', en: 'Rate this app'),
                trailing: icon(Icons.star_outline),
                onTap: () async {
                  try {
                    await InAppReview.instance.openStoreListing(appStoreId: Branding.appStoreId);
                  } catch (e) {
                    if (context.mounted) {
                      dsToast(context, tr(zh: '无法打开 App Store,请稍后再试。', en: 'Could not open the App Store. Please try again later.'), long: true);
                    }
                  }
                },
              ),
              DsRow(
                title: tr(zh: '恢复购买', en: 'Restore purchases'),
                subtitle: store.pro ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked') : null,
                trailing: icon(Icons.restore),
                onTap: () => PurchaseService.instance.restore(),
              ),
              DsRow(
                title: tr(zh: '开源许可', en: 'Open-source licences'),
                trailing: icon(Icons.chevron_right),
                onTap: () => showLicensePage(context: context, applicationName: Branding.appName, applicationVersion: Branding.version),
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
}

/// Sensitivity: tracked locally while dragging, saved on release. Applies to
/// the next night and is stored with each night.
class _Sensitivity extends StatefulWidget {
  const _Sensitivity({required this.store});
  final AutoSnoreStore store;

  @override
  State<_Sensitivity> createState() => _SensitivityState();
}

class _SensitivityState extends State<_Sensitivity> {
  double? drag;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final v = drag ?? widget.store.sensitivity;
    return Container(
      padding: const EdgeInsets.only(top: 16, bottom: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(tr(zh: '灵敏度', en: 'Sensitivity'), style: display(16, FontWeight.w500, color: c.ink))),
          Text('${sensitivityWord(v)} · ${(v * 100).round()}%', style: sys(14, FontWeight.w400, color: c.ink, tabular: true)),
        ]),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            activeTrackColor: c.accent,
            inactiveTrackColor: c.soft,
            thumbColor: c.accent,
            overlayShape: SliderComponentShape.noOverlay,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Slider(
              value: v,
              semanticFormatterCallback: (x) => '${sensitivityWord(x)} ${(x * 100).round()}%',
              onChanged: (x) => setState(() => drag = x),
              onChangeEnd: (x) {
                widget.store.setSensitivity(x);
                setState(() => drag = null);
              },
            ),
          ),
        ),
        Row(children: [
          Expanded(child: Text(tr(zh: '只记明显打鼾', en: 'Clear snoring only'), style: DsText.caption(c))),
          Text(tr(zh: '较轻的声音也记', en: 'Fainter sounds too'), style: DsText.caption(c)),
        ]),
        const SizedBox(height: 4),
        Text(tr(zh: '从下一晚开始生效,并随每晚一起保存。', en: 'Applies from the next night and is saved with each night.'), style: DsText.caption(c)),
      ]),
    );
  }
}

class _ProCard extends StatelessWidget {
  const _ProCard({required this.store});
  final AutoSnoreStore store;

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
          Expanded(child: Text(tr(zh: '鼾声记录 Pro', en: 'AutoSnore Pro'), style: display(20, FontWeight.w500, color: c.ink))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(999)),
            child: store.pro
                ? Text(tr(zh: '已解锁', en: 'Unlocked'), style: sys(12, FontWeight.w700, color: c.accent))
                : ProPriceText(fallback: r'$3.99', style: sys(12, FontWeight.w700, color: c.accent, tabular: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          store.pro
              ? tr(zh: '完整历史、趋势与 CSV 导出已解锁。谢谢支持。', en: 'Unlimited history, trends and CSV export. Thank you.')
              : tr(zh: '完整历史、跨夜趋势与 CSV 导出。', en: 'Unlimited history, trends and CSV export.'),
          style: sys(15, FontWeight.w400, height: 21, color: c.muted),
        ),
        if (!store.pro) ...[
          const SizedBox(height: 4),
          Transform.translate(
            offset: const Offset(-6, 0),
            child: DsLink(
              label: tr(zh: '了解 Pro', en: 'Explore Pro'),
              trailingIcon: Icons.chevron_right,
              onPressed: () => showPaywall(context, store),
            ),
          ),
        ] else
          const SizedBox(height: 8),
      ]),
    );
  }
}
