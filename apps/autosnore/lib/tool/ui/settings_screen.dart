import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../export.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'format.dart';
import 'paywall_screen.dart';

String howItWorksText() => tr(
            zh: '记录时,AutoSnore 通过麦克风持续测量声音的响度(不保存任何音频),'
                '当响度明显高于房间的背景噪音并持续一小段时间,就记为一次「鼾声/响声」事件。\n\n'
                '早晨你会看到:整夜的鼾声次数、鼾声指数(每小时次数)、鼾声占比、'
                '最响时刻,以及一条整夜事件时间线。规律出现的响声更可能是持续打鼾,'
                '零散的更像偶发环境噪音。\n\n'
                '全程离线:应用没有网络权限,声音只在你的手机上分析,'
                '数据不会上传到任何服务器。\n\n'
                '这是一个记录与自我观察工具,不用于任何医疗诊断。如果长期打鼾,请咨询医生。',
            en: 'While recording, AutoSnore continuously measures how loud the '
                'sound is through the microphone (no audio is ever saved). When '
                'the loudness rises clearly above the room\'s background noise '
                'for a short while, it is logged as one snore / noise event.\n\n'
                'In the morning you see: the number of snore events, the snore '
                'index (events per hour), the share of the night spent snoring, '
                'the loudest moment, and a timeline of the events across the night. '
                'Rhythmic events are more likely real snoring; scattered ones '
                'are more likely occasional ambient noise.\n\n'
                'Fully offline: the app has no network permission, sound is '
                'analysed only on your phone, and nothing is uploaded to any '
                'server.\n\n'
                'This is a recording and self-observation tool, not for any '
                'medical diagnosis. If you snore persistently, talk to a doctor.',
            zht: '記錄時，AutoSnore 透過麥克風持續測量聲音的響度（不會儲存任何音訊）。當響度明顯高於房間的背景噪音並持續一小段時間，就記為一次「鼾聲／聲響」事件。\n\n早上你會看到：鼾聲次數、鼾聲指數（每小時次數）、打鼾時間占整夜的比例、最響時刻，以及整夜的事件時間軸。規律出現的聲響較可能是真正的打鼾，零散的則較像偶發的環境噪音。\n\n完全離線：App 沒有網路權限，聲音只在你的手機上分析，不會上傳到任何伺服器。\n\n這是記錄與自我觀察工具，不用於任何醫療診斷。如果長期打鼾，請諮詢醫師。',
            ja: '記録中、AutoSnore はマイクで音の大きさを測り続けます（音声は一切保存しません）。音量が部屋の背景ノイズをはっきり上回る状態が少し続くと、いびき／物音のイベントとして1回記録します。\n\n朝には、いびきの回数、いびき指数（1時間あたりの回数）、ひと晩のうちいびきをかいていた割合、最も大きかった時刻、そしてひと晩のイベントのタイムラインが表示されます。規則的なイベントは実際のいびきである可能性が高く、ばらばらなものはときどき入る周囲の物音である可能性が高くなります。\n\n完全オフライン：アプリにネットワーク権限はなく、音はスマホの中だけで解析され、どのサーバーにもアップロードされません。\n\n記録とセルフチェックのためのツールであり、医療診断には使用できません。いびきが長く続く場合は医師に相談してください。',
            ko: '기록하는 동안 AutoSnore는 마이크로 소리 크기를 계속 측정합니다(오디오는 절대 저장하지 않습니다). 소리 크기가 방의 배경 소음보다 뚜렷하게 높은 상태가 잠시 이어지면 코골이/소음 이벤트 1회로 기록합니다.\n\n아침에는 코골이 횟수, 코골이 지수(시간당 횟수), 밤중 코골이 비율, 가장 큰 순간, 밤사이 이벤트 타임라인을 볼 수 있습니다. 규칙적인 이벤트는 실제 코골이일 가능성이 높고, 흩어진 이벤트는 가끔 들리는 주변 소음일 가능성이 높습니다.\n\n완전 오프라인: 앱에는 네트워크 권한이 없고, 소리는 휴대폰에서만 분석되며 어떤 서버에도 업로드되지 않습니다.\n\n기록과 자가 관찰을 위한 도구이며, 어떠한 의료 진단에도 사용할 수 없습니다. 코골이가 계속되면 의사와 상담하세요.',
            de: 'Während der Aufzeichnung misst AutoSnore laufend, wie laut es ist (es wird nie Audio gespeichert). Steigt die Lautstärke für kurze Zeit deutlich über das Grundrauschen des Raums, wird das als ein Schnarch-/Geräuschereignis erfasst.\n\nAm Morgen siehst du: die Anzahl der Schnarchereignisse, den Schnarchindex (Ereignisse pro Stunde), den Anteil der Nacht mit Schnarchen, den lautesten Moment und eine Zeitleiste der Ereignisse über die Nacht. Rhythmische Ereignisse sind eher echtes Schnarchen; verstreute eher gelegentliche Umgebungsgeräusche.\n\nVollständig offline: Die App hat keine Netzwerkberechtigung, der Ton wird nur auf deinem Telefon analysiert und nichts wird auf einen Server hochgeladen.\n\nDies ist ein Werkzeug zum Aufzeichnen und Selbstbeobachten, nicht für medizinische Diagnosen jeglicher Art. Wenn du dauerhaft schnarchst, sprich mit einem Arzt.',
            fr: 'Pendant l’enregistrement, AutoSnore mesure en continu le volume sonore via le micro (aucun audio n’est jamais conservé). Quand le volume dépasse nettement le bruit de fond de la pièce pendant un court instant, c’est noté comme un épisode de ronflement ou de bruit.\n\nLe matin, vous voyez\u00A0: le nombre d’épisodes, l’indice de ronflement (épisodes par heure), la part de la nuit passée à ronfler, le moment le plus fort et une chronologie des épisodes sur la nuit. Les épisodes rythmés sont plus probablement de vrais ronflements\u00A0; les épisodes dispersés, plutôt des bruits ambiants occasionnels.\n\nEntièrement hors ligne\u00A0: l’app n’a aucune autorisation réseau, le son est analysé uniquement sur votre téléphone et rien n’est envoyé à un serveur.\n\nC’est un outil d’enregistrement et d’auto-observation, pas pour un quelconque diagnostic médical. Si vous ronflez de façon persistante, parlez-en à un médecin.',
            es: 'Durante el registro, AutoSnore mide continuamente el volumen del sonido con el micrófono (nunca se guarda audio). Cuando el volumen sube claramente por encima del ruido de fondo de la habitación durante un momento, se anota como un episodio de ronquido o ruido.\n\nPor la mañana verás: el número de episodios, el índice de ronquido (episodios por hora), la parte de la noche roncando, el momento más fuerte y una cronología de los episodios de la noche. Los episodios con ritmo suelen ser ronquidos reales; los dispersos, ruido ambiental ocasional.\n\nTotalmente sin conexión: la app no tiene permiso de red, el sonido se analiza solo en tu teléfono y nada se sube a ningún servidor.\n\nEs una herramienta de registro y autoobservación, no sirve para ningún diagnóstico médico. Si roncas de forma persistente, consulta a un médico.',
            pt: 'Durante o registro, o AutoSnore mede continuamente o volume do som pelo microfone (nenhum áudio é salvo). Quando o volume fica claramente acima do ruído de fundo do quarto por um instante, isso é anotado como um episódio de ronco ou ruído.\n\nDe manhã você vê: o número de episódios, o índice de ronco (episódios por hora), a parte da noite roncando, o momento mais alto e uma linha do tempo dos episódios da noite. Episódios com ritmo tendem a ser ronco de verdade; os dispersos, ruído ocasional do ambiente.\n\nTotalmente offline: o app não tem permissão de rede, o som é analisado só no seu celular e nada é enviado a nenhum servidor.\n\nEsta é uma ferramenta de registro e auto-observação, não serve para nenhum diagnóstico médico. Se você ronca com frequência, converse com um médico.',
            it: 'Durante la registrazione, AutoSnore misura di continuo il volume del suono tramite il microfono (nessun audio viene mai salvato). Quando il volume supera nettamente il rumore di fondo della stanza per un breve tempo, viene annotato come un episodio di russamento o rumore.\n\nAl mattino vedi: il numero di episodi, l’indice di russamento (episodi all’ora), la parte della notte passata a russare, il momento più forte e una sequenza degli episodi della notte. Gli episodi ritmici sono più probabilmente russamento vero; quelli sparsi, rumori ambientali occasionali.\n\nCompletamente offline: l’app non ha permessi di rete, il suono viene analizzato solo sul tuo telefono e nulla viene caricato su alcun server.\n\nÈ uno strumento di registrazione e auto-osservazione, non per alcuna diagnosi medica. Se russi in modo persistente, parlane con un medico.',
          );

