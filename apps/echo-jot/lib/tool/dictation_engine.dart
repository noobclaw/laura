import 'package:flutter/material.dart';

import '../core/json_file_store.dart';
import '../core/l10n.dart';
import 'whisper_engine.dart';

/// Which engine turns speech into text.
///
/// [system] is the original path: the OS's on-device recognizer, live text
/// while speaking, no audio ever written. [whisper] (added 2026-09-05) runs a
/// bundled whisper.cpp model after the recording stops — it depends on
/// nothing in the system (no Siri/dictation switches, no language packs), so
/// it is the answer to "系统语音识别中断了" and "只支持英文" on iPhones.
enum DictationEngine { system, whisper }

/// Persisted engine choice. Default stays [DictationEngine.system]: it is
/// faster and live where it works, and the capability banner offers the
/// switch to Whisper exactly where the system engine is missing.
class DictationEnginePref {
  DictationEnginePref._();

  static final ValueNotifier<DictationEngine> current =
      ValueNotifier<DictationEngine>(DictationEngine.system);
  static final JsonFileStore _file = JsonFileStore('dictation_engine.json');
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final raw = await _file.read();
      final name = raw?['engine'];
      if (name is String) {
        for (final e in DictationEngine.values) {
          if (e.name == name) current.value = e;
        }
      }
    } catch (e) {
      debugPrint('dictation engine load skipped: $e');
    }
  }

  static Future<void> set(DictationEngine engine) async {
    current.value = engine;
    _file.write({'engine': engine.name});
  }

  static String label(DictationEngine e) => switch (e) {
        DictationEngine.system => tr(zh: '系统识别', en: 'System recognizer', zht: '系統辨識', ja: 'システム認識', ko: '시스템 인식', de: 'Systemerkennung', fr: 'Reconnaissance système', es: 'Reconocimiento del sistema', pt: 'Reconhecimento do sistema', it: 'Riconoscimento di sistema'),
        DictationEngine.whisper => tr(zh: 'Whisper 离线', en: 'Whisper offline', zht: 'Whisper 離線', ja: 'Whisper オフライン', ko: 'Whisper 오프라인', de: 'Whisper offline', fr: 'Whisper hors ligne', es: 'Whisper sin conexión', pt: 'Whisper offline', it: 'Whisper offline'),
      };

  /// One-line explanation for the picker and the settings row.
  static String description(DictationEngine e) => switch (e) {
        DictationEngine.system => tr(
            zh: '边说边出字，不写任何音频；需要系统装有该语言的离线识别。',
            en: 'Live text while you speak, no audio written; needs the '
                'system\'s offline recognition for that language.',
            zht: '邊說邊出字，不寫入任何音訊；需要系統有該語言的離線辨識。',
            ja: '話しながら文字に。音声は書き込みません。その言語のオフライン認識がシステムに必要です。',
            ko: '말하는 동안 텍스트로, 음성은 저장하지 않음. 해당 언어의 오프라인 인식이 시스템에 필요합니다.',
            de: 'Text beim Sprechen, kein Audio; braucht die Offline-Erkennung des Systems für diese Sprache.',
            fr: 'Texte en direct pendant que vous parlez, aucun audio écrit ; nécessite la reconnaissance hors ligne du système pour cette langue.',
            es: 'Texto en vivo mientras hablas, sin audio; necesita el reconocimiento sin conexión del sistema para ese idioma.',
            pt: 'Texto ao vivo enquanto você fala, sem áudio gravado; precisa do reconhecimento offline do sistema para esse idioma.',
            it: 'Testo dal vivo mentre parli, nessun audio scritto; richiede il riconoscimento offline di sistema per quella lingua.',
          ),
        DictationEngine.whisper => tr(
            zh: '停止后用内置 ${WhisperEngine.modelDisplayName} 模型转写'
                '（随应用打包，约 ${WhisperEngine.modelSizeMb} MB），'
                '近百种语言，不依赖系统语音设置；录音暂存本机、转完即删。',
            en: 'Transcribes after you stop with the bundled '
                '${WhisperEngine.modelDisplayName} model (ships in the app, '
                '~${WhisperEngine.modelSizeMb} MB), ~100 languages, independent '
                'of system speech settings; the recording stays on the phone '
                'and is deleted once transcribed.',
            zht: '停止後用內建 ${WhisperEngine.modelDisplayName} 模型轉寫（隨 App 安裝，約 ${WhisperEngine.modelSizeMb} MB），近百種語言，不依賴系統語音設定；錄音暫存在本機、轉完即刪。',
            ja: '停止後に内蔵の ${WhisperEngine.modelDisplayName} モデルで文字起こし（アプリに同梱、約 ${WhisperEngine.modelSizeMb} MB）。約 100 言語に対応し、システムの音声設定は不要。録音は端末内に一時保存し、変換後に削除します。',
            ko: '멈춘 뒤 내장 ${WhisperEngine.modelDisplayName} 모델로 변환(앱에 포함, 약 ${WhisperEngine.modelSizeMb}MB). 약 100개 언어, 시스템 음성 설정과 무관. 녹음은 휴대폰에 잠시 보관했다가 변환 후 삭제합니다.',
            de: 'Transkribiert nach dem Stoppen mit dem mitgelieferten ${WhisperEngine.modelDisplayName}-Modell (in der App, ca. ${WhisperEngine.modelSizeMb} MB), ~100 Sprachen, unabhängig von Systemeinstellungen; die Aufnahme bleibt auf dem Telefon und wird nach der Transkription gelöscht.',
            fr: 'Transcrit après l’arrêt avec le modèle ${WhisperEngine.modelDisplayName} fourni (dans l’app, ~${WhisperEngine.modelSizeMb} Mo), ~100 langues, indépendant des réglages vocaux du système ; l’enregistrement reste sur le téléphone et est supprimé une fois transcrit.',
            es: 'Transcribe al detenerte con el modelo ${WhisperEngine.modelDisplayName} incluido (en la app, ~${WhisperEngine.modelSizeMb} MB), unos 100 idiomas, sin depender de los ajustes de voz del sistema; la grabación se queda en el teléfono y se borra al transcribirse.',
            pt: 'Transcreve depois que você para, com o modelo ${WhisperEngine.modelDisplayName} incluído (no app, ~${WhisperEngine.modelSizeMb} MB), ~100 idiomas, sem depender dos ajustes de voz do sistema; a gravação fica no celular e é apagada após a transcrição.',
            it: 'Trascrive dopo che ti fermi con il modello ${WhisperEngine.modelDisplayName} incluso (nell’app, ~${WhisperEngine.modelSizeMb} MB), ~100 lingue, indipendente dalle impostazioni vocali di sistema; la registrazione resta sul telefono e viene eliminata dopo la trascrizione.',
          ),
      };

  static IconData icon(DictationEngine e) => switch (e) {
        DictationEngine.system => Icons.phonelink_ring_outlined,
        DictationEngine.whisper => Icons.memory_outlined,
      };

  /// Bottom sheet picker. Applies immediately; the next dictation uses it.
  static Future<void> pick(BuildContext context) {
    final selected = current.value;
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(tr(zh: '转写引擎', en: 'Transcription engine', zht: '轉寫引擎', ja: '文字起こしエンジン', ko: '변환 엔진', de: 'Transkriptions-Engine', fr: 'Moteur de transcription', es: 'Motor de transcripción', pt: 'Motor de transcrição', it: 'Motore di trascrizione'),
                  style: Theme.of(ctx).textTheme.titleMedium),
            ),
            for (final e in DictationEngine.values)
              ListTile(
                leading: Icon(selected == e
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off),
                title: Text(label(e)),
                subtitle: Text(description(e)),
                isThreeLine: true,
                onTap: () {
                  set(e);
                  Navigator.of(ctx).pop();
                },
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Text(
                tr(
                  zh: '两种引擎都只在这台手机上运行，都不联网。',
                  en: 'Both engines run only on this phone; neither goes online.',
                  zht: '兩種引擎都只在這支手機上運行，都不連網。',
                  ja: 'どちらのエンジンもこの端末内だけで動き、通信しません。',
                  ko: '두 엔진 모두 이 휴대폰에서만 실행되며 온라인에 연결하지 않습니다.',
                  de: 'Beide Engines laufen nur auf diesem Telefon; keine geht online.',
                  fr: 'Les deux moteurs tournent uniquement sur ce téléphone ; aucun ne se connecte.',
                  es: 'Ambos motores funcionan solo en este teléfono; ninguno se conecta.',
                  pt: 'Os dois motores rodam só neste celular; nenhum fica online.',
                  it: 'Entrambi i motori funzionano solo su questo telefono; nessuno va online.',
                ),
                style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
