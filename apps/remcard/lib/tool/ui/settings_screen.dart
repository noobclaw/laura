import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../fsrs.dart';
import '../store.dart';
import 'home_screen.dart';
import 'paywall_screen.dart';
import 'rc_tokens.dart';
import 'rc_widgets.dart';

/// Settings in the redesign order: Pro card → Language → Privacy policy →
/// app controls (target retention, how SRS works, import) → Rate this app →
/// Restore purchases → About.
class RcSettingsScreen extends StatelessWidget {
  const RcSettingsScreen({super.key, required this.store});

  final RemcardStore store;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    Widget row(String t, String? s, IconData icon, VoidCallback onTap) =>
        RcRow(title: t, subtitle: s, onTap: onTap, trailing: Icon(icon, size: 20, color: c.muted));
    return Scaffold(
      backgroundColor: c.bg,
      appBar: RcTopBar(title: tr(zh: '设置', en: 'Settings')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([store, AppLanguage.override]),
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              _ProCard(store: store),
              const SizedBox(height: 10),
              row(tr(zh: '语言', en: 'Language'), AppLanguage.label(AppLanguage.override.value), Icons.language,
                  () => pickLanguage(context)),
              row(tr(zh: '隐私政策', en: 'Privacy policy'), tr(zh: '数据只在本机', en: 'Your data stays on this device'),
                  Icons.lock_outline, () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy'), Branding.privacyPolicy)),
              _RetentionRow(store: store),
              row(tr(zh: '间隔重复原理', en: 'How spaced repetition works'), tr(zh: '下次复习是怎么排的', en: 'How your next review is chosen'),
                  Icons.chevron_right, () => openTextPage(context, tr(zh: '间隔重复原理', en: 'How spaced repetition works'), srsExplainText())),
              row(tr(zh: '导入牌组文件', en: 'Import a deck file'), 'CSV / TSV / Anki .apkg', Icons.chevron_right,
                  () => openImport(context, store)),
              row(tr(zh: '给我们评分', en: 'Rate this app'), null, Icons.star_outline,
                  () => InAppReview.instance.openStoreListing(appStoreId: Branding.appStoreId)),
              row(tr(zh: '恢复购买', en: 'Restore purchases'), null, Icons.restore, () => PurchaseService.instance.restore()),
              row(tr(zh: '关于', en: 'About'), '${Branding.appName} · ${tr(zh: '版本', en: 'Version')} ${Branding.version}',
                  Icons.info_outline, () => openTextPage(context, tr(zh: '关于', en: 'About'), Branding.aboutText)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProCard extends StatelessWidget {
  const _ProCard({required this.store});

  final RemcardStore store;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(RcRadius.card),
        border: Border.all(color: c.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Remcard Pro', style: RcText.item(c))),
          if (!store.pro)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(RcRadius.control)),
              child: ProPriceText(fallback: r'$4.99', style: sys(12, FontWeight.w600, color: c.accent)),
            ),
        ]),
        const SizedBox(height: 6),
        Text(
          store.pro
              ? tr(zh: '已解锁：牌组不限数量。谢谢支持。', en: 'Unlocked: unlimited decks. Thank you.')
              : tr(zh: '牌组不限数量，卡片一直不限。', en: 'Unlimited decks. Unlimited cards are always free.'),
          style: RcText.small(c).copyWith(fontSize: 14),
        ),
        if (!store.pro) RcLink(label: tr(zh: '了解 Pro', en: 'Explore Pro'), icon: Icons.chevron_right, onPressed: () => showPaywall(context)),
        if (store.pro) const SizedBox(height: 6),
      ]),
    );
  }
}

/// Inline target-retention slider (FSRS 80–95 %), with what it trades.
class _RetentionRow extends StatelessWidget {
  const _RetentionRow({required this.store});

