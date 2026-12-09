import 'package:flutter/material.dart';
import 'l10n.dart';

/// All per-app identity lives here.
abstract final class Branding {
  static const String appNameEn = 'EchoJot';
  static const String appNameZh = '回声笔记';
  static String get appName => tr(zh: appNameZh, en: appNameEn, zht: appNameEn, ja: appNameEn, ko: appNameEn, de: appNameEn, fr: appNameEn, es: appNameEn, pt: appNameEn, it: appNameEn);

  static const String version = '1.2.1';

  /// App Store ID, for the Settings "Rate this app" row.
  static const String appStoreId = '6806894265';

  /// Seed for the Material 3 color scheme.
  static const Color seedColor = Color(0xFF7C4DFF); // violet (258°)

  static String get aboutText => tr(
        zh: '离线语音笔记。转写在这台手机上完成：用系统内置的「设备端语音识别」（边说边出字），'
            '或应用自带的 Whisper 模型（停止后转写）。不上传、不保存音频文件——'
            '无账号、无广告、无网络权限，你的声音不出这台手机。\n\n'
            '内含开源组件：whisper.cpp（MIT）、FFmpeg（LGPL v3）。',
        en: 'Offline voice notes. Transcription happens on this phone: either '
            'the system\'s built-in on-device speech recognizer (text as you '
            'speak) or the app\'s bundled Whisper model (after you stop). '
            'Nothing is uploaded and no audio file is kept. No account, no ads, '
            'no network permission: your voice never leaves this phone.\n\n'
            'Includes open-source components: whisper.cpp (MIT), FFmpeg (LGPL v3).',
        zht: '離線語音筆記。轉寫在這支手機上完成：用系統內建的「裝置端語音辨識」（邊說邊出字），或 App 內附的 Whisper 模型（停止後轉寫）。不上傳、不保存音訊檔——無帳號、無廣告、無網路權限，你的聲音不會離開這支手機。\n\n內含開源元件：whisper.cpp（MIT）、FFmpeg（LGPL v3）。',
        ja: 'オフラインの音声メモ。文字起こしはこの端末内で行います：システム内蔵のオンデバイス音声認識（話しながら文字に）か、アプリ内蔵の Whisper モデル（停止後に変換）。アップロードせず、音声ファイルも残しません。アカウント・広告・通信なし。あなたの声は端末の外に出ません。\n\nオープンソース：whisper.cpp（MIT）、FFmpeg（LGPL v3）。',
        ko: '오프라인 음성 메모. 받아쓰기는 이 휴대폰 안에서 이루어집니다: 시스템 내장 온디바이스 음성 인식(말하는 동안 텍스트로) 또는 앱에 포함된 Whisper 모델(멈춘 뒤 변환). 업로드도, 음성 파일 보관도 없습니다. 계정·광고·네트워크 권한 없음 — 목소리는 이 휴대폰 밖으로 나가지 않습니다.\n\n오픈소스 구성 요소: whisper.cpp(MIT), FFmpeg(LGPL v3).',
        de: 'Offline-Sprachnotizen. Die Transkription läuft auf diesem Telefon: entweder mit der integrierten On-Device-Spracherkennung des Systems (Text beim Sprechen) oder mit dem mitgelieferten Whisper-Modell (nach dem Stoppen). Nichts wird hochgeladen, keine Audiodatei bleibt. Kein Konto, keine Werbung, keine Netzwerkberechtigung: Deine Stimme verlässt das Telefon nie.\n\nEnthält Open-Source-Komponenten: whisper.cpp (MIT), FFmpeg (LGPL v3).',
        fr: 'Notes vocales hors ligne. La transcription se fait sur ce téléphone : soit avec la reconnaissance vocale intégrée du système (le texte s’écrit pendant que vous parlez), soit avec le modèle Whisper fourni avec l’app (après l’arrêt). Rien n’est envoyé et aucun fichier audio n’est conservé. Sans compte, sans pub, sans accès réseau : votre voix ne quitte jamais ce téléphone.\n\nComposants open source : whisper.cpp (MIT), FFmpeg (LGPL v3).',
        es: 'Notas de voz sin conexión. La transcripción se hace en este teléfono: con el reconocimiento de voz integrado del sistema (texto mientras hablas) o con el modelo Whisper incluido en la app (al detenerte). No se sube nada ni se guarda ningún audio. Sin cuenta, sin anuncios, sin permiso de red: tu voz nunca sale del teléfono.\n\nIncluye componentes de código abierto: whisper.cpp (MIT), FFmpeg (LGPL v3).',
        pt: 'Notas de voz offline. A transcrição acontece neste celular: com o reconhecimento de voz integrado do sistema (texto enquanto você fala) ou com o modelo Whisper incluído no app (depois de parar). Nada é enviado e nenhum arquivo de áudio é guardado. Sem conta, sem anúncios, sem permissão de rede: sua voz nunca sai do celular.\n\nInclui componentes de código aberto: whisper.cpp (MIT), FFmpeg (LGPL v3).',
        it: 'Note vocali offline. La trascrizione avviene su questo telefono: con il riconoscimento vocale integrato del sistema (il testo appare mentre parli) o con il modello Whisper incluso nell’app (dopo che ti fermi). Niente viene caricato e nessun file audio viene conservato. Nessun account, niente pubblicità, nessun permesso di rete: la tua voce non lascia mai il telefono.\n\nComponenti open source: whisper.cpp (MIT), FFmpeg (LGPL v3).',
      );

