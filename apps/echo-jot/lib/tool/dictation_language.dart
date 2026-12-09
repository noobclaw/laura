import 'package:flutter/material.dart';

import '../core/json_file_store.dart';
import '../core/l10n.dart';
import 'dictation.dart';
import 'dictation_controller.dart';
import 'dictation_engine.dart';

/// Which language the on-device recognizer listens for.
///
/// Until 2026-09-04 this silently followed the phone's system language, so a
/// Chinese speaker on an English-system iPhone got English-only recognition
/// and no way to change it. Now: an explicit choice (persisted), else the
/// app's own UI language if the user set one, else the system language.
class DictationLanguage {
  DictationLanguage._();

  /// Offered in the picker. Tags are what both platforms' recognizers take.
  static const List<(String tag, String label)> choices = [
    ('zh-CN', '中文（简体）'),
    ('zh-TW', '中文（繁體）'),
    ('en-US', 'English (US)'),
    ('en-GB', 'English (UK)'),
    ('ja-JP', '日本語'),
    ('ko-KR', '한국어'),
    ('de-DE', 'Deutsch'),
    ('fr-FR', 'Français'),
    ('es-ES', 'Español'),
    ('pt-BR', 'Português (Brasil)'),
    ('it-IT', 'Italiano'),
  ];

