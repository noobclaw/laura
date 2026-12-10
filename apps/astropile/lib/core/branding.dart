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
  static String get appName => appNameEn;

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
        en: '''
The developer does not collect personal data from this app. Processing takes place on your device, with no account, ads, or analytics.

Imported photos and camera captures are processed on your device. The app uses temporary copies for alignment and stacking. You choose whether to save the result to Photos or share it with another app.

Deleting the app removes its local data. Copies you saved or shared separately can remain. The app store handles payments. The developer does not receive your payment details.
''',
        zh: '''
开发者不会从本应用收集个人数据。处理在你的设备上完成，无需账号，应用不含广告或分析工具。

导入和拍摄的照片都在你的设备上处理。应用会使用临时副本进行对齐和叠加。是否把结果存入照片图库或分享到其他应用，由你决定。

删除应用会移除其本地数据。你另行保存或分享的副本可能仍然存在。付款由应用商店处理，开发者不会收到你的付款资料。
''',
        zht: '''
開發者不會從本 App 收集個人資料。處理在你的裝置上完成，無需帳號，App 不含廣告或分析工具。

匯入和拍攝的照片都在你的裝置上處理。App 會用暫存副本對齊和疊加照片。是否將結果儲存到照片圖庫或分享到其他 App，由你決定。

刪除 App 會移除其本機資料。你另行儲存或分享的副本可能仍然存在。付款由應用程式商店處理，開發者不會收到你的付款資料。
''',
        ja: '''
開発元はこのアプリから個人データを収集しません。処理は端末上で行われ、アカウント、広告、分析ツールはありません。

読み込んだ写真と撮影した写真は端末内で処理されます。位置合わせや合成には一時コピーを使用します。結果を写真ライブラリに保存するか、他のアプリと共有するかは、ご自身で選べます。

アプリを削除するとアプリ内のデータも削除されます。別途保存または共有したコピーは残る場合があります。支払いはストアが処理し、開発元は支払い情報を受け取りません。
''',
        ko: '''
개발자는 이 앱에서 개인정보를 수집하지 않습니다. 모든 처리는 기기에서 이루어지며 계정, 광고, 분석 도구를 사용하지 않습니다.

가져오거나 촬영한 사진은 기기에서 처리합니다. 정렬과 합성에는 임시 사본을 사용합니다. 결과를 사진 보관함에 저장하거나 다른 앱에 공유할 수 있습니다.

앱을 삭제하면 앱의 로컬 데이터도 삭제됩니다. 따로 저장하거나 공유한 사본은 남을 수 있습니다. 결제는 앱 스토어에서 처리하며 개발자는 결제 정보를 받지 않습니다.
''',
        de: '''
Der Entwickler erhebt über diese App keine personenbezogenen Daten. Die Verarbeitung erfolgt auf deinem Gerät. Die App verwendet keine Konten, Werbung oder Analysedienste.

Importierte und aufgenommene Fotos werden auf deinem Gerät verarbeitet. Für Ausrichtung und Stapelung verwendet die App temporäre Kopien. Du entscheidest, ob du das Ergebnis in Fotos speicherst oder über eine andere App teilst.

Beim Löschen der App werden ihre lokalen Daten entfernt. Separat gespeicherte oder geteilte Kopien können erhalten bleiben. Der App Store verarbeitet Zahlungen. Der Entwickler erhält keine Zahlungsdaten.
''',
        fr: '''
Le développeur ne collecte aucune donnée personnelle via cette app. Le traitement se fait sur votre appareil, sans compte, publicité ni outil d’analyse.

L’app traite les photos importées ou prises sur votre appareil. Elle utilise des copies temporaires pour les aligner et les empiler. Vous décidez d’enregistrer le résultat dans Photos ou de le partager avec une autre app.

La suppression de l’app efface ses données locales. Les copies enregistrées ou partagées séparément peuvent subsister. Le magasin d’applications traite les paiements. Le développeur ne reçoit pas vos données de paiement.
''',
        es: '''
El desarrollador no recopila datos personales a través de esta app. El procesamiento se realiza en tu dispositivo sin cuenta, publicidad ni herramientas de análisis.

La app procesa las fotos importadas o tomadas en tu dispositivo. Usa copias temporales para alinearlas y apilarlas. Tú eliges si guardas el resultado en Fotos o lo compartes con otra app.

Al eliminar la app se borran sus datos locales. Las copias guardadas o compartidas por separado pueden permanecer. La tienda de aplicaciones gestiona los pagos. El desarrollador no recibe tus datos de pago.
''',
        pt: '''
O desenvolvedor não coleta dados pessoais por meio deste app. O processamento acontece no seu aparelho, sem conta, anúncios ou ferramentas de análise.

O app processa as fotos importadas ou tiradas no seu aparelho. Ele usa cópias temporárias para alinhar e empilhar as imagens. Você decide se quer salvar o resultado em Fotos ou compartilhar com outro app.

Ao apagar o app, os dados locais são excluídos. Cópias salvas ou compartilhadas separadamente podem permanecer. A loja de apps processa os pagamentos. O desenvolvedor não recebe seus dados de pagamento.
''',
        it: '''
Lo sviluppatore non raccoglie dati personali tramite questa app. L’elaborazione avviene sul dispositivo, senza account, pubblicità o strumenti di analisi.

L’app elabora sul dispositivo le foto importate o scattate. Usa copie temporanee per allineare e combinare le immagini. Puoi scegliere se salvare il risultato in Foto o condividerlo con un’altra app.

L’eliminazione dell’app rimuove i dati locali. Le copie salvate o condivise separatamente possono rimanere. L’app store gestisce i pagamenti. Lo sviluppatore non riceve i tuoi dati di pagamento.
''',
      );
}
