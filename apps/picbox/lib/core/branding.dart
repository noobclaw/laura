import 'package:flutter/material.dart';
import 'l10n.dart';

/// All per-app identity lives here. `scripts/new_app.mjs` rewrites the
/// string constants; tweak colors/links by hand per app.
///
/// i18n: the script seeds the same display name into both languages — set the
/// proper per-locale names by hand (store/listing.md has both). Same for the
/// android side: android/app/src/main/res/values{,-zh}/strings.xml.
abstract final class Branding {
  static const String appNameEn = 'PicWorks';
  static const String appNameZh = 'PicWorks';
  static String get appName => appNameEn;

  static const String version = '1.0.1';

  /// App Store ID, for the Settings "Rate this app" row.
  static const String appStoreId = '6811098421';

  /// Seed for the Material 3 color scheme: lime (hue ~88°) — a fresh
  /// "workbench" green that no sibling app uses (echo-jot/remcard own teal,
  /// fieldstamp owns forest green). Surfaces are cream in light mode and
  /// charcoal in dark mode (tool/app_theme.dart).
  static const Color seedColor = Color(0xFF7CB342);

  /// Shown in Settings > About. Keep the no-network promise accurate:
  /// the app ships without the INTERNET permission. The second paragraph is
  /// the Apache-2.0 attribution for the reference implementation whose
  /// processing rules (size search, resize anchors, metadata handling) were
  /// studied and re-implemented in Dart.
  static String get aboutText => tr(
        zh: '一站式离线图片工具箱:压缩、缩放、格式转换、裁剪旋转、去除元数据、加水印,支持批量处理。'
            '全部在你的设备上完成,无账号、无广告,图片不出手机。\n\n'
            '处理逻辑参考了开源项目 ImageToolbox(T8RIN,Apache License 2.0,'
            'https://github.com/T8RIN/ImageToolbox),已用 Dart 重新实现;'
            '未复制其代码与资源。感谢原作者。',
        en: 'A one-stop offline image toolbox: compress, resize, convert, crop & rotate, '
            'strip metadata and watermark — in batches. Everything runs on your device: '
            'no account, no ads, no picture ever leaves the phone.\n\n'
            'Processing rules were studied from the open-source ImageToolbox project '
            '(T8RIN, Apache License 2.0, https://github.com/T8RIN/ImageToolbox) and '
            're-implemented in Dart; no code or assets were copied. Thanks to the author.',
        zht: '一站式離線圖片工具箱:壓縮、縮放、轉換格式、裁切旋轉、移除中繼資料、加浮水印,支援批次處理。全部在你的裝置上完成:不需帳號、沒有廣告,照片不會離開手機。\n\n處理邏輯參考了開源專案 ImageToolbox(T8RIN,Apache License 2.0,https://github.com/T8RIN/ImageToolbox),並以 Dart 重新實作;未複製其程式碼與資源。感謝原作者。',
        ja: 'オフラインで使える画像ツールボックス:圧縮・リサイズ・形式変換・切り抜きと回転・メタデータ削除・透かしを一括で。すべて端末内で処理し、アカウント不要・広告なし、写真がスマホの外に出ることはありません。\n\n処理ルールはオープンソースの ImageToolbox(T8RIN、Apache License 2.0、https://github.com/T8RIN/ImageToolbox)を参考に Dart で実装し直したもので、コードや素材はコピーしていません。作者に感謝します。',
        ko: '오프라인 이미지 도구 모음: 압축, 크기 조정, 형식 변환, 자르기·회전, 메타데이터 제거, 워터마크를 일괄 처리합니다. 모든 처리는 기기에서 이루어지며 계정도 광고도 없고, 사진이 휴대폰 밖으로 나가지 않습니다.\n\n처리 규칙은 오픈소스 ImageToolbox(T8RIN, Apache License 2.0, https://github.com/T8RIN/ImageToolbox)를 참고해 Dart로 새로 구현했으며, 코드나 리소스는 복사하지 않았습니다. 원작자에게 감사드립니다.',
        de: 'Ein Offline-Werkzeugkasten für Bilder: komprimieren, skalieren, konvertieren, zuschneiden & drehen, Metadaten entfernen und Wasserzeichen – im Stapel. Alles läuft auf deinem Gerät: kein Konto, keine Werbung, kein Bild verlässt das Handy.\n\nDie Verarbeitungsregeln wurden am Open-Source-Projekt ImageToolbox (T8RIN, Apache License 2.0, https://github.com/T8RIN/ImageToolbox) studiert und in Dart neu umgesetzt; Code und Ressourcen wurden nicht kopiert. Danke an den Autor.',
        fr: 'Une boîte à outils d’images hors ligne : compresser, redimensionner, convertir, recadrer et pivoter, supprimer les métadonnées et ajouter un filigrane, par lots. Tout se fait sur votre appareil : pas de compte, pas de pub, aucune image ne quitte le téléphone.\n\nLes règles de traitement s’inspirent du projet open source ImageToolbox (T8RIN, Apache License 2.0, https://github.com/T8RIN/ImageToolbox) et ont été réécrites en Dart ; aucun code ni ressource n’a été copié. Merci à son auteur.',
        es: 'Una caja de herramientas de imagen sin conexión: comprimir, redimensionar, convertir, recortar y girar, quitar metadatos y poner marca de agua, por lotes. Todo ocurre en tu dispositivo: sin cuenta, sin anuncios y ninguna imagen sale del móvil.\n\nLas reglas de procesamiento se estudiaron del proyecto de código abierto ImageToolbox (T8RIN, Apache License 2.0, https://github.com/T8RIN/ImageToolbox) y se reescribieron en Dart; no se copió código ni recursos. Gracias a su autor.',
        pt: 'Uma caixa de ferramentas de imagem offline: comprimir, redimensionar, converter, cortar e girar, remover metadados e aplicar marca d’água, em lote. Tudo roda no seu aparelho: sem conta, sem anúncios, nenhuma imagem sai do celular.\n\nAs regras de processamento foram estudadas no projeto de código aberto ImageToolbox (T8RIN, Apache License 2.0, https://github.com/T8RIN/ImageToolbox) e reescritas em Dart; nenhum código ou recurso foi copiado. Obrigado ao autor.',
        it: 'Una cassetta degli attrezzi per immagini offline: comprimi, ridimensiona, converti, ritaglia e ruota, rimuovi metadati e applica filigrane, in blocco. Tutto avviene sul tuo dispositivo: niente account, niente pubblicità, nessuna immagine lascia il telefono.\n\nLe regole di elaborazione sono state studiate dal progetto open source ImageToolbox (T8RIN, Apache License 2.0, https://github.com/T8RIN/ImageToolbox) e riscritte in Dart; nessun codice o risorsa è stato copiato. Grazie all’autore.',
      );

