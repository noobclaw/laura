import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../models.dart';
import '../store.dart';
import 'calendar_block.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';

/// Full-screen paywall: what Pro adds, the store's own localized price
/// (`$1.99` only while the store has not answered), Unlock, Restore. The Pro
/// flag itself is flipped by PurchaseService's onUnlocked (main.dart), so a
/// purchase restored on another device arrives the same way.
Future<void> showPaywall(BuildContext context, EventStore store, {String? reason}) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ProUnlockCloser(child: PaywallScreen(store: store, reason: reason)),
  ));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, required this.store, this.reason});
  final EventStore store;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final ps = PurchaseService.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([store, ps.buying, ps.restoring]),
      builder: (context, _) => _buildPaywall(context, ps),
    );
  }

  Widget _buildPaywall(BuildContext context, PurchaseService ps) {
    final isBuying = ps.buying.value;
    final isRestoring = ps.restoring.value;
    final busy = isBuying || isRestoring;
    final c = DsColors.of(context);
    final today = dateOnly(DateTime.now());
    final featured = sortedEvents(store.events, today).firstOrNull ??
        CountdownEvent(
          id: 'sample',
          title: tr(zh: '下一个重要日子', en: 'Your next big day', zht: '下一個重要日子', ja: '次の大切な日', ko: '다음 소중한 날', de: 'Dein nächster großer Tag', fr: 'Votre prochain grand jour', es: 'Tu próximo gran día', pt: 'Seu próximo grande dia', it: 'Il tuo prossimo grande giorno'),
          date: today.add(const Duration(days: 23)),
          pinned: true,
        );
    Widget benefit(String t, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.check, size: 22, color: c.ink),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: sys(17, FontWeight.w600, height: 24, color: c.ink)),
                const SizedBox(height: 6),
                Text(s, style: sys(15, FontWeight.w400, height: 21, color: c.muted)),
              ]),
            ),
          ]),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: const DsTopBar(close: true),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            Center(
              child: SizedBox(
                width: 244,
                child: FittedBox(
                  child: SizedBox(
                    width: 392,
                    child: IgnorePointer(child: CalendarBlock(event: featured, today: today)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(tr(zh: '倒数日 Pro', en: 'Daybird Pro', zht: '倒數日 Pro', ja: 'Daybird Pro', ko: 'Daybird Pro', de: 'Daybird Pro', fr: 'Daybird Pro', es: 'Daybird Pro', pt: 'Daybird Pro', it: 'Daybird Pro'), style: display(48, FontWeight.w400, height: 54, color: c.ink)),
            const SizedBox(height: 8),
            Text(reason ?? tr(zh: '给每一个重要日子都留个位置。', en: 'Make room for the dates that matter.', zht: '給每一個重要日子都留個位置。', ja: '大切な日を、もっと残せるように。', ko: '소중한 날을 위한 자리를 더 넉넉하게.', de: 'Platz für die Tage, die zählen.', fr: 'De la place pour les dates qui comptent.', es: 'Espacio para las fechas que importan.', pt: 'Espaço para as datas que importam.', it: 'Spazio per le date che contano.'),
                style: sys(18, FontWeight.w400, height: 25, color: c.muted)),
            const SizedBox(height: 30),
            benefit(tr(zh: '记下每一个重要日子', en: 'Keep every important date', zht: '記下每一個重要日子', ja: '大切な日をすべて記録', ko: '소중한 날을 모두 기록', de: 'Jedes wichtige Datum behalten', fr: 'Gardez chaque date importante', es: 'Guarda cada fecha importante', pt: 'Guarde cada data importante', it: 'Conserva ogni data importante'),
                tr(zh: '日子不限数量，免费版可存 ${EventStore.freeLimit} 个。',
                    en: 'Unlimited days. The free plan keeps ${_spell(EventStore.freeLimit)}.',
                    zht: '日子不限數量，免費版可存 ${EventStore.freeLimit} 個。',
                    ja: '日数は無制限。無料版は ${EventStore.freeLimit} 件まで。',
                    ko: '날짜 수 제한 없음. 무료 버전은 ${EventStore.freeLimit}개까지.',
                    de: 'Unbegrenzt viele Tage. Gratis sind ${EventStore.freeLimit}.',
                    fr: 'Jours illimités. La version gratuite en garde ${EventStore.freeLimit}.',
                    es: 'Días ilimitados. El plan gratuito guarda ${EventStore.freeLimit}.',
                    pt: 'Dias ilimitados. O plano gratuito guarda ${EventStore.freeLimit}.',
                    it: 'Giorni illimitati. Il piano gratuito ne conserva ${EventStore.freeLimit}.')),
            benefit(tr(zh: '八种墨色随便选', en: 'Choose all eight ink colors', zht: '八種墨色隨你選', ja: 'インク 8 色すべて', ko: '잉크 8가지 모두 사용', de: 'Alle acht Tintenfarben', fr: 'Les huit encres', es: 'Las ocho tintas', pt: 'Todas as oito tintas', it: 'Tutti gli otto inchiostri'),
                tr(zh: '每个日子配它自己的颜色。', en: 'Match each day to its own color.', zht: '每個日子配上自己的顏色。', ja: 'それぞれの日に、その日の色を。', ko: '날마다 어울리는 색을 골라 보세요.', de: 'Jeder Tag bekommt seine eigene Farbe.', fr: 'Chaque jour a sa propre couleur.', es: 'Cada día con su propio color.', pt: 'Cada dia com a sua própria cor.', it: 'Ogni giorno con il suo colore.')),
            benefit(tr(zh: '付一次，一直用', en: 'Pay once, yours for good', zht: '付一次，一直用', ja: '一度の購入でずっと', ko: '한 번 구매로 계속', de: 'Einmal zahlen, für immer', fr: 'Payez une fois, pour toujours', es: 'Pagas una vez, para siempre', pt: 'Pague uma vez, para sempre', it: 'Paghi una volta, per sempre'),
                tr(zh: '没有订阅，不用账号。置顶、每年重复和小组件本来就对所有人免费。', en: 'No subscription, no account. Pinning, yearly repeats and widgets stay free for everyone.', zht: '沒有訂閱，不用帳號。置頂、每年重複和小工具本來就對所有人免費。', ja: 'サブスクなし、アカウント不要。固定・毎年の繰り返し・ウィジェットは誰でも無料です。', ko: '구독도 계정도 필요 없어요. 고정, 매년 반복, 위젯은 누구에게나 무료입니다.', de: 'Kein Abo, kein Konto. Anheften, jährliche Wiederholung und Widgets bleiben für alle gratis.', fr: 'Sans abonnement ni compte. Épingles, répétition annuelle et widgets restent gratuits pour tous.', es: 'Sin suscripción ni cuenta. Fijar, repetir cada año y los widgets siguen gratis para todos.', pt: 'Sem assinatura nem conta. Fixar, repetir todo ano e os widgets continuam grátis para todos.', it: 'Nessun abbonamento né account. Fissare, ripetere ogni anno e i widget restano gratis per tutti.')),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(
                flex: 3,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(zh: '一次买断', en: 'One-time purchase', zht: '一次買斷', ja: '買い切り', ko: '한 번 구매', de: 'Einmalkauf', fr: 'Achat unique', es: 'Pago único', pt: 'Compra única', it: 'Acquisto unico'), style: sys(18, FontWeight.w400, color: c.ink)),
                  const SizedBox(height: 2),
                  Text(tr(zh: '不是订阅', en: 'No subscription', zht: '不是訂閱', ja: 'サブスクではありません', ko: '구독 아님', de: 'Kein Abo', fr: 'Sans abonnement', es: 'Sin suscripción', pt: 'Sem assinatura', it: 'Nessun abbonamento'), style: sys(15, FontWeight.w400, color: c.muted)),
                ]),
              ),
              const SizedBox(width: 12),
              Flexible(
                flex: 2,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: ProPriceText(
                    fallback: r'$1.99',
                    style: display(46, FontWeight.w400, color: c.ink),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 26),
            DsButton(
              loading: isBuying,
              label: store.pro
                  ? tr(
                      zh: 'Pro 已解锁',
                      en: 'Pro is unlocked',
                      zht: 'Pro 已解鎖',
                      ja: 'Pro は解除済みです',
                      ko: 'Pro가 잠금 해제되었습니다',
                      de: 'Pro ist freigeschaltet',
                      fr: 'Pro est débloqué',
                      es: 'Pro está desbloqueado',
                      pt: 'Pro está desbloqueado',
                      it: 'Pro è sbloccato',
                    )
                  : tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', ko: 'Pro 잠금 해제', de: 'Pro freischalten', fr: 'Débloquer Pro', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', it: 'Sblocca Pro'),
              onPressed: store.pro || isRestoring ? null : ps.buyPro,
            ),
            const SizedBox(height: 10),
            Center(
              child: DsLink(
                label: tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'),
                color: busy ? c.muted.withValues(alpha: .5) : c.muted,
                onPressed: busy ? null : ps.restore,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(alignment: WrapAlignment.center, spacing: 16, children: [
              DsLink(
                  label: tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'),
                  color: c.muted,
                  onPressed: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), Branding.privacyPolicy)),
              DsLink(
                  label: tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Condizioni d’uso'),
                  color: c.muted,
                  onPressed: () => openTextPage(context, tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Condizioni d’uso'), termsText())),
            ]),
          ],
        ),
      ),
    );
  }
}