  static String get privacyPolicy => tr(
        zh: '''
本应用不收集、不存储、不传输任何个人数据。

语音转写全程在你的手机上完成,有两种引擎可选:
• 系统识别:使用系统内置的「设备端语音识别」,边说边出字,不写入任何音频。
• Whisper 离线:使用随应用打包的 Whisper 语音模型(约 57 MB,安装时已包含,不会下载)。录音以临时文件形式保存在应用私有目录,转写完成后立即删除。

本应用未申请网络权限,不包含任何统计或广告 SDK,不使用任何第三方服务;两种引擎都不联网。若系统未提供设备端识别能力,应用会明确提示并停止,或由你改用 Whisper 离线引擎,绝不改用联网识别。

除上述临时录音外,应用不保存音频文件。

你的笔记文字只保存在本机,卸载应用即被移除。你可以随时通过「导出全部笔记」自行备份。
''',
        en: '''
This app does not collect, store, or transmit any personal data.

Speech is transcribed entirely on your phone, by one of two engines you choose:
• System recognizer: the system's built-in on-device speech recognition; text appears as you speak and no audio is written.
• Whisper offline: a Whisper speech model bundled inside the app (about 57 MB, included at install time, never downloaded). The recording is held as a temporary file in the app's private directory and deleted as soon as it has been transcribed.

The app does not request network access, contains no analytics or advertising SDKs, and uses no third-party services; neither engine goes online. If the system offers no on-device recognition, the app says so plainly and stops, or you switch to the Whisper offline engine — it never falls back to online recognition.

Apart from that temporary recording, no audio file is kept.

Your notes stay on this device and are removed when you uninstall the app. You can back them up any time with "Export all notes".
''',
        zht: '\n本 App 不收集、不儲存、不傳輸任何個人資料。\n\n語音轉寫全程在你的手機上完成，有兩種引擎可選：\n• 系統辨識：使用系統內建的「裝置端語音辨識」，邊說邊出字，不寫入任何音訊。\n• Whisper 離線：使用 App 內附的 Whisper 語音模型（約 57 MB，安裝時已包含，不會下載）。錄音以暫存檔保存在 App 的私有目錄，轉寫完成後立即刪除。\n\n本 App 未要求網路權限，不含任何分析或廣告 SDK，也不使用任何第三方服務；兩種引擎都不連網。若系統沒有裝置端辨識能力，App 會明確告知並停止，或由你改用 Whisper 離線引擎，絕不改用連網辨識。\n\n除上述暫存錄音外，App 不保存音訊檔。\n\n你的筆記文字只保存在本機，刪除 App 時一併移除。你可以隨時用「匯出全部筆記」自行備份。\n',
        ja: '\nこのアプリは個人データを収集、保存、送信しません。\n\n音声の文字起こしはすべて端末内で行われ、次の 2 つのエンジンから選べます：\n• システム認識：システム内蔵のオンデバイス音声認識を使用。話しながら文字になり、音声は書き込みません。\n• Whisper オフライン：アプリ内蔵の Whisper 音声モデル（約 57 MB、インストール時に同梱、ダウンロードなし）を使用。録音はアプリ専用フォルダに一時ファイルとして保存され、文字起こしが終わるとすぐ削除されます。\n\nネットワークへのアクセスは要求せず、分析・広告 SDK やサードパーティのサービスも使用しません。どちらのエンジンも通信しません。オンデバイス認識が使えない場合ははっきりそう伝えて停止するか、Whisper オフラインに切り替えられます。オンライン認識に切り替えることはありません。\n\nこの一時的な録音を除き、音声ファイルは保存しません。\n\nメモはこの端末にのみ保存され、アプリを削除すると消去されます。「すべてのメモを書き出す」でいつでもバックアップできます。\n',
        ko: '\n이 앱은 어떤 개인 데이터도 수집·저장·전송하지 않습니다.\n\n음성 받아쓰기는 모두 휴대폰 안에서 이루어지며 두 가지 엔진 중 선택할 수 있습니다:\n• 시스템 인식: 시스템 내장 온디바이스 음성 인식을 사용하며, 말하는 동안 텍스트가 나타나고 음성은 저장하지 않습니다.\n• Whisper 오프라인: 앱에 포함된 Whisper 음성 모델(약 57MB, 설치 시 포함, 다운로드 없음)을 사용합니다. 녹음은 앱 전용 폴더에 임시 파일로 저장되며 변환이 끝나면 바로 삭제됩니다.\n\n앱은 네트워크 권한을 요청하지 않고 분석·광고 SDK나 제3자 서비스를 사용하지 않으며, 두 엔진 모두 온라인에 연결하지 않습니다. 온디바이스 인식을 쓸 수 없으면 분명히 알리고 멈추거나 Whisper 오프라인으로 바꿀 수 있게 하며, 온라인 인식으로 넘어가지 않습니다.\n\n위의 임시 녹음 외에는 음성 파일을 보관하지 않습니다.\n\n메모는 이 기기에만 저장되며 앱을 삭제하면 함께 지워집니다. ‘모든 메모 내보내기’로 언제든 백업할 수 있습니다.\n',
        de: '\nDiese App erhebt, speichert und überträgt keine personenbezogenen Daten.\n\nSprache wird vollständig auf deinem Telefon transkribiert, mit einer von zwei Engines deiner Wahl:\n• Systemerkennung: die integrierte On-Device-Spracherkennung des Systems; der Text erscheint beim Sprechen, es wird kein Audio geschrieben.\n• Whisper offline: ein in der App enthaltenes Whisper-Sprachmodell (ca. 57 MB, bei der Installation enthalten, nie heruntergeladen). Die Aufnahme liegt als temporäre Datei im privaten App-Ordner und wird gelöscht, sobald sie transkribiert ist.\n\nDie App fordert keinen Netzwerkzugriff an, enthält keine Analyse- oder Werbe-SDKs und nutzt keine Dienste Dritter; keine der Engines geht online. Bietet das System keine On-Device-Erkennung, sagt die App das klar und stoppt – oder du wechselst zu Whisper offline. Auf Online-Erkennung weicht sie nie aus.\n\nAbgesehen von dieser temporären Aufnahme wird keine Audiodatei gespeichert.\n\nDeine Notizen bleiben auf diesem Gerät und werden beim Löschen der App entfernt. Mit „Alle Notizen exportieren“ kannst du sie jederzeit sichern.\n',
        fr: '\nCette app ne collecte, ne stocke et ne transmet aucune donnée personnelle.\n\nLa parole est transcrite entièrement sur votre téléphone, par l’un des deux moteurs de votre choix :\n• Reconnaissance système : la reconnaissance vocale intégrée du système ; le texte s’affiche pendant que vous parlez et aucun audio n’est écrit.\n• Whisper hors ligne : un modèle vocal Whisper fourni avec l’app (environ 57 Mo, inclus à l’installation, jamais téléchargé). L’enregistrement est conservé comme fichier temporaire dans le dossier privé de l’app et supprimé dès qu’il est transcrit.\n\nL’app ne demande pas d’accès réseau, ne contient aucun SDK d’analyse ou de publicité et n’utilise aucun service tiers ; aucun moteur ne se connecte. Si le système n’offre pas de reconnaissance sur l’appareil, l’app le dit clairement et s’arrête, ou vous passez à Whisper hors ligne — elle ne bascule jamais vers une reconnaissance en ligne.\n\nHormis cet enregistrement temporaire, aucun fichier audio n’est conservé.\n\nVos notes restent sur cet appareil et sont supprimées avec l’app. Vous pouvez les sauvegarder à tout moment avec « Exporter toutes les notes ».\n',
        es: '\nEsta app no recopila, almacena ni transmite ningún dato personal.\n\nLa voz se transcribe por completo en tu teléfono, con uno de los dos motores que elijas:\n• Reconocimiento del sistema: el reconocimiento de voz integrado del sistema; el texto aparece mientras hablas y no se graba audio.\n• Whisper sin conexión: un modelo de voz Whisper incluido en la app (unos 57 MB, incluido al instalar, nunca se descarga). La grabación se guarda como archivo temporal en la carpeta privada de la app y se borra en cuanto se transcribe.\n\nLa app no pide acceso a la red, no incluye SDK de analítica ni de publicidad y no usa servicios de terceros; ningún motor se conecta. Si el sistema no ofrece reconocimiento en el dispositivo, la app lo dice claramente y se detiene, o cambias a Whisper sin conexión; nunca recurre al reconocimiento en línea.\n\nAparte de esa grabación temporal, no se guarda ningún archivo de audio.\n\nTus notas se quedan en este dispositivo y se eliminan al desinstalar la app. Puedes hacer una copia cuando quieras con «Exportar todas las notas».\n',
        pt: '\nEste app não coleta, armazena nem transmite nenhum dado pessoal.\n\nA fala é transcrita inteiramente no seu celular, por um dos dois motores que você escolher:\n• Reconhecimento do sistema: o reconhecimento de voz integrado do sistema; o texto aparece enquanto você fala e nenhum áudio é gravado.\n• Whisper offline: um modelo de voz Whisper incluído no app (cerca de 57 MB, incluído na instalação, nunca baixado). A gravação fica como arquivo temporário na pasta privada do app e é apagada assim que é transcrita.\n\nO app não pede acesso à rede, não contém SDKs de análise ou publicidade e não usa serviços de terceiros; nenhum motor fica online. Se o sistema não oferecer reconhecimento no aparelho, o app avisa claramente e para, ou você muda para o Whisper offline — ele nunca recorre ao reconhecimento online.\n\nAlém dessa gravação temporária, nenhum arquivo de áudio é guardado.\n\nSuas notas ficam neste aparelho e são apagadas ao desinstalar o app. Você pode fazer backup a qualquer momento com “Exportar todas as notas”.\n',
        it: '\nQuesta app non raccoglie, conserva né trasmette alcun dato personale.\n\nLa voce viene trascritta interamente sul tuo telefono, con uno dei due motori che scegli:\n• Riconoscimento di sistema: il riconoscimento vocale integrato del sistema; il testo appare mentre parli e non viene scritto alcun audio.\n• Whisper offline: un modello vocale Whisper incluso nell’app (circa 57 MB, incluso all’installazione, mai scaricato). La registrazione resta come file temporaneo nella cartella privata dell’app e viene eliminata appena trascritta.\n\nL’app non chiede accesso alla rete, non contiene SDK di analisi o pubblicità e non usa servizi di terze parti; nessun motore va online. Se il sistema non offre il riconoscimento sul dispositivo, l’app lo dice chiaramente e si ferma, oppure passi a Whisper offline: non ripiega mai sul riconoscimento online.\n\nA parte questa registrazione temporanea, non viene conservato alcun file audio.\n\nLe note restano su questo dispositivo e vengono rimosse disinstallando l’app. Puoi farne un backup in qualsiasi momento con «Esporta tutte le note».\n',
      );
}
