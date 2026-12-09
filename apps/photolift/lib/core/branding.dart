import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'l10n.dart';

/// All per-app identity lives here. `scripts/new_app.mjs` rewrites the
/// string constants; tweak colors/links by hand per app.
abstract final class Branding {
  static const String appNameEn = 'PixelLift';
  // "老照片修复" alone is shared by dozens of store listings; the "离线"
  // qualifier is the product wedge and keeps the name distinct.
  static const String appNameZh = '离线老照片修复';
  static String get appName =>
      tr(zh: appNameZh, en: appNameEn, zht: '離線老照片修復');

  static const String version = '1.2.0';

  /// App Store ID, for the Settings "Rate this app" row.
  static const String appStoreId = '6811098971';

  /// Seed for the Material 3 color scheme: rose (hue ~335°) — warm against
  /// the sepia of the photos it restores and on its own hue band among the
  /// sibling apps. Gold (`kLiftGold` in tool/app_theme.dart) marks "lifted".
  static const Color seedColor = Color(0xFFE0407A);

  /// Shown in Settings > About. Keep the no-network promise accurate:
  /// the app ships without the INTERNET permission.
  static String get aboutText => tr(
        zh: '把模糊的老照片放大、修清晰。AI 模型(Real-ESRGAN)完全在你的手机上运行,'
            '照片从不上传。无账号、无广告、一次买断。',
        en: 'Upscale and sharpen old, blurry photos. The AI model (Real-ESRGAN) '
            'runs entirely on your phone — photos are never uploaded. '
            'No account, no ads, one-time purchase.',
        zht: '把模糊的老照片放大、修清晰。AI 模型（Real-ESRGAN）完全在你的手機上執行，照片從不上傳。免帳號、無廣告、一次買斷。',
        ja: 'ぼやけた古い写真を拡大して鮮明に。AIモデル（Real-ESRGAN）はすべてiPhone上で動作し、写真がアップロードされることはありません。アカウント不要・広告なし・買い切り。',
        es: 'Amplía y da nitidez a fotos antiguas y borrosas. El modelo de IA (Real-ESRGAN) funciona por completo en tu teléfono: tus fotos nunca se suben. Sin cuenta, sin anuncios, pago único.',
        pt: 'Amplie e dê nitidez a fotos antigas e borradas. O modelo de IA (Real-ESRGAN) roda inteiramente no seu celular — suas fotos nunca são enviadas. Sem conta, sem anúncios, compra única.',
        de: 'Alte, unscharfe Fotos vergrößern und schärfen. Das KI-Modell (Real-ESRGAN) läuft vollständig auf deinem Telefon – Fotos werden nie hochgeladen. Kein Konto, keine Werbung, Einmalkauf.',
        fr: 'Agrandissez et rendez nettes vos vieilles photos floues. Le modèle d\'IA (Real-ESRGAN) fonctionne entièrement sur votre téléphone : vos photos ne sont jamais envoyées. Sans compte, sans pub, achat unique.', ko: '오래되고 흐린 사진을 확대하고 선명하게 만듭니다. AI 모델(Real-ESRGAN)은 전부 휴대폰에서 실행되며 사진은 업로드되지 않습니다. 계정 없음, 광고 없음, 한 번 구매.', it: 'Ingrandisci e rendi nitide le foto vecchie e sfocate. Il modello di IA (Real-ESRGAN) funziona interamente sul telefono: le foto non vengono mai caricate. Nessun account, nessuna pubblicità, acquisto unico.',
      );

  /// The store this binary is sold through - App Review reads a mention of
  /// the other platform in an iOS build as guideline 2.3.10.
  static String get _storeName =>
      Platform.isIOS || Platform.isMacOS ? 'App Store' : 'Google Play';

