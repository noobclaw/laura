import 'dart:io';

import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../engine/output.dart';
import '../engine/picker.dart';
import '../models.dart';
import '../pro.dart';
import '../store.dart';
import 'capture_screen.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'frames_screen.dart';
import 'star_field.dart';
import 'widgets.dart';

/// Home: one line about the job, the night panel, Pick photos and the burst.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store});
  final AstroStore store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FrameImporter _importer = FrameImporter();
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    // Leftovers from a run that was interrupted (crash, force-quit). A
    // full-resolution 32-frame run leaves about a gigabyte behind.
    WorkDirs.clearAll();
  }

  Future<void> _pick() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final result = await _importer.pickFromLibrary(limit: widget.store.frameLimit);
      if (!mounted) return;
      if (result.error != null) {
        showNotice(
          context,
          result.error!,
          action: result.permissionDenied
              ? SnackBarAction(
                  label: tr(zh: '去设置', en: 'Settings'),
                  onPressed: openSystemSettings,
                )
              : null,
        );
        return;
      }
      // One snackbar, not one per file: showNotice hides the previous one, so
      // a loop would leave only the last reason on screen.
      if (result.skipped.isNotEmpty) {
        final shown = result.skipped.take(3).join('\n');
        final rest = result.skipped.length - 3;
        showNotice(
            context,
            rest > 0
                ? '$shown\n${tr(zh: '另有 $rest 张被跳过', en: '$rest more were skipped')}'
                : shown);
      }
      if (result.frames.isEmpty) return; // cancelled, or nothing usable
      if (result.frames.length < 2) {
        showNotice(
            context,
            tr(
              zh: '叠加至少需要 2 张同一场景的照片。',
              en: 'Stacking needs at least two photos of the same scene.',
            ));
        return;
      }
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => FramesScreen(
          store: widget.store,
          frames: result.frames,
          scratchDir: result.scratchDir,
        ),
      ));
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final store = widget.store;
    Widget step(String n, String title, String body) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 26, child: Text(n, style: display(20, FontWeight.w600, color: c.accent, tabular: true))),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: sys(15, FontWeight.w600, color: c.ink)),
                Text(body, style: sys(13, FontWeight.w400, height: 19, color: c.muted)),
              ]),
            ),
          ]),
        );
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        // Read inside the builder: recordLast() notifies, and the outer build
        // does not rerun for it.
        final kept = store.last;
        // A missing file (cleared storage) shows the illustration, labelled
        // as one, never a drawing captioned as the user's stack.
        final last = kept != null && File(kept.imagePath).existsSync() ? kept : null;
        return Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                children: [
                  Row(children: [
                    Expanded(child: Text('AstroPile', style: display(26, FontWeight.w600, color: c.ink))),
                    IconButton(
                      tooltip: tr(zh: '设置', en: 'Settings'),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store))),
                      icon: Icon(Icons.more_horiz, color: c.muted),
                    ),
                  ]),
                  const SizedBox(height: 18),
                  Text(tr(zh: '一片星空，少一点噪点。', en: 'One sky. Less noise.'), style: display(44, FontWeight.w600, height: 48, color: c.ink)),
                  const SizedBox(height: 8),
                  Text(tr(zh: '找星点 → 对齐 → 叠加，全在这台手机上。', en: 'Find stars → Align → Stack, on this device'), style: sys(13, FontWeight.w400, color: c.muted)),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(DsRadius.card),
                    child: SizedBox(
                      height: 210,
                      child: Stack(fit: StackFit.expand, children: [
                        const DecoratedBox(decoration: BoxDecoration(color: Color(0xFF1B2023))),
                        if (last != null)
                          Image.file(
                            File(last.imagePath),
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            errorBuilder: (_, _, _) => const StarField(seed: 7, density: 1.1),
                          )
                        else
                          const StarField(seed: 7, density: 1.1),
                        Positioned(
                          right: 10,
                          top: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: const Color(0x99232729), borderRadius: BorderRadius.circular(DsRadius.control)),
                            child: Text(last != null ? tr(zh: '最近一次叠加', en: 'Latest stack') : tr(zh: '示意图', en: 'Illustration'), style: sys(10, FontWeight.w500, color: const Color(0xFFB4C0C3))),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            color: const Color(0xCC232729),
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(
                                last != null
                                    ? tr(zh: '叠加 ${last.used} 张 · 丢弃 ${last.dropped} 张', en: '${last.used} stacked · ${last.dropped} dropped')
                                    : store.stackedCount == 0
                                    ? tr(zh: '你的第一张叠加图会在这里', en: 'Your first stack appears here')
                                    : tr(zh: '已完成 ${store.stackedCount} 次叠加', en: '${store.stackedCount} ${store.stackedCount == 1 ? 'stack' : 'stacks'} made on this phone'),
                                style: sys(14, FontWeight.w500, color: Colors.white),
                              ),
                              Text(
                                last != null
                                    ? '${stackModeLabel(last.mode)} · ${last.width} × ${last.height}'
                                    : tr(zh: '同一片天空的 2–${store.frameLimit} 张照片', en: '2–${store.frameLimit} photos of the same sky'),
                                style: sys(11, FontWeight.w400, color: const Color(0xFFB4C0C3)),
                              ),
                            ]),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  if (last != null && last.frames.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    ResidualBars(reports: last.reports, total: last.frames.length, height: 48),
                  ],
                  const SizedBox(height: 24),
                  Text(tr(zh: '每一张都有交代。', en: 'Every frame accounted for.'), style: display(24, FontWeight.w600, color: c.ink)),
                  const SizedBox(height: 12),
                  step('1', tr(zh: '找星点', en: 'Finds the stars'), tr(zh: '在每一张照片上量出星点位置，亚像素精度。', en: 'Measures every star on every frame, to sub-pixel precision.')),
                  step('2', tr(zh: '对齐', en: 'Lines them up'), tr(zh: '按星阵形状对到参考帧，并告诉你每张对得多准。', en: 'Matches star patterns to the reference and reports how well each fit.')),
                  step('3', tr(zh: '叠加', en: 'Stacks them'), tr(zh: '逐像素合并：噪点被平均掉，暗处的细节留下。', en: 'Combines pixel by pixel: the noise averages away, faint detail stays.')),
                  const SizedBox(height: 4),
                  Text(
                    store.pro
                        ? tr(zh: '一次最多叠 $kProFrameLimit 张。逐帧报告一直可看。', en: 'Stack up to $kProFrameLimit frames. The per-frame report is always available.')
                        : tr(zh: '免费版一次叠 $kFreeFrameLimit 张。逐帧报告一直可看。', en: 'Stack up to $kFreeFrameLimit frames free. The per-frame report is always available.'),
                    style: sys(13, FontWeight.w400, color: c.muted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: DsButton(
                label: _picking ? tr(zh: '正在读取…', en: 'Reading…') : tr(zh: '选择照片开始叠加', en: 'Pick photos to stack'),
                icon: Icons.image_outlined,
                onPressed: _picking ? null : _pick,
              ),
            ),
            DsLink(
              label: tr(zh: '用相机连拍一组', en: 'Shoot a camera burst'),
              icon: Icons.photo_camera_outlined,
              onPressed: _picking
                  ? null
                  : () async {
                      final r = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => CaptureScreen(store: store)));
                      if (r == 'pick' && mounted) _pick();
                    },
            ),
            const SizedBox(height: 6),
          ]),
        ),
      );
      },
    );
  }
}

