import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';

/// Paste TLE text. Every set is checked here; a failed set never replaces
/// the orbit it would have updated. Orbit never fetches anything itself.
class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key, required this.store});
  final OrbitStore store;

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  static const sourceUrl = 'https://celestrak.org/NORAD/elements/gp.php?GROUP=visual&FORMAT=tle';

  final _text = TextEditingController();
  final _focus = FocusNode();
  String? _result;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final t = data?.text;
    if (!mounted) return;
    if (t == null || t.trim().isEmpty) {
      setState(() {
        _error = true;
        _result = tr(zh: '剪贴板是空的。', en: 'The clipboard is empty.', zht: '剪貼簿是空的。', ja: 'クリップボードが空です。', ko: '클립보드가 비어 있습니다.', de: 'Die Zwischenablage ist leer.', fr: 'Le presse-papiers est vide.', es: 'El portapapeles está vacío.', pt: 'A área de transferência está vazia.', it: 'Gli appunti sono vuoti.');
      });
      return;
    }
    setState(() {
      _text.text = t;
      _result = null;
    });
  }

  void _import() {
    if (_text.text.trim().isEmpty) {
      setState(() {
        _error = true;
        _result = tr(zh: '先粘贴一段轨道根数文本。', en: 'Paste some element-set text first.', zht: '請先貼上一段軌道根數文字。', ja: '先に軌道要素のテキストを貼り付けてください。', ko: '먼저 궤도 요소 텍스트를 붙여 넣으세요.', de: 'Füge zuerst Bahnelemente-Text ein.', fr: 'Collez d’abord un texte d’éléments orbitaux.', es: 'Primero pega un texto de elementos orbitales.', pt: 'Primeiro cole um texto de elementos orbitais.', it: 'Prima incolla un testo di elementi orbitali.');
      });
      return;
    }
    final r = widget.store.importTle(_text.text);
    setState(() {
      if (r.error != null) {
        _error = true;
        _result = r.error;
      } else if (r.parsed == 0 && r.rejected > 0) {
        _error = true;
        _result = tr(
          zh: '这 ${r.rejected} 组都是高轨目标(如导航、地球同步卫星),本应用的预报不支持它们,未导入。',
          en: 'All ${r.rejected} sets are deep-space objects (navigation or geostationary satellites). Their passes cannot be forecast here, so nothing was imported.', zht: '這 ${r.rejected} 組都是高軌目標（如導航、地球同步衛星），本應用程式無法預報，未匯入。', ja: '${r.rejected} 件すべてが深宇宙の天体(航法衛星や静止衛星)です。ここでは通過を予報できないため、取り込みませんでした。', ko: '${r.rejected}개 모두 심우주 천체(항법·정지 위성)입니다. 여기서는 통과를 예보할 수 없어 가져오지 않았습니다.', de: 'Alle ${r.rejected} Sätze sind Objekte im tiefen Raum (Navigations- oder geostationäre Satelliten). Ihre Überflüge lassen sich hier nicht vorhersagen, daher wurde nichts importiert.', fr: 'Les ${r.rejected} jeux concernent des objets en orbite haute (navigation ou géostationnaires). Leurs passages ne peuvent pas être prévus ici : rien n’a été importé.', es: 'Los ${r.rejected} conjuntos son objetos de espacio profundo (navegación o geoestacionarios). Aquí no se pueden prever sus pasos, así que no se importó nada.', pt: 'Os ${r.rejected} conjuntos são objetos de espaço profundo (navegação ou geoestacionários). Não dá para prever suas passagens aqui, então nada foi importado.', it: 'Tutti i ${r.rejected} set sono oggetti in orbita alta (navigazione o geostazionari). Qui non se ne possono prevedere i passaggi, quindi non è stato importato nulla.',
        );
      } else if (r.parsed == 0) {
        _error = true;
        _result = tr(
          zh: '没认出任何轨道根数。每组三行：名称、以「1 」开头的一行、以「2 」开头的一行。',
          en: 'No element sets recognised. Each comes in threes: a name, a line starting “1 ”, a line starting “2 ”.', zht: '沒有認出任何軌道根數。每組三行：名稱、以「1 」開頭的一行、以「2 」開頭的一行。', ja: '軌道要素が見つかりません。1 組は 3 行です:名前、「1 」で始まる行、「2 」で始まる行。', ko: '궤도 요소를 찾지 못했습니다. 한 세트는 세 줄입니다: 이름, ‘1 ’로 시작하는 줄, ‘2 ’로 시작하는 줄.', de: 'Keine Bahnelemente erkannt. Jeder Satz hat drei Zeilen: einen Namen, eine Zeile mit „1 “ am Anfang und eine mit „2 “.', fr: 'Aucun jeu d’éléments reconnu. Chacun compte trois lignes : un nom, une ligne commençant par « 1 », une ligne commençant par « 2 ».', es: 'No se reconoció ningún conjunto. Cada uno tiene tres líneas: un nombre, una línea que empieza por «1 » y otra por «2 ».', pt: 'Nenhum conjunto reconhecido. Cada um tem três linhas: um nome, uma linha começando com “1 ” e outra com “2 ”.', it: 'Nessun set riconosciuto. Ognuno ha tre righe: un nome, una riga che inizia con «1 » e una con «2 ».',
        );
      } else {
        _error = false;
        // Line pairs that failed the checksum or format are dropped by the
        // parser; say how many instead of hiding them.
        final candidates = RegExp(r'^1 ', multiLine: true).allMatches(_text.text).length;
        final failed = (candidates - r.parsed - r.rejected).clamp(0, candidates);
        _result = [
          tr(zh: '${r.updated + r.added} 个已更新', en: '${r.updated + r.added} updated', zht: '${r.updated + r.added} 個已更新', ja: '${r.updated + r.added} 件を更新', ko: '${r.updated + r.added}개 업데이트', de: '${r.updated + r.added} aktualisiert', fr: '${r.updated + r.added} mis à jour', es: '${r.updated + r.added} actualizados', pt: '${r.updated + r.added} atualizados', it: '${r.updated + r.added} aggiornati'),
          if (failed > 0) tr(zh: '$failed 组校验失败', en: '$failed failed the check', zht: '$failed 組驗證失敗', ja: '$failed 件がチェックに失敗', ko: '$failed개 검증 실패', de: '$failed ohne gültige Prüfsumme', fr: '$failed en échec de contrôle', es: '$failed no superaron la comprobación', pt: '$failed falharam na verificação', it: '$failed non superano il controllo'),
          if (r.added > 0) tr(zh: '其中新增 ${r.added}', en: '${r.added} new', zht: '其中新增 ${r.added}', ja: 'うち新規 ${r.added}', ko: '그중 신규 ${r.added}', de: 'davon ${r.added} neu', fr: 'dont ${r.added} nouveaux', es: '${r.added} nuevos', pt: '${r.added} novos', it: '${r.added} nuovi'),
          if (r.rejected > 0) tr(zh: '跳过 ${r.rejected} 个高轨目标', en: '${r.rejected} deep-space skipped', zht: '略過 ${r.rejected} 個高軌目標', ja: '深宇宙 ${r.rejected} 件をスキップ', ko: '심우주 ${r.rejected}개 건너뜀', de: '${r.rejected} im tiefen Raum übersprungen', fr: '${r.rejected} en orbite haute ignorés', es: '${r.rejected} de espacio profundo omitidos', pt: '${r.rejected} de espaço profundo ignorados', it: '${r.rejected} in orbita alta saltati'),
          if (r.needPro > 0) tr(zh: '${r.needPro} 个需要 Pro 才进入预报（已保存）', en: '${r.needPro} need Pro to enter the forecast (kept)', zht: '${r.needPro} 個需要 Pro 才會加入預報（已儲存）', ja: '${r.needPro} 件は Pro で予報に加わります(保存済み)', ko: '${r.needPro}개는 Pro에서 예보에 포함됩니다(저장됨)', de: '${r.needPro} brauchen Pro für die Vorhersage (gespeichert)', fr: '${r.needPro} nécessitent Pro pour la prévision (conservés)', es: '${r.needPro} necesitan Pro para entrar en la previsión (guardados)', pt: '${r.needPro} precisam do Pro para entrar na previsão (salvos)', it: '${r.needPro} richiedono Pro per la previsione (salvati)'),
        ].join(' · ');
        _text.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final focused = _focus.hasFocus;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '更新轨道数据', en: 'Update orbital data', zht: '更新軌道資料', ja: '軌道データを更新', ko: '궤도 데이터 업데이트', de: 'Bahndaten aktualisieren', fr: 'Mettre à jour les orbites', es: 'Actualizar datos orbitales', pt: 'Atualizar dados orbitais', it: 'Aggiorna dati orbitali'), close: true),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                Text(tr(zh: '粘贴一段 TLE。', en: 'Paste a TLE set.', zht: '貼上一段 TLE。', ja: 'TLE を貼り付けます。', ko: 'TLE를 붙여 넣으세요.', de: 'TLE einfügen.', fr: 'Collez un jeu TLE.', es: 'Pega un TLE.', pt: 'Cole um TLE.', it: 'Incolla un TLE.'), style: display(30, FontWeight.w700, color: c.ink)),
                const SizedBox(height: 6),
                Text(tr(zh: '每个目标一行名称加两行根数。全部在这台手机上解析。', en: 'One name line plus two element lines per target. All parsing happens on this device.', zht: '每個目標一行名稱加兩行根數。全部在這支手機上解析。', ja: '対象ごとに名前 1 行と要素 2 行。解析はすべてこの端末で行います。', ko: '대상마다 이름 1줄과 요소 2줄. 모든 해석은 이 기기에서 합니다.', de: 'Pro Ziel eine Namenszeile und zwei Elementzeilen. Alles wird auf diesem Gerät ausgewertet.', fr: 'Une ligne de nom et deux lignes d’éléments par cible. Tout est analysé sur cet appareil.', es: 'Una línea de nombre y dos de elementos por objetivo. Todo se analiza en este dispositivo.', pt: 'Uma linha de nome e duas de elementos por alvo. Tudo é analisado neste aparelho.', it: 'Una riga di nome e due di elementi per obiettivo. Tutto viene analizzato su questo dispositivo.'),
                    style: sys(13, FontWeight.w400, color: c.muted)),
                const SizedBox(height: 18),
                GestureDetector(
                  onTap: _focus.requestFocus,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: EdgeInsets.all(focused ? 11 : 12),
                    decoration: BoxDecoration(
                      color: c.paper,
                      borderRadius: BorderRadius.circular(DsRadius.control),
                      border: Border.all(color: focused ? c.accent : c.line, width: focused ? 2 : 1),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(tr(zh: '轨道根数 · TLE 文本', en: 'Orbital elements · TLE text', zht: '軌道根數 · TLE 文字', ja: '軌道要素 · TLE テキスト', ko: '궤도 요소 · TLE 텍스트', de: 'Bahnelemente · TLE-Text', fr: 'Éléments orbitaux · texte TLE', es: 'Elementos orbitales · texto TLE', pt: 'Elementos orbitais · texto TLE', it: 'Elementi orbitali · testo TLE'), style: sys(12, FontWeight.w500, color: c.muted))),
                        DsLink(label: tr(zh: '粘贴', en: 'Paste', zht: '貼上', ja: '貼り付け', ko: '붙여넣기', de: 'Einfügen', fr: 'Coller', es: 'Pegar', pt: 'Colar', it: 'Incolla'), icon: Icons.content_paste, onPressed: _paste),
                      ]),
                      TextField(
                        controller: _text,
                        focusNode: _focus,
                        minLines: 6,
                        maxLines: 10,
                        cursorColor: c.accent,
                        style: const TextStyle(fontFamily: 'Menlo', fontFamilyFallback: ['monospace'], fontSize: 11.5, height: 1.5),
                        decoration: InputDecoration.collapsed(
                          hintText: 'ISS (ZARYA)\n1 25544U 98067A   …\n2 25544  51.6312 …',
                          hintStyle: TextStyle(fontFamily: 'Menlo', fontFamilyFallback: const ['monospace'], fontSize: 11.5, color: c.muted),
                        ),
                      ),
                    ]),
                  ),
                ),
                if (_result != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _error ? c.paper : c.soft,
                      borderRadius: BorderRadius.circular(DsRadius.control),
                      border: _error ? Border.all(color: c.danger) : null,
                    ),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(_error ? Icons.error_outline : Icons.check, size: 18, color: _error ? c.danger : c.ink),
                      const SizedBox(width: 10),
                      Expanded(child: Text(_result!, style: sys(13, FontWeight.w500, height: 19, color: c.ink))),
                    ]),
                  ),
                ],
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(DsRadius.card), border: Border.all(color: c.line)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr(zh: '保留上一份有效数据', en: 'Keep the last valid data', zht: '保留上一份有效資料', ja: '最後の有効なデータを保持', ko: '마지막 유효 데이터 유지', de: 'Letzte gültige Daten bleiben', fr: 'Les dernières données valides restent', es: 'Se conservan los últimos datos válidos', pt: 'Os últimos dados válidos são mantidos', it: 'Restano gli ultimi dati validi'), style: display(18, FontWeight.w700, color: c.ink)),
                    const SizedBox(height: 6),
                    Text(
                      tr(zh: '校验失败的那一组不会替换它原有的轨道。改好那一行再导入即可。', en: 'A set that fails its checks never replaces the orbit it would update. Fix the line and import again.', zht: '驗證失敗的那一組不會取代原有的軌道。修正那一行再匯入即可。', ja: 'チェックに失敗した組が既存の軌道を置き換えることはありません。行を直してもう一度取り込んでください。', ko: '검증에 실패한 세트는 기존 궤도를 바꾸지 않습니다. 그 줄을 고친 뒤 다시 가져오세요.', de: 'Ein Satz, der die Prüfung nicht besteht, ersetzt nie die bisherige Bahn. Zeile korrigieren und erneut importieren.', fr: 'Un jeu qui échoue au contrôle ne remplace jamais l’orbite existante. Corrigez la ligne et importez à nouveau.', es: 'Un conjunto que no supera la comprobación nunca sustituye a la órbita anterior. Corrige la línea e importa de nuevo.', pt: 'Um conjunto que falha na verificação nunca substitui a órbita anterior. Corrija a linha e importe de novo.', it: 'Un set che non supera il controllo non sostituisce mai l’orbita precedente. Correggi la riga e importa di nuovo.'),
                      style: sys(13, FontWeight.w400, height: 19, color: c.muted),
                    ),
                  ]),
                ),
                const SizedBox(height: 22),
                Text(tr(zh: '数据来源', en: 'Source URL', zht: '資料來源', ja: 'データの入手先', ko: '데이터 출처', de: 'Quell-URL', fr: 'URL source', es: 'URL de origen', pt: 'URL de origem', it: 'URL di origine'), style: display(18, FontWeight.w700, color: c.ink)),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(DsRadius.control), border: Border.all(color: c.line)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr(zh: '你的来源 · 只复制，不会自动抓取', en: 'Your source · copied, not fetched automatically', zht: '你的來源 · 只複製，不會自動抓取', ja: '入手先 · コピーのみ、自動取得はしません', ko: '출처 · 복사만 하며 자동으로 가져오지 않습니다', de: 'Deine Quelle · nur kopiert, nie automatisch abgerufen', fr: 'Votre source · copiée, jamais téléchargée automatiquement', es: 'Tu fuente · solo se copia, nunca se descarga sola', pt: 'Sua fonte · só copiada, nunca baixada automaticamente', it: 'La tua fonte · solo copiata, mai scaricata in automatico'), style: sys(11, FontWeight.w400, color: c.muted)),
                    const SizedBox(height: 4),
                    SelectableText(sourceUrl, style: sys(13, FontWeight.w400, color: c.ink)),
                  ]),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: DsLink(
                    label: tr(zh: '复制来源链接', en: 'Copy source URL', zht: '複製來源連結', ja: '入手先 URL をコピー', ko: '출처 URL 복사', de: 'Quell-URL kopieren', fr: 'Copier l’URL source', es: 'Copiar URL de origen', pt: 'Copiar URL de origem', it: 'Copia URL di origine'),
                    icon: Icons.copy_outlined,
                    onPressed: () async {
                      await Clipboard.setData(const ClipboardData(text: sourceUrl));
                      if (context.mounted) dsToast(context, tr(zh: '已复制链接', en: 'Link copied', zht: '已複製連結', ja: 'リンクをコピーしました', ko: '링크를 복사했습니다', de: 'Link kopiert', fr: 'Lien copié', es: 'Enlace copiado', pt: 'Link copiado', it: 'Link copiato'));
                    },
                  ),
                ),
                if (widget.store.importedTleText.trim().isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: DsLink(
                      label: tr(zh: '清除导入的数据，回到内置快照', en: 'Clear imported data and use the bundled snapshot', zht: '清除匯入的資料，回到內建快照', ja: '取り込んだデータを消して内蔵データに戻す', ko: '가져온 데이터를 지우고 내장 데이터로 돌아가기', de: 'Importierte Daten löschen und eingebaute verwenden', fr: 'Effacer les données importées et revenir à l’instantané intégré', es: 'Borrar los datos importados y volver a los incluidos', pt: 'Apagar os dados importados e voltar aos incluídos', it: 'Cancella i dati importati e torna a quelli integrati'),
                      icon: Icons.restart_alt,
                      color: c.muted,
                      onPressed: () async {
                        final ok = await dsSheet<bool>(
                          context,
                          title: tr(zh: '清除导入的数据?', en: 'Clear imported data?', zht: '清除匯入的資料？', ja: '取り込んだデータを消しますか?', ko: '가져온 데이터를 지울까요?', de: 'Importierte Daten löschen?', fr: 'Effacer les données importées ?', es: '¿Borrar los datos importados?', pt: 'Apagar os dados importados?', it: 'Cancellare i dati importati?'),
                          builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Text(tr(zh: '粘贴导入的轨道根数会被删除,预报改回使用内置快照。', en: 'Pasted orbital elements are removed and forecasts use the bundled snapshot again.', zht: '貼上匯入的軌道根數會被刪除，預報改回使用內建快照。', ja: '貼り付けた軌道要素が削除され、予報は内蔵データに戻ります。', ko: '붙여 넣은 궤도 요소가 삭제되고 예보는 내장 데이터로 돌아갑니다.', de: 'Eingefügte Bahnelemente werden entfernt; die Vorhersage nutzt wieder die eingebauten Daten.', fr: 'Les éléments collés sont supprimés et les prévisions reviennent à l’instantané intégré.', es: 'Se eliminan los elementos pegados y la previsión vuelve a usar los datos incluidos.', pt: 'Os elementos colados são removidos e a previsão volta aos dados incluídos.', it: 'Gli elementi incollati vengono rimossi e la previsione torna ai dati integrati.'),
                                style: sys(15, FontWeight.w400, height: 21, color: c.muted)),
                            const SizedBox(height: 20),
                            DsButton(label: tr(zh: '清除', en: 'Clear', zht: '清除', ja: '消去', ko: '지우기', de: 'Löschen', fr: 'Effacer', es: 'Borrar', pt: 'Apagar', it: 'Cancella'), danger: true, secondary: true, onPressed: () => Navigator.pop(ctx, true)),
                            const SizedBox(height: 10),
                            DsButton(label: tr(zh: '保留', en: 'Keep', zht: '保留', ja: '残す', ko: '유지', de: 'Behalten', fr: 'Garder', es: 'Conservar', pt: 'Manter', it: 'Mantieni'), onPressed: () => Navigator.pop(ctx, false)),
                          ]),
                        );
                        if (ok != true || !mounted) return;
                        await widget.store.clearImportedTle();
                        if (!mounted) return;
                        setState(() {
                          _error = false;
                          _result = tr(zh: '已清除导入的数据。', en: 'Imported data cleared.', zht: '已清除匯入的資料。', ja: '取り込んだデータを消しました。', ko: '가져온 데이터를 지웠습니다.', de: 'Importierte Daten gelöscht.', fr: 'Données importées effacées.', es: 'Datos importados borrados.', pt: 'Dados importados apagados.', it: 'Dati importati cancellati.');
                        });
                      },
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: DsButton(label: tr(zh: '检查并导入', en: 'Check and import', zht: '檢查並匯入', ja: '確認して取り込む', ko: '확인 후 가져오기', de: 'Prüfen und importieren', fr: 'Vérifier et importer', es: 'Comprobar e importar', pt: 'Verificar e importar', it: 'Controlla e importa'), onPressed: _import),
          ),
        ]),
      ),
    );
  }
}