  /// iOS only: the one-time model download is the app's only network use.
  static String get _packsNote => !Platform.isIOS
      ? ''
      : tr(
          zh: '\n唯一的联网:人脸修复和黑白上色要用的 AI 模型,在你第一次打开这两个功能、并确认下载后,从我们的文件服务器(noobclaw.oss-ap-northeast-1.aliyuncs.com,阿里云东京)下载一次。只下载模型文件,不发送任何照片或个人数据;和任何下载一样,服务器的访问日志会记录发出请求的 IP 地址。模型可在设置里删除。\n',
          en: '\nThe only network use: the face-restoration and colorization models are downloaded once from our file server (noobclaw.oss-ap-northeast-1.aliyuncs.com, Alibaba Cloud Tokyo), only after you turn one of those features on and confirm the download. Only the model files come down; no photo or personal data is sent. As with any download, the server\'s access log records the requesting IP address. You can delete the models in Settings.\n',
          zht: '\n唯一的連網：人臉修復和黑白上色要用的 AI 模型，在你第一次開啟這兩個功能、並確認下載後，從我們的檔案伺服器（noobclaw.oss-ap-northeast-1.aliyuncs.com，阿里雲東京）下載一次。只下載模型檔案，不傳送任何照片或個人資料；和任何下載一樣，伺服器的存取記錄會記下發出請求的 IP 位址。模型可在設定裡刪除。\n',
          ja: '\n唯一の通信：顔補正とカラー化の AI モデルは、どちらかの機能を初めてオンにしてダウンロードを確認したときに、当社のファイルサーバー（noobclaw.oss-ap-northeast-1.aliyuncs.com、Alibaba Cloud 東京）から一度だけダウンロードします。ダウンロードするのはモデルファイルだけで、写真や個人データは送信しません。一般的なダウンロードと同様、サーバーのアクセスログには要求元の IP アドレスが記録されます。モデルは設定から削除できます。\n',
          es: '\nEl único uso de la red: los modelos de restauración de rostros y de coloreado se descargan una sola vez desde nuestro servidor de archivos (noobclaw.oss-ap-northeast-1.aliyuncs.com, Alibaba Cloud Tokio), solo después de que actives una de esas funciones y confirmes la descarga. Solo se descargan los archivos del modelo; no se envía ninguna foto ni dato personal. Como en cualquier descarga, el registro del servidor anota la dirección IP que hace la solicitud. Puedes borrar los modelos en Ajustes.\n',
          pt: '\nO único uso da rede: os modelos de restauração de rostos e de colorização são baixados uma única vez do nosso servidor de arquivos (noobclaw.oss-ap-northeast-1.aliyuncs.com, Alibaba Cloud Tóquio), só depois que você ativa um desses recursos e confirma o download. Só os arquivos do modelo são baixados; nenhuma foto ou dado pessoal é enviado. Como em qualquer download, o registro do servidor anota o endereço IP que fez o pedido. Você pode apagar os modelos em Ajustes.\n',
          de: '\nDie einzige Netzwerknutzung: Die Modelle für Gesichtsrestaurierung und Kolorieren werden einmal von unserem Dateiserver geladen (noobclaw.oss-ap-northeast-1.aliyuncs.com, Alibaba Cloud Tokio), erst nachdem du eine dieser Funktionen einschaltest und den Download bestätigst. Nur die Modelldateien werden geladen; es werden keine Fotos oder persönlichen Daten gesendet. Wie bei jedem Download protokolliert der Server die anfragende IP-Adresse. Die Modelle lassen sich in den Einstellungen löschen.\n',
          fr: '\nLa seule utilisation du réseau : les modèles de restauration des visages et de colorisation sont téléchargés une seule fois depuis notre serveur de fichiers (noobclaw.oss-ap-northeast-1.aliyuncs.com, Alibaba Cloud Tokyo), seulement après que vous activez l’une de ces fonctions et confirmez le téléchargement. Seuls les fichiers du modèle sont téléchargés ; aucune photo ni donnée personnelle n’est envoyée. Comme pour tout téléchargement, le journal du serveur enregistre l’adresse IP qui fait la demande. Vous pouvez supprimer les modèles dans Réglages.\n', ko: '\n유일한 네트워크 사용: 얼굴 보정과 컬러화에 쓰는 AI 모델은 해당 기능을 처음 켜고 다운로드를 확인한 뒤에만 당사 파일 서버(noobclaw.oss-ap-northeast-1.aliyuncs.com, Alibaba Cloud 도쿄)에서 한 번 다운로드됩니다. 모델 파일만 내려받으며 사진이나 개인 정보는 전송되지 않습니다. 일반적인 다운로드와 마찬가지로 서버 접속 기록에는 요청한 IP 주소가 남습니다. 모델은 설정에서 삭제할 수 있습니다.\n', it: '\nL’unico uso della rete: i modelli per il restauro dei volti e la colorazione vengono scaricati una sola volta dal nostro file server (noobclaw.oss-ap-northeast-1.aliyuncs.com, Alibaba Cloud Tokyo), solo dopo che attivi una di queste funzioni e confermi il download. Vengono scaricati solo i file del modello; nessuna foto né dato personale viene inviato. Come per ogni download, il registro del server annota l’indirizzo IP della richiesta. Puoi eliminare i modelli nelle Impostazioni.\n',
        );

