import 'package:flutter/material.dart';
import 'l10n.dart';

/// All per-app identity lives here. `scripts/new_app.mjs` rewrites the
/// string constants; tweak colors/links by hand per app.
///
/// i18n: per-locale display names come from store/listing.md. Same for the
/// android side: android/app/src/main/res/values{,-zh}/strings.xml.
abstract final class Branding {
  static const String appNameEn = 'Daybird';
  static const String appNameZh = '倒数日';
  static String get appName => tr(zh: appNameZh, en: appNameEn, zht: appNameEn, ja: appNameEn, ko: appNameEn, de: appNameEn, fr: appNameEn, es: appNameEn, pt: appNameEn, it: appNameEn);

  static const String version = '1.1.4';

  /// App Store ID, for the Settings "Rate this app" row.
  static const String appStoreId = '6808051854';

  /// Seed for the Material 3 color scheme — a warm coral that reads well both
  /// in the app and on the home-screen widget background.
  static const Color seedColor = Color(0xFFE7625F);

  /// Shown in Settings > About. Keep the no-network promise accurate:
  /// the app ships without the INTERNET permission.
  static String get aboutText => tr(
        zh: '倒数日 — 记录每个重要日子的倒计时与纪念日，全部在本机运行。'
            '桌面小组件一眼看到最近的日子。无账号、无广告、不联网。',
        en: 'Daybird — countdowns and days-since for every date that matters, '
            'all on your device. See the nearest day at a glance on the '
            'home-screen widget. No account, no ads, no network.',
        zht: '倒數日 — 為每個重要日子倒數或累計天數，全部在本機運行。桌面小工具一眼看到最近的日子。無帳號、無廣告、不連網。',
        ja: 'Daybird — 大切な日までのカウントダウンと経過日数を、すべて端末内で。ホーム画面ウィジェットで次の日がひと目でわかります。アカウント不要、広告なし、通信なし。',
        ko: 'Daybird — 소중한 날까지의 디데이와 지난 날짜를 모두 기기 안에서 계산합니다. 홈 화면 위젯으로 가장 가까운 날을 한눈에. 계정·광고·네트워크 없음.',
        de: 'Daybird – Countdowns und vergangene Tage für jedes wichtige Datum, komplett auf deinem Gerät. Das Widget zeigt den nächsten Tag auf einen Blick. Kein Konto, keine Werbung, kein Netzwerk.',
        fr: 'Daybird — comptes à rebours et jours écoulés pour chaque date importante, entièrement sur votre appareil. Le widget montre le prochain jour d’un coup d’œil. Sans compte, sans pub, sans réseau.',
        es: 'Daybird — cuentas atrás y días transcurridos para cada fecha importante, todo en tu dispositivo. El widget muestra el día más cercano de un vistazo. Sin cuenta, sin anuncios, sin red.',
        pt: 'Daybird — contagens regressivas e dias passados para cada data importante, tudo no seu aparelho. O widget mostra o dia mais próximo num relance. Sem conta, sem anúncios, sem rede.',
        it: 'Daybird — conti alla rovescia e giorni trascorsi per ogni data importante, tutto sul tuo dispositivo. Il widget mostra il giorno più vicino a colpo d’occhio. Nessun account, niente pubblicità, nessuna rete.',
      );

  static String get privacyPolicy => tr(
        zh: '''
倒数日不收集、不存储、也不传输任何个人数据。

所有事件与设置都只保存在你的设备本地。App 不申请网络访问权限，不含任何统计或广告 SDK，也不使用任何第三方服务。

你创建的日子只存在这台设备上，卸载 App 即随之删除。
''',
        en: '''
Daybird does not collect, store, or transmit any personal data.

All events and settings stay on your device. The app does not request network access, contains no analytics or advertising SDKs, and uses no third-party services.

The days you create live only on this device and are removed when you uninstall the app.
''',
        zht: '\n倒數日不收集、不儲存，也不傳輸任何個人資料。\n\n所有日子與設定都只保存在你的裝置上。App 不要求網路存取權限，不含任何分析或廣告 SDK，也不使用任何第三方服務。\n\n你建立的日子只存在這台裝置上，刪除 App 時一併移除。\n',
        ja: '\nDaybird は個人データを収集、保存、送信しません。\n\nすべての日付と設定はこの端末内にのみ保存されます。ネットワークへのアクセスは行わず、分析や広告の SDK もサードパーティのサービスも使用しません。\n\n作成した日付はこの端末にのみ存在し、アプリを削除すると一緒に削除されます。\n',
        ko: '\nDaybird는 어떤 개인 데이터도 수집·저장·전송하지 않습니다.\n\n모든 날짜와 설정은 이 기기에만 저장됩니다. 앱은 네트워크에 접근하지 않으며 분석·광고 SDK나 제3자 서비스를 사용하지 않습니다.\n\n만든 날짜는 이 기기에만 있으며 앱을 삭제하면 함께 삭제됩니다.\n',
        de: '\nDaybird erhebt, speichert und überträgt keine personenbezogenen Daten.\n\nAlle Tage und Einstellungen bleiben auf deinem Gerät. Die App greift nicht auf das Netzwerk zu, enthält keine Analyse- oder Werbe-SDKs und nutzt keine Dienste Dritter.\n\nDeine Tage existieren nur auf diesem Gerät und werden beim Löschen der App entfernt.\n',
        fr: '\nDaybird ne collecte, ne stocke et ne transmet aucune donnée personnelle.\n\nTous les jours et réglages restent sur votre appareil. L’app n’accède pas au réseau, ne contient aucun SDK d’analyse ou de publicité et n’utilise aucun service tiers.\n\nLes jours que vous créez n’existent que sur cet appareil et sont supprimés avec l’app.\n',
        es: '\nDaybird no recopila, almacena ni transmite ningún dato personal.\n\nTodos los días y ajustes se quedan en tu dispositivo. La app no accede a la red, no incluye SDK de analítica ni de publicidad y no usa servicios de terceros.\n\nLos días que creas solo existen en este dispositivo y se eliminan al desinstalar la app.\n',
        pt: '\nO Daybird não coleta, armazena nem transmite nenhum dado pessoal.\n\nTodos os dias e ajustes ficam no seu aparelho. O app não acessa a rede, não contém SDKs de análise ou publicidade e não usa serviços de terceiros.\n\nOs dias que você cria existem só neste aparelho e são apagados ao desinstalar o app.\n',
        it: '\nDaybird non raccoglie, conserva né trasmette alcun dato personale.\n\nTutti i giorni e le impostazioni restano sul tuo dispositivo. L’app non accede alla rete, non contiene SDK di analisi o pubblicità e non usa servizi di terze parti.\n\nI giorni che crei esistono solo su questo dispositivo e vengono rimossi disinstallando l’app.\n',
      );
}
