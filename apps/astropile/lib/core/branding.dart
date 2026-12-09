import 'package:flutter/material.dart';
import 'l10n.dart';

/// All per-app identity lives here. `scripts/new_app.mjs` rewrites the
/// string constants; tweak colors/links by hand per app.
///
/// i18n: the script seeds the same display name into both languages — set the
/// proper per-locale names by hand (store/listing.md has both). Same for the
/// android side: android/app/src/main/res/values{,-zh}/strings.xml.
abstract final class Branding {
  static const String appNameEn = 'AstroPile';
  static const String appNameZh = '星野叠加';
  static String get appName => tr(zh: appNameZh, en: appNameEn, zht: appNameEn);

  static const String version = '1.1.0';

  /// App Store ID, for the Settings "Rate this app" row.
  static const String appStoreId = '6811097582';

  /// Seed for the Material 3 color scheme: a low-saturation silver grey, so
  /// the scheme stays neutral and the only colour on screen is the star and
  /// the alignment cyan (see tool/app_theme.dart).
  static const Color seedColor = Color(0xFFB4BCCB);

  /// Shown in Settings > About. Keep the no-network promise accurate:
  /// the shell ships without the INTERNET permission.
  static String get aboutText => tr(
        zh: '把连拍的夜空照片对齐叠加成一张更干净的照片,并逐帧告诉你对上了没有、对不上是为什么。'
            '全部计算在你的设备上完成,无账号、无广告,照片不出手机。\n\n'
            '开源致谢:星阵配准参考 astroalign(MIT,© 2016 Martin Beroiz),'
            '叠加合成参考 OpenSkyStacker(MIT,© 2017 Benjamin Schubert),'
            '星点清晰度评估参考 astra_lite(MIT,© 2023 Denis Artyomov)的公开设计思路,'
            'κ-σ 剪切与暗场/平场校准参考 DeepSkyStacker(BSD-3,© 2006-2019 LucCoiffier、'
            '© 2018-2025 David C. Partridge 等)。'
            '本应用为独立的 Dart 实现,未复制其代码。',
        en: 'Aligns a burst of night-sky photos and stacks them into one '
            'cleaner picture, telling you frame by frame whether it lined up '
            'and why it did not. Everything runs on your device — no account, '
            'no ads, no photo ever leaves the phone.\n\n'
            'Credits: star-field registration follows astroalign (MIT, '
            '© 2016 Martin Beroiz), frame stacking follows OpenSkyStacker '
            '(MIT, © 2017 Benjamin Schubert), and the star-sharpness check '
            'follows the published design of astra_lite (MIT, © 2023 Denis '
            'Artyomov); kappa-sigma clipping and dark/flat calibration follow '
            'DeepSkyStacker (BSD-3, © 2006-2019 LucCoiffier and © 2018-2025 '
            'David C. Partridge and others). This app is an independent Dart '
            'implementation and copies none of their code.', zht: '把連拍的夜空照片對齊疊加成一張更乾淨的照片，並逐幀告訴你有沒有對上、沒對上是為什麼。全部運算都在你的裝置上完成，沒有帳號、沒有廣告，照片不會離開手機。\n\n開源致謝：星點配準參考 astroalign(MIT,© 2016 Martin Beroiz)，疊加合成參考 OpenSkyStacker(MIT,© 2017 Benjamin Schubert)，星點清晰度評估參考 astra_lite(MIT,© 2023 Denis Artyomov）公開的設計，κ-σ 剪裁與暗場/平場校正參考 DeepSkyStacker(BSD-3,© 2006-2019 LucCoiffier、© 2018-2025 David C. Partridge 等）。本應用程式為獨立的 Dart 實作，未複製其程式碼。', ja: '連写した夜空の写真を位置合わせして重ね、ノイズの少ない一枚にします。どのフレームが合い、合わなかったのはなぜかを 1 枚ずつ示します。処理はすべて端末内で行い、アカウントも広告もなく、写真が端末の外に出ることはありません。\n\nクレジット:星の位置合わせは astroalign(MIT、© 2016 Martin Beroiz)、合成は OpenSkyStacker(MIT、© 2017 Benjamin Schubert)、星像の鮮明度チェックは astra_lite(MIT、© 2023 Denis Artyomov)の公開設計、κ-σ クリップとダーク/フラット補正は DeepSkyStacker(BSD-3、© 2006-2019 LucCoiffier、© 2018-2025 David C. Partridge ほか)に基づきます。本アプリは独自の Dart 実装で、これらのコードは一切複製していません。', ko: '연사로 찍은 밤하늘 사진을 정렬해 겹쳐 더 깨끗한 한 장으로 만들고, 프레임마다 맞았는지, 안 맞았다면 왜인지 알려 줍니다. 모든 처리는 기기 안에서 이루어지며 계정·광고가 없고 사진이 휴대폰 밖으로 나가지 않습니다.\n\n크레딧: 별 정렬은 astroalign(MIT, © 2016 Martin Beroiz), 합성은 OpenSkyStacker(MIT, © 2017 Benjamin Schubert), 별 선명도 검사는 astra_lite(MIT, © 2023 Denis Artyomov)의 공개 설계, κ-σ 클리핑과 다크/플랫 보정은 DeepSkyStacker(BSD-3, © 2006-2019 LucCoiffier, © 2018-2025 David C. Partridge 외)를 따릅니다. 이 앱은 독자적인 Dart 구현이며 해당 코드를 복사하지 않았습니다.', de: 'Richtet eine Serie von Nachthimmelfotos aus und stapelt sie zu einem rauschärmeren Bild – und sagt dir für jedes Einzelbild, ob es gepasst hat und warum nicht. Alles läuft auf deinem Gerät: kein Konto, keine Werbung, kein Foto verlässt das Telefon.\n\nDanksagung: Die Sternfeld-Registrierung folgt astroalign (MIT, © 2016 Martin Beroiz), das Stapeln OpenSkyStacker (MIT, © 2017 Benjamin Schubert) und die Schärfeprüfung dem veröffentlichten Entwurf von astra_lite (MIT, © 2023 Denis Artyomov); Kappa-Sigma-Clipping sowie Dark-/Flat-Kalibrierung folgen DeepSkyStacker (BSD-3, © 2006-2019 LucCoiffier und © 2018-2025 David C. Partridge u. a.). Diese App ist eine eigenständige Dart-Umsetzung und übernimmt keinen ihrer Codes.', fr: 'Aligne une rafale de photos du ciel nocturne et les empile en une image plus propre, en vous disant pour chaque image si elle s’est alignée et pourquoi sinon. Tout se fait sur votre appareil : pas de compte, pas de publicité, aucune photo ne quitte le téléphone.\n\nCrédits : l’alignement du champ d’étoiles suit astroalign (MIT, © 2016 Martin Beroiz), l’empilement suit OpenSkyStacker (MIT, © 2017 Benjamin Schubert) et le contrôle de netteté suit la conception publiée d’astra_lite (MIT, © 2023 Denis Artyomov) ; l’écrêtage kappa-sigma et le calibrage dark/flat suivent DeepSkyStacker (BSD-3, © 2006-2019 LucCoiffier et © 2018-2025 David C. Partridge et al.). Cette app est une implémentation Dart indépendante et ne copie aucun de leurs codes.', es: 'Alinea una ráfaga de fotos del cielo nocturno y las apila en una imagen más limpia, y te dice fotograma a fotograma si encajó y por qué no. Todo se hace en tu dispositivo: sin cuenta, sin anuncios y ninguna foto sale del teléfono.\n\nCréditos: el registro del campo estelar sigue a astroalign (MIT, © 2016 Martin Beroiz), el apilado a OpenSkyStacker (MIT, © 2017 Benjamin Schubert) y la comprobación de nitidez al diseño publicado de astra_lite (MIT, © 2023 Denis Artyomov); el recorte kappa-sigma y la calibración dark/flat siguen a DeepSkyStacker (BSD-3, © 2006-2019 LucCoiffier y © 2018-2025 David C. Partridge y otros). Esta app es una implementación independiente en Dart y no copia nada de su código.', pt: 'Alinha uma sequência de fotos do céu noturno e as empilha em uma imagem mais limpa, dizendo quadro a quadro se ele alinhou e, se não, por quê. Tudo roda no seu aparelho: sem conta, sem anúncios e nenhuma foto sai do celular.\n\nCréditos: o registro do campo estelar segue o astroalign (MIT, © 2016 Martin Beroiz), o empilhamento segue o OpenSkyStacker (MIT, © 2017 Benjamin Schubert) e a verificação de nitidez segue o projeto publicado do astra_lite (MIT, © 2023 Denis Artyomov); o corte kappa-sigma e a calibração dark/flat seguem o DeepSkyStacker (BSD-3, © 2006-2019 LucCoiffier e © 2018-2025 David C. Partridge e outros). Este app é uma implementação independente em Dart e não copia nada do código deles.', it: 'Allinea una raffica di foto del cielo notturno e le sovrappone in un’immagine più pulita, dicendoti fotogramma per fotogramma se si è allineato e, se no, perché. Tutto avviene sul dispositivo: niente account, niente pubblicità, nessuna foto lascia il telefono.\n\nRiconoscimenti: la registrazione del campo stellare segue astroalign (MIT, © 2016 Martin Beroiz), l’impilamento segue OpenSkyStacker (MIT, © 2017 Benjamin Schubert) e il controllo di nitidezza segue il progetto pubblicato di astra_lite (MIT, © 2023 Denis Artyomov); il clipping kappa-sigma e la calibrazione dark/flat seguono DeepSkyStacker (BSD-3, © 2006-2019 LucCoiffier e © 2018-2025 David C. Partridge e altri). Questa app è un’implementazione Dart indipendente e non copia nulla del loro codice.',
      );

