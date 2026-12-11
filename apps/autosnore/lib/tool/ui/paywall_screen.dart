import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'ridge.dart';

/// Full-screen paywall. Price comes from the store ($3.99 only until it
/// answers); the Pro flag is flipped by PurchaseService.onUnlocked in main.
Future<void> showPaywall(BuildContext context, AutoSnoreStore store, {String? reason}) {
  PurchaseService.instance.ensurePrice();
  return Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ProUnlockCloser(child: PaywallScreen(store: store, reason: reason)),
  ));
}

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key, required this.store, this.reason});
  final AutoSnoreStore store;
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
    final c = DsColors.of(context);
    Widget benefit(String t, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 1), child: Icon(Icons.check, size: 21, color: c.ink)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: display(16, FontWeight.w500, height: 22, color: c.ink)),
                const SizedBox(height: 6),
                Text(s, style: sys(13, FontWeight.w400, height: 19, color: c.muted)),
              ]),
            ),
          ]),
        );
    final last = store.sessions.isEmpty ? null : store.sessions.first;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(trailing: IconButton(
        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
        onPressed: () => Navigator.of(context).maybePop(),
        icon: Icon(Icons.close, color: c.ink),
      )),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            if (last != null) ...[
              const SizedBox(height: 28),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: NightRidge(session: last, height: 84, labelSize: 10),
              ),
              const SizedBox(height: 40),
            ] else
              const SizedBox(height: 24),
            Text('AutoSnore Pro', style: display(30, FontWeight.w600, color: c.ink)),
            const SizedBox(height: 10),
            Text(reason ?? tr(zh: '把每一晚看得更长远。', en: 'A longer view of your nights.', zht: '把每一晚看得更長遠。', ja: 'あなたの夜を、もっと長い目で。', ko: '내 밤을 더 길게 돌아보세요.', de: 'Ein längerer Blick auf deine Nächte.', fr: 'Un regard plus long sur vos nuits.', es: 'Una vista más amplia de tus noches.', pt: 'Uma visão mais ampla das suas noites.', it: 'Uno sguardo più lungo sulle tue notti.'),
                style: sys(16, FontWeight.w400, height: 23, color: c.muted)),
            const SizedBox(height: 30),
            benefit(tr(zh: '保留不止三晚', en: 'Keep more than three nights', zht: '保留不只三晚', ja: '3夜より前も残す', ko: '3일 넘게 보관', de: 'Mehr als drei Nächte behalten', fr: 'Gardez plus de trois nuits', es: 'Guarda más de tres noches', pt: 'Guarde mais de três noites', it: 'Conserva più di tre notti'),
                tr(zh: '在本机保存全部历史。', en: 'Unlimited history on your device.', zht: '在本機保存全部歷史。', ja: '端末内に履歴を無制限に保存。', ko: '기기에 기록을 무제한 보관합니다.', de: 'Unbegrenzter Verlauf auf deinem Gerät.', fr: 'Historique illimité sur votre appareil.', es: 'Historial ilimitado en tu dispositivo.', pt: 'Histórico ilimitado no seu aparelho.', it: 'Cronologia illimitata sul tuo dispositivo.')),
            benefit(tr(zh: '看清每晚的变化', en: 'See changes across nights', zht: '看清每晚的變化', ja: '夜ごとの変化を見る', ko: '밤별 변화 보기', de: 'Veränderungen sehen', fr: 'Voyez l’évolution', es: 'Ve los cambios entre noches', pt: 'Veja a mudança entre noites', it: 'Vedi i cambiamenti'),
                tr(zh: '按周对比与鼾声指数趋势。', en: 'Weekly comparisons and snore-index trends.', zht: '按週比較與鼾聲指數趨勢。', ja: '週ごとの比較といびき指数の推移。', ko: '주별 비교와 코골이 지수 추이.', de: 'Wochenvergleiche und Schnarchindex-Trends.', fr: 'Comparaisons hebdomadaires et tendances de l’indice de ronflement.', es: 'Comparativas semanales y tendencias del índice de ronquido.', pt: 'Comparações semanais e tendências do índice de ronco.', it: 'Confronti settimanali e andamento dell’indice di russamento.')),
            benefit(tr(zh: '导出你的记录', en: 'Export your records', zht: '匯出你的記錄', ja: '記録を書き出す', ko: '기록 내보내기', de: 'Daten exportieren', fr: 'Exportez vos données', es: 'Exporta tus registros', pt: 'Exporte seus registros', it: 'Esporta i tuoi dati'),
                tr(zh: 'CSV 摘要与事件数据,不含任何音频。', en: 'CSV summaries and event data. No audio files.', zht: 'CSV 摘要與事件資料，不含任何音訊。', ja: 'CSV のサマリーとイベントデータ。音声ファイルは含みません。', ko: 'CSV 요약과 이벤트 데이터. 오디오 파일은 없습니다.', de: 'CSV-Übersichten und Ereignisdaten. Keine Audiodateien.', fr: 'Résumés et épisodes en CSV. Aucun fichier audio.', es: 'Resúmenes y episodios en CSV. Sin archivos de audio.', pt: 'Resumos e episódios em CSV. Sem arquivos de áudio.', it: 'Riepiloghi ed episodi in CSV. Nessun file audio.')),
            const SizedBox(height: 18),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Expanded(
                flex: 3,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(zh: '一次买断', en: 'One-time purchase', zht: '一次買斷', ja: '買い切り', ko: '한 번 구매', de: 'Einmalkauf', fr: 'Achat unique', es: 'Pago único', pt: 'Compra única', it: 'Acquisto unico'), style: display(16, FontWeight.w400, color: c.ink)),
                  const SizedBox(height: 4),
                  Text(tr(zh: '不是订阅', en: 'No subscription', zht: '不是訂閱', ja: 'サブスクではありません', ko: '구독 아님', de: 'Kein Abo', fr: 'Sans abonnement', es: 'Sin suscripción', pt: 'Sem assinatura', it: 'Nessun abbonamento'), style: sys(13, FontWeight.w400, color: c.muted)),
                ]),
              ),
              const SizedBox(width: 12),
              Flexible(
                flex: 2,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: ProPriceText(
                    fallback: r'$3.99',
                    style: display(40, FontWeight.w700, color: c.ink, tabular: true),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 26),
            DsButton(
              label: store.pro ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro は解除済み', ko: 'Pro 잠금 해제됨', de: 'Pro ist freigeschaltet', fr: 'Pro est débloqué', es: 'Pro desbloqueado', pt: 'Pro desbloqueado', it: 'Pro sbloccato') : tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', ko: 'Pro 잠금 해제', de: 'Pro freischalten', fr: 'Débloquer Pro', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', it: 'Sblocca Pro'),
              loading: isBuying,
              onPressed: store.pro || isRestoring ? null : ps.buyPro,
            ),
            const SizedBox(height: 14),
            Center(
              child: DsLink(
                label: tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'),
                color: c.muted,
                onPressed: isBuying || isRestoring ? null : ps.restore,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(alignment: WrapAlignment.center, spacing: 16, children: [
              DsLink(
                  label: tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'),
                  color: c.muted,
                  onPressed: () => openPrivacyPage(context)),
              DsLink(
                  label: tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Termini d’uso'),
                  color: c.muted,
                  onPressed: () => openTextPage(context, tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Termini d’uso'), termsText())),
            ]),
          ],
        ),
      ),
    );
  }
}

