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

  static String get privacyPolicy => tr(
        zh: '''
本应用不收集、不存储、不传输任何个人数据。

定位只用于在本机计算你所在地点的日出、日落和黄金时段;除非你把它保存为机位,否则不会被存储。所有处理均在你的设备本地完成。应用不申请网络权限,不包含任何统计或广告 SDK,也不使用任何第三方服务。

你在应用内创建的数据仅保存在你的设备上,卸载应用即被删除。
''',
        en: '''
This app does not collect, store, or transmit any personal data.

Your location is used only to calculate sun and moon times for where you are, on this device; it is not stored unless you save it as a spot. All processing happens locally on your device. The app does not request network access, does not contain analytics or advertising SDKs, and does not use third-party services.

Data you create in the app stays on your device and is removed when you uninstall the app.
''', zht: '''
本 App 不蒐集、不儲存、不傳輸任何個人資料。

定位只用於在本機計算你所在地點的日出、日落和黃金時刻；除非你把它儲存為機位，否則不會被保存。所有處理都在你的裝置上完成。App 不使用網路，不包含任何統計或廣告 SDK，也不使用第三方服務。

你在 App 內建立的資料只存在你的裝置上，移除 App 時即被刪除。
''', ja: '''
このアプリは個人データを収集・保存・送信しません。

位置情報は、現在地の日の出・日の入りなどをこの端末で計算するためだけに使い、スポットとして保存しない限り記録しません。処理はすべて端末内で行います。ネットワークは使わず、解析や広告の SDK、第三者サービスも含みません。

アプリで作成したデータは端末内にとどまり、アプリを削除すると消えます。
''', ko: '''
이 앱은 어떤 개인 데이터도 수집, 저장, 전송하지 않습니다.

위치는 현재 위치의 해와 달 시각을 이 기기에서 계산하는 데만 쓰이며, 촬영지로 저장하지 않는 한 기록되지 않습니다. 모든 처리는 기기에서 이루어집니다. 네트워크를 쓰지 않고 분석·광고 SDK나 제3자 서비스도 없습니다.

앱에서 만든 데이터는 기기에만 남으며 앱을 삭제하면 지워집니다.
''', de: '''
Diese App erhebt, speichert oder überträgt keine personenbezogenen Daten.

Dein Standort dient nur dazu, auf diesem Gerät die Sonnen- und Mondzeiten für deinen Ort zu berechnen; gespeichert wird er nur, wenn du ihn als Spot sicherst. Alles wird lokal verarbeitet. Die App nutzt kein Netzwerk, enthält keine Analyse- oder Werbe-SDKs und keine Dienste Dritter.

Daten, die du in der App anlegst, bleiben auf deinem Gerät und werden beim Löschen der App entfernt.
''', fr: '''
Cette app ne collecte, ne stocke ni ne transmet aucune donnée personnelle.

Votre position sert uniquement à calculer sur cet appareil les heures du soleil et de la lune là où vous êtes ; elle n’est conservée que si vous l’enregistrez comme spot. Tout est traité localement. L’app n’utilise pas le réseau, ne contient aucun SDK d’analyse ou de publicité et aucun service tiers.

Les données créées dans l’app restent sur votre appareil et sont supprimées avec elle.
''', es: '''
Esta app no recopila, guarda ni transmite ningún dato personal.

Tu ubicación solo se usa para calcular en este dispositivo las horas del sol y la luna donde estás; no se guarda salvo que la añadas como lugar. Todo se procesa en tu dispositivo. La app no usa la red, no incluye SDK de análisis ni de publicidad y no usa servicios de terceros.

Los datos que creas en la app se quedan en tu dispositivo y se borran al eliminarla.
''', pt: '''
Este app não coleta, armazena nem transmite nenhum dado pessoal.

Sua localização é usada só para calcular neste aparelho os horários do sol e da lua onde você está; ela não é guardada, a menos que você a salve como local. Tudo é processado no seu aparelho. O app não usa a internet, não tem SDKs de análise ou anúncios e não usa serviços de terceiros.

Os dados criados no app ficam no seu aparelho e são apagados quando você o remove.
''', it: '''
Questa app non raccoglie, conserva né trasmette alcun dato personale.

La tua posizione serve solo a calcolare su questo dispositivo gli orari di sole e luna dove ti trovi; non viene salvata a meno che tu non la memorizzi come punto. Tutto viene elaborato sul dispositivo. L’app non usa la rete, non contiene SDK di analisi o pubblicità e non usa servizi di terzi.

I dati creati nell’app restano sul tuo dispositivo e vengono eliminati insieme all’app.
''',
      );
}
