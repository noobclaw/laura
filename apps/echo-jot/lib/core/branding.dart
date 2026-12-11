import 'package:flutter/material.dart';
import 'l10n.dart';

/// All per-app identity lives here.
abstract final class Branding {
  static const String appNameEn = 'EchoJot';
  static const String appNameZh = appNameEn;
  static const String appName = appNameEn;

  static const String version = '1.2.1';

  /// App Store ID, for the Settings "Rate this app" row.
  static const String appStoreId = '6806894265';

  /// Seed for the Material 3 color scheme.
  static const Color seedColor = Color(0xFF7C4DFF); // violet (258°)

  static String get aboutText => tr(
        zh: '离线语音笔记。转写在这台手机上完成：用系统内置的「设备端语音识别」（边说边出字），'
            '或应用自带的 Whisper 模型（停止后转写）。不上传录音。离线转写成功后会删除临时录音。'
            '无账号、无广告、无网络权限，你的声音不出这台手机。\n\n'
            '内含开源组件：whisper.cpp（MIT）、FFmpeg（LGPL v3）。',
        en: 'Offline voice notes. Transcription happens on this phone: either '
            'the system\'s built-in on-device speech recognizer (text as you '
            'speak) or the app\'s bundled Whisper model (after you stop). '
            'Recordings stay on this device. Temporary recordings are deleted after successful transcription. No account, no ads, '
            'no network permission: your voice never leaves this phone.\n\n'
            'Includes open-source components: whisper.cpp (MIT), FFmpeg (LGPL v3).',
        zht: '離線語音筆記。轉寫在這支手機上完成：用系統內建的「裝置端語音辨識」（邊說邊出字），或 App 內附的 Whisper 模型（停止後轉寫）。不上傳錄音。離線轉寫成功後會刪除暫存錄音。無帳號、無廣告、無網路權限，你的聲音不會離開這支手機。\n\n內含開源元件：whisper.cpp（MIT）、FFmpeg（LGPL v3）。',
        ja: 'オフラインの音声メモ。文字起こしはこの端末内で行います：システム内蔵のオンデバイス音声認識（話しながら文字に）か、アプリ内蔵の Whisper モデル（停止後に変換）。録音はアップロードされず、文字起こしに成功すると一時録音を削除します。アカウント・広告・通信なし。あなたの声は端末の外に出ません。\n\nオープンソース：whisper.cpp（MIT）、FFmpeg（LGPL v3）。',
        ko: '오프라인 음성 메모. 받아쓰기는 이 휴대폰 안에서 이루어집니다: 시스템 내장 온디바이스 음성 인식(말하는 동안 텍스트로) 또는 앱에 포함된 Whisper 모델(멈춘 뒤 변환). 녹음은 업로드되지 않으며 받아쓰기가 완료되면 임시 녹음을 삭제합니다. 계정·광고·네트워크 권한 없음 — 목소리는 이 휴대폰 밖으로 나가지 않습니다.\n\n오픈소스 구성 요소: whisper.cpp(MIT), FFmpeg(LGPL v3).',
        de: 'Offline-Sprachnotizen. Die Transkription läuft auf diesem Telefon: entweder mit der integrierten On-Device-Spracherkennung des Systems (Text beim Sprechen) oder mit dem mitgelieferten Whisper-Modell (nach dem Stoppen). Aufnahmen bleiben auf diesem Gerät. Temporäre Aufnahmen werden nach erfolgreicher Transkription gelöscht. Kein Konto, keine Werbung, keine Netzwerkberechtigung: Deine Stimme verlässt das Telefon nie.\n\nEnthält Open-Source-Komponenten: whisper.cpp (MIT), FFmpeg (LGPL v3).',
        fr: 'Notes vocales hors ligne. La transcription se fait sur ce téléphone : soit avec la reconnaissance vocale intégrée du système (le texte s’écrit pendant que vous parlez), soit avec le modèle Whisper fourni avec l’app (après l’arrêt). Les enregistrements restent sur cet appareil. Les fichiers temporaires sont supprimés après une transcription réussie. Sans compte, sans pub, sans accès réseau : votre voix ne quitte jamais ce téléphone.\n\nComposants open source : whisper.cpp (MIT), FFmpeg (LGPL v3).',
        es: 'Notas de voz sin conexión. La transcripción se hace en este teléfono: con el reconocimiento de voz integrado del sistema (texto mientras hablas) o con el modelo Whisper incluido en la app (al detenerte). Las grabaciones se quedan en el dispositivo. Las temporales se eliminan cuando la transcripción termina correctamente. Sin cuenta, sin anuncios, sin permiso de red: tu voz nunca sale del teléfono.\n\nIncluye componentes de código abierto: whisper.cpp (MIT), FFmpeg (LGPL v3).',
        pt: 'Notas de voz offline. A transcrição acontece neste celular: com o reconhecimento de voz integrado do sistema (texto enquanto você fala) ou com o modelo Whisper incluído no app (depois de parar). As gravações ficam neste dispositivo. Os arquivos temporários são apagados após uma transcrição bem-sucedida. Sem conta, sem anúncios, sem permissão de rede: sua voz nunca sai do celular.\n\nInclui componentes de código aberto: whisper.cpp (MIT), FFmpeg (LGPL v3).',
        it: 'Note vocali offline. La trascrizione avviene su questo telefono: con il riconoscimento vocale integrato del sistema (il testo appare mentre parli) o con il modello Whisper incluso nell’app (dopo che ti fermi). Le registrazioni restano sul dispositivo. I file temporanei vengono eliminati dopo una trascrizione riuscita. Nessun account, niente pubblicità, nessun permesso di rete: la tua voce non lascia mai il telefono.\n\nComponenti open source: whisper.cpp (MIT), FFmpeg (LGPL v3).',
      );