String _spell(int n) => const {3: 'three', 4: 'four', 5: 'five', 6: 'six'}[n] ?? '$n';

String termsText() {
  if (defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    return _appleTermsText();
  }
  const playTerms = 'https://play.google.com/intl/en_us/about/play-terms/';
  return tr(
    zh: '本 App 的使用受 Google Play 服务条款约束。\n$playTerms\n\n'
        'Pro 为一次性购买。使用同一 Google Play 账号可随时恢复购买。',
    en: 'Use of this app is governed by the Google Play Terms of Service.\n$playTerms\n\n'
        'Pro is a one-time purchase. You can restore it any time using the same Google Play account.',
    zht: '本 App 的使用受 Google Play 服務條款約束。\n$playTerms\n\n'
        'Pro 為一次性購買。使用同一 Google Play 帳號可隨時恢復購買。',
    ja: '本アプリには Google Play 利用規約が適用されます。\n$playTerms\n\n'
        'Pro は買い切りです。同じ Google Play アカウントでいつでも購入を復元できます。',
    ko: '이 앱에는 Google Play 서비스 약관이 적용됩니다.\n$playTerms\n\n'
        'Pro는 한 번만 구매하면 됩니다. 같은 Google Play 계정으로 언제든 구매를 복원할 수 있습니다.',
    de: 'Für diese App gelten die Nutzungsbedingungen von Google Play.\n$playTerms\n\n'
        'Pro ist ein Einmalkauf. Mit demselben Google Play-Konto kannst du ihn jederzeit wiederherstellen.',
    fr: 'Cette application est soumise aux conditions d’utilisation de Google Play.\n$playTerms\n\n'
        'Pro est un achat unique. Vous pouvez le restaurer à tout moment avec le même compte Google Play.',
    es: 'Esta aplicación se rige por las condiciones del servicio de Google Play.\n$playTerms\n\n'
        'Pro es un pago único. Puedes restaurar la compra cuando quieras con la misma cuenta de Google Play.',
    pt: 'Este app está sujeito aos termos de serviço do Google Play.\n$playTerms\n\n'
        'O Pro é uma compra única. Você pode restaurá-la a qualquer momento com a mesma conta do Google Play.',
    it: 'A questa app si applicano i termini di servizio di Google Play.\n$playTerms\n\n'
        'Pro è un acquisto unico. Puoi ripristinarlo in qualsiasi momento con lo stesso account Google Play.',
  );
}

