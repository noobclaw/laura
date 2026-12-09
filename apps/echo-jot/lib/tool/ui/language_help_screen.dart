import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../dictation.dart';
import '../dictation_controller.dart';
import '../dictation_engine.dart';
import '../dictation_language.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';

Future<void> openLanguageHelp(BuildContext context, DictationController controller) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => LanguageHelpScreen(controller: controller)));

/// The system engine has no offline recognition for the chosen language.
/// EchoJot never falls back to online recognition: it says how to add the
/// language, lets the user check again, or switch to the bundled Whisper.
class LanguageHelpScreen extends StatelessWidget {
  const LanguageHelpScreen({super.key, required this.controller});
  final DictationController controller;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final lang = DictationLanguage.label(controller.language);
    final ios = DictationService.needsSpeechPermission;
    final steps = ios
        ? [
            tr(zh: '打开「设置 → 通用 → 键盘」。', en: 'Open Settings → General → Keyboard.', zht: '打開「設定 → 一般 → 鍵盤」。', ja: '「設定 → 一般 → キーボード」を開きます。', ko: '‘설정 → 일반 → 키보드’를 엽니다.', de: 'Öffne Einstellungen → Allgemein → Tastatur.', fr: 'Ouvrez Réglages → Général → Clavier.', es: 'Abre Ajustes → General → Teclado.', pt: 'Abra Ajustes → Geral → Teclado.', it: 'Apri Impostazioni → Generali → Tastiera.'),
            tr(zh: '打开「启用听写」，并在「听写语言」里选上$lang。', en: 'Turn on Enable Dictation and select $lang under Dictation Languages.', zht: '打開「啟用聽寫」，並在「聽寫語言」中選擇$lang。', ja: '「音声入力」をオンにし、「音声入力の言語」で$langを選びます。', ko: '‘받아쓰기 활성화’를 켜고 ‘받아쓰기 언어’에서 $lang을(를) 선택합니다.', de: 'Schalte die Diktierfunktion ein und wähle $lang unter Diktiersprachen.', fr: 'Activez la dictée et choisissez $lang dans Langues de dictée.', es: 'Activa Dictado y elige $lang en Idiomas de dictado.', pt: 'Ative o Ditado e escolha $lang em Idiomas do Ditado.', it: 'Attiva la dettatura e scegli $lang in Lingue dettatura.'),
            tr(zh: '等 iOS 准备好离线语言，回到这里点「再检查一次」。', en: 'Let iOS finish preparing the offline language, then come back and check again.', zht: '等 iOS 準備好離線語言後，回到這裡點「再檢查一次」。', ja: 'iOS がオフライン言語の準備を終えたら、ここに戻って再確認します。', ko: 'iOS가 오프라인 언어 준비를 마치면 여기로 돌아와 다시 확인하세요.', de: 'Lass iOS die Offline-Sprache vorbereiten, komm dann zurück und prüfe erneut.', fr: 'Laissez iOS préparer la langue hors ligne, puis revenez vérifier.', es: 'Deja que iOS prepare el idioma sin conexión y vuelve a comprobarlo aquí.', pt: 'Deixe o iOS preparar o idioma offline e volte aqui para verificar.', it: 'Lascia che iOS prepari la lingua offline, poi torna qui e ricontrolla.'),
          ]
        : [
            tr(zh: '打开「系统设置 → 系统 → 语言与输入法」。', en: 'Open Settings → System → Languages & input.', zht: '打開「系統設定 → 系統 → 語言與輸入法」。', ja: '「設定 → システム → 言語と入力」を開きます。', ko: '‘설정 → 시스템 → 언어 및 입력’을 엽니다.', de: 'Öffne Einstellungen → System → Sprachen & Eingabe.', fr: 'Ouvrez Paramètres → Système → Langues et saisie.', es: 'Abre Ajustes → Sistema → Idiomas e introducción de texto.', pt: 'Abra Configurações → Sistema → Idiomas e entrada.', it: 'Apri Impostazioni → Sistema → Lingue e immissione.'),
            tr(zh: '在「设备端语音识别」里下载$lang。', en: 'Download $lang under On-device speech recognition.', zht: '在「裝置端語音辨識」中下載$lang。', ja: '「オンデバイス音声認識」で$langをダウンロードします。', ko: '‘온디바이스 음성 인식’에서 $lang을(를) 내려받습니다.', de: 'Lade $lang unter On-Device-Spracherkennung herunter.', fr: 'Téléchargez $lang dans Reconnaissance vocale sur l’appareil.', es: 'Descarga $lang en Reconocimiento de voz en el dispositivo.', pt: 'Baixe $lang em Reconhecimento de fala no dispositivo.', it: 'Scarica $lang in Riconoscimento vocale sul dispositivo.'),
            tr(zh: '下载完成后回到这里点「再检查一次」。', en: 'When it has downloaded, come back and check again.', zht: '下載完成後回到這裡點「再檢查一次」。', ja: 'ダウンロードが終わったら、ここに戻って再確認します。', ko: '다운로드가 끝나면 여기로 돌아와 다시 확인하세요.', de: 'Wenn es geladen ist, komm zurück und prüfe erneut.', fr: 'Une fois téléchargé, revenez vérifier.', es: 'Cuando termine la descarga, vuelve y compruébalo.', pt: 'Quando terminar de baixar, volte e verifique de novo.', it: 'A download completato, torna qui e ricontrolla.'),
          ];
    Future<void> check() async {
      await controller.probe();
      if (!context.mounted) return;
      if (controller.capabilities?.ready == true) {
        dsToast(context, tr(zh: '$lang 已就绪', en: '$lang is ready', zht: '$lang 已準備好', ja: '$langが使えるようになりました', ko: '$lang 준비 완료', de: '$lang ist bereit', fr: '$lang est prêt', es: '$lang está listo', pt: '$lang está pronto', it: '$lang è pronto'));
        Navigator.of(context).pop();
      } else {
        dsToast(context, tr(zh: '$lang 还没就绪', en: '$lang is still not ready', zht: '$lang 還沒準備好', ja: '$langはまだ準備できていません', ko: '$lang이(가) 아직 준비되지 않았어요', de: '$lang ist noch nicht bereit', fr: '$lang n’est toujours pas prêt', es: '$lang todavía no está listo', pt: '$lang ainda não está pronto', it: '$lang non è ancora pronto'), long: true);
      }
    }

    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '语言还没就绪', en: 'Language not ready', zht: '語言還沒準備好', ja: '言語の準備ができていません', ko: '언어가 준비되지 않음', de: 'Sprache nicht bereit', fr: 'Langue pas prête', es: 'Idioma no disponible', pt: 'Idioma não pronto', it: 'Lingua non pronta')),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              children: [
                Text(tr(zh: '系统设备端 · $lang', en: 'System on-device · $lang', zht: '系統裝置端 · $lang', ja: 'システム（端末内） · $lang', ko: '시스템 온디바이스 · $lang', de: 'System auf dem Gerät · $lang', fr: 'Système sur l’appareil · $lang', es: 'Sistema en el dispositivo · $lang', pt: 'Sistema no aparelho · $lang', it: 'Sistema sul dispositivo · $lang'), style: sys(14, FontWeight.w400, color: c.muted)),
                const SizedBox(height: 14),
                Text(tr(zh: '这台手机上还不能离线识别$lang。', en: '$lang isn’t available offline on this device.', zht: '這支手機還無法離線辨識$lang。', ja: 'この端末では$langをオフラインで認識できません。', ko: '이 기기에서는 $lang을(를) 오프라인으로 인식할 수 없습니다.', de: '$lang ist auf diesem Gerät offline nicht verfügbar.', fr: '$lang n’est pas disponible hors ligne sur cet appareil.', es: '$lang no está disponible sin conexión en este dispositivo.', pt: '$lang não está disponível offline neste aparelho.', it: '$lang non è disponibile offline su questo dispositivo.'),
                    style: display(40, FontWeight.w500, height: 46, color: c.ink)),
                const SizedBox(height: 24),
                Container(height: 1, color: c.line),
                const SizedBox(height: 22),
                Text(tr(zh: '添加系统语言', en: 'Add the system language', zht: '加入系統語言', ja: 'システムに言語を追加', ko: '시스템 언어 추가', de: 'Systemsprache hinzufügen', fr: 'Ajouter la langue au système', es: 'Añadir el idioma al sistema', pt: 'Adicionar o idioma ao sistema', it: 'Aggiungi la lingua al sistema'), style: display(24, FontWeight.w400, color: c.ink)),
                const SizedBox(height: 10),
                for (var i = 0; i < steps.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 22, child: Text('${i + 1}', style: display(18, FontWeight.w400, color: c.muted))),
                      Expanded(child: Text(steps[i], style: sys(15, FontWeight.w400, height: 21, color: c.ink))),
                    ]),
                  ),
                const SizedBox(height: 24),
                DsNote(
                  text: tr(zh: 'EchoJot 不会改用联网识别。已有的笔记都在。', en: 'EchoJot will not switch to online recognition. Your existing notes are safe.', zht: 'EchoJot 不會改用連網辨識。已有的筆記都還在。', ja: 'EchoJot はオンライン認識に切り替えません。これまでのメモはそのまま残ります。', ko: 'EchoJot은 온라인 인식으로 바꾸지 않습니다. 기존 메모는 그대로 있어요.', de: 'EchoJot wechselt nicht zur Online-Erkennung. Deine Notizen sind sicher.', fr: 'EchoJot ne passera pas à la reconnaissance en ligne. Vos notes sont intactes.', es: 'EchoJot no pasará al reconocimiento en línea. Tus notas siguen a salvo.', pt: 'O EchoJot não muda para reconhecimento online. Suas notas estão seguras.', it: 'EchoJot non passerà al riconoscimento online. Le tue note sono al sicuro.'),
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: DsLink(
                    label: tr(zh: '打开系统设置', en: 'Open speech settings', zht: '打開系統設定', ja: '音声の設定を開く', ko: '음성 설정 열기', de: 'Spracheinstellungen öffnen', fr: 'Ouvrir les réglages vocaux', es: 'Abrir ajustes de voz', pt: 'Abrir ajustes de fala', it: 'Apri impostazioni vocali'),
                    trailingIcon: Icons.chevron_right,
                    onPressed: controller.openSystemSettings,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
            child: Column(children: [
              DsButton(secondary: true, label: tr(zh: '再检查一次', en: 'Check again', zht: '再檢查一次', ja: 'もう一度確認', ko: '다시 확인', de: 'Erneut prüfen', fr: 'Vérifier à nouveau', es: 'Comprobar de nuevo', pt: 'Verificar de novo', it: 'Ricontrolla'), icon: Icons.refresh, onPressed: check),
              const SizedBox(height: 10),
              DsButton(
                label: tr(zh: '改用 Whisper 离线', en: 'Use Whisper offline instead', zht: '改用 Whisper 離線', ja: 'Whisper オフラインを使う', ko: 'Whisper 오프라인 사용', de: 'Whisper offline nutzen', fr: 'Utiliser Whisper hors ligne', es: 'Usar Whisper sin conexión', pt: 'Usar o Whisper offline', it: 'Usa Whisper offline'),
                onPressed: () async {
                  await DictationEnginePref.set(DictationEngine.whisper);
                  if (!context.mounted) return;
                  dsToast(context, tr(zh: '已切换到 Whisper 离线：停止说话后开始转写。', en: 'Switched to Whisper offline: transcription starts when you stop.', zht: '已切換到 Whisper 離線：停止說話後開始轉寫。', ja: 'Whisper オフラインに切り替えました。停止すると文字起こしが始まります。', ko: 'Whisper 오프라인으로 바꿨습니다. 멈추면 변환이 시작됩니다.', de: 'Zu Whisper offline gewechselt: Die Transkription beginnt, wenn du stoppst.', fr: 'Passé à Whisper hors ligne : la transcription commence à l’arrêt.', es: 'Cambiado a Whisper sin conexión: la transcripción empieza al detenerte.', pt: 'Mudou para o Whisper offline: a transcrição começa quando você para.', it: 'Passato a Whisper offline: la trascrizione inizia quando ti fermi.'));
                  Navigator.of(context).pop();
                },
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
