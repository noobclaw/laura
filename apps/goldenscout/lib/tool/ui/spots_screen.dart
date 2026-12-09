import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/review_prompt.dart';
import '../location_store.dart';
import '../models.dart';
import '../sensors.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'paywall_screen.dart';

/// Shooting spots: the current position, saved spots (free keeps one) and a
/// manual spot by name and coordinates. Coordinates are validated in the
/// field and never silently clamped.
class SpotsScreen extends StatefulWidget {
  const SpotsScreen({super.key, required this.store, required this.onDone});
  final LocationStore store;

  /// Back to Today once a place is chosen.
  final VoidCallback onDone;

  @override
  State<SpotsScreen> createState() => _SpotsScreenState();
}

class _SpotsScreenState extends State<SpotsScreen> {
  final _name = TextEditingController();
  final _lat = TextEditingController();
  final _lon = TextEditingController();
  String? _nameErr, _latErr, _lonErr;
  bool _locating = false;

  LocationStore get store => widget.store;

  @override
  void dispose() {
    _name.dispose();
    _lat.dispose();
    _lon.dispose();
    super.dispose();
  }

  Future<void> _useCurrent() async {
    setState(() => _locating = true);
    try {
      final fix = await SensorHub.currentFix();
      store.useCurrentLocation(fix.lat, fix.lon);
      unawaited(ReviewPrompt.noteCoreAction());
      if (mounted) {
        dsToast(context, tr(zh: '已使用你的当前位置', en: 'Using your current location', zht: '已使用你的目前位置', ja: '現在地を使用しています', ko: '현재 위치를 사용합니다', de: 'Aktueller Standort wird verwendet', fr: 'Position actuelle utilisée', es: 'Usando tu ubicación actual', pt: 'Usando sua localização atual', it: 'Uso la tua posizione attuale'));
        widget.onDone();
      }
    } on LocationFailure catch (e) {
      if (!mounted) return;
      final (label, action) = switch (e.kind) {
        LocationFailureKind.deniedForever => (tr(zh: '去设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'), SensorHub.openAppSettings),
        LocationFailureKind.serviceOff => (tr(zh: '打开定位', en: 'Turn on', zht: '開啟定位', ja: 'オンにする', ko: '켜기', de: 'Einschalten', fr: 'Activer', es: 'Activar', pt: 'Ativar', it: 'Attiva'), SensorHub.openLocationSettings),
        LocationFailureKind.denied => (tr(zh: '重新申请', en: 'Ask again', zht: '重新申請', ja: 'もう一度許可を求める', ko: '다시 요청', de: 'Erneut fragen', fr: 'Redemander', es: 'Volver a pedir', pt: 'Pedir de novo', it: 'Chiedi di nuovo'), () async => _useCurrent()),
        LocationFailureKind.other => (null, null),
      };
      dsToast(context, e.message, long: true, action: label, onAction: action == null ? null : () => action());
    } catch (e) {
      if (mounted) dsToast(context, '$e', long: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _save() async {
    if (store.atSavedLimit) {
      await showPaywall(context, store,
          reason: tr(zh: '免费版可保存一个机位。Pro 不限数量，当前的机位照常可用。', en: 'The free plan keeps one saved spot. Pro removes the limit; your current spot remains available.', zht: '免費版可儲存一個機位。Pro 不限數量，目前的機位照常可用。', ja: '無料版で保存できるスポットは 1 つです。Pro なら無制限。今のスポットはそのまま使えます。', ko: '무료 버전은 촬영지를 1곳 저장할 수 있습니다. Pro는 제한이 없으며 현재 촬영지는 그대로 사용할 수 있습니다.', de: 'Die Gratisversion speichert einen Spot. Pro hebt das Limit auf; dein aktueller Spot bleibt verfügbar.', fr: 'La version gratuite garde un spot. Pro supprime la limite ; votre spot actuel reste disponible.', es: 'La versión gratuita guarda un lugar. Pro quita el límite; tu lugar actual sigue disponible.', pt: 'A versão grátis salva um local. O Pro tira o limite; seu local atual continua disponível.', it: 'La versione gratuita salva un punto. Pro toglie il limite; il punto attuale resta disponibile.'));
      if (!mounted || store.atSavedLimit) return;
    }
    final name = _name.text.trim();
    // iOS shows a decimal comma on the number pad in many regions, and
    // "NaN"/"Infinity" parse as doubles but are not coordinates.
    double? parse(String raw) {
      final v = double.tryParse(raw.trim().replaceAll('−', '-').replaceAll(',', '.'));
      return v != null && v.isFinite ? v : null;
    }
    final lat = parse(_lat.text);
    final lon = parse(_lon.text);
    setState(() {
      _nameErr = name.isEmpty ? tr(zh: '给机位起个名字，比如「贝克海滩」。', en: 'Add a name, like “Baker Beach”.', zht: '替機位取個名字，例如「淡水漁人碼頭」。', ja: '名前を付けてください（例：「ベイカー・ビーチ」）。', ko: '이름을 입력하세요. 예: “베이커 비치”.', de: 'Gib einen Namen ein, z. B. „Baker Beach“.', fr: 'Ajoutez un nom, par ex. « Baker Beach ».', es: 'Añade un nombre, por ejemplo «Baker Beach».', pt: 'Dê um nome, por exemplo “Baker Beach”.', it: 'Aggiungi un nome, ad es. “Baker Beach”.') : null;
      _latErr = lat == null || lat < -90 || lat > 90 ? tr(zh: '纬度要在 −90 到 90 之间。', en: 'Latitude must be between −90 and 90.', zht: '緯度要在 −90 到 90 之間。', ja: '緯度は −90〜90 の範囲で入力してください。', ko: '위도는 −90에서 90 사이여야 합니다.', de: 'Die Breite muss zwischen −90 und 90 liegen.', fr: 'La latitude doit être comprise entre −90 et 90.', es: 'La latitud debe estar entre −90 y 90.', pt: 'A latitude deve ficar entre −90 e 90.', it: 'La latitudine deve essere tra −90 e 90.') : null;
      _lonErr = lon == null || lon < -180 || lon > 180 ? tr(zh: '经度要在 −180 到 180 之间。', en: 'Longitude must be between −180 and 180.', zht: '經度要在 −180 到 180 之間。', ja: '経度は −180〜180 の範囲で入力してください。', ko: '경도는 −180에서 180 사이여야 합니다.', de: 'Die Länge muss zwischen −180 und 180 liegen.', fr: 'La longitude doit être comprise entre −180 et 180.', es: 'La longitud debe estar entre −180 y 180.', pt: 'A longitude deve ficar entre −180 e 180.', it: 'La longitudine deve essere tra −180 e 180.') : null;
    });
    if (_nameErr != null || _latErr != null || _lonErr != null) return;
    final added = store.addSaved(name, lat!, lon!);
    if (added == null) return;
    store.selectSaved(added);
    unawaited(ReviewPrompt.noteCoreAction());
    _name.clear();
    _lat.clear();
    _lon.clear();
    FocusScope.of(context).unfocus();
    dsToast(context, tr(zh: '已保存在这台手机上', en: 'Saved on this device', zht: '已儲存在這台手機上', ja: 'この端末に保存しました', ko: '이 기기에 저장됨', de: 'Auf diesem Gerät gespeichert', fr: 'Enregistré sur cet appareil', es: 'Guardado en este dispositivo', pt: 'Salvo neste aparelho', it: 'Salvato su questo dispositivo'));
    widget.onDone();
  }

  Future<void> _rename(SavedLocation s) async {
    final ctrl = TextEditingController(text: s.name);
    final name = await dsSheet<String>(
      context,
      title: tr(zh: '重命名机位', en: 'Rename spot', zht: '重新命名機位', ja: 'スポット名を変更', ko: '촬영지 이름 변경', de: 'Spot umbenennen', fr: 'Renommer le spot', es: 'Renombrar lugar', pt: 'Renomear local', it: 'Rinomina punto'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DsField(label: tr(zh: '机位名称', en: 'Place name', zht: '機位名稱', ja: '場所の名前', ko: '장소 이름', de: 'Ortsname', fr: 'Nom du lieu', es: 'Nombre del lugar', pt: 'Nome do local', it: 'Nome del luogo'), controller: ctrl, autofocus: true, onSubmitted: (v) => Navigator.pop(ctx, v)),
        const SizedBox(height: 16),
        DsButton(label: tr(zh: '保存', en: 'Save', zht: '儲存', ja: '保存', ko: '저장', de: 'Speichern', fr: 'Enregistrer', es: 'Guardar', pt: 'Salvar', it: 'Salva'), onPressed: () => Navigator.pop(ctx, ctrl.text)),
      ]),
    );
    if (name != null) store.renameSaved(s, name);
  }

  Future<void> _delete(SavedLocation s) async {
    final c = DsColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(zh: '删除「${s.name}」？', en: 'Delete “${s.name}”?', zht: '刪除「${s.name}」？', ja: '「${s.name}」を削除しますか？', ko: '“${s.name}”을(를) 삭제할까요?', de: '„${s.name}“ löschen?', fr: 'Supprimer « ${s.name} » ?', es: '¿Eliminar «${s.name}»?', pt: 'Excluir “${s.name}”?', it: 'Eliminare “${s.name}”?')),
        content: Text(tr(zh: '只删除这个保存的机位，不影响别的。', en: 'Only this saved spot is removed.', zht: '只刪除這個儲存的機位，不影響其他。', ja: '保存したこのスポットだけを削除します。', ko: '저장된 이 촬영지만 삭제됩니다.', de: 'Nur dieser gespeicherte Spot wird entfernt.', fr: 'Seul ce spot enregistré est supprimé.', es: 'Solo se elimina este lugar guardado.', pt: 'Só este local salvo será removido.', it: 'Viene rimosso solo questo punto salvato.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(zh: '保留', en: 'Keep', zht: '保留', ja: '残す', ko: '유지', de: 'Behalten', fr: 'Garder', es: 'Conservar', pt: 'Manter', it: 'Mantieni'), style: sys(16, FontWeight.w600, color: c.ink))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Excluir', it: 'Elimina'), style: sys(16, FontWeight.w600, color: c.danger))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final at = store.deleteSaved(s);
    dsToast(context, tr(zh: '已删除「${s.name}」', en: 'Deleted “${s.name}”', zht: '已刪除「${s.name}」', ja: '「${s.name}」を削除しました', ko: '“${s.name}” 삭제됨', de: '„${s.name}“ gelöscht', fr: '« ${s.name} » supprimé', es: '«${s.name}» eliminado', pt: '“${s.name}” excluído', it: '“${s.name}” eliminato'),
        action: tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '元に戻す', ko: '실행 취소', de: 'Rückgängig', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla'), onAction: () => store.restoreSaved(s, at), long: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final limit = store.atSavedLimit;
        return Column(children: [
          SizedBox(
            height: 56,
            child: Center(child: Text(tr(zh: '拍摄机位', en: 'Shooting spots', zht: '拍攝機位', ja: '撮影スポット', ko: '촬영지', de: 'Foto-Spots', fr: 'Spots photo', es: 'Lugares de foto', pt: 'Locais de foto', it: 'Punti di scatto'), style: sys(17, FontWeight.w600, color: c.ink))),
          ),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                DsButton(
                  secondary: true,
                  label: _locating ? tr(zh: '定位中…', en: 'Locating…', zht: '定位中…', ja: '測位中…', ko: '위치 찾는 중…', de: 'Standort wird ermittelt …', fr: 'Localisation…', es: 'Localizando…', pt: 'Localizando…', it: 'Localizzazione…') : tr(zh: '使用当前位置', en: 'Use current location', zht: '使用目前位置', ja: '現在地を使う', ko: '현재 위치 사용', de: 'Aktuellen Standort verwenden', fr: 'Utiliser ma position', es: 'Usar ubicación actual', pt: 'Usar localização atual', it: 'Usa posizione attuale'),
                  icon: Icons.location_on_outlined,
                  onPressed: _locating ? null : _useCurrent,
                ),
                const SizedBox(height: 22),
                Row(children: [
                  Expanded(child: Text(tr(zh: '保存的机位', en: 'Saved spots', zht: '儲存的機位', ja: '保存したスポット', ko: '저장된 촬영지', de: 'Gespeicherte Spots', fr: 'Spots enregistrés', es: 'Lugares guardados', pt: 'Locais salvos', it: 'Punti salvati'), style: display(19, FontWeight.w600, color: c.ink))),
                  if (!store.pro)
                    Text(tr(zh: '${store.saved.length} / ${LocationStore.freeSavedLimit} 免费', en: '${store.saved.length} of ${LocationStore.freeSavedLimit} free', zht: '${store.saved.length} / ${LocationStore.freeSavedLimit} 免費', ja: '${store.saved.length} / ${LocationStore.freeSavedLimit}（無料）', ko: '${store.saved.length} / ${LocationStore.freeSavedLimit} 무료', de: '${store.saved.length} von ${LocationStore.freeSavedLimit} gratis', fr: '${store.saved.length} sur ${LocationStore.freeSavedLimit} gratuit', es: '${store.saved.length} de ${LocationStore.freeSavedLimit} gratis', pt: '${store.saved.length} de ${LocationStore.freeSavedLimit} grátis', it: '${store.saved.length} di ${LocationStore.freeSavedLimit} gratis'), style: sys(12, FontWeight.w400, color: c.muted)),
                ]),
                const SizedBox(height: 6),
                if (store.saved.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(tr(zh: '还没有保存的机位。', en: 'No saved spots yet.', zht: '還沒有儲存的機位。', ja: '保存したスポットはまだありません。', ko: '아직 저장된 촬영지가 없습니다.', de: 'Noch keine gespeicherten Spots.', fr: 'Aucun spot enregistré pour l’instant.', es: 'Aún no hay lugares guardados.', pt: 'Nenhum local salvo ainda.', it: 'Ancora nessun punto salvato.'), style: sys(14, FontWeight.w400, color: c.muted)),
                  ),
                for (final s in store.saved) _spot(c, s),
                const SizedBox(height: 24),
                Text(tr(zh: '添加拍摄机位', en: 'Add a shooting spot', zht: '新增拍攝機位', ja: '撮影スポットを追加', ko: '촬영지 추가', de: 'Spot hinzufügen', fr: 'Ajouter un spot', es: 'Añadir un lugar', pt: 'Adicionar um local', it: 'Aggiungi un punto'), style: display(19, FontWeight.w600, color: c.ink)),
                const SizedBox(height: 12),
                DsField(label: tr(zh: '机位名称', en: 'Place name', zht: '機位名稱', ja: '場所の名前', ko: '장소 이름', de: 'Ortsname', fr: 'Nom du lieu', es: 'Nombre del lugar', pt: 'Nome do local', it: 'Nome del luogo'), controller: _name, error: _nameErr, textInputAction: TextInputAction.next),
                const SizedBox(height: 10),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: DsField(
                      label: tr(zh: '纬度', en: 'Latitude', zht: '緯度', ja: '緯度', ko: '위도', de: 'Breite', fr: 'Latitude', es: 'Latitud', pt: 'Latitude', it: 'Latitudine'),
                      controller: _lat,
                      error: _latErr,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DsField(
                      label: tr(zh: '经度', en: 'Longitude', zht: '經度', ja: '経度', ko: '경도', de: 'Länge', fr: 'Longitude', es: 'Longitud', pt: 'Longitude', it: 'Longitudine'),
                      controller: _lon,
                      error: _lonErr,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    ),
                  ),
                ]),
                const SizedBox(height: 10),
                Text(tr(zh: '输入坐标，或用手机的当前位置。所有数据只存在这台手机上。', en: 'Enter coordinates or use the phone’s current position. Everything is stored on this device.', zht: '輸入座標，或用手機的目前位置。所有資料只存在這台手機上。', ja: '座標を入力するか、現在地を使います。すべてこの端末に保存されます。', ko: '좌표를 입력하거나 휴대폰의 현재 위치를 사용하세요. 모든 데이터는 이 기기에 저장됩니다.', de: 'Gib Koordinaten ein oder nutze die aktuelle Position. Alles bleibt auf diesem Gerät.', fr: 'Saisissez des coordonnées ou utilisez la position actuelle. Tout reste sur cet appareil.', es: 'Escribe coordenadas o usa la posición actual del teléfono. Todo se guarda en este dispositivo.', pt: 'Digite as coordenadas ou use a posição atual do celular. Tudo fica neste aparelho.', it: 'Inserisci le coordinate o usa la posizione attuale. Tutto resta su questo dispositivo.'),
                    style: sys(12, FontWeight.w400, color: c.muted)),
                if (limit) ...[
                  const SizedBox(height: 14),
                  DsNote(
                    icon: Icons.lock_outline,
                    text: tr(zh: 'Pro 取消保存机位的数量限制。当前机位照常可用。', en: 'Pro removes the saved-spot limit. Your current spot will remain available.', zht: 'Pro 取消儲存機位的數量限制。目前的機位照常可用。', ja: 'Pro なら保存数の上限がなくなります。今のスポットはそのまま使えます。', ko: 'Pro는 저장 개수 제한을 없앱니다. 현재 촬영지는 그대로 사용할 수 있습니다.', de: 'Pro hebt das Spot-Limit auf. Dein aktueller Spot bleibt verfügbar.', fr: 'Pro supprime la limite de spots. Votre spot actuel reste disponible.', es: 'Pro quita el límite de lugares. Tu lugar actual sigue disponible.', pt: 'O Pro tira o limite de locais. Seu local atual continua disponível.', it: 'Pro toglie il limite di punti. Il punto attuale resta disponibile.'),
                  ),
                ],
                const SizedBox(height: 14),
                DsButton(label: limit ? tr(zh: '用 Pro 保存机位', en: 'Save spot with Pro', zht: '用 Pro 儲存機位', ja: 'Pro で保存', ko: 'Pro로 저장', de: 'Mit Pro speichern', fr: 'Enregistrer avec Pro', es: 'Guardar con Pro', pt: 'Salvar com Pro', it: 'Salva con Pro') : tr(zh: '保存机位', en: 'Save spot', zht: '儲存機位', ja: 'スポットを保存', ko: '촬영지 저장', de: 'Spot speichern', fr: 'Enregistrer le spot', es: 'Guardar lugar', pt: 'Salvar local', it: 'Salva punto'), onPressed: _save),
              ],
            ),
          ),
        ]);
      },
    );
  }

  Widget _spot(DsColors c, SavedLocation s) {
    final selected = store.activeLat == s.lat && store.activeLon == s.lon && store.activeName == s.name;
    return Container(
      padding: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Column(children: [
        Semantics(
          button: true,
          selected: selected,
          child: InkWell(
            onTap: () {
              store.selectSaved(s);
              widget.onDone();
            },
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.name, style: sys(15, FontWeight.w600, color: c.ink)),
                  Text(coordPair(s.lat, s.lon), style: display(12, FontWeight.w400, color: c.muted, tabular: true)),
                ]),
              ),
              if (selected) ...[
                Text(tr(zh: '已选', en: 'Selected', zht: '已選', ja: '選択中', ko: '선택됨', de: 'Ausgewählt', fr: 'Sélectionné', es: 'Seleccionado', pt: 'Selecionado', it: 'Selezionato'), style: sys(13, FontWeight.w400, color: c.ink)),
                const SizedBox(width: 6),
                Icon(Icons.check, size: 18, color: c.ink),
              ],
            ]),
          ),
        ),
        Row(children: [
          Transform.translate(
            offset: const Offset(-6, 0),
            child: DsLink(label: tr(zh: '重命名', en: 'Rename', zht: '重新命名', ja: '名前を変更', ko: '이름 변경', de: 'Umbenennen', fr: 'Renommer', es: 'Renombrar', pt: 'Renomear', it: 'Rinomina'), icon: Icons.edit_outlined, color: c.ink, onPressed: () => _rename(s)),
          ),
          const Spacer(),
          DsLink(label: tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Excluir', it: 'Elimina'), icon: Icons.delete_outline, color: c.ink, onPressed: () => _delete(s)),
        ]),
      ]),
    );
  }
}
