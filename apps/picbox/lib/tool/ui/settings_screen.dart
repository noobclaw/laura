import 'dart:io';

import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../engine/output.dart';
import '../engine/resize_math.dart';
import '../pro.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';

/// Settings in the required order: Pro → Language → Privacy → app controls
/// (temporary files, open-source credits) → Rate → Restore → About.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.store});
  final PicboxStore store;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Future<int> _temp = _tempBytes();

  static Future<int> _tempBytes() async {
    try {
      final root = await WorkDirs.root();
      if (!await root.exists()) return 0;
      var total = 0;
      await for (final e in root.list(recursive: true)) {
        if (e is File) total += await e.length();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _pickLanguage(String? current) async {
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

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final store = widget.store;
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
                  onTap: () => _pickLanguage(code),
                ),
              ),
              DsRow(
                title: tr(zh: '隐私政策', en: 'Privacy policy'),
                subtitle: tr(zh: '数据只留在这台设备上', en: 'Your data stays on this device'),
                trailing: icon(Icons.lock_outline),
                onTap: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy'), Branding.privacyPolicy),
              ),
              FutureBuilder<int>(
                future: _temp,
                builder: (context, snap) => DsRow(
                  title: tr(zh: '清理临时文件', en: 'Clear temporary files'),
                  subtitle: tr(
                    zh: '${formatBytes(snap.data ?? 0)} · 原图不受影响',
                    en: '${formatBytes(snap.data ?? 0)} · originals remain untouched',
                  ),
                  trailing: icon(Icons.chevron_right),
                  onTap: () async {
                    await WorkDirs.clearAll();
                    store.forgetLastResults();
                    if (!mounted) return;
                    setState(() {
                      _temp = _tempBytes();
                    });
                    dsToast(this.context, tr(zh: '已清理', en: 'Cleared'));
                  },
                ),
              ),
              DsRow(
                title: tr(zh: '开源致谢', en: 'Open-source credits'),
                subtitle: tr(zh: 'Apache 等开源许可的依赖', en: 'Apache-licensed dependencies'),
                trailing: icon(Icons.chevron_right),
                onTap: () => showLicensePage(context: context, applicationName: Branding.appName, applicationVersion: Branding.version),
              ),
              DsRow(
                title: tr(zh: '给我们评分', en: 'Rate this app'),
                trailing: icon(Icons.star_outline),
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
  final PicboxStore store;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.card),
        border: Border.all(color: c.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(tr(zh: '图片万能箱 Pro', en: 'PicWorks Pro'), style: display(21, FontWeight.w600, color: c.ink))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            color: c.soft,
            child: store.pro
                ? Text(tr(zh: '已解锁', en: 'Unlocked'), style: sys(12, FontWeight.w700, color: c.accent))
                : ProPriceText(fallback: kProFallbackPrice, style: sys(12, FontWeight.w700, color: c.accent, tabular: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          tr(zh: '不限张数批处理、转成 WebP 和水印预设。', en: 'Unlimited batches, converting to WebP and watermark presets.'),
          style: sys(14, FontWeight.w400, height: 20, color: c.muted),
        ),
        if (!store.pro) ...[
          const SizedBox(height: 4),
          Transform.translate(
            offset: const Offset(-6, 0),
            child: DsLink(
              label: tr(zh: '了解 Pro', en: 'Explore Pro'),
              trailingIcon: Icons.chevron_right,
              onPressed: () => showProSheet(context),
            ),
          ),
        ] else
          const SizedBox(height: 8),
      ]),
    );
  }
}
