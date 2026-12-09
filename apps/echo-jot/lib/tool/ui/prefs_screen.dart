import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../dictation.dart';
import '../dictation_controller.dart';
import '../dictation_engine.dart';
import '../dictation_language.dart';
import '../whisper_engine.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'language_help_screen.dart';

Future<void> openPrefs(BuildContext context, DictationController controller) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PrefsScreen(controller: controller)));

/// Dictation engine and dictation language, chosen together and applied with
/// one button. The dictation language is independent of the app language.
class PrefsScreen extends StatefulWidget {
  const PrefsScreen({super.key, required this.controller});
  final DictationController controller;

  @override
  State<PrefsScreen> createState() => _PrefsScreenState();
}

class _PrefsScreenState extends State<PrefsScreen> {
  late DictationEngine _engine = DictationEnginePref.current.value;
  late String? _tag = DictationLanguage.override.value;

  DictationController get ctl => widget.controller;

  String get _effective => _tag ?? DictationLanguage.effectiveTag;

  /// What we honestly know about a language on the system engine: the probe
  /// covers the language it was run for, Android also lists installed packs.
  bool? _systemReady(String tag) {
    final caps = ctl.capabilities;
    if (caps == null) return null;
    final installed = caps.installedLanguages.map((e) => e.toLowerCase()).toList();
    if (installed.isNotEmpty) {
      final t = tag.toLowerCase();
      return installed.any((i) => i == t || i.startsWith(t.split('-').first));
    }
    if (tag.toLowerCase() == ctl.language.toLowerCase()) return caps.ready;
    return null;
  }

  String _langStatus(String tag) {
    if (_engine == DictationEngine.whisper) return tr(zh: '内置模型支持', en: 'Included in the bundled model', zht: '內建模型支援', ja: '内蔵モデルで対応', ko: '내장 모델에 포함', de: 'Im mitgelieferten Modell enthalten', fr: 'Inclus dans le modèle fourni', es: 'Incluido en el modelo integrado', pt: 'Incluído no modelo do app', it: 'Incluso nel modello integrato');
    return switch (_systemReady(tag)) {
      true => tr(zh: '本机可用', en: 'Available on this device', zht: '本機可用', ja: 'この端末で使えます', ko: '이 기기에서 사용 가능', de: 'Auf diesem Gerät verfügbar', fr: 'Disponible sur cet appareil', es: 'Disponible en este dispositivo', pt: 'Disponível neste aparelho', it: 'Disponibile su questo dispositivo'),
      false => tr(zh: '系统还没装这个语言', en: 'System pack not installed', zht: '系統還沒裝這個語言', ja: 'システムに言語パックがありません', ko: '시스템 언어 팩 없음', de: 'Systempaket nicht installiert', fr: 'Pack système non installé', es: 'Paquete del sistema no instalado', pt: 'Pacote do sistema não instalado', it: 'Pacchetto di sistema non installato'),
      null => tr(zh: '选用后检测', en: 'Checked when you choose it', zht: '選用後檢查', ja: '選んだときに確認します', ko: '선택하면 확인합니다', de: 'Wird bei Auswahl geprüft', fr: 'Vérifié quand vous le choisissez', es: 'Se comprueba al elegirlo', pt: 'Verificado quando você escolher', it: 'Verificato quando lo scegli'),
    };
  }

