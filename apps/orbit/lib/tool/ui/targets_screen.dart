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
      ElementFreshness.fresh => tr(zh: '新', en: 'fresh', zht: '新', ja: '最新', ko: '최신', de: 'aktuell', fr: 'récent', es: 'reciente', pt: 'recente', it: 'recente'),
      ElementFreshness.aging => tr(zh: '偏旧', en: 'aging', zht: '偏舊', ja: 'やや古い', ko: '약간 오래됨', de: 'älter', fr: 'vieillissant', es: 'algo antiguo', pt: 'envelhecendo', it: 'datato'),
      ElementFreshness.stale => tr(zh: '过期', en: 'stale', zht: '過期', ja: '古い', ko: '오래됨', de: 'veraltet', fr: 'périmé', es: 'caducado', pt: 'desatualizado', it: 'scaduto'),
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
      appBar: DsTopBar(title: tr(zh: '卫星目标', en: 'Satellite targets', zht: '衛星目標', ja: '衛星の対象', ko: '위성 대상', de: 'Satellitenziele', fr: 'Satellites suivis', es: 'Satélites objetivo', pt: 'Satélites-alvo', it: 'Satelliti obiettivo')),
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
                          '${mag == null ? tr(zh: '亮度未知', en: 'brightness unknown', zht: '亮度未知', ja: '明るさ不明', ko: '밝기 알 수 없음', de: 'Helligkeit unbekannt', fr: 'éclat inconnu', es: 'brillo desconocido', pt: 'brilho desconhecido', it: 'luminosità sconosciuta') : tr(zh: '${formatMagnitude(mag)} 等', en: 'mag ${formatMagnitude(mag)}', zht: '${formatMagnitude(mag)} 等', ja: '${formatMagnitude(mag)} 等', ko: '${formatMagnitude(mag)}등급', de: '${formatMagnitude(mag)} mag', fr: '${formatMagnitude(mag)} mag', es: '${formatMagnitude(mag)} mag', pt: '${formatMagnitude(mag)} mag', it: '${formatMagnitude(mag)} mag')}',
                          style: sys(12, FontWeight.w400, color: c.muted),
                        ),
                      ]),
                    ),
                    if (locked) ...[
                      Text('Pro', style: sys(13, FontWeight.w500, color: c.ink)),
                      const SizedBox(width: 6),
                      Icon(Icons.lock_outline, size: 17, color: c.ink),
                    ] else ...[
                      Text(tr(zh: '追踪中', en: 'Tracked', zht: '追蹤中', ja: '追跡中', ko: '추적 중', de: 'Verfolgt', fr: 'Suivi', es: 'Siguiendo', pt: 'Seguindo', it: 'Seguito'), style: sys(13, FontWeight.w400, color: c.ink)),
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
                Text(tr(zh: '挑一个来看。', en: 'Pick what to watch.', zht: '挑一個來看。', ja: '見たいものを選ぼう。', ko: '볼 대상을 고르세요.', de: 'Wähle, was du sehen willst.', fr: 'Choisissez quoi observer.', es: 'Elige qué observar.', pt: 'Escolha o que observar.', it: 'Scegli cosa osservare.'), style: display(30, FontWeight.w700, color: c.ink)),
                const SizedBox(height: 6),
                Text(tr(zh: '免费追踪 ${free.length} 个精选目标 · Pro 追踪完整目录', en: '${free.length} featured targets free · full catalogue with Pro', zht: '免費追蹤 ${free.length} 個精選目標 · Pro 追蹤完整目錄', ja: '無料で注目の ${free.length} 対象 · Pro で全カタログ', ko: '무료 추천 ${free.length}개 · Pro는 전체 목록', de: '${free.length} Top-Ziele kostenlos · ganzer Katalog mit Pro', fr: '${free.length} cibles phares gratuites · tout le catalogue avec Pro', es: '${free.length} objetivos destacados gratis · todo el catálogo con Pro', pt: '${free.length} alvos em destaque grátis · catálogo completo com Pro', it: '${free.length} obiettivi in evidenza gratis · tutto il catalogo con Pro'),
                    style: sys(13, FontWeight.w400, color: c.muted)),
                const SizedBox(height: 22),
                Row(children: [
                  Expanded(child: Text(tr(zh: '精选', en: 'Featured', zht: '精選', ja: '注目', ko: '추천', de: 'Top-Ziele', fr: 'À la une', es: 'Destacados', pt: 'Destaques', it: 'In evidenza'), style: display(19, FontWeight.w700, color: c.ink))),
                  DsLink(label: tr(zh: '更新数据', en: 'Update data', zht: '更新資料', ja: 'データを更新', ko: '데이터 업데이트', de: 'Daten aktualisieren', fr: 'Mettre à jour', es: 'Actualizar datos', pt: 'Atualizar dados', it: 'Aggiorna dati'), onPressed: openImport),
                ]),
                for (final e in free) row(e, locked: false),
                const SizedBox(height: 22),
                Row(children: [
                  Expanded(child: Text(tr(zh: '完整目录', en: 'Full catalogue', zht: '完整目錄', ja: '全カタログ', ko: '전체 목록', de: 'Ganzer Katalog', fr: 'Catalogue complet', es: 'Catálogo completo', pt: 'Catálogo completo', it: 'Catalogo completo'), style: display(19, FontWeight.w700, color: c.ink))),
                  if (!store.pro) const Tag('Pro'),
                ]),
                const SizedBox(height: 4),
                Text(
                  store.pro
                      ? tr(zh: '${rest.length} 个亮目标，全部在追踪', en: '${rest.length} bright objects, all tracked', zht: '${rest.length} 個亮目標，全部追蹤中', ja: '明るい ${rest.length} 対象をすべて追跡中', ko: '밝은 대상 ${rest.length}개 모두 추적 중', de: '${rest.length} helle Objekte, alle verfolgt', fr: '${rest.length} objets brillants, tous suivis', es: '${rest.length} objetos brillantes, todos seguidos', pt: '${rest.length} objetos brilhantes, todos seguidos', it: '${rest.length} oggetti luminosi, tutti seguiti')
                      : tr(zh: '另外 ${rest.length} 个亮目标：火箭末级、遥感卫星等', en: '${rest.length} more bright objects: spent rocket stages, research satellites', zht: '另外 ${rest.length} 個亮目標：火箭末級、遙測衛星等', ja: '明るい対象がさらに ${rest.length}:ロケット上段、観測衛星など', ko: '밝은 대상 ${rest.length}개 더: 로켓 상단, 관측 위성 등', de: '${rest.length} weitere helle Objekte: ausgebrannte Raketenstufen, Forschungssatelliten', fr: '${rest.length} autres objets brillants : étages de fusée, satellites scientifiques', es: '${rest.length} objetos brillantes más: etapas de cohete, satélites científicos', pt: 'Mais ${rest.length} objetos brilhantes: estágios de foguete, satélites científicos', it: 'Altri ${rest.length} oggetti luminosi: stadi di razzo, satelliti scientifici'),
                  style: sys(12, FontWeight.w400, color: c.muted),
                ),
                for (final e in rest) row(e, locked: !store.pro),
                const SizedBox(height: 16),
                DsNote(
                  text: tr(zh: '轨道越新预报越准。亮度未知就显示「—」，不会编一个星等。', en: 'Freshness affects prediction accuracy. Unknown brightness stays “—”, never a made-up magnitude.', zht: '軌道越新預報越準。亮度未知就顯示「—」，不會編一個星等。', ja: '軌道が新しいほど予報は正確です。明るさ不明は「—」のままで、等級を作り出しません。', ko: '궤도가 최신일수록 예보가 정확합니다. 밝기를 모르면 ‘—’로 두고 등급을 지어내지 않습니다.', de: 'Je aktueller die Bahn, desto genauer die Vorhersage. Unbekannte Helligkeit bleibt „—“, nie eine erfundene Magnitude.', fr: 'Plus l’orbite est récente, plus la prévision est juste. Un éclat inconnu reste « — », jamais une magnitude inventée.', es: 'Cuanto más reciente la órbita, más precisa la previsión. Un brillo desconocido queda como «—», nunca una magnitud inventada.', pt: 'Quanto mais recente a órbita, mais precisa a previsão. Brilho desconhecido fica “—”, nunca uma magnitude inventada.', it: 'Più l’orbita è recente, più la previsione è precisa. Una luminosità sconosciuta resta «—», mai una magnitudine inventata.'),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: DsLink(label: tr(zh: '更新轨道数据', en: 'Update orbital data', zht: '更新軌道資料', ja: '軌道データを更新', ko: '궤도 데이터 업데이트', de: 'Bahndaten aktualisieren', fr: 'Mettre à jour les orbites', es: 'Actualizar datos orbitales', pt: 'Atualizar dados orbitais', it: 'Aggiorna dati orbitali'), icon: Icons.download_outlined, onPressed: openImport),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
