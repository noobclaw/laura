import 'package:flutter/material.dart';
import 'l10n.dart';

/// All per-app identity lives here. `scripts/new_app.mjs` rewrites the
/// string constants; tweak colors/links by hand per app.
///
/// i18n: the script seeds the same display name into both languages — set the
/// proper per-locale names by hand (store/listing.md has both). Same for the
/// android side: android/app/src/main/res/values{,-zh}/strings.xml.
abstract final class Branding {
  static const String appNameEn = 'SiteStamp';
  static const String appNameZh = '定位水印相机';
  /// The product name is not translated (factory rule 7).
  static String get appName => appNameEn;

  static const String version = '1.1.3';

  /// App Store ID, for the Settings "Rate this app" row.
  static const String appStoreId = '6806894894';

  /// Seed for the Material 3 color scheme (field green).
  static const Color seedColor = Color(0xFF2E7D32);

  /// Shown in Settings > About. Keep the no-network promise accurate:
  /// the app ships without the INTERNET permission.
  static String get aboutText => tr(
        zh: 'SiteStamp(现场印记)— 纯离线的 GPS 现场取证相机。'
            '每张照片都会在拍摄瞬间把 GPS 坐标、海拔、方位和时间直接烧入像素。'
            '可导出 PDF 巡检报告或 CSV 台账。无账号、无广告;'
            '你的照片和坐标永远不会离开这台手机。',
        en: 'SiteStamp — an offline GPS field-evidence camera. '
            'Every photo is stamped with GPS coordinates, altitude, bearing and time, '
            'burned into the pixels at capture. Export PDF inspection reports or CSV '
            'ledgers. No account, no ads; your photos and coordinates never leave this phone.', zht: 'SiteStamp — 純離線的 GPS 現場取證相機。每張照片都會在拍攝瞬間把 GPS 座標、海拔、方位和時間直接燒進像素。可匯出 PDF 巡檢報告或 CSV 台帳。無帳號、無廣告；你的照片和座標永遠不會離開這台手機。', ja: 'SiteStamp — オフラインで使える GPS 現場記録カメラ。撮影の瞬間に GPS 座標・標高・方位・時刻を画素へ焼き込みます。PDF 点検レポートや CSV 台帳を書き出せます。アカウント不要、広告なし。写真と座標がこのスマホの外に出ることはありません。', ko: 'SiteStamp — 오프라인 GPS 현장 기록 카메라. 촬영 순간 GPS 좌표, 고도, 방위, 시간을 픽셀에 새깁니다. PDF 점검 보고서나 CSV 대장을 내보낼 수 있습니다. 계정도 광고도 없으며 사진과 좌표는 이 휴대폰 밖으로 나가지 않습니다.', de: 'SiteStamp – eine Offline-GPS-Kamera für Baustellendokumentation. Jedes Foto erhält GPS-Koordinaten, Höhe, Richtung und Uhrzeit, beim Auslösen in die Pixel gebrannt. PDF-Prüfberichte oder CSV-Listen exportieren. Kein Konto, keine Werbung; Fotos und Koordinaten verlassen dein Telefon nie.', fr: 'SiteStamp — un appareil photo GPS hors ligne pour la documentation de terrain. Chaque photo reçoit coordonnées GPS, altitude, cap et heure, incrustés dans les pixels à la prise de vue. Exportez des rapports PDF ou des registres CSV. Sans compte ni publicité ; vos photos et coordonnées ne quittent jamais ce téléphone.', es: 'SiteStamp — una cámara GPS sin conexión para documentar en campo. Cada foto lleva coordenadas GPS, altitud, rumbo y hora grabados en los píxeles al disparar. Exporta informes PDF o registros CSV. Sin cuenta ni anuncios; tus fotos y coordenadas nunca salen de este teléfono.', pt: 'SiteStamp — uma câmera GPS offline para documentação em campo. Cada foto recebe coordenadas GPS, altitude, direção e hora gravadas nos pixels no clique. Exporte relatórios PDF ou registros CSV. Sem conta e sem anúncios; suas fotos e coordenadas nunca saem deste celular.', it: 'SiteStamp — una fotocamera GPS offline per la documentazione sul campo. Ogni foto riceve coordinate GPS, altitudine, direzione e ora impresse nei pixel allo scatto. Esporta report PDF o registri CSV. Nessun account, nessuna pubblicità; foto e coordinate non lasciano mai questo telefono.',
      );

