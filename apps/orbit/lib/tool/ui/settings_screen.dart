import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../store.dart';
import 'import_screen.dart';
import 'passes_screen.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'paywall_screen.dart';

/// Settings in the required order: Pro → Language → Privacy → app controls
/// (passes you can't see, forecast window, orbital data) → Rate → Restore →
/// About.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});
  final OrbitStore store;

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

  Future<void> _pickWindow(BuildContext context) async {
    final c = DsColors.of(context);
    const all = [1, 2, 3, 5, 7, 10];
    final d = await dsSheet<int>(
      context,
      title: tr(zh: '预报范围', en: 'Forecast window'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        for (final n in all)
          DsRow(
            title: tr(zh: '$n 天', en: n == 1 ? '1 day' : '$n days'),
            subtitle: n > store.maxWindowDays ? 'Pro' : null,
            trailing: n == store.windowDays
                ? Icon(Icons.check, color: c.accent)
                : n > store.maxWindowDays
                    ? Icon(Icons.lock_outline, color: c.muted)
                    : null,
            onTap: () => Navigator.pop(ctx, n),
          ),
      ]),
    );
    if (d == null || !context.mounted) return;
    if (d > store.maxWindowDays) {
      await showPaywall(context, store, reason: tr(zh: '超过 ${OrbitStore.freeWindowDays} 天的预报是 Pro 功能。', en: 'Forecasts longer than ${OrbitStore.freeWindowDays} days are part of Pro.'));
      if (d > store.maxWindowDays) return;
    }
    await store.setWindowDays(d);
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
          listenable: store,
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
                title: tr(zh: '包含看不见的过境', en: 'Include passes you can’t see'),
                subtitle: store.pro
                    ? (store.includeDarkPasses ? tr(zh: '开 · 地影和白天的过境也列出', en: 'On · eclipsed and daylight passes listed') : tr(zh: '关', en: 'Off'))
                    : tr(zh: '关 · Pro', en: 'Off · Pro'),
                trailing: Switch.adaptive(
                  value: store.pro && store.includeDarkPasses,
                  onChanged: (v) => store.pro ? store.setIncludeDarkPasses(v) : showPaywall(context, store),
                ),
              ),
              DsRow(
                title: tr(zh: '预报范围', en: 'Forecast window'),
                subtitle: store.pro
                    ? tr(zh: '${store.windowDays} 天', en: '${store.windowDays} ${store.windowDays == 1 ? 'day' : 'days'}')
                    : tr(zh: '${store.windowDays} 天 · Pro 最长 10 天', en: '${store.windowDays} ${store.windowDays == 1 ? 'day' : 'days'} · longer with Pro'),
                trailing: icon(Icons.chevron_right),
                onTap: () => _pickWindow(context),
              ),
              DsRow(
                title: tr(zh: '轨道数据', en: 'Orbital data'),
                subtitle: tr(zh: '历元 ${epochAge(store.catalogAgeDays)}', en: 'Epoch ${epochAge(store.catalogAgeDays)}'),
                trailing: icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ImportScreen(store: store))),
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
}

class _ProCard extends StatelessWidget {
  const _ProCard({required this.store});
  final OrbitStore store;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.card),
        border: Border.all(color: c.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('Orbit Pro', style: display(22, FontWeight.w600, color: c.ink)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
            child: store.pro
                ? Text(tr(zh: '已解锁', en: 'Unlocked'), style: sys(14, FontWeight.w700, color: c.accent))
                : ProPriceText(fallback: r'$3.99', style: sys(14, FontWeight.w700, color: c.accent, tabular: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          store.pro
              ? tr(zh: '完整目录、更长的预报、导入 TLE。谢谢支持。', en: 'Full catalogue, longer forecasts and imported TLEs. Thank you.')
              : tr(zh: '完整目录、更长的预报和导入的 TLE。', en: 'Full catalogue, longer forecasts and imported TLEs.'),
          style: sys(16, FontWeight.w400, height: 22, color: c.muted),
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
          const SizedBox(height: 6),
      ]),
    );
  }
}