  static Uri get privacyPolicyUri => Uri.https(
        '256btc.com',
        '/privacy/picbox/',
        {'lang': switch (AppLanguage.effectiveCode) {
          'zh' => 'zh-Hans',
          'zht' => 'zh-Hant',
          'pt' => 'pt-BR',
          final code => code,
        }},
      );

  static String get privacyPolicy => tr(
        zh: '''
本应用不收集、不存储、不传输任何个人数据。

所有图片处理均在你的设备本地完成。应用不申请网络权限,不包含任何统计或广告 SDK,也不使用任何第三方服务。

你选择的图片只在处理期间以临时文件形式存在于应用沙盒中;处理结果只有在你点击「保存到相册」或「分享」时才会离开应用沙盒,去向由你决定。应用内的设置与水印预设仅保存在你的设备上,卸载应用即被删除。

「去元数据」工具会读取图片内嵌的 EXIF/GPS 等信息并展示给你,这些信息不会被上传或用于任何其他用途。
''',
        en: '''
This app does not collect, store, or transmit any personal data.

All image processing happens locally on your device. The app does not request network access, does not contain analytics or advertising SDKs, and does not use third-party services.

Pictures you pick exist only as temporary files inside the app sandbox while they are processed; results leave the sandbox only when you tap "Save to Photos" or "Share", and only where you send them. Settings and watermark presets are stored on your device and removed when you uninstall the app.

The metadata tool reads the EXIF/GPS data embedded in a picture to show it to you; that data is never uploaded or used for any other purpose.
''',
        zht: '本 App 不會收集、儲存或傳送任何個人資料。\n\n所有圖片處理都在你的裝置本機完成。App 不要求網路權限,不含任何分析或廣告 SDK,也不使用任何第三方服務。\n\n你選取的照片只在處理期間以暫存檔形式存在於 App 沙盒中;處理結果只有在你點「儲存到相簿」或「分享」時才會離開沙盒,去向由你決定。設定與浮水印預設只存在你的裝置上,刪除 App 時一併移除。\n\n「移除中繼資料」工具會讀取圖片內嵌的 EXIF/GPS 資訊並顯示給你,這些資訊不會被上傳,也不會用於其他用途。',
        ja: 'このアプリは個人データを収集・保存・送信しません。\n\n画像処理はすべて端末内で行われます。ネットワークへのアクセスを求めず、分析や広告の SDK を含まず、第三者のサービスも使いません。\n\n選んだ写真は処理中だけアプリのサンドボックス内に一時ファイルとして存在します。結果がサンドボックスの外に出るのは「写真に保存」か「共有」をタップしたときだけで、送り先はあなたが決めます。設定と透かしプリセットは端末内に保存され、アプリを削除すると消えます。\n\nメタデータ削除ツールは画像に埋め込まれた EXIF/GPS データを読み取って表示しますが、そのデータがアップロードされたり他の目的に使われたりすることはありません。',
        ko: '이 앱은 개인 데이터를 수집, 저장, 전송하지 않습니다.\n\n모든 이미지 처리는 기기에서 이루어집니다. 앱은 네트워크 접근을 요청하지 않으며 분석·광고 SDK나 제3자 서비스를 사용하지 않습니다.\n\n선택한 사진은 처리하는 동안에만 앱 샌드박스 안에 임시 파일로 존재합니다. 결과는 ‘사진에 저장’이나 ‘공유’를 눌렀을 때만, 보내는 곳으로만 샌드박스를 벗어납니다. 설정과 워터마크 프리셋은 기기에 저장되며 앱을 삭제하면 지워집니다.\n\n메타데이터 도구는 사진에 담긴 EXIF/GPS 데이터를 읽어 보여 줄 뿐이며, 이 데이터는 업로드되거나 다른 용도로 쓰이지 않습니다.',
        de: 'Diese App erfasst, speichert oder überträgt keine personenbezogenen Daten.\n\nDie gesamte Bildbearbeitung findet lokal auf deinem Gerät statt. Die App fordert keinen Netzwerkzugriff an, enthält keine Analyse- oder Werbe-SDKs und nutzt keine Dienste Dritter.\n\nAusgewählte Bilder liegen nur während der Bearbeitung als temporäre Dateien in der App-Sandbox. Ergebnisse verlassen die Sandbox nur, wenn du „In Fotos sichern“ oder „Teilen“ tippst, und nur dorthin, wohin du sie schickst. Einstellungen und Wasserzeichen-Vorlagen werden auf deinem Gerät gespeichert und beim Löschen der App entfernt.\n\nDas Metadaten-Werkzeug liest die in einem Bild enthaltenen EXIF-/GPS-Daten, um sie dir anzuzeigen; diese Daten werden nie hochgeladen oder anderweitig verwendet.',
        fr: 'Cette app ne collecte, ne stocke et ne transmet aucune donnée personnelle.\n\nTout le traitement des images se fait localement sur votre appareil. L’app ne demande pas d’accès au réseau, ne contient aucun SDK d’analyse ou de publicité et n’utilise aucun service tiers.\n\nLes images choisies n’existent que comme fichiers temporaires dans le bac à sable de l’app pendant le traitement ; les résultats n’en sortent que lorsque vous touchez « Enregistrer dans Photos » ou « Partager », et uniquement vers la destination choisie. Les réglages et préréglages de filigrane restent sur votre appareil et sont supprimés avec l’app.\n\nL’outil de métadonnées lit les données EXIF/GPS d’une image pour vous les montrer ; ces données ne sont jamais envoyées ni utilisées à d’autres fins.',
        es: 'Esta app no recopila, almacena ni transmite datos personales.\n\nTodo el procesamiento de imágenes ocurre en tu dispositivo. La app no pide acceso a la red, no incluye SDK de análisis ni de publicidad y no usa servicios de terceros.\n\nLas imágenes que eliges solo existen como archivos temporales dentro del entorno aislado de la app mientras se procesan; los resultados salen de él solo cuando tocas «Guardar en Fotos» o «Compartir», y solo hacia donde los envías. Los ajustes y preajustes de marca de agua se guardan en tu dispositivo y se eliminan al desinstalar la app.\n\nLa herramienta de metadatos lee los datos EXIF/GPS de una imagen para mostrártelos; esos datos nunca se suben ni se usan para nada más.',
        pt: 'Este app não coleta, armazena nem transmite dados pessoais.\n\nTodo o processamento de imagens acontece no seu aparelho. O app não pede acesso à rede, não contém SDKs de análise ou publicidade e não usa serviços de terceiros.\n\nAs imagens escolhidas existem só como arquivos temporários na área isolada do app durante o processamento; os resultados só saem de lá quando você toca em “Salvar em Fotos” ou “Compartilhar”, e só para onde você enviar. Ajustes e predefinições de marca d’água ficam no seu aparelho e são apagados ao desinstalar o app.\n\nA ferramenta de metadados lê os dados EXIF/GPS de uma imagem para mostrá-los a você; esses dados nunca são enviados nem usados para outra finalidade.',
        it: 'Questa app non raccoglie, conserva né trasmette dati personali.\n\nTutta l’elaborazione delle immagini avviene sul tuo dispositivo. L’app non richiede l’accesso alla rete, non contiene SDK di analisi o pubblicità e non usa servizi di terzi.\n\nLe immagini scelte esistono solo come file temporanei nella sandbox dell’app durante l’elaborazione; i risultati ne escono solo quando tocchi «Salva in Foto» o «Condividi», e solo verso la destinazione scelta. Impostazioni e preset di filigrana restano sul dispositivo e vengono eliminati disinstallando l’app.\n\nLo strumento metadati legge i dati EXIF/GPS di un’immagine per mostrarteli; questi dati non vengono mai caricati né usati per altri scopi.',
      );
}