  static String get privacyPolicy => tr(
        zh: '''
SiteStamp(现场印记)不收集、不存储、不传输任何个人数据。

应用仅使用你设备上的相机和定位传感器,在本机生成带地理水印的照片。它不申请网络权限,不包含任何统计或广告 SDK,也不使用任何第三方服务。你的照片、坐标、项目以及所有导出文件都只保存在你的设备上。

你在应用内创建的照片和数据会在卸载应用时一并删除。当你主动分享或导出照片、PDF 或 CSV 时,文件会通过系统分享面板交给你选择的应用——SiteStamp 本身从不上传任何内容。
''',
        en: '''
SiteStamp does not collect, store, or transmit any personal data.

The app uses your device camera and location sensors only to create geo-stamped photos on this device. It requests no network permission, contains no analytics or advertising SDKs, and uses no third-party services. Your photos, coordinates, projects, and any exports stay on your device.

Photos and data you create are removed when you uninstall the app. When you choose to share or export a photo, PDF, or CSV, it is handed to whatever app you pick via the system share sheet — SiteStamp itself never uploads anything.
''', zht: '''
SiteStamp 不蒐集、不儲存、不傳輸任何個人資料。

App 只使用你裝置上的相機和定位感測器，在本機產生帶地理浮水印的照片。它不使用網路，不包含任何統計或廣告 SDK，也不使用任何第三方服務。你的照片、座標、專案以及所有匯出檔案都只存在你的裝置上。

你在 App 內建立的照片和資料會在移除 App 時一併刪除。當你主動分享或匯出照片、PDF 或 CSV 時，檔案會透過系統分享面板交給你選擇的 App——SiteStamp 本身從不上傳任何內容。
''', ja: '''
SiteStamp は個人データを収集・保存・送信しません。

このアプリは、この端末上で位置情報付きの写真を作るためだけに、カメラと位置情報センサーを使います。ネットワークは使わず、解析や広告の SDK も第三者サービスも含みません。写真・座標・プロジェクト・書き出したファイルはすべて端末内にとどまります。

作成した写真とデータは、アプリを削除すると一緒に消えます。写真・PDF・CSV を共有や書き出しすると、システムの共有シートで選んだアプリに渡されます。SiteStamp 自身が何かをアップロードすることはありません。
''', ko: '''
SiteStamp는 어떤 개인 데이터도 수집, 저장, 전송하지 않습니다.

앱은 이 기기에서 위치 스탬프 사진을 만들기 위해서만 카메라와 위치 센서를 사용합니다. 네트워크를 쓰지 않고 분석·광고 SDK나 제3자 서비스도 없습니다. 사진, 좌표, 프로젝트, 내보낸 파일은 모두 기기에만 남습니다.

만든 사진과 데이터는 앱을 삭제하면 함께 지워집니다. 사진, PDF, CSV를 공유하거나 내보내면 시스템 공유 시트에서 고른 앱으로 전달되며, SiteStamp 자체는 아무것도 업로드하지 않습니다.
''', de: '''
SiteStamp erhebt, speichert oder überträgt keine personenbezogenen Daten.

Die App nutzt Kamera und Ortungssensoren deines Geräts nur, um auf diesem Gerät Fotos mit Ortsstempel zu erstellen. Sie nutzt kein Netzwerk, enthält keine Analyse- oder Werbe-SDKs und keine Dienste Dritter. Fotos, Koordinaten, Projekte und Exporte bleiben auf deinem Gerät.

Deine Fotos und Daten werden beim Löschen der App entfernt. Wenn du ein Foto, PDF oder CSV teilst oder exportierst, geht es über das System-Teilen-Menü an die App deiner Wahl – SiteStamp selbst lädt nie etwas hoch.
''', fr: '''
SiteStamp ne collecte, ne stocke ni ne transmet aucune donnée personnelle.

L’app utilise l’appareil photo et les capteurs de position uniquement pour créer des photos géotamponnées sur cet appareil. Elle n’utilise pas le réseau, ne contient aucun SDK d’analyse ou de publicité et aucun service tiers. Vos photos, coordonnées, projets et exports restent sur votre appareil.

Les photos et données créées sont supprimées avec l’app. Quand vous partagez ou exportez une photo, un PDF ou un CSV, le fichier est remis à l’app de votre choix via la feuille de partage du système ; SiteStamp n’envoie jamais rien.
''', es: '''
SiteStamp no recopila, guarda ni transmite ningún dato personal.

La app usa la cámara y los sensores de ubicación solo para crear fotos con sello de ubicación en este dispositivo. No usa la red, no incluye SDK de análisis ni de publicidad y no usa servicios de terceros. Tus fotos, coordenadas, proyectos y exportaciones se quedan en tu dispositivo.

Las fotos y datos que creas se borran al eliminar la app. Cuando compartes o exportas una foto, un PDF o un CSV, se entrega a la app que elijas desde la hoja de compartir del sistema; SiteStamp nunca sube nada.
''', pt: '''
O SiteStamp não coleta, armazena nem transmite nenhum dado pessoal.

O app usa a câmera e os sensores de localização só para criar fotos com carimbo de local neste aparelho. Ele não usa a internet, não tem SDKs de análise ou anúncios e não usa serviços de terceiros. Suas fotos, coordenadas, projetos e exportações ficam no seu aparelho.

As fotos e os dados criados são apagados quando você remove o app. Ao compartilhar ou exportar uma foto, PDF ou CSV, o arquivo vai para o app que você escolher pela planilha de compartilhamento do sistema; o SiteStamp nunca envia nada.
''', it: '''
SiteStamp non raccoglie, conserva né trasmette alcun dato personale.

L’app usa la fotocamera e i sensori di posizione solo per creare foto con timbro di posizione su questo dispositivo. Non usa la rete, non contiene SDK di analisi o pubblicità e non usa servizi di terzi. Foto, coordinate, progetti ed esportazioni restano sul tuo dispositivo.

Foto e dati creati vengono eliminati insieme all’app. Quando condividi o esporti una foto, un PDF o un CSV, il file passa all’app che scegli tramite il menu di condivisione del sistema; SiteStamp non carica mai nulla.
''',
      );
}
