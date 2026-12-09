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
      title: tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'),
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
      title: tr(zh: '预报范围', en: 'Forecast window', zht: '預報範圍', ja: '予報期間', ko: '예보 기간', de: 'Vorhersagezeitraum', fr: 'Période de prévision', es: 'Periodo de previsión', pt: 'Período da previsão', it: 'Periodo di previsione'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        for (final n in all)
          DsRow(
            title: tr(zh: '$n 天', en: n == 1 ? '1 day' : '$n days', zht: '$n 天', ja: '$n 日', ko: '$n일', de: n == 1 ? '1 Tag' : '$n Tage', fr: n == 1 ? '1 jour' : '$n jours', es: n == 1 ? '1 día' : '$n días', pt: n == 1 ? '1 dia' : '$n dias', it: n == 1 ? '1 giorno' : '$n giorni'),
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
      await showPaywall(context, store, reason: tr(zh: '超过 ${OrbitStore.freeWindowDays} 天的预报是 Pro 功能。', en: 'Forecasts longer than ${OrbitStore.freeWindowDays} days are part of Pro.', zht: '超過 ${OrbitStore.freeWindowDays} 天的預報是 Pro 功能。', ja: '${OrbitStore.freeWindowDays} 日を超える予報は Pro の機能です。', ko: '${OrbitStore.freeWindowDays}일을 넘는 예보는 Pro 기능입니다.', de: 'Vorhersagen über ${OrbitStore.freeWindowDays} Tage gehören zu Pro.', fr: 'Les prévisions au-delà de ${OrbitStore.freeWindowDays} jours font partie de Pro.', es: 'Las previsiones de más de ${OrbitStore.freeWindowDays} días son parte de Pro.', pt: 'Previsões acima de ${OrbitStore.freeWindowDays} dias fazem parte do Pro.', it: 'Le previsioni oltre ${OrbitStore.freeWindowDays} giorni fanno parte di Pro.'));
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
      appBar: DsTopBar(title: tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni')),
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
                  title: tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'),
                  subtitle: AppLanguage.label(code),
                  trailing: icon(Icons.language),
                  onTap: () => _pickLanguage(context, code),
                ),
              ),
              DsRow(
                title: tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'),
                subtitle: tr(zh: '数据只留在这台手机上', en: 'Your data stays on this device', zht: '資料只留在這支手機上', ja: 'データはこの端末にだけ残ります', ko: '데이터는 이 기기에만 남습니다', de: 'Deine Daten bleiben auf diesem Gerät', fr: 'Vos données restent sur cet appareil', es: 'Tus datos se quedan en este dispositivo', pt: 'Seus dados ficam neste aparelho', it: 'I tuoi dati restano su questo dispositivo'),
                trailing: icon(Icons.lock_outline),
                onTap: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), Branding.privacyPolicy),
              ),
              DsRow(
                title: tr(zh: '包含看不见的过境', en: 'Include passes you can’t see', zht: '包含看不見的過境', ja: '見えない通過も含める', ko: '보이지 않는 통과 포함', de: 'Auch unsichtbare Überflüge', fr: 'Inclure les passages invisibles', es: 'Incluir pasos no visibles', pt: 'Incluir passagens não visíveis', it: 'Includi passaggi non visibili'),
                subtitle: store.pro
                    ? (store.includeDarkPasses ? tr(zh: '开 · 地影和白天的过境也列出', en: 'On · eclipsed and daylight passes listed', zht: '開 · 地影與白天的過境也列出', ja: 'オン · 影や昼間の通過も表示', ko: '켬 · 그림자·낮 통과도 표시', de: 'An · auch im Schatten und am Tag', fr: 'Activé · passages dans l’ombre et de jour listés', es: 'Activado · también en sombra y de día', pt: 'Ativado · também na sombra e de dia', it: 'Attivo · anche in ombra e di giorno') : tr(zh: '关', en: 'Off', zht: '關', ja: 'オフ', ko: '끔', de: 'Aus', fr: 'Désactivé', es: 'Desactivado', pt: 'Desativado', it: 'Disattivo'))
                    : tr(zh: '关 · Pro', en: 'Off · Pro', zht: '關 · Pro', ja: 'オフ · Pro', ko: '끔 · Pro', de: 'Aus · Pro', fr: 'Désactivé · Pro', es: 'Desactivado · Pro', pt: 'Desativado · Pro', it: 'Disattivo · Pro'),
                trailing: Switch.adaptive(
                  value: store.pro && store.includeDarkPasses,
                  onChanged: (v) => store.pro ? store.setIncludeDarkPasses(v) : showPaywall(context, store),
                ),
              ),
              DsRow(
                title: tr(zh: '预报范围', en: 'Forecast window', zht: '預報範圍', ja: '予報期間', ko: '예보 기간', de: 'Vorhersagezeitraum', fr: 'Période de prévision', es: 'Periodo de previsión', pt: 'Período da previsão', it: 'Periodo di previsione'),
                subtitle: store.pro
                    ? tr(zh: '${store.windowDays} 天', en: '${store.windowDays} ${store.windowDays == 1 ? 'day' : 'days'}', zht: '${store.windowDays} 天', ja: '${store.windowDays} 日', ko: '${store.windowDays}일', de: '${store.windowDays} ${store.windowDays == 1 ? 'Tag' : 'Tage'}', fr: '${store.windowDays} ${store.windowDays == 1 ? 'jour' : 'jours'}', es: '${store.windowDays} ${store.windowDays == 1 ? 'día' : 'días'}', pt: '${store.windowDays} ${store.windowDays == 1 ? 'dia' : 'dias'}', it: '${store.windowDays} ${store.windowDays == 1 ? 'giorno' : 'giorni'}')
                    : tr(zh: '${store.windowDays} 天 · Pro 最长 10 天', en: '${store.windowDays} ${store.windowDays == 1 ? 'day' : 'days'} · longer with Pro', zht: '${store.windowDays} 天 · Pro 最長 10 天', ja: '${store.windowDays} 日 · Pro で最長 10 日', ko: '${store.windowDays}일 · Pro는 최대 10일', de: '${store.windowDays} ${store.windowDays == 1 ? 'Tag' : 'Tage'} · mit Pro länger', fr: '${store.windowDays} ${store.windowDays == 1 ? 'jour' : 'jours'} · plus avec Pro', es: '${store.windowDays} ${store.windowDays == 1 ? 'día' : 'días'} · más con Pro', pt: '${store.windowDays} ${store.windowDays == 1 ? 'dia' : 'dias'} · mais com Pro', it: '${store.windowDays} ${store.windowDays == 1 ? 'giorno' : 'giorni'} · di più con Pro'),
                trailing: icon(Icons.chevron_right),
                onTap: () => _pickWindow(context),
              ),
              DsRow(
                title: tr(zh: '轨道数据', en: 'Orbital data', zht: '軌道資料', ja: '軌道データ', ko: '궤도 데이터', de: 'Bahndaten', fr: 'Données orbitales', es: 'Datos orbitales', pt: 'Dados orbitais', it: 'Dati orbitali'),
                subtitle: tr(zh: '历元 ${epochAge(store.catalogAgeDays)}', en: 'Epoch ${epochAge(store.catalogAgeDays)}', zht: '軌道 ${epochAge(store.catalogAgeDays)}', ja: '軌道 ${epochAge(store.catalogAgeDays)}', ko: '궤도 ${epochAge(store.catalogAgeDays)}', de: 'Epoche ${epochAge(store.catalogAgeDays)}', fr: 'Époque ${epochAge(store.catalogAgeDays)}', es: 'Época ${epochAge(store.catalogAgeDays)}', pt: 'Época ${epochAge(store.catalogAgeDays)}', it: 'Epoca ${epochAge(store.catalogAgeDays)}'),
                trailing: icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ImportScreen(store: store))),
              ),
              DsRow(
                title: tr(zh: '给我们评分', en: 'Rate this app', zht: '為我們評分', ja: 'このアプリを評価', ko: '앱 평가하기', de: 'App bewerten', fr: 'Noter l’app', es: 'Valorar la app', pt: 'Avaliar o app', it: 'Valuta l’app'),
                trailing: icon(Icons.star_outline),
                // Opens the App Store review page; no reward, no fake stars.
                onTap: () => InAppReview.instance.openStoreListing(appStoreId: Branding.appStoreId),
              ),
              DsRow(
                title: tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'),
                subtitle: store.pro ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro は解除済み', ko: 'Pro 해제됨', de: 'Pro ist freigeschaltet', fr: 'Pro est débloqué', es: 'Pro está desbloqueado', pt: 'Pro desbloqueado', it: 'Pro è sbloccato') : null,
                trailing: icon(Icons.restore),
                onTap: () => PurchaseService.instance.restore(),
              ),
              DsRow(
                title: tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über die App', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Informazioni'),
                subtitle: tr(zh: '${Branding.appName} · 版本 ${Branding.version}', en: '${Branding.appName} · Version ${Branding.version}', zht: '${Branding.appName} · 版本 ${Branding.version}', ja: '${Branding.appName} · バージョン ${Branding.version}', ko: '${Branding.appName} · 버전 ${Branding.version}', de: '${Branding.appName} · Version ${Branding.version}', fr: '${Branding.appName} · version ${Branding.version}', es: '${Branding.appName} · versión ${Branding.version}', pt: '${Branding.appName} · versão ${Branding.version}', it: '${Branding.appName} · versione ${Branding.version}'),
                trailing: icon(Icons.info_outline),
                onTap: () => openTextPage(context, tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über die App', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Informazioni'), Branding.aboutText),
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
                ? Text(tr(zh: '已解锁', en: 'Unlocked', zht: '已解鎖', ja: '解除済み', ko: '해제됨', de: 'Freigeschaltet', fr: 'Débloqué', es: 'Desbloqueado', pt: 'Desbloqueado', it: 'Sbloccato'), style: sys(14, FontWeight.w700, color: c.accent))
                : ProPriceText(fallback: r'$3.99', style: sys(14, FontWeight.w700, color: c.accent, tabular: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          store.pro
              ? tr(zh: '完整目录、更长的预报、导入 TLE。谢谢支持。', en: 'Full catalogue, longer forecasts and imported TLEs. Thank you.', zht: '完整目錄、更長的預報、匯入 TLE。感謝支持。', ja: '全カタログ、長い予報、TLE の取り込み。ありがとうございます。', ko: '전체 목록, 더 긴 예보, TLE 가져오기. 감사합니다.', de: 'Ganzer Katalog, längere Vorhersagen, eigene TLEs. Danke!', fr: 'Catalogue complet, prévisions plus longues et TLE importés. Merci.', es: 'Catálogo completo, previsiones más largas y TLE importados. Gracias.', pt: 'Catálogo completo, previsões mais longas e TLEs importados. Obrigado.', it: 'Catalogo completo, previsioni più lunghe e TLE importati. Grazie.')
              : tr(zh: '完整目录、更长的预报和导入的 TLE。', en: 'Full catalogue, longer forecasts and imported TLEs.', zht: '完整目錄、更長的預報與匯入的 TLE。', ja: '全カタログ、長い予報、TLE の取り込み。', ko: '전체 목록, 더 긴 예보, TLE 가져오기.', de: 'Ganzer Katalog, längere Vorhersagen, eigene TLEs.', fr: 'Catalogue complet, prévisions plus longues et TLE importés.', es: 'Catálogo completo, previsiones más largas y TLE importados.', pt: 'Catálogo completo, previsões mais longas e TLEs importados.', it: 'Catalogo completo, previsioni più lunghe e TLE importati.'),
          style: sys(16, FontWeight.w400, height: 22, color: c.muted),
        ),
        if (!store.pro) ...[
          const SizedBox(height: 4),
          Transform.translate(
            offset: const Offset(-6, 0),
            child: DsLink(
              label: tr(zh: '了解 Pro', en: 'Explore Pro', zht: '了解 Pro', ja: 'Pro について', ko: 'Pro 알아보기', de: 'Pro ansehen', fr: 'Découvrir Pro', es: 'Ver Pro', pt: 'Conhecer o Pro', it: 'Scopri Pro'),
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
