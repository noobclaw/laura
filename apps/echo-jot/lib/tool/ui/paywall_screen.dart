import 'package:flutter/material.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../note.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'wave.dart';

/// Free tier: this many notes. Reading, copying and exporting existing notes
/// stay available at the limit; nothing is ever discarded.
const int freeNoteLimit = 30;

/// True if the user may start another note; at the limit the paywall says
/// why. A purchase made there lets dictation start straight away.
Future<bool> checkNoteQuota(BuildContext context, NoteStore store) async {
  if (store.pro || store.notes.length < freeNoteLimit) return true;
  await showPaywall(context,
      reason: tr(
        zh: '免费版可保存 $freeNoteLimit 条笔记，你已经用满了。已有的笔记照常阅读、复制和导出。',
        en: 'The free plan keeps $freeNoteLimit notes and yours are full. Existing notes can still be read, copied and exported.',
      ));
  return store.pro;
}

/// Full-screen paywall with the store's own localized price ($4.99 only
/// until the store answers). The Pro flag is flipped by PurchaseService's
/// onUnlocked (main.dart), so restores arrive the same way.
Future<void> showPaywall(BuildContext context, {String? reason}) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => PaywallScreen(reason: reason),
  ));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, this.reason});
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget benefit(String t, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.check, size: 22, color: c.ink)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: sys(17, FontWeight.w600, height: 24, color: c.ink)),
                const SizedBox(height: 4),
                Text(s, style: sys(15, FontWeight.w400, height: 21, color: c.muted)),
              ]),
            ),
          ]),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: const DsTopBar(close: true),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SizedBox(height: 18),
                Text(tr(zh: '值得留下的念头', en: 'An idea worth keeping'), style: display(30, FontWeight.w500, color: c.ink)),
                Container(width: 2, height: 28, margin: const EdgeInsets.only(top: 6), color: c.accent),
                const VoiceLine(levels: [], demo: true, height: 40),
              ]),
            ),
            const SizedBox(height: 40),
            Text(tr(zh: 'EchoJot Pro', en: 'EchoJot Pro'), style: display(48, FontWeight.w500, height: 54, color: c.ink)),
            const SizedBox(height: 8),
            Text(reason ?? tr(zh: '给你的想法多留些地方。', en: 'More room for the way you think.'),
                style: sys(17, FontWeight.w400, height: 24, color: c.muted)),
            const SizedBox(height: 28),
            benefit(tr(zh: '每个念头都留下', en: 'Keep every spoken thought'),
                tr(zh: '笔记不限数量，免费版 $freeNoteLimit 条。', en: 'Unlimited notes instead of the free $freeNoteLimit.')),
            benefit(tr(zh: '整本导出', en: 'Export your complete notebook'),
                tr(zh: '所有笔记合成一份文本导出。', en: 'All notes together in one text export.')),
            benefit(tr(zh: '两种引擎都离线', en: 'Stay offline with either engine'),
                tr(zh: '设备端识别和 Whisper 都照常可用。', en: 'On-device and Whisper remain available.')),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(zh: '一次买断', en: 'One-time purchase'), style: sys(17, FontWeight.w400, color: c.ink)),
                  const SizedBox(height: 2),
                  Text(tr(zh: '不是订阅', en: 'No subscription'), style: sys(15, FontWeight.w400, color: c.muted)),
                ]),
              ),
              ProPriceText(fallback: r'$4.99', style: display(44, FontWeight.w500, color: c.ink, tabular: true)),
            ]),
            const SizedBox(height: 26),
            DsButton(
              label: tr(zh: '解锁 Pro', en: 'Unlock Pro'),
              onPressed: () {
                Navigator.of(context).pop();
                PurchaseService.instance.buyPro();
              },
            ),
            const SizedBox(height: 10),
            Center(
              child: DsLink(
                label: tr(zh: '恢复购买', en: 'Restore purchases'),
                color: c.muted,
                onPressed: () {
                  Navigator.of(context).pop();
                  PurchaseService.instance.restore();
                },
              ),
            ),
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              DsLink(
                  label: tr(zh: '隐私政策', en: 'Privacy policy'),
                  color: c.muted,
                  onPressed: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy'), Branding.privacyPolicy)),
              const SizedBox(width: 16),
              DsLink(
                  label: tr(zh: '使用条款', en: 'Terms of use'),
                  color: c.muted,
                  onPressed: () => openTextPage(context, tr(zh: '使用条款', en: 'Terms of use'), termsText())),
            ]),
          ],
        ),
      ),
    );
  }
}

String termsText() => tr(
      zh: '本 App 的使用受 Apple 标准最终用户许可协议（EULA）约束：\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro 为一次性购买，不是订阅；在同一 Apple 账号下可随时「恢复购买」。',
      en: 'Use of this app is governed by Apple’s Standard End User License Agreement (EULA):\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro is a one-time purchase, not a subscription. Use Restore purchases on the same Apple account at any time.',
    );

void openTextPage(BuildContext context, String title, String body) {
  Navigator.of(context).push(MaterialPageRoute(builder: (ctx) {
    final c = DsColors.of(ctx);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: title),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: SelectableText(body.trim(), style: DsText.body(c).copyWith(height: 1.55)),
        ),
      ),
    );
  }));
}