String termsText() {
  final platform = defaultTargetPlatform;
  final storeTerms = platform == TargetPlatform.iOS || platform == TargetPlatform.macOS
      ? _appleTerms()
      : _googlePlayTerms();
  return '$storeTerms\n\n${_medicalDisclaimer()}';
}

String _appleTerms() => tr(
      zh: '本 App 的使用受 Apple 标准最终用户许可协议（EULA）约束：\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro 为一次性购买，不是订阅；在同一 Apple 账号下可随时「恢复购买」。',
      en: 'Use of this app is governed by Apple’s Standard End User License Agreement (EULA):\n'
          'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\n'
          'Pro is a one-time purchase, not a subscription. Use Restore purchases on the same Apple account at any time.',
      zht: '本 App 的使用受 Apple 標準終端使用者授權合約（EULA）規範：\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro 為一次性購買，不是訂閱；在同一個 Apple 帳號下可隨時「恢復購買」。',
      ja: 'このアプリの利用には、Apple の標準エンドユーザー使用許諾契約（EULA）が適用されます：\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro は買い切りで、サブスクリプションではありません。同じ Apple アカウントでいつでも「購入を復元」できます。',
      ko: '이 앱의 사용에는 Apple 표준 최종 사용자 사용권 계약(EULA)이 적용됩니다:\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro는 구독이 아닌 한 번 구매입니다. 같은 Apple 계정에서 언제든 ‘구매 복원’을 사용할 수 있습니다.',
      de: 'Für die Nutzung dieser App gilt Apples Standard-Endbenutzer-Lizenzvertrag (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro ist ein Einmalkauf, kein Abo. Mit „Käufe wiederherstellen“ bekommst du es mit derselben Apple-ID jederzeit zurück.',
      fr: 'L’utilisation de cette app est régie par le contrat de licence utilisateur final standard d’Apple (EULA)\u00A0:\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro est un achat unique, pas un abonnement. Utilisez «\u00A0Restaurer les achats\u00A0» avec le même compte Apple à tout moment.',
      es: 'El uso de esta app se rige por el Contrato de licencia de usuario final estándar de Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro es un pago único, no una suscripción. Usa «Restaurar compras» con la misma cuenta de Apple cuando quieras.',
      pt: 'O uso deste app é regido pelo Contrato de Licença de Usuário Final padrão da Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nO Pro é uma compra única, não uma assinatura. Use “Restaurar compras” com a mesma conta Apple a qualquer momento.',
      it: 'L’uso di questa app è regolato dal Contratto di licenza per l’utente finale standard di Apple (EULA):\nhttps://www.apple.com/legal/internet-services/itunes/dev/stdeula/\n\nPro è un acquisto unico, non un abbonamento. Usa «Ripristina acquisti» con lo stesso account Apple in qualsiasi momento.',
    );