/// Settings in the required order: Pro → Language → Privacy → app controls
/// (scratch files, credits) → Rate → Restore → About.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});
  final AstroStore store;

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
              const _ClearScratchRow(),
              DsRow(
                title: tr(zh: '开源致谢', en: 'Open-source credits'),
                subtitle: tr(zh: '对齐与叠加参考的项目', en: 'Alignment and stacking references'),
                trailing: icon(Icons.chevron_right),
                onTap: () => showLicensePage(context: context, applicationName: 'AstroPile', applicationVersion: Branding.version),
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
  final AstroStore store;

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
            child: Text('AstroPile Pro', style: display(22, FontWeight.w600, color: c.ink)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
            child: store.pro
                ? Text(tr(zh: '已解锁', en: 'Unlocked'), style: sys(14, FontWeight.w700, color: c.accent))
                : ProPriceText(fallback: kProFallbackPrice, style: sys(14, FontWeight.w700, color: c.accent, tabular: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          store.pro
              ? tr(zh: '$kProFrameLimit 张、进阶叠加和校准。谢谢支持。', en: '$kProFrameLimit frames, advanced stacking and calibration. Thank you.')
              : tr(zh: '$kProFrameLimit 张、进阶叠加和校准。', en: '$kProFrameLimit frames, advanced stacking and calibration.'),
          style: sys(16, FontWeight.w400, height: 22, color: c.muted),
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
          const SizedBox(height: 6),
      ]),
    );
  }
}

/// Shows how much scratch space is sitting there before offering to clear it.
class _ClearScratchRow extends StatefulWidget {
  const _ClearScratchRow();

  @override
  State<_ClearScratchRow> createState() => _ClearScratchRowState();
}

class _ClearScratchRowState extends State<_ClearScratchRow> {
  int? _bytes;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  Future<void> _measure() async {
    final b = await WorkDirs.usedBytes();
    if (mounted) setState(() => _bytes = b);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final b = _bytes;
    return DsRow(
      title: tr(zh: '清理临时文件', en: 'Clear temporary files'),
      subtitle: b == null
          ? tr(zh: '正在统计…', en: 'Measuring…')
          : tr(zh: '${formatBytes(b)} · 原片永远不会被删', en: '${formatBytes(b)} · originals are never deleted'),
      trailing: Icon(Icons.chevron_right, color: c.ink),
      onTap: b == null || b == 0
          ? null
          : () async {
              await WorkDirs.clearAll();
              if (!context.mounted) return;
              dsToast(context, tr(zh: '已清理', en: 'Cleared'));
              await _measure();
            },
    );
  }
}