  Future<void> _apply() async {
    await DictationEnginePref.set(_engine);
    await DictationLanguage.set(_tag);
    ctl.setLanguage(DictationLanguage.effectiveTag);
    await ctl.probe();
    if (!mounted) return;
    final notReady = _engine == DictationEngine.system && ctl.capabilities?.ready != true;
    if (notReady) {
      await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => LanguageHelpScreen(controller: ctl)));
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget engineCard(DictationEngine e, String title, String lead, String body) {
      final sel = _engine == e;
      final ready = _systemReady(_effective);
      final badge = !sel
          ? null
          : e == DictationEngine.whisper
              ? tr(zh: '已选 · 内置模型，无需下载', en: 'Selected · bundled, no download', zht: '已選 · 內建模型，無需下載', ja: '選択中 · 内蔵、ダウンロード不要', ko: '선택됨 · 내장, 다운로드 없음', de: 'Ausgewählt · enthalten, kein Download', fr: 'Sélectionné · inclus, sans téléchargement', es: 'Seleccionado · incluido, sin descarga', pt: 'Selecionado · incluído, sem download', it: 'Selezionato · incluso, nessun download')
              : ready == false
                  ? tr(zh: '已选 · ${DictationLanguage.label(_effective)} 未就绪', en: 'Selected · ${DictationLanguage.label(_effective)} not ready', zht: '已選 · ${DictationLanguage.label(_effective)} 未就緒', ja: '選択中 · ${DictationLanguage.label(_effective)}は未対応', ko: '선택됨 · ${DictationLanguage.label(_effective)} 준비 안 됨', de: 'Ausgewählt · ${DictationLanguage.label(_effective)} nicht bereit', fr: 'Sélectionné · ${DictationLanguage.label(_effective)} pas prêt', es: 'Seleccionado · ${DictationLanguage.label(_effective)} no disponible', pt: 'Selecionado · ${DictationLanguage.label(_effective)} não pronto', it: 'Selezionato · ${DictationLanguage.label(_effective)} non pronto')
                  : ready == true
                      ? tr(zh: '已选 · ${DictationLanguage.label(_effective)} 可用', en: 'Selected · ${DictationLanguage.label(_effective)} available', zht: '已選 · ${DictationLanguage.label(_effective)} 可用', ja: '選択中 · ${DictationLanguage.label(_effective)}に対応', ko: '선택됨 · ${DictationLanguage.label(_effective)} 사용 가능', de: 'Ausgewählt · ${DictationLanguage.label(_effective)} verfügbar', fr: 'Sélectionné · ${DictationLanguage.label(_effective)} disponible', es: 'Seleccionado · ${DictationLanguage.label(_effective)} disponible', pt: 'Selecionado · ${DictationLanguage.label(_effective)} disponível', it: 'Selezionato · ${DictationLanguage.label(_effective)} disponibile')
                      : tr(zh: '已选', en: 'Selected', zht: '已選', ja: '選択中', ko: '선택됨', de: 'Ausgewählt', fr: 'Sélectionné', es: 'Seleccionado', pt: 'Selecionado', it: 'Selezionato');
      return Semantics(
        selected: sel,
        button: true,
        child: GestureDetector(
          onTap: () => setState(() => _engine = e),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.only(bottom: 16),
            padding: EdgeInsets.all(sel ? 21 : 22),
            decoration: BoxDecoration(
              color: c.paper,
              borderRadius: BorderRadius.circular(DsRadius.card),
              border: Border.all(color: sel ? c.accent : c.line, width: sel ? 2 : 1),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(title, style: display(26, FontWeight.w500, color: c.ink))),
                if (sel) Icon(Icons.check, color: c.accent, size: 28),
              ]),
              const SizedBox(height: 12),
              Text(lead, style: sys(17, FontWeight.w400, color: c.ink)),
              const SizedBox(height: 10),
              Text(body, style: sys(14, FontWeight.w400, height: 20, color: c.muted)),
              if (badge != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
                  child: Text(badge, style: sys(13, FontWeight.w600, color: c.accent)),
                ),
              ],
            ]),
          ),
        ),
      );
    }

    Widget langRow(String? tag, String title) {
      final sel = _tag == tag;
      return DsRow(
        title: title,
        subtitle: tag == null
            ? tr(zh: '跟随 App 语言，否则跟随系统（现在是 ${DictationLanguage.label(DictationLanguage.effectiveTag)}）',
                en: 'Follows the app language, else the system (now ${DictationLanguage.label(DictationLanguage.effectiveTag)})',
                zht: '跟隨 App 語言，否則跟隨系統（目前是 ${DictationLanguage.label(DictationLanguage.effectiveTag)}）',
                ja: 'アプリの言語、なければシステムに合わせます（現在：${DictationLanguage.label(DictationLanguage.effectiveTag)}）',
                ko: '앱 언어를 따르고, 없으면 시스템을 따릅니다(현재: ${DictationLanguage.label(DictationLanguage.effectiveTag)})',
                de: 'Folgt der App-Sprache, sonst dem System (jetzt ${DictationLanguage.label(DictationLanguage.effectiveTag)})',
                fr: 'Suit la langue de l’app, sinon le système (actuellement ${DictationLanguage.label(DictationLanguage.effectiveTag)})',
                es: 'Sigue el idioma de la app o, si no, el del sistema (ahora ${DictationLanguage.label(DictationLanguage.effectiveTag)})',
                pt: 'Segue o idioma do app, senão o do sistema (agora ${DictationLanguage.label(DictationLanguage.effectiveTag)})',
                it: 'Segue la lingua dell’app, altrimenti il sistema (ora ${DictationLanguage.label(DictationLanguage.effectiveTag)})')
            : _langStatus(tag),
        trailing: sel ? Icon(Icons.check, color: c.ink) : null,
        onTap: () => setState(() => _tag = tag),
      );
    }

    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '听写偏好', en: 'Dictation preferences', zht: '聽寫偏好', ja: '音声入力の設定', ko: '받아쓰기 환경설정', de: 'Diktat-Einstellungen', fr: 'Préférences de dictée', es: 'Preferencias de dictado', pt: 'Preferências de ditado', it: 'Preferenze di dettatura')),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              children: [
                Text(tr(zh: '听写引擎', en: 'Dictation engine', zht: '聽寫引擎', ja: '音声入力エンジン', ko: '받아쓰기 엔진', de: 'Diktier-Engine', fr: 'Moteur de dictée', es: 'Motor de dictado', pt: 'Motor de ditado', it: 'Motore di dettatura'), style: display(36, FontWeight.w500, color: c.ink)),
                const SizedBox(height: 22),
                engineCard(
                  DictationEngine.system,
                  tr(zh: '系统设备端', en: 'System on-device', zht: '系統裝置端', ja: 'システム（端末内）', ko: '시스템 온디바이스', de: 'System auf dem Gerät', fr: 'Système sur l’appareil', es: 'Sistema en el dispositivo', pt: 'Sistema no aparelho', it: 'Sistema sul dispositivo'),
                  tr(zh: '边说边出字。', en: 'Text appears while you speak.', zht: '邊說邊出字。', ja: '話しながら文字になります。', ko: '말하는 동안 텍스트가 나타납니다.', de: 'Text erscheint beim Sprechen.', fr: 'Le texte s’écrit pendant que vous parlez.', es: 'El texto aparece mientras hablas.', pt: 'O texto aparece enquanto você fala.', it: 'Il testo appare mentre parli.'),
                  DictationService.needsSpeechPermission
                      ? tr(zh: '实时听写，需要 iOS 已有该语言的离线听写。声音不出这台手机。', en: 'Fast live dictation. Requires the language’s offline dictation in iOS. Audio stays on this device.', zht: '即時聽寫，需要 iOS 已有該語言的離線聽寫。聲音不會離開這支手機。', ja: '高速なリアルタイム入力。iOS にその言語のオフライン音声入力が必要です。音声は端末の外に出ません。', ko: '빠른 실시간 받아쓰기. iOS에 해당 언어의 오프라인 받아쓰기가 필요합니다. 음성은 기기 밖으로 나가지 않습니다.', de: 'Schnelles Live-Diktat. Braucht das Offline-Diktat von iOS für die Sprache. Das Audio bleibt auf dem Gerät.', fr: 'Dictée en direct rapide. Nécessite la dictée hors ligne d’iOS pour la langue. L’audio reste sur l’appareil.', es: 'Dictado en vivo y rápido. Requiere el dictado sin conexión de iOS para el idioma. El audio se queda en el dispositivo.', pt: 'Ditado ao vivo e rápido. Requer o ditado offline do iOS para o idioma. O áudio fica no aparelho.', it: 'Dettatura dal vivo veloce. Richiede la dettatura offline di iOS per la lingua. L’audio resta sul dispositivo.')
                      : tr(zh: '实时听写，需要系统装有该语言的设备端语言包。声音不出这台手机。', en: 'Fast live dictation. Requires an installed language pack. Audio stays on this device.', zht: '即時聽寫，需要系統已安裝該語言的語言包。聲音不會離開這支手機。', ja: '高速なリアルタイム入力。言語パックのインストールが必要です。音声は端末の外に出ません。', ko: '빠른 실시간 받아쓰기. 언어 팩이 설치되어 있어야 합니다. 음성은 기기 밖으로 나가지 않습니다.', de: 'Schnelles Live-Diktat. Braucht ein installiertes Sprachpaket. Das Audio bleibt auf dem Gerät.', fr: 'Dictée en direct rapide. Nécessite un pack de langue installé. L’audio reste sur l’appareil.', es: 'Dictado en vivo y rápido. Requiere un paquete de idioma instalado. El audio se queda en el dispositivo.', pt: 'Ditado ao vivo e rápido. Requer um pacote de idioma instalado. O áudio fica no aparelho.', it: 'Dettatura dal vivo veloce. Richiede un pacchetto lingua installato. L’audio resta sul dispositivo.'),
                ),
                engineCard(
                  DictationEngine.whisper,
                  tr(zh: 'Whisper 离线', en: 'Whisper offline', zht: 'Whisper 離線', ja: 'Whisper オフライン', ko: 'Whisper 오프라인', de: 'Whisper offline', fr: 'Whisper hors ligne', es: 'Whisper sin conexión', pt: 'Whisper offline', it: 'Whisper offline'),
                  tr(zh: '停止后转写。', en: 'Transcribes after you stop.', zht: '停止後開始轉寫。', ja: '停止すると文字起こしが始まります。', ko: '멈추면 변환을 시작합니다.', de: 'Wird nach dem Stoppen transkribiert.', fr: 'La transcription commence à l’arrêt.', es: 'Se transcribe al detenerte.', pt: 'Transcreve quando você parar.', it: 'Trascrive quando ti fermi.'),
                  tr(
                    zh: '支持的语言更多。${WhisperEngine.modelSizeMb} MB 的模型随应用安装，不需要系统语言包，也不下载任何东西。',
                    en: 'Broader language support. The ${WhisperEngine.modelSizeMb} MB model is bundled with the app. No system pack or download required.',
                    zht: '支援的語言更多。${WhisperEngine.modelSizeMb} MB 的模型隨 App 安裝，不需要系統語言包，也不下載任何東西。',
                    ja: '対応言語がより多く、${WhisperEngine.modelSizeMb} MB のモデルはアプリに同梱。言語パックもダウンロードも不要です。',
                    ko: '더 많은 언어 지원. ${WhisperEngine.modelSizeMb}MB 모델이 앱에 포함되어 시스템 언어 팩도 다운로드도 필요 없습니다.',
                    de: 'Mehr Sprachen. Das ${WhisperEngine.modelSizeMb}-MB-Modell ist in der App enthalten. Kein Sprachpaket, kein Download.',
                    fr: 'Plus de langues. Le modèle de ${WhisperEngine.modelSizeMb} Mo est fourni avec l’app. Ni pack système ni téléchargement.',
                    es: 'Más idiomas. El modelo de ${WhisperEngine.modelSizeMb} MB viene con la app. Sin paquetes del sistema ni descargas.',
                    pt: 'Mais idiomas. O modelo de ${WhisperEngine.modelSizeMb} MB vem com o app. Sem pacote do sistema nem download.',
                    it: 'Più lingue. Il modello da ${WhisperEngine.modelSizeMb} MB è incluso nell’app. Nessun pacchetto di sistema né download.',
                  ),
                ),
                const SizedBox(height: 14),
                Text(tr(zh: '听写语言', en: 'Dictation language', zht: '聽寫語言', ja: '音声入力の言語', ko: '받아쓰기 언어', de: 'Diktiersprache', fr: 'Langue de dictée', es: 'Idioma del dictado', pt: 'Idioma do ditado', it: 'Lingua di dettatura'), style: display(26, FontWeight.w500, color: c.ink)),
                const SizedBox(height: 8),
                langRow(null, tr(zh: '自动', en: 'Automatic', zht: '自動', ja: '自動', ko: '자동', de: 'Automatisch', fr: 'Automatique', es: 'Automático', pt: 'Automático', it: 'Automatica')),
                for (final (tag, label) in DictationLanguage.choices) langRow(tag, label),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
            child: DsButton(label: tr(zh: '使用这些设置', en: 'Use these preferences', zht: '使用這些設定', ja: 'この設定を使う', ko: '이 설정 사용', de: 'Diese Einstellungen nutzen', fr: 'Utiliser ces préférences', es: 'Usar estas preferencias', pt: 'Usar estas preferências', it: 'Usa queste preferenze'), onPressed: _apply),
          ),
        ]),
      ),
    );
  }
}