String _googlePlayTerms() {
  const url = 'https://play.google.com/intl/en_us/about/play-terms/';
  return tr(
    zh: '本 App 的使用受 Google Play 服务条款约束：\n$url\n\nPro 为一次性购买，并非订阅。可使用同一 Google Play 账号恢复购买。',
    en: 'Use of this app is governed by the Google Play Terms of Service:\n$url\n\nPro is a one-time purchase. Use Restore purchases with the same Google Play account.',
    zht: '本 App 的使用受 Google Play 服務條款約束：\n$url\n\nPro 為一次性購買，並非訂閱。可使用同一個 Google Play 帳號恢復購買。',
    ja: 'このアプリの利用には Google Play 利用規約が適用されます：\n$url\n\nPro は買い切りです。同じ Google Play アカウントで購入を復元できます。',
    ko: '이 앱에는 Google Play 서비스 약관이 적용됩니다:\n$url\n\nPro는 일회성 구매입니다. 같은 Google Play 계정에서 구매를 복원할 수 있습니다.',
    de: 'Für diese App gelten die Nutzungsbedingungen von Google Play:\n$url\n\nPro ist ein Einmalkauf. Du kannst den Kauf mit demselben Google Play-Konto wiederherstellen.',
    fr: 'Cette application est soumise aux conditions d’utilisation de Google Play :\n$url\n\nPro est un achat unique. Vous pouvez le restaurer avec le même compte Google Play.',
    es: 'El uso de esta aplicación se rige por los Términos del Servicio de Google Play:\n$url\n\nPro es un pago único. Puedes restaurar la compra con la misma cuenta de Google Play.',
    pt: 'O uso deste app é regido pelos Termos de Serviço do Google Play:\n$url\n\nO Pro é uma compra única. Você pode restaurar a compra com a mesma conta do Google Play.',
    it: 'L’uso di questa app è soggetto ai Termini di servizio di Google Play:\n$url\n\nPro è un acquisto unico. Puoi ripristinarlo con lo stesso account Google Play.',
  );
}