  static String get privacyPolicy => tr(
        zh: '''
本应用不收集、不存储、不传输任何个人数据。

所有处理均在你的设备本地完成。应用不申请网络权限,不包含任何统计或广告 SDK,也不使用任何第三方服务。

你选择的照片只在本机读取与处理;叠加过程中的临时文件保存在应用的私有缓存目录,任务结束或下次启动时自动删除。成片只有在你主动点击「保存到相册」或「分享」时才离开本应用。

你在应用内创建的数据仅保存在你的设备上,卸载应用即被删除。
''',
        en: '''
This app does not collect, store, or transmit any personal data.

All processing happens locally on your device. The app does not request network access, does not contain analytics or advertising SDKs, and does not use third-party services.

The photos you pick are read and processed on this device only. Intermediate files live in the app's private cache directory and are deleted when the run finishes or on the next launch. The finished picture leaves the app only when you tap Save to Photos or Share.

Data you create in the app stays on your device and is removed when you uninstall the app.
''', zht: '''
本應用程式不收集、不儲存、不傳輸任何個人資料。

所有處理都在你的裝置本機完成。應用程式不需要網路權限，不含任何統計或廣告 SDK，也不使用任何第三方服務。

你挑選的照片只在本機讀取與處理；疊加過程中的暫存檔放在應用程式的私有快取目錄，任務結束或下次啟動時自動刪除。成品只有在你主動點「儲存到相簿」或「分享」時才會離開本應用程式。

你在應用程式中建立的資料只儲存在你的裝置上，解除安裝即刪除。
''', ja: '''
このアプリは個人データを収集・保存・送信しません。

すべての処理は端末内で行われます。ネットワーク権限を求めず、解析や広告の SDK も第三者サービスも使いません。

選んだ写真は端末内でのみ読み込み・処理します。途中のファイルはアプリ専用のキャッシュに置かれ、処理の終了時か次回起動時に削除されます。仕上がった画像がアプリの外に出るのは、「写真に保存」か「共有」をタップしたときだけです。

アプリで作成したデータは端末内にのみ保存され、アプリを削除すると消去されます。
''', ko: '''
이 앱은 어떤 개인 데이터도 수집·저장·전송하지 않습니다.

모든 처리는 기기 안에서 이루어집니다. 네트워크 권한을 요청하지 않으며 분석·광고 SDK나 외부 서비스를 사용하지 않습니다.

선택한 사진은 기기 안에서만 읽고 처리합니다. 중간 파일은 앱 전용 캐시에 두었다가 작업이 끝나거나 다음 실행 때 삭제합니다. 완성된 사진은 ‘사진에 저장’이나 ‘공유’를 누를 때만 앱 밖으로 나갑니다.

앱에서 만든 데이터는 기기에만 저장되고 앱을 삭제하면 함께 지워집니다.
''', de: '''
Diese App erhebt, speichert und überträgt keine personenbezogenen Daten.

Alle Berechnungen laufen lokal auf deinem Gerät. Die App fordert keinen Netzwerkzugriff an, enthält keine Analyse- oder Werbe-SDKs und nutzt keine Drittanbieterdienste.

Die ausgewählten Fotos werden nur auf diesem Gerät gelesen und verarbeitet. Zwischendateien liegen im privaten Cache der App und werden am Ende des Vorgangs oder beim nächsten Start gelöscht. Das fertige Bild verlässt die App nur, wenn du auf „In Fotos sichern“ oder „Teilen“ tippst.

Daten, die du in der App anlegst, bleiben auf deinem Gerät und werden beim Löschen der App entfernt.
''', fr: '''
Cette application ne collecte, ne stocke ni ne transmet aucune donnée personnelle.

Tous les traitements ont lieu sur votre appareil. L’app ne demande pas d’accès réseau, ne contient aucun SDK d’analyse ou de publicité et n’utilise aucun service tiers.

Les photos choisies sont lues et traitées uniquement sur cet appareil. Les fichiers intermédiaires restent dans le cache privé de l’app et sont supprimés à la fin du traitement ou au lancement suivant. L’image finale ne quitte l’app que si vous touchez Enregistrer dans Photos ou Partager.

Les données créées dans l’app restent sur votre appareil et sont supprimées avec l’app.
''', es: '''
Esta app no recopila, almacena ni transmite datos personales.

Todo el procesamiento se hace en tu dispositivo. La app no solicita acceso a la red, no contiene SDK de analítica ni de publicidad y no usa servicios de terceros.

Las fotos que eliges se leen y procesan solo en este dispositivo. Los archivos intermedios quedan en la caché privada de la app y se borran al terminar o en el siguiente inicio. La imagen final solo sale de la app cuando tocas Guardar en Fotos o Compartir.

Los datos que crees en la app se quedan en tu dispositivo y se borran al desinstalarla.
''', pt: '''
Este app não coleta, armazena nem transmite dados pessoais.

Todo o processamento acontece no seu aparelho. O app não pede acesso à rede, não contém SDKs de análise ou publicidade e não usa serviços de terceiros.

As fotos escolhidas são lidas e processadas só neste aparelho. Os arquivos intermediários ficam no cache privado do app e são apagados ao terminar ou na próxima abertura. A imagem final só sai do app quando você toca em Salvar em Fotos ou Compartilhar.

Os dados criados no app ficam no seu aparelho e são apagados ao desinstalá-lo.
''', it: '''
Questa app non raccoglie, conserva né trasmette dati personali.

Tutta l’elaborazione avviene sul dispositivo. L’app non richiede accesso alla rete, non contiene SDK di analisi o pubblicità e non usa servizi di terze parti.

Le foto scelte vengono lette ed elaborate solo su questo dispositivo. I file intermedi restano nella cache privata dell’app e vengono eliminati a fine elaborazione o al successivo avvio. L’immagine finale lascia l’app solo quando tocchi Salva in Foto o Condividi.

I dati creati nell’app restano sul dispositivo e vengono eliminati quando disinstalli l’app.
''',
      );
}
