import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../models.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'paywall_screen.dart';
import 'projects_screen.dart';

/// Settings in the required order: Pro → Language → Privacy → app controls
/// (coordinates, altitude, projects, how the stamp works) → Rate → Restore →
/// About.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});
  final FieldStampStore store;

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

  Future<void> _pickCoords(BuildContext context) async {
    final c = DsColors.of(context);
    final f = await dsSheet<CoordFormat>(
      context,
      title: tr(zh: '坐标格式', en: 'Coordinate format'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        DsRow(
          title: tr(zh: '十进制度', en: 'Decimal degrees'),
          subtitle: '37.806400, -122.474700',
          trailing: store.coordFormat == CoordFormat.decimal ? Icon(Icons.check, color: c.accent) : null,
          onTap: () => Navigator.pop(ctx, CoordFormat.decimal),
        ),
        DsRow(
          title: store.pro ? tr(zh: '度分秒', en: 'Degrees, minutes, seconds') : tr(zh: '度分秒（Pro）', en: 'Degrees, minutes, seconds (Pro)'),
          subtitle: "37°48'23.0\"N  122°28'29.9\"W",
          trailing: store.coordFormat == CoordFormat.dms
              ? Icon(Icons.check, color: c.accent)
              : store.pro
                  ? null
                  : Icon(Icons.lock_outline, color: c.muted),
          onTap: () => Navigator.pop(ctx, CoordFormat.dms),
        ),
      ]),
    );
    if (f == null || !context.mounted) return;
    if (f == CoordFormat.dms && !store.pro) {
      await showPaywall(context, store, reason: tr(zh: '度分秒坐标是 Pro 功能。', en: 'DMS coordinates are part of Pro.'));
      if (!store.pro) return;
    }
    store.setCoordFormat(f);
  }

  Future<void> _pickAltitude(BuildContext context) async {
    final c = DsColors.of(context);
    final u = await dsSheet<AltUnit>(
      context,
      title: tr(zh: '海拔单位', en: 'Altitude unit'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        for (final (unit, label) in [(AltUnit.meters, tr(zh: '米', en: 'Metres')), (AltUnit.feet, tr(zh: '英尺', en: 'Feet'))])
          DsRow(
            title: label,
            trailing: store.altUnit == unit ? Icon(Icons.check, color: c.accent) : null,
            onTap: () => Navigator.pop(ctx, unit),
          ),
      ]),
    );
    if (u != null) store.setAltUnit(u);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget icon(IconData i) => Icon(i, color: c.ink, size: 22);
    void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '设置', en: 'Settings')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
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
                title: tr(zh: '坐标格式', en: 'Coordinate format'),
                subtitle: store.coordFormat == CoordFormat.decimal
                    ? tr(zh: '十进制度 · 度分秒需 Pro', en: 'Decimal degrees · DMS with Pro')
                    : tr(zh: '度分秒', en: 'Degrees, minutes, seconds'),
                trailing: icon(Icons.chevron_right),
                onTap: () => _pickCoords(context),
              ),
              DsRow(
                title: tr(zh: '海拔单位', en: 'Altitude unit'),
                subtitle: store.altUnit == AltUnit.meters ? tr(zh: '米', en: 'Metres') : tr(zh: '英尺', en: 'Feet'),
                trailing: icon(Icons.chevron_right),
                onTap: () => _pickAltitude(context),
              ),
              DsRow(
                title: tr(zh: '项目', en: 'Projects'),
                subtitle: tr(zh: '${store.projects.length} 个项目', en: store.projects.length == 1 ? '1 project' : '${store.projects.length} projects'),
                trailing: icon(Icons.chevron_right),
                onTap: () => push(ProjectsScreen(store: store)),
              ),
              DsRow(
                title: tr(zh: '水印是怎么烧进去的', en: 'How the stamp works'),
                subtitle: tr(zh: '拍摄数据直接写进像素', en: 'Captured data is burned into pixels'),
                trailing: icon(Icons.chevron_right),
                onTap: () => push(const HowItWorksScreen()),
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
  final FieldStampStore store;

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
          Expanded(child: Text('SiteStamp Pro', style: display(22, FontWeight.w700, color: c.ink))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
            child: store.pro
                ? Text(tr(zh: '已解锁', en: 'Unlocked'), style: sys(12, FontWeight.w700, color: c.accent))
                : ProPriceText(fallback: r'$6.99', style: sys(12, FontWeight.w700, color: c.accent, tabular: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          store.pro
              ? tr(zh: '报告、多个项目、无角标。谢谢支持。', en: 'Reports, unlimited projects and no corner tag. Thank you.')
              : tr(zh: '报告、多个项目、去掉角标。', en: 'Reports, unlimited projects and no corner tag.'),
          style: sys(15, FontWeight.w400, height: 21, color: c.muted),
        ),
        if (!store.pro)
          Transform.translate(
            offset: const Offset(-6, 0),
            child: DsLink(label: tr(zh: '了解 Pro', en: 'Explore Pro'), trailingIcon: Icons.chevron_right, onPressed: () => showPaywall(context, store)),
          )
        else
          const SizedBox(height: 8),
      ]),
    );
  }
}

class HowItWorksScreen extends StatelessWidget {
  const HowItWorksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final body = tr(
      zh: '''
SiteStamp 把每张照片都变成一份小小的现场证据。

按下快门时,应用会读取设备的 GPS(经纬度、海拔和精度)、磁力计方位和当前时间,连同项目名一起直接烧入照片的像素里。因为水印是在拍摄瞬间合成的(不是事后叠加),照片本身就承载着这份记录。

这些数值也会随每张照片一起保存,之后可以导出 PDF 巡检报告或 CSV 台账。拍摄时间(含时区)和 GPS 位置还会写进照片的 EXIF 信息,相册和地图应用可以直接读出拍摄地点。

拍出好水印的小技巧:
• 在户外给 GPS 几秒钟时间,让精度(显示为 ±米)达到理想值。
• 如果方位看起来不对,把手机按"8"字形晃动以校准罗盘。
• 海拔来自 GPS,可能有波动,仅供参考。

隐私:一切都在本机完成。SiteStamp 不申请网络权限——你的照片和坐标永远不会离开你的手机。
''',
      en: '''
SiteStamp turns every photo into a small piece of field evidence.

When you tap the shutter, the app reads your device's GPS (latitude, longitude, altitude and accuracy), the magnetometer bearing, and the current time — then burns them, together with the project name, directly into the photo's pixels. Because the stamp is composited at the moment of capture (not added afterward), the image itself carries the record.

The same values are also saved alongside each photo so you can export a PDF inspection report or a CSV ledger later. The capture time (with its time zone) and the GPS position are also written into the photo's EXIF data, so photo and map apps can place it.

Tips for good stamps:
• Give the GPS a few seconds outdoors to reach good accuracy (shown as ±metres).
• Move the phone in a figure-8 to calibrate the compass if the bearing looks off.
• Altitude comes from GPS and can vary; treat it as approximate.

Privacy: everything happens on this device. SiteStamp requests no network permission — your photos and coordinates never leave your phone.
''',
    );
    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '水印是怎么烧进去的', en: 'How the stamp works')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          child: Text(body.trim(), style: DsText.body(c).copyWith(height: 1.55)),
        ),
      ),
    );
  }
}