  static String get privacyPolicy => _privacyBase + _packsNote;

  static String get _privacyBase => tr(
        zh: '''
本应用不收集、不存储、不传输任何个人数据。

所有照片处理(放大、降噪)都由内置的 AI 模型在你的设备本地完成。应用不申请网络权限,不包含任何统计或广告 SDK,也不使用任何第三方服务。

你选择的照片和修复后的结果只保存在本应用的私有目录中;只有当你点击「保存到相册」时,结果才会写入系统相册。卸载应用即删除应用内的全部数据。

内购通过 $_storeName 完成,应用本身不会接触你的支付信息。
''',
        en: '''
This app does not collect, store, or transmit any personal data.

All photo processing (upscaling, denoising) is done by the bundled AI model locally on your device. The app does not request network access, does not contain analytics or advertising SDKs, and does not use third-party services.

Photos you pick and their enhanced results are kept only in the app's private folder; a result is written to your system photo library only when you tap "Save to Photos". Uninstalling the app removes all of its data.

In-app purchases go through $_storeName; the app itself never sees your payment details.
''',
        zht: '\n本應用不收集、不儲存、不傳輸任何個人資料。\n\n所有照片處理（放大、降噪）都由內建的 AI 模型在你的裝置本機完成。應用不申請網路權限，不包含任何統計或廣告 SDK，也不使用任何第三方服務。\n\n你選擇的照片和修復後的結果只保存在本應用的私有目錄中；只有當你點擊「儲存到相簿」時，結果才會寫入系統相簿。解除安裝應用即刪除應用內的全部資料。\n\n內購透過 $_storeName 完成，應用本身不會接觸你的付款資訊。\n',
        ja: '\nこのアプリは個人データを一切収集・保存・送信しません。\n\n写真の処理（拡大・ノイズ除去）はすべて、内蔵のAIモデルが端末上で行います。ネットワーク権限は要求せず、分析・広告SDKも第三者サービスも使用しません。\n\n選んだ写真と処理結果はアプリ専用のフォルダにのみ保存され、「写真に保存」をタップしたときだけ写真ライブラリに書き込まれます。アプリを削除するとすべてのデータが消去されます。\n\nアプリ内課金は $_storeName を通じて行われ、アプリが支払い情報に触れることはありません。\n',
        es: '\nEsta app no recopila, almacena ni transmite ningún dato personal.\n\nTodo el procesamiento de fotos (ampliación, reducción de ruido) lo realiza el modelo de IA incluido, de forma local en tu dispositivo. La app no solicita acceso a la red, no contiene SDK de análisis ni de publicidad y no usa servicios de terceros.\n\nLas fotos que eliges y sus resultados se guardan solo en la carpeta privada de la app; un resultado se escribe en tu fototeca solo cuando tocas "Guardar en Fotos". Al desinstalar la app se borran todos sus datos.\n\nLas compras dentro de la app se realizan a través de $_storeName; la app nunca ve tus datos de pago.\n',
        pt: '\nEste app não coleta, armazena nem transmite nenhum dado pessoal.\n\nTodo o processamento de fotos (ampliação, redução de ruído) é feito pelo modelo de IA incluído, localmente no seu aparelho. O app não pede acesso à rede, não contém SDKs de análise ou de publicidade e não usa serviços de terceiros.\n\nAs fotos que você escolhe e os resultados ficam apenas na pasta privada do app; um resultado só é gravado na sua fototeca quando você toca em "Salvar em Fotos". Desinstalar o app apaga todos os dados dele.\n\nAs compras no app são feitas pela $_storeName; o app nunca vê seus dados de pagamento.\n',
        de: '\nDiese App erhebt, speichert und überträgt keinerlei personenbezogene Daten.\n\nDie gesamte Fotobearbeitung (Vergrößern, Entrauschen) erledigt das mitgelieferte KI-Modell lokal auf deinem Gerät. Die App fordert keinen Netzwerkzugriff an, enthält keine Analyse- oder Werbe-SDKs und nutzt keine Dienste Dritter.\n\nAusgewählte Fotos und Ergebnisse liegen nur im privaten Ordner der App; ein Ergebnis wird nur dann in deine Fotomediathek geschrieben, wenn du auf „In Fotos sichern“ tippst. Beim Löschen der App werden alle ihre Daten entfernt.\n\nIn-App-Käufe laufen über $_storeName; die App sieht deine Zahlungsdaten nie.\n',
        fr: '\nCette app ne collecte, ne stocke et ne transmet aucune donnée personnelle.\n\nTout le traitement des photos (agrandissement, réduction du bruit) est effectué par le modèle d\'IA intégré, localement sur votre appareil. L\'app ne demande pas d\'accès réseau, ne contient aucun SDK d\'analyse ou de publicité et n\'utilise aucun service tiers.\n\nLes photos choisies et leurs résultats restent dans le dossier privé de l\'app ; un résultat n\'est écrit dans votre photothèque que lorsque vous touchez « Enregistrer dans Photos ». Désinstaller l\'app supprime toutes ses données.\n\nLes achats intégrés passent par $_storeName ; l\'app ne voit jamais vos informations de paiement.\n', ko: '\n이 앱은 어떠한 개인 정보도 수집, 저장, 전송하지 않습니다.\n\n모든 사진 처리(확대, 노이즈 제거)는 내장된 AI 모델이 기기에서 직접 수행합니다. 앱은 네트워크 권한을 요청하지 않으며, 분석이나 광고 SDK가 없고 제3자 서비스도 사용하지 않습니다.\n\n선택한 사진과 결과물은 앱 전용 폴더에만 보관되며, "사진에 저장"을 누를 때만 사진 보관함에 기록됩니다. 앱을 삭제하면 모든 데이터가 함께 삭제됩니다.\n\n앱 내 구매는 $_storeName을(를) 통해 이루어지며, 앱은 결제 정보를 보지 않습니다.\n', it: '\nQuesta app non raccoglie, non conserva e non trasmette alcun dato personale.\n\nTutta l’elaborazione delle foto (ingrandimento, riduzione del rumore) è svolta dal modello di IA incluso, direttamente sul tuo dispositivo. L’app non richiede l’accesso alla rete, non contiene SDK di analisi o pubblicità e non usa servizi di terzi.\n\nLe foto che scegli e i risultati restano solo nella cartella privata dell’app; un risultato viene scritto nella libreria foto solo quando tocchi "Salva in Foto". Disinstallando l’app vengono eliminati tutti i suoi dati.\n\nGli acquisti in-app passano da $_storeName; l’app non vede mai i tuoi dati di pagamento.\n',
      );
}