  static Uri get privacyPolicyUri => Uri.https(
        '256btc.com',
        '/privacy/echo-jot/',
        {'lang': switch (AppLanguage.effectiveCode) {
          'zh' => 'zh-Hans',
          'zht' => 'zh-Hant',
          'pt' => 'pt-BR',
          final code => code,
        }},
      );

  static String get privacyPolicy => tr(
        en: "EchoJot transcribes speech on your device. The system recognizer requires on-device speech recognition. If it is unavailable, you can switch to the bundled Whisper model. EchoJot does not download this model or send recordings to a transcription service.\n\nWhisper temporarily stores a recording in the app’s private storage. After successful transcription, EchoJot deletes the temporary recording. If processing is interrupted, an unfinished recording may remain on the device so you can recover or delete it. Notes are stored on your device until you delete them or uninstall the app.\n\nThere is no account, advertising, or analytics. EchoJot does not send recordings or notes to the developer. If you export or share a note, the copy goes to the location or service you choose. The App Store or Google Play handles purchases. The developer does not receive payment details.\n\nlineascription@gmail.com",
        zh: "EchoJot 在你的设备上转写语音。系统识别仅使用设备端语音识别。如果系统不支持，你可以改用 App 内附的 Whisper 模型。EchoJot 不下载该模型，也不会将录音发送给转写服务。\n\nWhisper 会将录音暂时存放在应用私有目录中。转写成功后，EchoJot 会删除临时录音。处理若被中断，未完成的录音可能保留在设备上，以便你恢复或删除。笔记保存在设备上，直到你删除笔记或卸载应用。\n\n应用无需账号，不含广告和分析工具。EchoJot 不会将录音或笔记发送给开发者。如果你导出或分享笔记，副本将保存到你选择的位置或发送给你选择的服务。购买由 App Store 或 Google Play 处理。开发者不会收到付款详情。\n\nlineascription@gmail.com",
        zht: "EchoJot 在你的裝置上轉寫語音。系統辨識僅使用裝置端語音辨識。如果系統不支援，你可以改用 App 內附的 Whisper 模型。EchoJot 不會下載這個模型，也不會將錄音傳送給轉寫服務。\n\nWhisper 會暫時把錄音存放在 App 私有空間。轉寫成功後，EchoJot 會刪除暫存錄音。處理若遭中斷，未完成的錄音可能留在裝置上，讓你復原或刪除。筆記保存在裝置上，直到你刪除筆記或移除 App。\n\nApp 無須帳號，沒有廣告或分析工具。EchoJot 不會將錄音或筆記傳送給開發者。匯出或分享筆記時，副本會儲存到你選擇的位置，或傳送給你選擇的服務。購買由 App Store 或 Google Play 處理。開發者不會收到付款資料。\n\nlineascription@gmail.com",
        ja: "EchoJot は端末上で文字起こしを行います。システム認識にはオンデバイス音声認識が必要です。利用できない場合は、同梱の Whisper モデルに切り替えられます。EchoJot がこのモデルをダウンロードしたり、録音を文字起こしサービスへ送信したりすることはありません。\n\nWhisper は録音をアプリの専用ストレージに一時保存し、文字起こしに成功すると削除します。処理が中断した場合、復元または削除できるよう、未処理の録音が端末に残ることがあります。メモは削除するかアプリをアンインストールするまで端末に保存されます。\n\nアカウント、広告、利用状況の分析はありません。録音やメモは開発者に送信されません。エクスポートや共有で作成したコピーは、選んだ場所またはサービスに送られます。購入は App Store または Google Play が処理し、開発者に支払い情報は渡りません。\n\nlineascription@gmail.com",
        ko: "EchoJot는 기기에서 음성을 받아씁니다. 시스템 음성 인식은 온디바이스 인식을 사용합니다. 사용할 수 없으면 앱에 포함된 Whisper 모델로 전환할 수 있습니다. EchoJot는 이 모델을 다운로드하거나 녹음을 외부 받아쓰기 서비스에 보내지 않습니다.\n\nWhisper는 녹음을 앱의 비공개 저장소에 임시로 보관하고 받아쓰기가 완료되면 삭제합니다. 처리가 중단되면 복구하거나 삭제할 수 있도록 미완료 녹음이 기기에 남을 수 있습니다. 메모는 직접 삭제하거나 앱을 제거할 때까지 기기에 보관됩니다.\n\n계정, 광고, 분석 도구가 없습니다. 녹음이나 메모를 개발자에게 보내지 않습니다. 메모를 내보내거나 공유하면 사본은 지정한 위치 또는 서비스로 전송됩니다. 구매는 App Store 또는 Google Play가 처리하며 개발자는 결제 정보를 받지 않습니다.\n\nlineascription@gmail.com",
        de: "EchoJot transkribiert Sprache auf deinem Gerät. Die Systemerkennung setzt Spracherkennung auf dem Gerät voraus. Ist sie nicht verfügbar, kannst du zum mitgelieferten Whisper-Modell wechseln. EchoJot lädt dieses Modell nicht herunter und sendet keine Aufnahmen an einen Transkriptionsdienst.\n\nWhisper speichert Aufnahmen vorübergehend im privaten App-Speicher und löscht sie nach erfolgreicher Transkription. Bei einer Unterbrechung kann eine Aufnahme auf dem Gerät bleiben, damit du sie wiederherstellen oder löschen kannst. Notizen bleiben auf dem Gerät, bis du sie löschst oder die App deinstallierst.\n\nEs gibt kein Konto, keine Werbung und keine Analyse. Aufnahmen und Notizen werden nicht an den Entwickler übermittelt. Beim Exportieren oder Teilen gelangt die Kopie an den von dir gewählten Ort oder Dienst. Einkäufe werden über den App Store oder Google Play abgewickelt. Der Entwickler erhält keine Zahlungsdaten.\n\nlineascription@gmail.com",
        fr: "EchoJot transcrit la voix sur votre appareil. La reconnaissance système nécessite la reconnaissance vocale sur l’appareil. Si elle est indisponible, vous pouvez utiliser le modèle Whisper inclus. EchoJot ne télécharge pas ce modèle et n’envoie aucun enregistrement à un service de transcription.\n\nWhisper conserve temporairement l’enregistrement dans le stockage privé de l’application, puis le supprime après une transcription réussie. Si le traitement est interrompu, un enregistrement peut rester sur l’appareil afin que vous puissiez le récupérer ou le supprimer. Les notes restent sur l’appareil jusqu’à leur suppression ou à la désinstallation de l’application.\n\nAucun compte, aucune publicité et aucun outil d’analyse. Les enregistrements et les notes ne sont pas transmis au développeur. L’exportation ou le partage envoie une copie à l’emplacement ou au service choisi. Les achats sont gérés par l’App Store ou Google Play. Le développeur ne reçoit pas vos données de paiement.\n\nlineascription@gmail.com",
        es: "EchoJot transcribe la voz en tu dispositivo. El reconocimiento del sistema requiere que la voz se procese en el propio dispositivo. Si no está disponible, puedes usar el modelo Whisper incluido. EchoJot no descarga este modelo ni envía grabaciones a un servicio de transcripción.\n\nWhisper guarda temporalmente la grabación en el espacio privado de la app y la elimina cuando la transcripción termina correctamente. Si el proceso se interrumpe, una grabación puede quedar en el dispositivo para que la recuperes o elimines. Las notas permanecen en el dispositivo hasta que las borres o desinstales la app.\n\nNo hay cuentas, anuncios ni herramientas de análisis. Las grabaciones y notas no se envían al desarrollador. Al exportar o compartir, la copia se envía a la ubicación o al servicio que elijas. El App Store o Google Play procesa las compras. El desarrollador no recibe tus datos de pago.\n\nlineascription@gmail.com",
        pt: "O EchoJot transcreve a fala no seu dispositivo. O reconhecimento do sistema precisa processar a fala no próprio aparelho. Se estiver indisponível, você pode usar o modelo Whisper incluído. O EchoJot não baixa esse modelo nem envia gravações a um serviço de transcrição.\n\nO Whisper guarda a gravação temporariamente no armazenamento privado do app e a exclui após uma transcrição bem-sucedida. Se o processamento for interrompido, uma gravação pode permanecer no aparelho para você recuperar ou excluir. As notas ficam no dispositivo até você excluí-las ou desinstalar o app.\n\nNão há conta, anúncios ou ferramentas de análise. As gravações e notas não são enviadas ao desenvolvedor. Ao exportar ou compartilhar, a cópia é enviada para o local ou serviço que você escolher. As compras são processadas pela App Store ou pelo Google Play. O desenvolvedor não recebe seus dados de pagamento.\n\nlineascription@gmail.com",
        it: "EchoJot trascrive la voce sul dispositivo. Il riconoscimento di sistema richiede l’elaborazione vocale sul dispositivo. Se non è disponibile, puoi usare il modello Whisper incluso. EchoJot non scarica questo modello e non invia registrazioni a un servizio di trascrizione.\n\nWhisper conserva temporaneamente la registrazione nello spazio privato dell’app e la rimuove dopo una trascrizione riuscita. Se l’elaborazione si interrompe, una registrazione può rimanere sul dispositivo per consentirti di recuperarla o eliminarla. Le note rimangono sul dispositivo finché non le elimini o disinstalli l’app.\n\nNon sono presenti account, pubblicità o strumenti di analisi. Registrazioni e note non vengono inviate allo sviluppatore. Se esporti o condividi una nota, la copia va nella posizione o al servizio scelto. Gli acquisti sono gestiti dall’App Store o da Google Play. Lo sviluppatore non riceve i dati di pagamento.\n\nlineascription@gmail.com",
      );
}
