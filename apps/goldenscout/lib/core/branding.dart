import 'package:flutter/material.dart';
import 'l10n.dart';

/// All per-app identity lives here. `scripts/new_app.mjs` rewrites the
/// string constants; tweak colors/links by hand per app.
///
/// i18n: the script seeds the same display name into both languages — set the
/// proper per-locale names by hand (store/listing.md has both). Same for the
/// android side: android/app/src/main/res/values{,-zh}/strings.xml.
abstract final class Branding {
  static const String appNameEn = 'GoldenScout';
  // Store listing zh title is "GoldenScout 天光规划器"; the short form keeps
  // the launcher/app-bar label readable.
  static const String appNameZh = '天光规划器';
  /// The product name is not translated (factory rule 7).
  static String get appName => appNameEn;

  static const String version = '1.1.2';

  /// App Store ID, for the Settings "Rate this app" row.
  static const String appStoreId = '6806894625';

  /// Seed for the Material 3 color scheme — golden-hour amber.
  static const Color seedColor = Color(0xFFF5A623);

  /// Shown in Settings > About. Keep the no-network promise accurate:
  /// the app ships without the INTERNET permission.
  static String get aboutText => tr(
        zh: 'GoldenScout 完全在你的设备上规划光线——日出日落、黄金时段、蓝调时刻,'
            '以及太阳与月亮的罗盘方位。日月历法是确定性的天文数学;GPS 与罗盘是'
            '本机传感器。无账号、无广告、零联网。时间按你设备所在时区显示;远处的机位按经度估算时区(不含夏令时)。',
        en: 'GoldenScout plans your light — sunrise, sunset, golden hour, blue hour '
            'and the sun & moon\'s compass bearings — entirely on your device. '
            'The sun/moon almanac is deterministic astronomy math; GPS and the '
            'compass are local sensors. No account, no ads, no network. Times are '
            'shown in your device\'s time zone; for spots far away the zone is '
            'estimated from longitude (no daylight saving).', zht: 'GoldenScout 完全在你的裝置上規劃光線——日出日落、黃金時刻、藍調時刻，以及太陽與月亮的羅盤方位。日月曆法是確定性的天文數學；GPS 與指南針是本機感測器。無帳號、無廣告、不連網。時間按你裝置所在時區顯示；遠處的機位依經度估算時區（不含夏令時間）。', ja: 'GoldenScout は、日の出・日の入り、ゴールデンアワー、ブルーアワー、太陽と月の方位をすべて端末上で計算します。暦計算は決定的な天文計算で、GPS とコンパスは端末のセンサーです。アカウント・広告・通信なし。時刻は端末のタイムゾーンで表示し、遠く離れたスポットは経度からタイムゾーンを推定します（夏時間なし）。', ko: 'GoldenScout는 일출·일몰, 골든아워, 블루아워, 해와 달의 나침반 방위를 모두 기기에서 계산합니다. 천문력은 결정적인 천문 계산이고 GPS와 나침반은 기기 센서입니다. 계정, 광고, 네트워크 없음. 시간은 기기 시간대로 표시하며 멀리 떨어진 촬영지는 경도로 시간대를 추정합니다(서머타임 제외).', de: 'GoldenScout plant dein Licht – Sonnenauf- und -untergang, Goldene und Blaue Stunde sowie die Kompassrichtung von Sonne und Mond – komplett auf deinem Gerät. Die Ephemeriden sind deterministische Astronomie, GPS und Kompass lokale Sensoren. Kein Konto, keine Werbung, kein Netz. Zeiten in der Zeitzone deines Geräts; für ferne Spots wird die Zone aus der Länge geschätzt (ohne Sommerzeit).', fr: 'GoldenScout planifie votre lumière — lever et coucher du soleil, heure dorée, heure bleue et caps du soleil et de la lune — entièrement sur votre appareil. Les éphémérides sont un calcul astronomique déterministe ; le GPS et la boussole sont des capteurs locaux. Sans compte, sans pub, sans réseau. Heures affichées dans le fuseau de l’appareil ; pour les spots lointains, le fuseau est estimé d’après la longitude (sans heure d’été).', es: 'GoldenScout planifica tu luz —salida y puesta del sol, hora dorada, hora azul y rumbo del sol y la luna— por completo en tu dispositivo. Las efemérides son cálculo astronómico determinista; el GPS y la brújula son sensores locales. Sin cuenta, sin anuncios, sin red. Las horas se muestran en la zona horaria del dispositivo; para lugares lejanos se estima por la longitud (sin horario de verano).', pt: 'O GoldenScout planeja sua luz — nascer e pôr do sol, hora dourada, hora azul e direção do sol e da lua — inteiramente no seu aparelho. As efemérides são cálculo astronômico determinístico; GPS e bússola são sensores locais. Sem conta, sem anúncios, sem internet. Os horários usam o fuso do aparelho; para locais distantes, o fuso é estimado pela longitude (sem horário de verão).', it: 'GoldenScout pianifica la tua luce — alba, tramonto, ora d’oro, ora blu e direzione di sole e luna — interamente sul tuo dispositivo. Le effemeridi sono calcolo astronomico deterministico; GPS e bussola sono sensori locali. Nessun account, nessuna pubblicità, nessuna rete. Orari nel fuso del dispositivo; per i punti lontani il fuso è stimato dalla longitudine (senza ora legale).',
      );