String _appleTermsText() => tr(
      zh: '本 App 的使用受 Apple 标准最终用户许可协议（EULA）约束：\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro 为一次性购买，不是订阅；在同一 Apple 账号下可随时「恢复购买」。',
      en: 'Use of this app is governed by Apple’s Standard End User License Agreement (EULA):\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro is a one-time purchase, not a subscription. Use Restore purchases on the same Apple account at any time.',
      zht: '本 App 的使用受 Apple 標準終端使用者授權合約（EULA）約束：\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro 為一次性購買，不是訂閱；在同一 Apple 帳號下可隨時「恢復購買」。',
      ja: '本アプリの利用には Apple の標準使用許諾契約（EULA）が適用されます：\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro はサブスクではなく買い切りです。同じ Apple アカウントでいつでも「購入を復元」できます。',
      ko: '이 앱의 사용에는 Apple 표준 최종 사용자 라이선스 계약(EULA)이 적용됩니다:\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro는 구독이 아닌 한 번 구매입니다. 같은 Apple 계정이라면 언제든 ‘구매 복원’을 사용할 수 있습니다.',
      de: 'Für die Nutzung dieser App gilt Apples Standard-Endbenutzer-Lizenzvertrag (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro ist ein Einmalkauf, kein Abo. Mit „Käufe wiederherstellen“ bekommst du es mit demselben Apple-Account jederzeit zurück.',
      fr: 'L’utilisation de cette app est régie par le contrat de licence utilisateur final standard d’Apple (EULA) :\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro est un achat unique, pas un abonnement. Utilisez « Restaurer les achats » avec le même compte Apple à tout moment.',
      es: 'El uso de esta app se rige por el Contrato de Licencia de Usuario Final estándar de Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro es un pago único, no una suscripción. Usa «Restaurar compras» con la misma cuenta de Apple cuando quieras.',
      pt: 'O uso deste app é regido pelo Contrato de Licença de Usuário Final padrão da Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nO Pro é uma compra única, não uma assinatura. Use “Restaurar compras” com a mesma conta Apple a qualquer momento.',
      it: 'L’uso di questa app è regolato dal Contratto di licenza standard per l’utente finale di Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro è un acquisto unico, non un abbonamento. Usa «Ripristina acquisti» con lo stesso account Apple in qualsiasi momento.',
    );

void openTextPage(BuildContext context, String title, String body) {
  Navigator.of(context).push(MaterialPageRoute(builder: (ctx) {
    final c = DsColors.of(ctx);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: title),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: SelectableText(body.trim(), style: DsText.body(c).copyWith(height: 1.55)),
        ),
      ),
    );
  }));
}
