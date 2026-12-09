import 'package:flutter/material.dart';
import 'l10n.dart';

/// All per-app identity lives here. `scripts/new_app.mjs` rewrites the
/// string constants; tweak colors/links by hand per app.
///
/// The app name stays English in every language (factory rule 7), here, in
/// each `ios/Runner/<lang>.lproj/InfoPlist.strings` and in the Android
/// res/values*/strings.xml.
abstract final class Branding {
  static const String appNameEn = 'AutoSnore';
  static String get appName => appNameEn;

  static const String version = '1.1.3';

  /// App Store ID, for the Settings "Rate this app" row.
  static const String appStoreId = '6806894495';

  /// Seed for the Material 3 color scheme — plum purple (hue ≈ 290°), the
  /// app's own colour band; the night surfaces in tool/app_theme.dart are
  /// tuned to it.
  static const Color seedColor = Color(0xFF8E24AA);

  /// Shown in Settings > About. Keep the no-network promise accurate:
  /// the app ships without the INTERNET permission.
  static String get aboutText => tr(
        zh: '整夜离线记录你的打鼾与夜间响声。声音只在本机分析,不保存任何音频、'
            '无账号、无广告、无网络权限,数据不出手机。这是记录与自我观察工具,'
            '不用于医疗诊断。',
        en: 'Records your snoring and night noises all night, offline. Sound is '
            'analysed on-device — no audio is stored, no account, no ads, no '
            'network permission, nothing leaves your phone. A recording and '
            'self-observation tool, not for medical diagnosis.',
        zht: '整夜離線記錄你的打鼾與夜間聲響。聲音只在本機分析，不儲存任何音訊、無帳號、無廣告、無網路權限，資料不會離開手機。這是記錄與自我觀察工具，不用於醫療診斷。',
        ja: 'いびきと夜間の物音を、ひと晩中オフラインで記録します。音は端末内で解析し、音声は保存しません。アカウント不要、広告なし、ネットワーク権限なしで、データが端末の外に出ることはありません。記録とセルフチェックのためのツールであり、医療診断には使用できません。',
        ko: '코골이와 밤사이 소리를 밤새 오프라인으로 기록합니다. 소리는 기기에서만 분석하며 오디오는 저장하지 않습니다. 계정·광고·네트워크 권한이 없고 데이터가 휴대폰 밖으로 나가지 않습니다. 기록과 자가 관찰을 위한 도구이며, 의료 진단용이 아닙니다.',
        de: 'Zeichnet dein Schnarchen und nächtliche Geräusche die ganze Nacht offline auf. Der Ton wird auf dem Gerät analysiert – es wird kein Audio gespeichert, kein Konto, keine Werbung, keine Netzwerkberechtigung, nichts verlässt dein Telefon. Ein Werkzeug zum Aufzeichnen und Selbstbeobachten, nicht für medizinische Diagnosen.',
        fr: 'Enregistre vos ronflements et les bruits nocturnes toute la nuit, hors ligne. Le son est analysé sur l’appareil\u00A0: aucun audio n’est conservé, aucun compte, aucune publicité, aucune autorisation réseau, rien ne quitte votre téléphone. Un outil d’enregistrement et d’auto-observation, pas pour un diagnostic médical.',
        es: 'Registra tus ronquidos y los ruidos nocturnos toda la noche, sin conexión. El sonido se analiza en el dispositivo: no se guarda audio, sin cuenta, sin anuncios, sin permiso de red; nada sale de tu teléfono. Una herramienta de registro y autoobservación, no para diagnóstico médico.',
        pt: 'Registra seus roncos e os ruídos da noite inteira, offline. O som é analisado no aparelho: nenhum áudio é salvo, sem conta, sem anúncios, sem permissão de rede; nada sai do seu celular. Uma ferramenta de registro e auto-observação, não para diagnóstico médico.',
        it: 'Registra il tuo russare e i rumori notturni per tutta la notte, offline. Il suono viene analizzato sul dispositivo: nessun audio salvato, nessun account, nessuna pubblicità, nessun permesso di rete, nulla lascia il telefono. Uno strumento di registrazione e auto-osservazione, non per diagnosi mediche.',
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
        zht: '\n本 App 不收集、不儲存、不傳輸任何個人資料。\n\n所有處理都在你的裝置上完成。App 不要求網路權限，不含任何分析或廣告 SDK，也不使用任何第三方服務。\n\n你在 App 中建立的資料只保存在你的裝置上，解除安裝 App 即會刪除。\n',
        ja: '\nこのアプリは個人データを収集・保存・送信しません。\n\nすべての処理はお使いの端末内で行われます。アプリはネットワークへのアクセスを求めず、分析や広告の SDK を含まず、第三者のサービスも使用しません。\n\nアプリで作成したデータは端末内にのみ保存され、アプリを削除すると消去されます。\n',
        ko: '\n이 앱은 어떠한 개인 데이터도 수집, 저장, 전송하지 않습니다.\n\n모든 처리는 사용자의 기기에서 이루어집니다. 앱은 네트워크 접근을 요청하지 않으며, 분석이나 광고 SDK를 포함하지 않고, 제3자 서비스도 사용하지 않습니다.\n\n앱에서 만든 데이터는 기기에만 저장되며 앱을 삭제하면 함께 삭제됩니다.\n',
        de: '\nDiese App erhebt, speichert und überträgt keine personenbezogenen Daten.\n\nDie gesamte Verarbeitung erfolgt lokal auf deinem Gerät. Die App fordert keinen Netzwerkzugriff an, enthält keine Analyse- oder Werbe-SDKs und nutzt keine Dienste Dritter.\n\nDaten, die du in der App erstellst, bleiben auf deinem Gerät und werden beim Löschen der App entfernt.\n',
        fr: '\nCette app ne collecte, ne stocke et ne transmet aucune donnée personnelle.\n\nTout le traitement a lieu localement sur votre appareil. L’app ne demande pas d’accès au réseau, ne contient aucun SDK d’analyse ou de publicité et n’utilise aucun service tiers.\n\nLes données que vous créez dans l’app restent sur votre appareil et sont supprimées lorsque vous désinstallez l’app.\n',
        es: '\nEsta app no recopila, almacena ni transmite ningún dato personal.\n\nTodo el procesamiento se realiza localmente en tu dispositivo. La app no solicita acceso a la red, no contiene SDK de análisis ni de publicidad y no usa servicios de terceros.\n\nLos datos que creas en la app se quedan en tu dispositivo y se eliminan al desinstalar la app.\n',
        pt: '\nEste app não coleta, não armazena e não transmite nenhum dado pessoal.\n\nTodo o processamento acontece localmente no seu aparelho. O app não solicita acesso à rede, não contém SDKs de análise ou publicidade e não usa serviços de terceiros.\n\nOs dados que você cria no app ficam no seu aparelho e são removidos quando você desinstala o app.\n',
        it: '\nQuesta app non raccoglie, non conserva e non trasmette alcun dato personale.\n\nTutta l’elaborazione avviene localmente sul tuo dispositivo. L’app non richiede l’accesso alla rete, non contiene SDK di analisi o pubblicità e non usa servizi di terze parti.\n\nI dati che crei nell’app restano sul tuo dispositivo e vengono rimossi quando disinstalli l’app.\n',
      );
}