  static Uri get privacyPolicyUri => Uri.https(
        '256btc.com',
        '/privacy/goldenscout/',
        {'lang': switch (AppLanguage.effectiveCode) {
          'zh' => 'zh-Hans',
          'zht' => 'zh-Hant',
          'pt' => 'pt-BR',
          final code => code,
        }},
      );

  static String get privacyPolicy => tr(
        en: '''
GoldenScout uses your location on your device to calculate sunrise, sunset, golden hour, blue hour and the directions of the sun and moon. You can enter coordinates manually. Saved locations stay on your device.

GoldenScout does not require an account, contain ads or analytics, or send your location and saved places to the developer. When you share a plan, the information you choose is sent through the app or service you select.

Purchases are processed by the App Store or Google Play. The developer does not receive your payment details.
''',
        zh: '''
GoldenScout 在设备上使用你的位置，计算日出、日落、黄金时刻、蓝调时刻以及日月方位。你可以手动输入坐标。保存的机位留在设备上。

应用无需账号，没有广告或分析工具，也不会将你的位置和保存的机位发送给开发者。分享计划时，你选择的内容会通过你选定的应用或服务发送。

购买由 App Store 或 Google Play 处理。开发者不会收到你的付款详情。
''',
        zht: '''
GoldenScout 在裝置上使用你的位置，計算日出、日落、黃金時刻、藍調時刻及日月方位。你可以手動輸入座標。已儲存的拍攝地點留在裝置上。

本 App 無須帳號，沒有廣告或分析工具，也不會將你的位置或已儲存的地點傳送給開發者。分享拍攝計畫時，你選擇的內容會透過你指定的 App 或服務傳送。

購買由 App Store 或 Google Play 處理。開發者不會收到你的付款資料。
''',
        ja: '''
GoldenScout は端末上で位置情報を使い、日の出・日の入り、ゴールデンアワー、ブルーアワー、太陽と月の方位を計算します。座標は手動でも入力でき、保存した場所は端末内に残ります。

アカウントは不要で、広告や利用状況の分析はありません。位置情報や保存した場所が開発者に送信されることはありません。計画を共有するときは、選んだ情報が指定したアプリまたはサービスを通じて送信されます。

購入は App Store または Google Play が処理し、開発者に支払い情報は渡りません。
''',
        ko: '''
GoldenScout는 기기에서 위치 정보를 사용해 일출, 일몰, 골든아워, 블루아워와 해와 달의 방향을 계산합니다. 좌표를 직접 입력할 수도 있으며, 저장한 장소는 기기에 남습니다.

계정이 필요 없고 광고나 분석 도구가 없으며, 위치나 저장한 장소를 개발자에게 보내지 않습니다. 계획을 공유하면 선택한 정보가 지정한 앱이나 서비스를 통해 전송됩니다.

결제는 App Store 또는 Google Play가 처리하며 개발자는 결제 정보를 받지 않습니다.
''',
        de: '''
GoldenScout berechnet auf dem Gerät anhand deines Standorts Sonnenaufgang, Sonnenuntergang, goldene und blaue Stunde sowie die Richtung von Sonne und Mond. Koordinaten lassen sich auch manuell eingeben. Gespeicherte Orte bleiben auf deinem Gerät.

Die App benötigt kein Konto und enthält weder Werbung noch Analysewerkzeuge. Standortdaten und gespeicherte Orte werden nicht an den Entwickler übermittelt. Beim Teilen eines Plans sendet die ausgewählte App oder der ausgewählte Dienst die von dir gewählten Informationen.

Käufe werden vom App Store oder von Google Play abgewickelt. Der Entwickler erhält keine Zahlungsdaten.
''',
        fr: '''
GoldenScout utilise votre position sur votre appareil pour calculer le lever et le coucher du soleil, l’heure dorée, l’heure bleue et la direction du soleil et de la lune. Vous pouvez saisir les coordonnées manuellement. Les lieux enregistrés restent sur votre appareil.

L’application ne demande aucun compte et ne contient ni publicité ni outil d’analyse. Elle n’envoie ni votre position ni vos lieux enregistrés au développeur. Lorsque vous partagez un plan, les informations choisies sont envoyées par l’application ou le service que vous sélectionnez.

Les achats sont traités par l’App Store ou Google Play. Le développeur ne reçoit pas vos données de paiement.
''',
        es: '''
GoldenScout usa tu ubicación en el dispositivo para calcular el amanecer, el atardecer, la hora dorada, la hora azul y la dirección del sol y la luna. También puedes introducir las coordenadas manualmente. Los lugares guardados permanecen en el dispositivo.

La aplicación no exige una cuenta, no contiene anuncios ni herramientas de análisis y no envía al desarrollador tu ubicación ni tus lugares guardados. Si compartes un plan, la información que elijas se enviará mediante la aplicación o el servicio que selecciones.

Las compras se procesan en el App Store o Google Play. El desarrollador no recibe tus datos de pago.
''',
        pt: '''
O GoldenScout usa sua localização no dispositivo para calcular o nascer e o pôr do sol, a hora dourada, a hora azul e a direção do sol e da lua. Você pode inserir as coordenadas manualmente. Os locais salvos ficam no dispositivo.

O app não exige conta, não contém anúncios nem ferramentas de análise e não envia sua localização nem os locais salvos ao desenvolvedor. Ao compartilhar um plano, as informações escolhidas são enviadas pelo app ou serviço que você selecionar.

As compras são processadas pela App Store ou pelo Google Play. O desenvolvedor não recebe seus dados de pagamento.
''',
        it: '''
GoldenScout usa la tua posizione sul dispositivo per calcolare alba, tramonto, ora d’oro, ora blu e la direzione del sole e della luna. Puoi inserire le coordinate manualmente. I luoghi salvati restano sul dispositivo.

L’app non richiede un account, non contiene pubblicità o strumenti di analisi e non invia allo sviluppatore la tua posizione né i luoghi salvati. Quando condividi un piano, le informazioni che scegli vengono inviate tramite l’app o il servizio selezionato.

Gli acquisti sono gestiti dall’App Store o da Google Play. Lo sviluppatore non riceve i tuoi dati di pagamento.
''',
      );
}