/// Settings in the required order: Pro → Language → Privacy → app controls
/// (sensitivity, how detection works, CSV) → Rate → Restore → About.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});
  final AutoSnoreStore store;

  Future<void> _pickLanguage(BuildContext context, String? current) async {
    final c = DsColors.of(context);
    const system = '_system';
    final chosen = await dsSheet<String>(
      context,
      title: tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'),
      // Eleven rows: scroll on small phones instead of overflowing.
      builder: (ctx) => Flexible(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final code in <String?>[null, ...AppLanguage.choices])
              DsRow(
                title: AppLanguage.label(code),
                onTap: () => Navigator.pop(ctx, code ?? system),
                trailing: code == current ? Icon(Icons.check, color: c.accent) : null,
              ),
          ]),
        ),
      ),
    );
    if (chosen == null) return;
    await AppLanguage.set(chosen == system ? null : chosen);
  }

  Future<void> _csv(BuildContext context) async {
    if (!store.pro) {
      await showPaywall(context, store, reason: tr(zh: 'CSV 导出是 Pro 功能。', en: 'CSV export is part of Pro.', zht: 'CSV 匯出是 Pro 功能。', ja: 'CSV 書き出しは Pro の機能です。', ko: 'CSV 내보내기는 Pro 기능입니다.', de: 'Der CSV-Export gehört zu Pro.', fr: 'L’export CSV fait partie de Pro.', es: 'La exportación CSV es parte de Pro.', pt: 'A exportação CSV faz parte do Pro.', it: 'L’esportazione CSV fa parte di Pro.'));
      if (!store.pro) return;
    }
    if (store.sessions.isEmpty) {
      if (context.mounted) dsToast(context, tr(zh: '还没有可以导出的夜晚。', en: 'No nights to export yet.', zht: '還沒有可以匯出的夜晚。', ja: '書き出せる夜はまだありません。', ko: '아직 내보낼 기록이 없습니다.', de: 'Noch keine Nächte zum Exportieren.', fr: 'Aucune nuit à exporter pour l’instant.', es: 'Aún no hay noches para exportar.', pt: 'Ainda não há noites para exportar.', it: 'Ancora nessuna notte da esportare.'), long: true);
      return;
    }
    final ok = await shareTrendCsv(store.sessions.reversed.toList());
    if (!ok && context.mounted) dsToast(context, tr(zh: '导出失败,请重试。', en: 'Export failed. Please try again.', zht: '匯出失敗，請再試一次。', ja: '書き出せませんでした。もう一度お試しください。', ko: '내보내지 못했습니다. 다시 시도하세요.', de: 'Export fehlgeschlagen. Bitte erneut versuchen.', fr: 'Échec de l’export. Veuillez réessayer.', es: 'No se pudo exportar. Inténtalo de nuevo.', pt: 'Falha na exportação. Tente novamente.', it: 'Esportazione non riuscita. Riprova.'), long: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget icon(IconData i) => Icon(i, color: c.ink, size: 22);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
            children: [
              _ProCard(store: store),
              const SizedBox(height: 6),
              ValueListenableBuilder<String?>(
                valueListenable: AppLanguage.override,
                builder: (context, code, _) => DsRow(
                  title: tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'),
                  subtitle: AppLanguage.label(code),
                  trailing: icon(Icons.language),
                  onTap: () => _pickLanguage(context, code),
                ),
              ),
              DsRow(
                title: tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'),
                subtitle: tr(zh: '数据只留在这台手机上', en: 'Your data stays on this device', zht: '資料只留在這支手機上', ja: 'データはこの端末の中だけ', ko: '데이터는 이 기기에만 남습니다', de: 'Deine Daten bleiben auf dem Gerät', fr: 'Vos données restent sur l’appareil', es: 'Tus datos se quedan en el dispositivo', pt: 'Seus dados ficam no aparelho', it: 'I tuoi dati restano sul dispositivo'),
                trailing: icon(Icons.lock_outline),
                onTap: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), Branding.privacyPolicy),
              ),
              _Sensitivity(store: store),
              DsRow(
                title: tr(zh: '检测原理', en: 'How detection works', zht: '偵測原理', ja: '検出のしくみ', ko: '감지 방식', de: 'So funktioniert die Erkennung', fr: 'Comment fonctionne la détection', es: 'Cómo funciona la detección', pt: 'Como funciona a detecção', it: 'Come funziona il rilevamento'),
                subtitle: tr(zh: '在本机分析响度与事件', en: 'On-device loudness and event analysis', zht: '在本機分析響度與事件', ja: '端末内で音量とイベントを解析', ko: '기기에서 소리 크기와 이벤트 분석', de: 'Lautstärke und Ereignisse, auf dem Gerät analysiert', fr: 'Volume et épisodes analysés sur l’appareil', es: 'Volumen y episodios analizados en el dispositivo', pt: 'Volume e episódios analisados no aparelho', it: 'Volume ed episodi analizzati sul dispositivo'),
                trailing: icon(Icons.chevron_right),
                onTap: () => openTextPage(context, tr(zh: '检测原理', en: 'How detection works', zht: '偵測原理', ja: '検出のしくみ', ko: '감지 방식', de: 'So funktioniert die Erkennung', fr: 'Comment fonctionne la détection', es: 'Cómo funciona la detección', pt: 'Como funciona a detecção', it: 'Come funziona il rilevamento'), howItWorksText()),
              ),
              DsRow(
                title: tr(zh: '导出 CSV', en: 'Export CSV', zht: '匯出 CSV', ja: 'CSV 書き出し', ko: 'CSV 내보내기', de: 'CSV-Export', fr: 'Exporter CSV', es: 'Exportar CSV', pt: 'Exportar CSV', it: 'Esporta CSV'),
                subtitle: tr(zh: 'Pro · 每晚一行摘要', en: 'Pro · one summary row per night', zht: 'Pro · 每晚一列摘要', ja: 'Pro · 1夜につき1行のサマリー', ko: 'Pro · 밤마다 요약 한 줄', de: 'Pro · eine Zeile pro Nacht', fr: 'Pro · une ligne de résumé par nuit', es: 'Pro · una fila de resumen por noche', pt: 'Pro · uma linha de resumo por noite', it: 'Pro · una riga di riepilogo per notte'),
                trailing: icon(Icons.chevron_right),
                onTap: () => _csv(context),
              ),
              DsRow(
                title: tr(zh: '给我们评分', en: 'Rate this app', zht: '為我們評分', ja: 'このアプリを評価', ko: '앱 평가하기', de: 'App bewerten', fr: 'Noter l’app', es: 'Valorar la app', pt: 'Avaliar o app', it: 'Valuta l’app'),
                trailing: icon(Icons.star_outline),
                onTap: () async {
                  try {
                    await InAppReview.instance.openStoreListing(appStoreId: Branding.appStoreId);
                  } catch (e) {
                    if (context.mounted) {
                      dsToast(context, tr(zh: '无法打开 App Store,请稍后再试。', en: 'Could not open the App Store. Please try again later.', zht: '無法開啟 App Store，請稍後再試。', ja: 'App Store を開けませんでした。しばらくしてからお試しください。', ko: 'App Store를 열 수 없습니다. 잠시 후 다시 시도하세요.', de: 'Der App Store ließ sich nicht öffnen. Bitte später erneut versuchen.', fr: 'Impossible d’ouvrir l’App Store. Réessayez plus tard.', es: 'No se pudo abrir el App Store. Inténtalo más tarde.', pt: 'Não foi possível abrir a App Store. Tente mais tarde.', it: 'Impossibile aprire l’App Store. Riprova più tardi.'), long: true);
                    }
                  }
                },
              ),
              DsRow(
                title: tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'),
                subtitle: store.pro ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro は解除済み', ko: 'Pro 잠금 해제됨', de: 'Pro ist freigeschaltet', fr: 'Pro est débloqué', es: 'Pro desbloqueado', pt: 'Pro desbloqueado', it: 'Pro sbloccato') : null,
                trailing: icon(Icons.restore),
                onTap: () => PurchaseService.instance.restore(),
              ),
              DsRow(
                title: tr(zh: '开源许可', en: 'Open-source licences', zht: '開放原始碼授權', ja: 'オープンソースライセンス', ko: '오픈 소스 라이선스', de: 'Open-Source-Lizenzen', fr: 'Licences open source', es: 'Licencias de código abierto', pt: 'Licenças de código aberto', it: 'Licenze open source'),
                trailing: icon(Icons.chevron_right),
                onTap: () => showLicensePage(context: context, applicationName: Branding.appName, applicationVersion: Branding.version),
              ),
              DsRow(
                title: tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Informazioni'),
                subtitle: tr(zh: '${Branding.appName} · 版本 ${Branding.version}', en: '${Branding.appName} · Version ${Branding.version}', zht: '${Branding.appName} · 版本 ${Branding.version}', ja: '${Branding.appName} · バージョン ${Branding.version}', ko: '${Branding.appName} · 버전 ${Branding.version}', de: '${Branding.appName} · Version ${Branding.version}', fr: '${Branding.appName} · Version ${Branding.version}', es: '${Branding.appName} · Versión ${Branding.version}', pt: '${Branding.appName} · Versão ${Branding.version}', it: '${Branding.appName} · Versione ${Branding.version}'),
                trailing: icon(Icons.info_outline),
                onTap: () => openTextPage(context, tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Informazioni'), Branding.aboutText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sensitivity: tracked locally while dragging, saved on release. Applies to
/// the next night and is stored with each night.
class _Sensitivity extends StatefulWidget {
  const _Sensitivity({required this.store});
  final AutoSnoreStore store;

  @override
  State<_Sensitivity> createState() => _SensitivityState();
}

class _SensitivityState extends State<_Sensitivity> {
  double? drag;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final v = drag ?? widget.store.sensitivity;
    return Container(
      padding: const EdgeInsets.only(top: 16, bottom: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(tr(zh: '灵敏度', en: 'Sensitivity', zht: '靈敏度', ja: '感度', ko: '감도', de: 'Empfindlichkeit', fr: 'Sensibilité', es: 'Sensibilidad', pt: 'Sensibilidade', it: 'Sensibilità'), style: display(16, FontWeight.w500, color: c.ink))),
          Text('${sensitivityWord(v)} · ${pct(v * 100)}', style: sys(14, FontWeight.w400, color: c.ink, tabular: true)),
        ]),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            activeTrackColor: c.accent,
            inactiveTrackColor: c.soft,
            thumbColor: c.accent,
            overlayShape: SliderComponentShape.noOverlay,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Slider(
              value: v,
              semanticFormatterCallback: (x) => '${sensitivityWord(x)} ${pct(x * 100)}',
              onChanged: (x) => setState(() => drag = x),
              onChangeEnd: (x) {
                widget.store.setSensitivity(x);
                setState(() => drag = null);
              },
            ),
          ),
        ),
        Row(children: [
          Expanded(child: Text(tr(zh: '只记明显打鼾', en: 'Clear snoring only', zht: '只記明顯打鼾', ja: 'はっきりしたいびきだけ', ko: '뚜렷한 코골이만', de: 'Nur deutliches Schnarchen', fr: 'Ronflements nets seulement', es: 'Solo ronquidos claros', pt: 'Só roncos claros', it: 'Solo russamento netto'), style: DsText.caption(c))),
          Text(tr(zh: '较轻的声音也记', en: 'Fainter sounds too', zht: '較輕的聲音也記', ja: '小さな音も', ko: '작은 소리도', de: 'Auch leisere Geräusche', fr: 'Sons plus faibles aussi', es: 'También sonidos suaves', pt: 'Sons mais fracos também', it: 'Anche suoni più deboli'), style: DsText.caption(c)),
        ]),
        const SizedBox(height: 4),
        Text(tr(zh: '从下一晚开始生效,并随每晚一起保存。', en: 'Applies from the next night and is saved with each night.', zht: '從下一晚開始生效，並隨每晚一起儲存。', ja: '次の夜から適用され、夜ごとに保存されます。', ko: '다음 밤부터 적용되며 밤마다 함께 저장됩니다.', de: 'Gilt ab der nächsten Nacht und wird mit jeder Nacht gespeichert.', fr: 'S’applique dès la nuit suivante et est enregistrée avec chaque nuit.', es: 'Se aplica desde la próxima noche y se guarda con cada noche.', pt: 'Vale a partir da próxima noite e é salvo com cada noite.', it: 'Vale dalla notte successiva e viene salvata con ogni notte.'), style: DsText.caption(c)),
      ]),
    );
  }
}

