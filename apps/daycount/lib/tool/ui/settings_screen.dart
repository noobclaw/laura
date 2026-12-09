import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'paywall_screen.dart';
import 'widgets_screen.dart';

/// Settings in the required order: Pro → Language → Privacy → widget
/// refresh → Rate → Restore → About.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});
  final EventStore store;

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
                subtitle: tr(zh: '数据只留在这台手机上', en: 'Your data stays on this device', zht: '資料只留在這台裝置上', ja: 'データはこの端末の中だけ', ko: '데이터는 이 기기에만 저장', de: 'Deine Daten bleiben auf dem Gerät', fr: 'Vos données restent sur l’appareil', es: 'Tus datos se quedan en el dispositivo', pt: 'Seus dados ficam no aparelho', it: 'I tuoi dati restano sul dispositivo'),
                trailing: icon(Icons.lock_outline),
                onTap: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), Branding.privacyPolicy),
              ),
              DsRow(
                title: tr(zh: '刷新小组件', en: 'Refresh widget', zht: '重新整理小工具', ja: 'ウィジェットを更新', ko: '위젯 새로고침', de: 'Widget aktualisieren', fr: 'Actualiser le widget', es: 'Actualizar widget', pt: 'Atualizar widget', it: 'Aggiorna widget'),
                subtitle: tr(zh: '把置顶或最近的日子同步到桌面', en: 'Sync your pinned or nearest day to the home screen', zht: '把置頂或最近的日子同步到桌面', ja: '固定した日または一番近い日をホーム画面へ', ko: '고정한 날이나 가장 가까운 날을 홈 화면에 동기화', de: 'Angehefteten oder nächsten Tag auf den Home-Bildschirm bringen', fr: 'Envoyer le jour épinglé ou le plus proche sur l’écran d’accueil', es: 'Lleva el día fijado o el más próximo a la pantalla de inicio', pt: 'Leve o dia fixado ou o mais próximo à tela inicial', it: 'Porta il giorno fissato o il più vicino nella schermata Home'),
                trailing: icon(Icons.chevron_right),
                onTap: () => refreshWidget(context, store),
              ),
              DsRow(
                title: tr(zh: '给我们评分', en: 'Rate this app', zht: '為我們評分', ja: 'このアプリを評価', ko: '앱 평가하기', de: 'App bewerten', fr: 'Noter l’app', es: 'Valorar la app', pt: 'Avaliar o app', it: 'Valuta l’app'),
                trailing: icon(Icons.star_outline),
                // Opens the App Store review page; no reward, no fake stars.
                onTap: () => InAppReview.instance.openStoreListing(appStoreId: Branding.appStoreId),
              ),
              DsRow(
                title: tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'),
                subtitle: store.pro ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro は解除済み', ko: 'Pro 잠금 해제됨', de: 'Pro ist freigeschaltet', fr: 'Pro est débloqué', es: 'Pro está desbloqueado', pt: 'Pro desbloqueado', it: 'Pro è sbloccato') : null,
                trailing: icon(Icons.restore),
                onTap: () => PurchaseService.instance.restore(),
              ),
              DsRow(
                title: tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Informazioni'),
                subtitle: tr(zh: '${Branding.appName} · 版本 ${Branding.version}', en: '${Branding.appName} · Version ${Branding.version}', zht: '${Branding.appName} · 版本 ${Branding.version}', ja: '${Branding.appName} · バージョン ${Branding.version}', ko: '${Branding.appName} · 버전 ${Branding.version}', de: '${Branding.appName} · Version ${Branding.version}', fr: '${Branding.appName} · Version ${Branding.version}', es: '${Branding.appName} · Versión ${Branding.version}', pt: '${Branding.appName} · Versão ${Branding.version}', it: '${Branding.appName} · Versione ${Branding.version}'),
                trailing: icon(Icons.info_outline),
                onTap: () => openTextPage(context, tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Informazioni'), Branding.aboutText),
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
  final EventStore store;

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
            child: Text(tr(zh: '倒数日 Pro', en: 'Daybird Pro', zht: '倒數日 Pro', ja: 'Daybird Pro', ko: 'Daybird Pro', de: 'Daybird Pro', fr: 'Daybird Pro', es: 'Daybird Pro', pt: 'Daybird Pro', it: 'Daybird Pro'), style: display(30, FontWeight.w400, height: 36, color: c.ink)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
            child: store.pro
                ? Text(tr(zh: '已解锁', en: 'Unlocked', zht: '已解鎖', ja: '解除済み', ko: '해제됨', de: 'Freigeschaltet', fr: 'Débloqué', es: 'Desbloqueado', pt: 'Desbloqueado', it: 'Sbloccato'), style: sys(14, FontWeight.w700, color: c.accent))
                : ProPriceText(fallback: r'$1.99', style: sys(14, FontWeight.w700, color: c.accent, tabular: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          store.pro
              ? tr(zh: '日子不限数量，八种墨色都能用。谢谢支持。', en: 'Unlimited days and every ink color. Thank you.', zht: '日子不限數量，八種墨色都能用。謝謝支持。', ja: '日数は無制限、インクは 8 色すべて使えます。ありがとうございます。', ko: '날짜는 무제한, 잉크 8가지를 모두 쓸 수 있어요. 감사합니다.', de: 'Unbegrenzte Tage und alle Tintenfarben. Danke!', fr: 'Jours illimités et toutes les encres. Merci.', es: 'Días ilimitados y todas las tintas. Gracias.', pt: 'Dias ilimitados e todas as tintas. Obrigado.', it: 'Giorni illimitati e tutti gli inchiostri. Grazie.')
              : tr(zh: '日子不限数量，八种墨色全部解锁。', en: 'Unlimited days and every ink color.', zht: '日子不限數量，八種墨色全部解鎖。', ja: '日数は無制限、インクは 8 色すべて。', ko: '날짜 무제한, 잉크 8가지 모두.', de: 'Unbegrenzte Tage und alle Tintenfarben.', fr: 'Jours illimités et toutes les encres.', es: 'Días ilimitados y todas las tintas.', pt: 'Dias ilimitados e todas as tintas.', it: 'Giorni illimitati e tutti gli inchiostri.'),
          style: sys(16, FontWeight.w400, height: 22, color: c.muted),
        ),
        if (!store.pro) ...[
          const SizedBox(height: 4),
          Transform.translate(
            offset: const Offset(-6, 0),
            child: DsLink(
              label: tr(zh: '了解 Pro', en: 'Explore Pro', zht: '了解 Pro', ja: 'Pro を見る', ko: 'Pro 알아보기', de: 'Pro ansehen', fr: 'Découvrir Pro', es: 'Ver Pro', pt: 'Conhecer o Pro', it: 'Scopri Pro'),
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
