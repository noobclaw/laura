import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../app_theme.dart';
import '../engine/stack.dart';
import '../models.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'widgets.dart';

/// Per-frame report: residual bars, one table row per frame, and the full
/// numbers for one chosen frame. Star trails show "not aligned" rather than
/// zeros that would read as perfect alignment.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, required this.outcome});
  final StackOutcome outcome;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late int _sel = () {
    final r = widget.outcome.reports;
    final i = r.indexWhere((x) => !x.ok);
    return i >= 0 ? i : 0;
  }();

  String _no(int i) => (i + 1).toString().padLeft(2, '0');

  Future<void> _pick() async {
    final c = DsColors.of(context);
    final r = widget.outcome.reports;
    final i = await dsSheet<int>(
      context,
      title: tr(zh: '选择帧', en: 'Choose a frame'),
      builder: (ctx) => Flexible(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var k = 0; k < r.length; k++)
              DsRow(
                title: '${_no(k)} · ${r[k].name}',
                trailing: k == _sel ? Icon(Icons.check, color: c.accent) : null,
                onTap: () => Navigator.pop(ctx, k),
              ),
          ]),
        ),
      ),
    );
    if (i != null) setState(() => _sel = i);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final o = widget.outcome;
    final reports = o.reports;
    final trails = o.mode.isTrails;
    final failed = reports.where((r) => !r.ok).toList();
    final status = AstroColors.of(context);
    final head = sys(11, FontWeight.w400, color: c.muted);
    final cell = sys(13, FontWeight.w400, color: c.ink, tabular: true);
    String result(FrameReport r) => r.isReference
        ? tr(zh: '参考', en: 'Ref.')
        : !r.ok
            ? tr(zh: '已丢弃', en: 'Dropped')
            : r.unaligned
                ? tr(zh: '未对齐', en: 'Not aligned')
                : tr(zh: '已用', en: 'Used');
    Widget row(List<Widget> cells, {bool header = false}) => Container(
          constraints: BoxConstraints(minHeight: header ? 36 : 44),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(children: [
            SizedBox(width: 52, child: cells[0]),
            Expanded(child: Align(alignment: Alignment.center, child: cells[1])),
            Expanded(child: Align(alignment: Alignment.center, child: cells[2])),
            SizedBox(width: 84, child: Align(alignment: Alignment.centerRight, child: cells[3])),
          ]),
        );
    final sel = reports.isEmpty ? null : reports[_sel.clamp(0, reports.length - 1)];
    Widget metric(String k, String v) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Text('$k ', style: sys(13, FontWeight.w400, color: c.muted)),
            Text(v, style: sys(13, FontWeight.w600, color: c.ink, tabular: true)),
          ]),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '逐帧报告', en: 'Per-frame report')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text(tr(zh: '每一帧,都有交代。', en: 'Every frame, explained.'), style: display(36, FontWeight.w600, color: c.ink)),
            const SizedBox(height: 18),
            if (!trails) ResidualBars(reports: reports, total: reports.length),
            if (o.calibrated) ...[
              const SizedBox(height: 12),
              Text(
                tr(
                  zh: '本次已做校准:暗场 ${o.darkFrames} 张、平场 ${o.flatFrames} 张,已在对齐前应用到每一帧。',
                  en: 'Calibrated with ${o.darkFrames} dark and ${o.flatFrames} flat frames, applied to every frame before alignment.',
                ),
                style: sys(12, FontWeight.w400, height: 18, color: c.muted),
              ),
            ],
            if (o.skippedCalibrationFrames > 0) ...[
              const SizedBox(height: 6),
              Text(
                tr(
                  zh: '另有 ${o.skippedCalibrationFrames} 张校准帧读不出来,没有参与 —— 主帧用剩下的那些计算。',
                  en: '${o.skippedCalibrationFrames} calibration frame(s) could not be read and were left out; the masters were built from the rest.',
                ),
                style: sys(12, FontWeight.w400, height: 18, color: status.warn),
              ),
            ],
            const SizedBox(height: 16),
            row([
              Text(tr(zh: '帧', en: 'Frame'), style: head),
              Text(tr(zh: '星点 / 匹配', en: 'Stars / fit'), style: head),
              Text(tr(zh: 'RMS 像素', en: 'RMS px'), style: head),
              Text(tr(zh: '结果', en: 'Result'), style: head),
            ], header: true),
            for (var i = 0; i < reports.length; i++)
              InkWell(
                onTap: () => setState(() => _sel = i),
                child: row([
                  Text(_no(i), style: cell),
                  Text(
                    reports[i].unaligned || reports[i].isReference
                        ? '${reports[i].starsDetected}'
                        : '${reports[i].starsDetected} / ${reports[i].matchedStars}',
                    style: cell,
                  ),
                  Text(
                    reports[i].isReference
                        ? '0.00'
                        : !reports[i].ok || reports[i].unaligned
                            ? '—'
                            : reports[i].rmsPixels.toStringAsFixed(2),
                    style: cell,
                  ),
                  Text(result(reports[i]),
                      style: sys(13, FontWeight.w500, color: !reports[i].ok ? c.muted : c.accent)),
                ]),
              ),
            if (failed.isNotEmpty) ...[
              const SizedBox(height: 16),
              DsNote(
                text: tr(
                  zh: '${_no(reports.indexOf(failed.first))}:${alignFailureText(failed.first.failure!)}。它的像素没有参与合成。${alignFailureHint(failed.first.failure!)}',
                  en: 'Frame ${_no(reports.indexOf(failed.first))}: ${alignFailureText(failed.first.failure!)}. Its pixels were not combined. ${alignFailureHint(failed.first.failure!)}',
                ),
              ),
            ],
            if (sel != null) ...[
              const SizedBox(height: 26),
              Row(children: [
                Expanded(
                  child: Text(tr(zh: '第 ${_no(_sel)} 帧详情', en: 'Frame ${_no(_sel)} details'), style: display(24, FontWeight.w600, color: c.ink)),
                ),
                DsLink(label: tr(zh: '换一帧', en: 'Change frame'), trailingIcon: Icons.keyboard_arrow_down, onPressed: _pick),
              ]),
              const SizedBox(height: 12),
              if (sel.unaligned)
                metric(tr(zh: '对齐', en: 'Alignment'), tr(zh: '未对齐(星轨)', en: 'Not aligned (trails)'))
              else if (sel.ok && !sel.isReference)
                Row(children: [
                  Expanded(child: metric(tr(zh: '位移', en: 'Shift'), '${sel.shiftPixels.toStringAsFixed(2)} px')),
                  Expanded(child: metric(tr(zh: '旋转', en: 'Rotation'), '${sel.rotationDegrees.toStringAsFixed(2)}°')),
                ]),
              if (sel.fwhmPixels > 0)
                Row(children: [
                  Expanded(child: metric('FWHM', '${sel.fwhmPixels.toStringAsFixed(1)} px')),
                  Expanded(child: metric(tr(zh: '拉长', en: 'Ovality'), '${sel.ovalityPixels.toStringAsFixed(1)} px')),
                ]),
              Text(
                sel.isReference
                    ? tr(zh: '参考帧 · 检出 ${sel.starsDetected} 颗星', en: 'Reference · ${sel.starsDetected} stars found')
                    : !sel.ok
                        ? '${alignFailureText(sel.failure!)} · ${tr(zh: '检出 ${sel.starsDetected} 颗星', en: '${sel.starsDetected} stars found')}'
                        : sel.unaligned
                            ? tr(zh: '检出 ${sel.starsDetected} 颗星', en: '${sel.starsDetected} stars found')
                            : tr(
                                zh: '质量分 ${sel.score} · 检出 ${sel.starsDetected} 颗星\n与参考帧匹配 ${sel.matchedStars} 颗',
                                en: 'Quality score ${sel.score} · ${sel.starsDetected} stars found\n${sel.matchedStars} matched to the reference',
                              ),
                style: sys(12, FontWeight.w400, height: 18, color: c.muted),
              ),
            ],
            const SizedBox(height: 18),
            Text(
              trails
                  ? tr(
                      zh: '星轨模式不做对齐,所以残差和匹配星点显示为「未对齐」,而不是 0。',
                      en: 'Star trails mode skips alignment. In that mode, residual and matched-star fields read "Not aligned", not zero.',
                    )
                  : tr(
                      zh: '残差 = 对齐后匹配星点与参考帧位置的平均偏差,单位像素。低于 1 px 已经很好。',
                      en: 'Residual = the average distance in pixels between matched stars and the reference after alignment. Under 1 px is good.',
                    ),
              style: sys(12, FontWeight.w400, height: 18, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}
