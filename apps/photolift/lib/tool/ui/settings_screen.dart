import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../models.dart';
import '../pro.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'pack_ui.dart';

String _languageWord() => tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', es: 'Idioma', pt: 'Idioma', de: 'Sprache', fr: 'Langue', ko: '언어', it: 'Lingua');
String _denoiseWord() => tr(zh: '默认降噪', en: 'Default denoise', zht: '預設降噪', ja: '標準のノイズ除去', es: 'Reducción de ruido predeterminada', pt: 'Redução de ruído padrão', de: 'Standard-Entrauschen', fr: 'Débruitage par défaut', ko: '기본 노이즈 제거', it: 'Riduzione rumore predefinita');

/// Settings in the required order: Pro → Language → Privacy → app controls
/// (default denoise, clear restorations, GPU on Android) → Rate → Restore →
/// About.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});
  final PhotoLiftStore store;

  Future<void> _pickLanguage(BuildContext context, String? current) async {
    final c = DsColors.of(context);
    const system = '_system';
    final chosen = await dsSheet<String>(
      context,
      title: _languageWord(),
      builder: (ctx) => Flexible(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final code in <String?>[null, ...AppLanguage.choices])
              DsRow(
                title: AppLanguage.label(code),
                onTap: () => Navigator.pop(ctx, code ?? system),
                trailing: code == current ? Icon(Icons.check, color: c.accent) : null,
              ),
          ]),
        ),
      ),
    );
    if (chosen == null) return;
    await AppLanguage.set(chosen == system ? null : chosen);
  }

  Future<void> _pickDenoise(BuildContext context) async {
    final c = DsColors.of(context);
    final picked = await dsSheet<DenoiseLevel>(
      context,
      title: _denoiseWord(),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        for (final d in DenoiseLevel.values)
          DsRow(
            title: d.label,
            onTap: () => Navigator.pop(ctx, d),
            trailing: d == store.defaultDenoise ? Icon(Icons.check, color: c.accent) : null,
          ),
      ]),
    );
    if (picked != null) store.setDefaultDenoise(picked);
  }

  Future<void> _clear(BuildContext context) async {
    final c = DsColors.of(context);
    final ok = await dsSheet<bool>(
      context,
      title: tr(zh: '清空修复记录?', en: 'Clear history?', zht: '清空修復紀錄？', ja: '履歴を消去しますか？', es: '¿Borrar el historial?', pt: 'Limpar o histórico?', de: 'Verlauf löschen?', fr: 'Effacer l\'historique ?', ko: '기록을 지울까요?', it: 'Cancellare la cronologia?'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          tr(
            zh: '会删除应用内保存的全部原图副本和修复结果。已保存到相册的照片不受影响。',
            en: 'Deletes every source copy and result kept inside the app. Photos already saved to your library are not affected.', zht: '會刪除應用內保存的全部原圖副本和修復結果。已儲存到相簿的照片不受影響。', ja: 'アプリ内に保存された元画像のコピーと結果をすべて削除します。写真ライブラリに保存済みの写真は影響を受けません。', es: 'Borra todas las copias originales y resultados guardados dentro de la app. Las fotos ya guardadas en tu fototeca no se ven afectadas.', pt: 'Apaga todas as cópias originais e resultados guardados no app. As fotos já salvas na sua fototeca não são afetadas.', de: 'Löscht alle in der App gespeicherten Original-Kopien und Ergebnisse. Bereits in deiner Mediathek gesicherte Fotos bleiben erhalten.', fr: 'Supprime toutes les copies d\'origine et tous les résultats conservés dans l\'app. Les photos déjà enregistrées dans votre photothèque ne sont pas touchées.', ko: '앱에 보관된 원본 사본과 결과를 모두 삭제합니다. 이미 사진 보관함에 저장한 사진에는 영향이 없습니다.', it: 'Elimina tutte le copie degli originali e i risultati conservati nell’app. Le foto già salvate nella libreria non vengono toccate.'),
          style: sys(15, FontWeight.w400, height: 21, color: c.muted),
        ),
        const SizedBox(height: 20),
        DsButton(label: tr(zh: '清空', en: 'Clear', zht: '清空', ja: '消去', es: 'Borrar', pt: 'Limpar', de: 'Löschen', fr: 'Effacer', ko: '지우기', it: 'Cancella'), danger: true, secondary: true, onPressed: () => Navigator.pop(ctx, true)),
        const SizedBox(height: 10),
        DsButton(label: tr(zh: '取消', en: 'Cancel', zht: '取消', ja: 'キャンセル', es: 'Cancelar', pt: 'Cancelar', de: 'Abbrechen', fr: 'Annuler', ko: '취소', it: 'Annulla'), onPressed: () => Navigator.pop(ctx, false)),
      ]),
    );
    if (ok == true) await store.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget icon(IconData i) => Icon(i, color: c.ink, size: 22);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', es: 'Ajustes', pt: 'Ajustes', de: 'Einstellungen', fr: 'Réglages', ko: '설정', it: 'Impostazioni')),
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
                  title: _languageWord(),
                  subtitle: AppLanguage.label(code),
                  trailing: icon(Icons.language),
                  onTap: () => _pickLanguage(context, code),
                ),
              ),
              DsRow(
                title: privacyTitle(),
                subtitle: tr(zh: '数据只留在这台设备上', en: 'Your data stays on this device', zht: '資料只留在這台裝置上', ja: 'データはこの端末から出ません', es: 'Tus datos se quedan en este dispositivo', pt: 'Seus dados ficam neste aparelho', de: 'Deine Daten bleiben auf diesem Gerät', fr: 'Vos données restent sur cet appareil', ko: '데이터는 이 기기에만 남습니다', it: 'I tuoi dati restano su questo dispositivo'),
                trailing: icon(Icons.lock_outline),
                onTap: () => openTextPage(context, privacyTitle(), Branding.privacyPolicy),
              ),
              DsRow(
                title: _denoiseWord(),
                subtitle: '${store.defaultDenoise.label} · ${DenoiseLevel.values.map((d) => d.label).join(' / ')}',
                trailing: icon(Icons.chevron_right),
                onTap: () => _pickDenoise(context),
              ),
              // iOS: the downloadable face / colour models, with delete.
              const PackSettingsRows(),
              FutureBuilder<int>(
                future: store.libraryBytes(),
                builder: (context, snap) {
                  final mb = ((snap.data ?? 0) / 1000000).toStringAsFixed(1);
                  final n = store.history.length;
                  return DsRow(
                    title: tr(zh: '清空修复记录', en: 'Clear restorations', zht: '清空修復紀錄', ja: '復元履歴を消去', es: 'Borrar restauraciones', pt: 'Limpar restaurações', de: 'Restaurierungen löschen', fr: 'Effacer les restaurations', ko: '복원 기록 지우기', it: 'Cancella i restauri'),
                    subtitle: tr(zh: '$n 张 · $mb MB · 仅应用内副本', en: '$n photos · $mb MB · app copies only', zht: '$n 張 · $mb MB · 僅應用內副本', ja: '$n 枚 · $mb MB · アプリ内のコピーのみ', es: '$n fotos · $mb MB · solo copias de la app', pt: '$n fotos · $mb MB · só cópias do app', de: '$n Fotos · $mb MB · nur App-Kopien', fr: '$n photos · $mb Mo · copies de l\'app uniquement', ko: '$n장 · $mb MB · 앱 내 사본만', it: '$n foto · $mb MB · solo copie dell’app'),
                    trailing: icon(Icons.chevron_right),
                    onTap: n == 0 ? null : () => _clear(context),
                  );
                },
              ),
              // iOS picks Core ML on its own, so the switch is Android-only.
              if (Platform.isAndroid)
                DsRow(
                  title: tr(zh: 'GPU 加速', en: 'GPU acceleration', zht: 'GPU 加速', ja: 'GPU アクセラレーション', es: 'Aceleración GPU', pt: 'Aceleração por GPU', de: 'GPU-Beschleunigung', fr: 'Accélération GPU', ko: 'GPU 가속', it: 'Accelerazione GPU'),
                  subtitle: 'Vulkan',
                  trailing: Switch.adaptive(value: store.useGpu, onChanged: store.setUseGpu),
                ),
              DsRow(
                title: tr(zh: '给我们评分', en: 'Rate this app', zht: '給我們評分', ja: 'アプリを評価', es: 'Valorar la app', pt: 'Avaliar o app', de: 'App bewerten', fr: "Noter l'app", ko: '앱 평가하기', it: 'Valuta l’app'),
                trailing: icon(Icons.star_outline),
                onTap: () => InAppReview.instance.openStoreListing(appStoreId: Branding.appStoreId),
              ),
              DsRow(
                title: tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', es: 'Restaurar compras', pt: 'Restaurar compras', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', ko: '구매 복원', it: 'Ripristina acquisti'),
                trailing: icon(Icons.restore),
                onTap: () => PurchaseService.instance.restore(),
              ),
              DsRow(
                title: tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', es: 'Acerca de', pt: 'Sobre', de: 'Über', fr: 'À propos', ko: '정보', it: 'Info'),
                subtitle: '${Branding.appName} · ${Branding.version}',
                trailing: icon(Icons.info_outline),
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: Branding.appName,
                  applicationVersion: Branding.version,
                  children: [Text(Branding.aboutText)],
                ),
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
  final PhotoLiftStore store;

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
          Expanded(child: Text('PixelLift Pro', style: display(20, FontWeight.w600, color: c.ink))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
            child: store.pro
                ? Text(tr(zh: '已解锁', en: 'Unlocked', zht: '已解鎖', ja: '解除済み', es: 'Activo', pt: 'Ativo', de: 'Aktiv', fr: 'Actif', ko: '잠금 해제됨', it: 'Attivo'), style: sys(12, FontWeight.w700, color: c.accent))
                : ProPriceText(fallback: r'$6.99', style: sys(12, FontWeight.w700, color: c.accent, tabular: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          tr(zh: '4 倍放大、不限张数、没有角标。', en: '4× scale, unlimited photos and no corner tag.', zht: '4 倍放大、不限張數、沒有角標。', ja: '4倍拡大・枚数無制限・ロゴなし。', es: 'Escala 4×, fotos ilimitadas y sin marca.', pt: 'Escala 4×, fotos ilimitadas e sem marca.', de: '4-fach, unbegrenzt viele Fotos, kein Zeichen.', fr: 'Échelle 4×, photos illimitées, sans marque.', ko: '4배 확대, 무제한 사진, 모서리 표시 없음.', it: 'Scala 4×, foto illimitate e nessun marchio.'),
          style: sys(14, FontWeight.w400, height: 20, color: c.muted),
        ),
        if (!store.pro) ...[
          const SizedBox(height: 4),
          Transform.translate(
            offset: const Offset(-6, 0),
            child: DsLink(
              label: tr(zh: '了解 Pro', en: 'Explore Pro', zht: '了解 Pro', ja: 'Pro を見る', es: 'Ver Pro', pt: 'Conhecer o Pro', de: 'Pro ansehen', fr: 'Découvrir Pro', ko: 'Pro 살펴보기', it: 'Scopri Pro'),
              trailingIcon: Icons.chevron_right,
              onPressed: () => showProSheet(context, store: store),
            ),
          ),
        ] else
          const SizedBox(height: 8),
      ]),
    );
  }
}