  /// null = automatic (app language, then system language).
  static final ValueNotifier<String?> override = ValueNotifier<String?>(null);
  static final JsonFileStore _file = JsonFileStore('dictation_language.json');
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final raw = await _file.read();
      final tag = raw?['tag'];
      if (tag is String && tag.isNotEmpty) override.value = tag;
    } catch (e) {
      debugPrint('dictation language load skipped: $e');
    }
  }

  static Future<void> set(String? tag) async {
    override.value = tag;
    _file.write({'tag': tag});
  }

  /// The tag handed to the recognizer right now.
  static String get effectiveTag {
    final chosen = override.value;
    if (chosen != null) return chosen;
    final app = forAppLanguage(AppLanguage.override.value);
    return app ?? DictationService.deviceLanguageTag;
  }

  /// The dictation tag that matches an app language code, or null.
  static String? forAppLanguage(String? code) => switch (code) {
        'zh' => 'zh-CN',
        'zht' => 'zh-TW',
        'en' => 'en-US',
        'ja' => 'ja-JP',
        'ko' => 'ko-KR',
        'de' => 'de-DE',
        'fr' => 'fr-FR',
        'es' => 'es-ES',
        'pt' => 'pt-BR',
        'it' => 'it-IT',
        _ => null,
      };

  /// Human label for a tag ("zh-CN" → 中文（简体）); unknown tags show as-is.
  static String label(String tag) {
    for (final (t, l) in choices) {
      if (t.toLowerCase() == tag.toLowerCase()) return l;
    }
    return tag;
  }

  /// What the chip / settings row shows: the label, plus "自动" when the
  /// choice is implicit so the user knows it will follow the system.
  static String currentLabel() {
    final auto = override.value == null;
    final l = label(effectiveTag);
    return auto ? tr(zh: '$l · 自动', en: '$l · auto', zht: '$l · 自動', ja: '$l · 自動', ko: '$l · 자동', de: '$l · automatisch', fr: '$l · auto', es: '$l · automático', pt: '$l · automático', it: '$l · automatico') : l;
  }

  /// Bottom sheet picker. Applies immediately; the next dictation uses it.
  static Future<void> pick(BuildContext context, DictationController controller) {
    final current = override.value;
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(tr(zh: '听写语言', en: 'Dictation language', zht: '聽寫語言', ja: '音声入力の言語', ko: '받아쓰기 언어', de: 'Diktiersprache', fr: 'Langue de dictée', es: 'Idioma del dictado', pt: 'Idioma do ditado', it: 'Lingua di dettatura'),
                  style: Theme.of(ctx).textTheme.titleMedium),
            ),
            ListTile(
              leading: Icon(current == null
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off),
              title: Text(tr(zh: '自动', en: 'Automatic', zht: '自動', ja: '自動', ko: '자동', de: 'Automatisch', fr: 'Automatique', es: 'Automático', pt: 'Automático', it: 'Automatica')),
              subtitle: Text(tr(
                zh: '跟随 App 语言，否则跟随系统语言',
                en: 'Follows the app language, else the system language',
                zht: '跟隨 App 語言，否則跟隨系統語言',
                ja: 'アプリの言語、なければシステムの言語に合わせる',
                ko: '앱 언어를 따르고, 없으면 시스템 언어를 따릅니다',
                de: 'Folgt der App-Sprache, sonst der Systemsprache',
                fr: 'Suit la langue de l’app, sinon celle du système',
                es: 'Sigue el idioma de la app o, si no, el del sistema',
                pt: 'Segue o idioma do app, senão o do sistema',
                it: 'Segue la lingua dell’app, altrimenti quella di sistema',
              )),
              onTap: () {
                set(null);
                controller.setLanguage(effectiveTag);
                Navigator.of(ctx).pop();
                controller.probe();
              },
            ),
            for (final (tag, label) in choices)
              ListTile(
                leading: Icon(current == tag
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off),
                title: Text(label),
                subtitle: Text(tag),
                onTap: () {
                  set(tag);
                  controller.setLanguage(tag);
                  Navigator.of(ctx).pop();
                  controller.probe();
                },
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Text(
                DictationEnginePref.current.value == DictationEngine.whisper
                    ? tr(
                        zh: 'Whisper 离线引擎自带这些语言（以及更多），不需要系统语言包；'
                            '「自动」时由模型自行判断语种。',
                        en: 'The Whisper offline engine ships these languages (and '
                            'more) itself — no system language pack needed; on '
                            '"Automatic" the model detects the language.',
                        zht: 'Whisper 離線引擎內附這些語言（以及更多），不需要系統語言包；選「自動」時由模型自行判斷語言。',
                        ja: 'Whisper オフラインはこれらの言語（ほかにも多数）を内蔵しており、システムの言語パックは不要です。「自動」ではモデルが言語を判別します。',
                        ko: 'Whisper 오프라인 엔진에는 이 언어들(그 외 다수)이 들어 있어 시스템 언어 팩이 필요 없습니다. ‘자동’이면 모델이 언어를 판별합니다.',
                        de: 'Die Whisper-Engine bringt diese Sprachen (und mehr) selbst mit – kein Sprachpaket nötig; bei „Automatisch“ erkennt das Modell die Sprache.',
                        fr: 'Le moteur Whisper hors ligne embarque ces langues (et d’autres) — aucun pack système nécessaire ; en « Automatique », le modèle détecte la langue.',
                        es: 'El motor Whisper sin conexión trae estos idiomas (y más); no necesita paquetes del sistema. En «Automático», el modelo detecta el idioma.',
                        pt: 'O motor Whisper offline já traz esses idiomas (e mais) — sem pacote do sistema; em “Automático”, o modelo detecta o idioma.',
                        it: 'Il motore Whisper offline include queste lingue (e altre): nessun pacchetto di sistema necessario; con «Automatica» il modello rileva la lingua.',
                      )
                    : DictationService.needsSpeechPermission
                    ? tr(
                        zh: '需要系统装有该语言的离线听写资源：在「设置 → 通用 → 键盘 → 听写语言」添加。',
                        en: 'The system must have offline dictation for that language: add it under Settings → General → Keyboard → Dictation Languages.',
                        zht: '系統需要有該語言的離線聽寫資源：在「設定 → 一般 → 鍵盤 → 聽寫語言」加入。',
                        ja: 'その言語のオフライン音声入力がシステムに必要です：「設定 → 一般 → キーボード → 音声入力の言語」で追加してください。',
                        ko: '해당 언어의 오프라인 받아쓰기가 시스템에 있어야 합니다: ‘설정 → 일반 → 키보드 → 받아쓰기 언어’에서 추가하세요.',
                        de: 'Das System braucht das Offline-Diktat für diese Sprache: unter Einstellungen → Allgemein → Tastatur → Diktiersprachen hinzufügen.',
                        fr: 'Le système doit disposer de la dictée hors ligne pour cette langue : ajoutez-la dans Réglages → Général → Clavier → Langues de dictée.',
                        es: 'El sistema necesita el dictado sin conexión de ese idioma: añádelo en Ajustes → General → Teclado → Idiomas de dictado.',
                        pt: 'O sistema precisa do ditado offline desse idioma: adicione em Ajustes → Geral → Teclado → Idiomas do Ditado.',
                        it: 'Il sistema deve avere la dettatura offline per quella lingua: aggiungila in Impostazioni → Generali → Tastiera → Lingue dettatura.',
                      )
                    : tr(
                        zh: '需要系统装有该语言的离线识别语言包：在系统「设备端语音识别」里下载。',
                        en: 'The system must have an offline language pack for that language: download it under On-device speech recognition.',
                        zht: '系統需要有該語言的離線辨識語言包：在系統「裝置端語音辨識」中下載。',
                        ja: 'その言語のオフライン言語パックがシステムに必要です：「オンデバイス音声認識」でダウンロードしてください。',
                        ko: '해당 언어의 오프라인 언어 팩이 시스템에 있어야 합니다: ‘온디바이스 음성 인식’에서 내려받으세요.',
                        de: 'Das System braucht ein Offline-Sprachpaket für diese Sprache: unter On-Device-Spracherkennung herunterladen.',
                        fr: 'Le système doit disposer d’un pack hors ligne pour cette langue : téléchargez-le dans Reconnaissance vocale sur l’appareil.',
                        es: 'El sistema necesita un paquete sin conexión para ese idioma: descárgalo en Reconocimiento de voz en el dispositivo.',
                        pt: 'O sistema precisa de um pacote offline desse idioma: baixe em Reconhecimento de fala no dispositivo.',
                        it: 'Il sistema deve avere un pacchetto offline per quella lingua: scaricalo in Riconoscimento vocale sul dispositivo.',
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