String _medicalDisclaimer() => tr(
  zh: '鼾声评分与 dBFS 为设备相对数值，不是经过校准的声压级，也不是医疗诊断。',
  en: 'Snore scores and dBFS values are device-relative, not calibrated sound pressure, and not a medical diagnosis.',
  zht: '鼾聲評分與 dBFS 為裝置相對數值，不是經過校準的聲壓，也不是醫療診斷。',
  ja: 'いびきスコアと dBFS の値は端末ごとの相対値であり、校正された音圧ではなく、医療診断でもありません。',
  ko: '코골이 점수와 dBFS 값은 기기 기준의 상대값이며, 보정된 음압이 아니고 의료 진단도 아닙니다.',
  de: 'Schnarchwerte und dBFS-Werte sind gerätebezogen, kein kalibrierter Schalldruck und keine medizinische Diagnose.',
  fr: 'Les scores de ronflement et les valeurs dBFS sont relatifs à l’appareil, ne sont pas une pression acoustique calibrée et ne constituent pas un diagnostic médical.',
  es: 'Las puntuaciones de ronquido y los valores dBFS son relativos al dispositivo, no una presión sonora calibrada ni un diagnóstico médico.',
  pt: 'As pontuações de ronco e os valores em dBFS são relativos ao aparelho, não são pressão sonora calibrada nem um diagnóstico médico.',
  it: 'I punteggi di russamento e i valori dBFS sono relativi al dispositivo, non sono una pressione sonora calibrata né una diagnosi medica.',
);

void openPrivacyPage(BuildContext context) {
  final locale = switch (AppLanguage.effectiveCode) {
    'zh' => 'zh-Hans',
    'zht' => 'zh-Hant',
    'pt' => 'pt-BR',
    final code => code,
  };
  final url = Uri.https('256btc.com', '/privacy/autosnore/', {'lang': locale});
  openTextPage(
    context,
    tr(
      zh: '隐私政策',
      en: 'Privacy policy',
      zht: '隱私權政策',
      ja: 'プライバシーポリシー',
      ko: '개인정보 처리방침',
      de: 'Datenschutz',
      fr: 'Confidentialité',
      es: 'Privacidad',
      pt: 'Privacidade',
      it: 'Privacy',
    ),
    Branding.privacyPolicy,
    policyUrl: url,
  );
}

Future<void> _openPolicyOnline(BuildContext context, Uri url) async {
  try {
    if (await launchUrl(url, mode: LaunchMode.inAppBrowserView)) return;
  } on PlatformException {
    // Keep the offline policy available if a browser view cannot open.
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      content: SelectableText(url.toString()),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(MaterialLocalizations.of(dialogContext).closeButtonLabel),
        ),
      ],
    ),
  );
}

void openTextPage(BuildContext context, String title, String body, {Uri? policyUrl}) {
  Navigator.of(context).push(MaterialPageRoute(builder: (ctx) {
    final c = DsColors.of(ctx);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: title),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(body.trim(), style: DsText.body(c).copyWith(height: 1.55)),
              if (policyUrl != null)
                TextButton(
                  key: const ValueKey('privacy-online'),
                  onPressed: () => _openPolicyOnline(ctx, policyUrl),
                  child: Text(tr(
                    zh: '查看官网隐私政策',
                    en: 'Read the policy online',
                    zht: '查看官網隱私政策',
                    ja: 'ウェブでポリシーを読む',
                    ko: '웹에서 개인정보 처리방침 읽기',
                    de: 'Datenschutz online lesen',
                    fr: 'Lire la politique en ligne',
                    es: 'Leer la política en línea',
                    pt: 'Ler a política on-line',
                    it: 'Leggi l’informativa online',
                  )),
                ),
            ],
          ),
        ),
      ),
    );
  }));
}
