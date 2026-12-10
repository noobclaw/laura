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
        en: '''
The developer does not collect personal data from this app. Processing takes place on your device, with no account, ads, or analytics.

When you start a session, the microphone supplies audio for on-device analysis. The app does not save the raw audio or send it to the developer. It saves session times, event measurements, and summaries on your device. You can delete sessions in the app and choose whether to share a CSV export.

Deleting the app removes its local data. Copies you saved or shared separately can remain. The app store handles payments. The developer does not receive your payment details.
''',
        zh: '''
开发者不会从本应用收集个人数据。处理在你的设备上完成，无需账号，应用不含广告或分析工具。

你主动开始记录时，应用使用麦克风在设备上分析声音。应用不会保存原始音频，也不会把音频发送给开发者，只会在设备上保存记录时间、事件测量值和摘要。你可以在应用中删除记录，也可以选择分享 CSV 文件。

删除应用会移除其本地数据。你另行保存或分享的副本可能仍然存在。付款由应用商店处理，开发者不会收到你的付款资料。
''',
        zht: '''
開發者不會從本 App 收集個人資料。處理在你的裝置上完成，無需帳號，App 不含廣告或分析工具。

你主動開始記錄時，App 使用麥克風在裝置上分析聲音。App 不會儲存原始音訊，也不會把音訊傳給開發者，只會在裝置上儲存記錄時間、事件測量值和摘要。你可以在 App 中刪除記錄，也可以選擇分享 CSV 檔案。

刪除 App 會移除其本機資料。你另行儲存或分享的副本可能仍然存在。付款由應用程式商店處理，開發者不會收到你的付款資料。
''',
        ja: '''
開発元はこのアプリから個人データを収集しません。処理は端末上で行われ、アカウント、広告、分析ツールはありません。

記録を開始すると、マイクの音を端末内で解析します。元の音声は保存せず、開発元にも送信しません。記録時刻、音の測定値、概要は端末に保存されます。アプリで記録を削除したり、CSV を共有したりできます。

アプリを削除するとアプリ内のデータも削除されます。別途保存または共有したコピーは残る場合があります。支払いはストアが処理し、開発元は支払い情報を受け取りません。
''',
        ko: '''
개발자는 이 앱에서 개인정보를 수집하지 않습니다. 모든 처리는 기기에서 이루어지며 계정, 광고, 분석 도구를 사용하지 않습니다.

기록을 시작하면 마이크로 들어온 소리를 기기에서 분석합니다. 원본 오디오는 저장하거나 개발자에게 전송하지 않습니다. 기록 시간, 이벤트 측정값, 요약은 기기에 저장됩니다. 앱에서 기록을 삭제하거나 CSV를 공유할 수 있습니다.

앱을 삭제하면 앱의 로컬 데이터도 삭제됩니다. 따로 저장하거나 공유한 사본은 남을 수 있습니다. 결제는 앱 스토어에서 처리하며 개발자는 결제 정보를 받지 않습니다.
''',
        de: '''
Der Entwickler erhebt über diese App keine personenbezogenen Daten. Die Verarbeitung erfolgt auf deinem Gerät. Die App verwendet keine Konten, Werbung oder Analysedienste.

Wenn du eine Sitzung startest, analysiert die App Mikrofonton auf dem Gerät. Sie speichert keine Audiodateien und sendet den Ton nicht an den Entwickler. Sitzungszeiten, Ereignismesswerte und Zusammenfassungen bleiben auf deinem Gerät. Du kannst Sitzungen löschen oder eine CSV-Datei teilen.

Beim Löschen der App werden ihre lokalen Daten entfernt. Separat gespeicherte oder geteilte Kopien können erhalten bleiben. Der App Store verarbeitet Zahlungen. Der Entwickler erhält keine Zahlungsdaten.
''',
        fr: '''
Le développeur ne collecte aucune donnée personnelle via cette app. Le traitement se fait sur votre appareil, sans compte, publicité ni outil d’analyse.

Quand vous démarrez une session, l’app analyse le son du microphone sur votre appareil. Elle ne conserve pas l’audio brut et ne l’envoie pas au développeur. Les horaires, mesures et résumés restent sur votre appareil. Vous pouvez supprimer ces sessions ou partager un fichier CSV.

La suppression de l’app efface ses données locales. Les copies enregistrées ou partagées séparément peuvent subsister. Le magasin d’applications traite les paiements. Le développeur ne reçoit pas vos données de paiement.
''',
        es: '''
El desarrollador no recopila datos personales a través de esta app. El procesamiento se realiza en tu dispositivo sin cuenta, publicidad ni herramientas de análisis.

Al iniciar una sesión, la app analiza el sonido del micrófono en el dispositivo. No guarda el audio original ni lo envía al desarrollador. Guarda en el dispositivo los horarios, mediciones y resúmenes. Puedes borrar sesiones o compartir un archivo CSV.

Al eliminar la app se borran sus datos locales. Las copias guardadas o compartidas por separado pueden permanecer. La tienda de aplicaciones gestiona los pagos. El desarrollador no recibe tus datos de pago.
''',
        pt: '''
O desenvolvedor não coleta dados pessoais por meio deste app. O processamento acontece no seu aparelho, sem conta, anúncios ou ferramentas de análise.

Ao iniciar uma sessão, o app analisa o som do microfone no aparelho. Ele não salva o áudio original nem o envia ao desenvolvedor. Horários, medições e resumos ficam no seu aparelho. Você pode apagar as sessões ou compartilhar um arquivo CSV.

Ao apagar o app, os dados locais são excluídos. Cópias salvas ou compartilhadas separadamente podem permanecer. A loja de apps processa os pagamentos. O desenvolvedor não recebe seus dados de pagamento.
''',
        it: '''
Lo sviluppatore non raccoglie dati personali tramite questa app. L’elaborazione avviene sul dispositivo, senza account, pubblicità o strumenti di analisi.

Quando avvii una sessione, l’app analizza sul dispositivo il suono del microfono. Non salva l’audio originale e non lo invia allo sviluppatore. Orari, misurazioni e riepiloghi restano sul dispositivo. Puoi eliminare le sessioni o condividere un file CSV.

L’eliminazione dell’app rimuove i dati locali. Le copie salvate o condivise separatamente possono rimanere. L’app store gestisce i pagamenti. Lo sviluppatore non riceve i tuoi dati di pagamento.
''',
      );
}
