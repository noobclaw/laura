import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../catalog.dart';
import '../models.dart';
import '../store.dart';
import '../ui_common.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'import_screen.dart';
import 'passes_screen.dart';
import 'paywall_screen.dart';

String freshWord(ElementFreshness f) => switch (f) {
      ElementFreshness.fresh => tr(zh: '新', en: 'fresh'),
      ElementFreshness.aging => tr(zh: '偏旧', en: 'aging'),
      ElementFreshness.stale => tr(zh: '过期', en: 'stale'),
    };

/// Targets: eight featured free, the full catalogue with Pro. Each shows its
/// orbital age; unknown brightness stays "—", never a made-up magnitude.
class TargetsScreen extends StatelessWidget {
  const TargetsScreen({super.key, required this.store});
  final OrbitStore store;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    void openImport() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ImportScreen(store: store)));
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '卫星目标', en: 'Satellite targets')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final free = SatelliteCatalog.freeTier(store.catalog);
            final freeIds = {for (final e in free) e.id};
            final rest = store.catalog.where((e) => !freeIds.contains(e.id)).toList();
            final now = DateTime.now();
            Widget row(SatEntry e, {required bool locked}) {
              final age = e.tle.ageInDays(now);
              final mag = e.standardMagnitude;
              return Container(
                constraints: const BoxConstraints(minHeight: 58),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                child: InkWell(
                  onTap: locked ? () => showPaywall(context, store) : null,
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(e.displayName, style: sys(15, FontWeight.w600, color: c.ink)),
                        Text(
                          '#${e.id} · ${epochAge(age)} · ${freshWord(freshnessOf(age))} · '
                          '${mag == null ? tr(zh: '亮度未知', en: 'brightness unknown') : tr(zh: '${formatMagnitude(mag)} 等', en: 'mag ${formatMagnitude(mag)}')}',
                          style: sys(12, FontWeight.w400, color: c.muted),
                        ),
                      ]),
                    ),
                    if (locked) ...[
                      Text('Pro', style: sys(13, FontWeight.w500, color: c.ink)),
                      const SizedBox(width: 6),
                      Icon(Icons.lock_outline, size: 17, color: c.ink),
                    ] else ...[
                      Text(tr(zh: '追踪中', en: 'Tracked'), style: sys(13, FontWeight.w400, color: c.ink)),
                      const SizedBox(width: 6),
                      Icon(Icons.check, size: 17, color: c.ink),
                    ],
                  ]),
                ),
              );
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                Text(tr(zh: '挑一个来看。', en: 'Pick what to watch.'), style: display(30, FontWeight.w700, color: c.ink)),
                const SizedBox(height: 6),
                Text(tr(zh: '免费追踪 ${free.length} 个精选目标 · Pro 追踪完整目录', en: '${free.length} featured targets free · full catalogue with Pro'),
                    style: sys(13, FontWeight.w400, color: c.muted)),
                const SizedBox(height: 22),
                Row(children: [
                  Expanded(child: Text(tr(zh: '精选', en: 'Featured'), style: display(19, FontWeight.w700, color: c.ink))),
                  DsLink(label: tr(zh: '更新数据', en: 'Update data'), onPressed: openImport),
                ]),
                for (final e in free) row(e, locked: false),
                const SizedBox(height: 22),
                Row(children: [
                  Expanded(child: Text(tr(zh: '完整目录', en: 'Full catalogue'), style: display(19, FontWeight.w700, color: c.ink))),
                  if (!store.pro) const Tag('Pro'),
                ]),
                const SizedBox(height: 4),
                Text(
                  store.pro
                      ? tr(zh: '${rest.length} 个亮目标，全部在追踪', en: '${rest.length} bright objects, all tracked')
                      : tr(zh: '另外 ${rest.length} 个亮目标：火箭末级、遥感卫星等', en: '${rest.length} more bright objects: spent rocket stages, research satellites'),
                  style: sys(12, FontWeight.w400, color: c.muted),
                ),
                for (final e in rest) row(e, locked: !store.pro),
                const SizedBox(height: 16),
                DsNote(
                  text: tr(zh: '轨道越新预报越准。亮度未知就显示「—」，不会编一个星等。', en: 'Freshness affects prediction accuracy. Unknown brightness stays “—”, never a made-up magnitude.'),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: DsLink(label: tr(zh: '更新轨道数据', en: 'Update orbital data'), icon: Icons.download_outlined, onPressed: openImport),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
