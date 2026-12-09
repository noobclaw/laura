import 'package:flutter/material.dart';
import 'l10n.dart';

/// All per-app identity lives here. `scripts/new_app.mjs` rewrites the
/// string constants; tweak colors/links by hand per app.
///
/// i18n: the script seeds the same display name into both languages — set the
/// proper per-locale names by hand (store/listing.md has both). Same for the
/// android side: android/app/src/main/res/values{,-zh}/strings.xml.
abstract final class Branding {
  static const String appNameEn = 'Remcard';
  static const String appNameZh = '记得';
  static String get appName => tr(zh: appNameZh, en: appNameEn, zht: appNameEn, ja: appNameEn, ko: appNameEn, de: appNameEn, fr: appNameEn, es: appNameEn, pt: appNameEn, it: appNameEn);

  static const String version = '1.2.2';

  /// App Store ID, for the Settings "Rate this app" row.
  static const String appStoreId = '6806790101';

  /// Seed for the Material 3 color scheme.
  static const Color seedColor = Color(0xFF00897B); // teal — calm, study-friendly

  /// Shown in Settings > About. Keep the no-network promise accurate:
  /// the app ships without the INTERNET permission.
  static String get aboutText => tr(
        zh: '记得(Remcard)— 纯离线的间隔重复记忆卡。'
            '建牌组、按 FSRS 算法复习,把知识记得更牢。'
            '无账号、无广告、无订阅,你的卡片永远不出这台手机。',
        en: 'Remcard — offline spaced-repetition flashcards. '
            'Build decks, review on the FSRS schedule, and remember more. '
            'No account, no ads, no subscription; your cards never leave this phone.',
        zht: 'Remcard:完全離線的間隔重複記憶卡。建立牌組、依 FSRS 排程複習,記得更多。無帳號、無廣告、無訂閱;你的卡片永遠不會離開這支手機。',
        ja: 'Remcard:オフラインで使える間隔反復の暗記カード。デッキを作り、FSRS のスケジュールで復習して、もっと覚えましょう。アカウントなし・広告なし・サブスクなし。カードがこのスマホから出ることはありません。',
        ko: 'Remcard: 오프라인 간격 반복 암기 카드. 덱을 만들고 FSRS 일정에 따라 복습해 더 많이 기억하세요. 계정·광고·구독 없음. 카드는 이 휴대폰 밖으로 나가지 않습니다.',
        de: 'Remcard – Karteikarten mit verteilter Wiederholung, komplett offline. Stapel anlegen, nach FSRS-Plan lernen und mehr behalten. Kein Konto, keine Werbung, kein Abo; deine Karten verlassen nie dieses Handy.',
        fr: 'Remcard — cartes mémoire à répétition espacée, hors ligne. Créez des paquets, révisez selon le planning FSRS et retenez davantage. Pas de compte, pas de pub, pas d’abonnement ; vos cartes ne quittent jamais ce téléphone.',
        es: 'Remcard: tarjetas de memoria con repetición espaciada, sin conexión. Crea mazos, repasa con el calendario FSRS y recuerda más. Sin cuenta, sin anuncios, sin suscripción; tus tarjetas nunca salen de este móvil.',
        pt: 'Remcard: flashcards com repetição espaçada, offline. Crie baralhos, revise no cronograma do FSRS e lembre mais. Sem conta, sem anúncios, sem assinatura; seus cartões nunca saem deste celular.',
        it: 'Remcard: flashcard con ripetizione dilazionata, offline. Crea mazzi, ripassa con il calendario FSRS e ricorda di più. Niente account, pubblicità o abbonamento; le tue carte non lasciano mai questo telefono.',
      );

  static String get privacyPolicy => tr(
        zh: '''
本应用不收集、不存储、不传输任何个人数据。

所有处理均在你的设备本地完成。应用不申请网络权限,不包含任何统计或广告 SDK,也不使用任何第三方服务。

你在应用内创建的数据仅保存在你的设备上,卸载应用即被删除。
''',
        en: '''
This app does not collect, store, or transmit any personal data.

All processing happens locally on your device. The app does not request network access, does not contain analytics or advertising SDKs, and does not use third-party services.

Data you create in the app stays on your device and is removed when you uninstall the app.
''',
        zht: '本 App 不會收集、儲存或傳送任何個人資料。\n\n所有處理都在你的裝置本機完成。App 不要求網路權限,不含任何分析或廣告 SDK,也不使用任何第三方服務。\n\n你在 App 內建立的資料只存在你的裝置上,刪除 App 時一併移除。',
        ja: 'このアプリは個人データを収集・保存・送信しません。\n\n処理はすべて端末内で行われます。ネットワークへのアクセスを求めず、分析や広告の SDK を含まず、第三者のサービスも使いません。\n\nアプリで作成したデータは端末内に保存され、アプリを削除すると消えます。',
        ko: '이 앱은 개인 데이터를 수집, 저장, 전송하지 않습니다.\n\n모든 처리는 기기에서 이루어집니다. 앱은 네트워크 접근을 요청하지 않으며 분석·광고 SDK나 제3자 서비스를 사용하지 않습니다.\n\n앱에서 만든 데이터는 기기에만 저장되며 앱을 삭제하면 지워집니다.',
        de: 'Diese App erfasst, speichert oder überträgt keine personenbezogenen Daten.\n\nAlle Verarbeitung findet lokal auf deinem Gerät statt. Die App fordert keinen Netzwerkzugriff an, enthält keine Analyse- oder Werbe-SDKs und nutzt keine Dienste Dritter.\n\nDaten, die du in der App anlegst, bleiben auf deinem Gerät und werden beim Löschen der App entfernt.',
        fr: 'Cette app ne collecte, ne stocke et ne transmet aucune donnée personnelle.\n\nTout le traitement se fait localement sur votre appareil. L’app ne demande pas d’accès au réseau, ne contient aucun SDK d’analyse ou de publicité et n’utilise aucun service tiers.\n\nLes données créées dans l’app restent sur votre appareil et sont supprimées avec l’app.',
        es: 'Esta app no recopila, almacena ni transmite datos personales.\n\nTodo el procesamiento ocurre en tu dispositivo. La app no pide acceso a la red, no incluye SDK de análisis ni de publicidad y no usa servicios de terceros.\n\nLos datos que creas en la app se quedan en tu dispositivo y se eliminan al desinstalarla.',
        pt: 'Este app não coleta, armazena nem transmite dados pessoais.\n\nTodo o processamento acontece no seu aparelho. O app não pede acesso à rede, não contém SDKs de análise ou publicidade e não usa serviços de terceiros.\n\nOs dados criados no app ficam no seu aparelho e são apagados ao desinstalá-lo.',
        it: 'Questa app non raccoglie, conserva né trasmette dati personali.\n\nTutta l’elaborazione avviene sul tuo dispositivo. L’app non richiede l’accesso alla rete, non contiene SDK di analisi o pubblicità e non usa servizi di terzi.\n\nI dati creati nell’app restano sul dispositivo e vengono eliminati disinstallandola.',
      );
}