class _ProCard extends StatelessWidget {
  const _ProCard({required this.store});
  final AutoSnoreStore store;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.card),
        border: Border.all(color: c.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('AutoSnore Pro', style: display(20, FontWeight.w500, color: c.ink))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(999)),
            child: store.pro
                ? Text(tr(zh: '已解锁', en: 'Unlocked', zht: '已解鎖', ja: '解除済み', ko: '잠금 해제됨', de: 'Freigeschaltet', fr: 'Débloqué', es: 'Desbloqueado', pt: 'Desbloqueado', it: 'Sbloccato'), style: sys(12, FontWeight.w700, color: c.accent))
                : ProPriceText(fallback: r'$3.99', style: sys(12, FontWeight.w700, color: c.accent, tabular: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          store.pro
              ? tr(zh: '完整历史、趋势与 CSV 导出已解锁。谢谢支持。', en: 'Unlimited history, trends and CSV export. Thank you.', zht: '完整歷史、趨勢與 CSV 匯出已解鎖。謝謝支持。', ja: '無制限の履歴、推移、CSV 書き出し。ありがとうございます。', ko: '무제한 기록, 추이, CSV 내보내기. 감사합니다.', de: 'Unbegrenzter Verlauf, Trends und CSV-Export. Danke.', fr: 'Historique illimité, tendances et export CSV. Merci.', es: 'Historial ilimitado, tendencias y exportación CSV. Gracias.', pt: 'Histórico ilimitado, tendências e exportação CSV. Obrigado.', it: 'Cronologia illimitata, andamento ed esportazione CSV. Grazie.')
              : tr(zh: '完整历史、跨夜趋势与 CSV 导出。', en: 'Unlimited history, trends and CSV export.', zht: '完整歷史、跨夜趨勢與 CSV 匯出。', ja: '無制限の履歴、推移、CSV 書き出し。', ko: '무제한 기록, 추이, CSV 내보내기.', de: 'Unbegrenzter Verlauf, Trends und CSV-Export.', fr: 'Historique illimité, tendances et export CSV.', es: 'Historial ilimitado, tendencias y exportación CSV.', pt: 'Histórico ilimitado, tendências e exportação CSV.', it: 'Cronologia illimitata, andamento ed esportazione CSV.'),
          style: sys(15, FontWeight.w400, height: 21, color: c.muted),
        ),
        if (!store.pro) ...[
          const SizedBox(height: 4),
          Transform.translate(
            offset: const Offset(-6, 0),
            child: DsLink(
              label: tr(zh: '了解 Pro', en: 'Explore Pro', zht: '了解 Pro', ja: 'Pro について', ko: 'Pro 알아보기', de: 'Pro entdecken', fr: 'Découvrir Pro', es: 'Descubrir Pro', pt: 'Conhecer o Pro', it: 'Scopri Pro'),
              trailingIcon: Icons.chevron_right,
              onPressed: () => showPaywall(context, store),
            ),
          ),
        ] else
          const SizedBox(height: 8),
      ]),
    );
  }
}