  final RemcardStore store;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    final v = store.desiredRetention;
    return Container(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(tr(zh: '目标记忆保持率', en: 'Target retention'), style: sys(16, FontWeight.w600, color: c.ink))),
          Text('${(v * 100).round()}%', style: nunito(22, FontWeight.w700, color: c.accent, tabular: true)),
        ]),
        Slider(
          value: v,
          min: Fsrs.minRetention,
          max: Fsrs.maxRetention,
          divisions: ((Fsrs.maxRetention - Fsrs.minRetention) * 100).round(),
          label: '${(v * 100).round()}%',
          onChanged: store.previewRetention,
          onChangeEnd: store.setDesiredRetention,
        ),
        Row(children: [
          Expanded(child: Text(tr(zh: '${(Fsrs.minRetention * 100).round()}% · 复习更少', en: '${(Fsrs.minRetention * 100).round()}% · fewer reviews'), style: RcText.caption(c))),
          Text(tr(zh: '${(Fsrs.maxRetention * 100).round()}% · 记得更牢', en: '${(Fsrs.maxRetention * 100).round()}% · stronger recall'), style: RcText.caption(c)),
        ]),
      ]),
    );
  }
}

/// Follow the system language, or pin one; rebuilds the app at once.
Future<void> pickLanguage(BuildContext context) async {
  const system = '_system';
  final current = AppLanguage.override.value;
  final chosen = await rcSheet<String>(
    context,
    title: tr(zh: '语言', en: 'Language'),
    builder: (ctx) => Column(children: [
      for (final code in <String?>[null, ...AppLanguage.choices])
        RcRow(
          title: AppLanguage.label(code),
          trailing: code == current ? Icon(Icons.check, color: RcColors.of(ctx).accent) : null,
          onTap: () => Navigator.pop(ctx, code ?? system),
        ),
    ]),
  );
  if (chosen == null) return;
  await AppLanguage.set(chosen == system ? null : chosen);
}

String srsExplainText() => tr(
      zh: '''
Remcard 用 FSRS 算法安排复习——Anki 也已内置采用的开源间隔重复算法。

它给每张卡片记两个数:「稳定度」(记忆还能撑多少天)和「难度」(这张卡有多难记)。每次复习后,算法按你给的评价更新这两个数,再算出记忆刚好要降到目标保持率(默认 90%)的那一天,把卡片排在那天。

复习一张卡片后,你会给出 4 档评价:
• 重来 — 没记住,本轮稍后再问一次;稳定度大幅回落,过几天再来。
• 困难 — 勉强想起,间隔小幅增加,难度上调。
• 良好 — 顺利答对,间隔按正常节奏拉长。
• 简单 — 秒答,间隔拉得更长,难度下调。

和传统的 SM-2 相比,FSRS 会考虑你复习时离「要忘记」还有多远:拖了几天才复习却仍然记得,间隔会拉得更长;提前复习则增长有限。在公开的复习数据上,达到同样的记忆效果,FSRS 需要的复习次数比 SM-2 少 20–30%。

在设置里可以调「目标记忆保持率」(80%–95%):调低复习更少,调高记得更牢。

全部计算都在这台手机上完成,不联网。
''',
      en: '''
Remcard schedules reviews with FSRS, the open-source spaced-repetition algorithm built into Anki as well.

It tracks two numbers per card: stability (how many days the memory will hold) and difficulty (how hard the card is to keep). After each review the algorithm updates both from your grade, works out the day your recall would drop to the target retention (90% by default), and schedules the card for that day.

After reviewing a card, you grade it on four levels:
• Again — you forgot; it comes back later this session, stability falls sharply and it returns within days.
• Hard — barely recalled; the interval grows a little and difficulty goes up.
• Good — recalled correctly; the interval grows at the normal pace.
• Easy — instant recall; the interval grows more and difficulty goes down.

Unlike classic SM-2, FSRS accounts for how close you were to forgetting: recall a card days late and its interval grows more; review early and it grows less. On public review data FSRS reaches the same memory with 20–30% fewer reviews than SM-2.

Target retention (80–95%) is adjustable in Settings: lower means fewer reviews, higher means stronger memory.

Every calculation happens on this phone, offline.
''',
    );
