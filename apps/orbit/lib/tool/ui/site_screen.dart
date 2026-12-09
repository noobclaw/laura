import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/l10n.dart';
import '../models.dart';
import '../sensors.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';

/// Where you watch from: GPS once, or a name plus latitude / longitude and an
/// optional magnetic declination. Bad values get field errors, never a clamp.
class SiteScreen extends StatefulWidget {
  const SiteScreen({super.key, required this.store});
  final OrbitStore store;

  @override
  State<SiteScreen> createState() => _SiteScreenState();
}

class _SiteScreenState extends State<SiteScreen> {
  late final _name = TextEditingController(text: widget.store.site?.name ?? '');
  late final _lat = TextEditingController(text: widget.store.site?.latitude.toStringAsFixed(4) ?? '');
  late final _lon = TextEditingController(text: widget.store.site?.longitude.toStringAsFixed(4) ?? '');
  late final _decl = TextEditingController(
      text: (widget.store.site?.magneticDeclinationDeg ?? 0) == 0 ? '' : widget.store.site!.magneticDeclinationDeg.toStringAsFixed(1));
  String? _latErr, _lonErr, _declErr;
  bool _locating = false;

  @override
  void dispose() {
    _name.dispose();
    _lat.dispose();
    _lon.dispose();
    _decl.dispose();
    super.dispose();
  }

  double? _num(TextEditingController c) => double.tryParse(c.text.trim().replaceAll('−', '-'));

  Future<void> _gps() async {
    setState(() => _locating = true);
    try {
      final fix = await SensorHub.currentFix();
      if (!mounted) return;
      _lat.text = fix.lat.toStringAsFixed(4);
      _lon.text = fix.lon.toStringAsFixed(4);
      if (_name.text.trim().isEmpty) _name.text = tr(zh: '当前位置', en: 'Current location', zht: '目前位置', ja: '現在地', ko: '현재 위치', de: 'Aktueller Standort', fr: 'Position actuelle', es: 'Ubicación actual', pt: 'Local atual', it: 'Posizione attuale');
      await widget.store.setSite(ObserverSite(
        latitude: fix.lat,
        longitude: fix.lon,
        altitudeKm: fix.altKm.clamp(-0.5, 9.0),
        magneticDeclinationDeg: _num(_decl) ?? 0,
        name: _name.text.trim(),
      ));
      if (mounted) dsToast(context, tr(zh: '观测点已更新', en: 'Observing site updated', zht: '觀測點已更新', ja: '観測地を更新しました', ko: '관측지를 업데이트했습니다', de: 'Standort aktualisiert', fr: 'Lieu mis à jour', es: 'Lugar actualizado', pt: 'Local atualizado', it: 'Luogo aggiornato'));
    } on LocationFailure catch (e) {
      if (!mounted) return;
      final (String? label, VoidCallback? act) = switch (e.kind) {
        LocationFailureKind.deniedForever => (tr(zh: '去设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'), () => Geolocator.openAppSettings()),
        LocationFailureKind.serviceOff => (tr(zh: '定位设置', en: 'Location settings', zht: '定位設定', ja: '位置情報の設定', ko: '위치 설정', de: 'Ortungsdienste', fr: 'Localisation', es: 'Ubicación', pt: 'Localização', it: 'Localizzazione'), () => Geolocator.openLocationSettings()),
        LocationFailureKind.denied => (tr(zh: '重新申请', en: 'Ask again', zht: '重新請求', ja: 'もう一度許可を求める', ko: '다시 요청', de: 'Erneut fragen', fr: 'Redemander', es: 'Volver a pedir', pt: 'Pedir de novo', it: 'Chiedi di nuovo'), () => _gps()),
        LocationFailureKind.other => (null, null),
      };
      dsToast(context, e.message, long: true, action: label, onAction: act);
    } catch (e) {
      if (mounted) dsToast(context, '$e', long: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _apply() async {
    final lat = _num(_lat), lon = _num(_lon);
    final declText = _decl.text.trim();
    final decl = declText.isEmpty ? 0.0 : _num(_decl);
    setState(() {
      _latErr = lat == null || lat.abs() > 90 ? tr(zh: '纬度要在 −90 到 90 之间。', en: 'Latitude must be between −90 and 90.', zht: '緯度要在 −90 到 90 之間。', ja: '緯度は −90〜90 の範囲で入力してください。', ko: '위도는 −90에서 90 사이여야 합니다.', de: 'Der Breitengrad muss zwischen −90 und 90 liegen.', fr: 'La latitude doit être comprise entre −90 et 90.', es: 'La latitud debe estar entre −90 y 90.', pt: 'A latitude deve estar entre −90 e 90.', it: 'La latitudine deve essere tra −90 e 90.') : null;
      _lonErr = lon == null || lon.abs() > 180 ? tr(zh: '经度要在 −180 到 180 之间。', en: 'Longitude must be between −180 and 180.', zht: '經度要在 −180 到 180 之間。', ja: '経度は −180〜180 の範囲で入力してください。', ko: '경도는 −180에서 180 사이여야 합니다.', de: 'Der Längengrad muss zwischen −180 und 180 liegen.', fr: 'La longitude doit être comprise entre −180 et 180.', es: 'La longitud debe estar entre −180 y 180.', pt: 'A longitude deve estar entre −180 e 180.', it: 'La longitudine deve essere tra −180 e 180.') : null;
      _declErr = decl == null || decl.abs() > 90 ? tr(zh: '填 −90 到 90 之间的数，东偏为正；不知道就留空。', en: 'Use a number from −90 to 90, east positive, or leave it blank.', zht: '填 −90 到 90 之間的數，東偏為正；不知道就留空。', ja: '−90〜90 の数値(東偏が正)を入れるか、空欄のままにしてください。', ko: '−90~90 사이 숫자(동편이 양수)를 넣거나 비워 두세요.', de: 'Zahl von −90 bis 90 (Ost positiv) oder leer lassen.', fr: 'Un nombre de −90 à 90 (est positif), ou laissez vide.', es: 'Un número de −90 a 90 (este positivo) o déjalo vacío.', pt: 'Um número de −90 a 90 (leste positivo) ou deixe em branco.', it: 'Un numero da −90 a 90 (est positivo) oppure lascia vuoto.') : null;
    });
    if (_latErr != null || _lonErr != null || _declErr != null) return;
    await widget.store.setSite(ObserverSite(
      latitude: lat!,
      longitude: lon!,
      magneticDeclinationDeg: decl!,
      name: _name.text.trim().isEmpty ? tr(zh: '手动输入', en: 'Entered manually', zht: '手動輸入', ja: '手入力', ko: '직접 입력', de: 'Manuell eingegeben', fr: 'Saisi à la main', es: 'Introducido a mano', pt: 'Digitado manualmente', it: 'Inserito a mano') : _name.text.trim(),
    ));
    if (!mounted) return;
    dsToast(context, tr(zh: '观测点已更新', en: 'Observing site updated', zht: '觀測點已更新', ja: '観測地を更新しました', ko: '관측지를 업데이트했습니다', de: 'Standort aktualisiert', fr: 'Lieu mis à jour', es: 'Lugar actualizado', pt: 'Local atualizado', it: 'Luogo aggiornato'));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    const numKb = TextInputType.numberWithOptions(decimal: true, signed: true);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '观测点', en: 'Observing site', zht: '觀測點', ja: '観測地', ko: '관측지', de: 'Beobachtungsort', fr: 'Lieu d’observation', es: 'Lugar de observación', pt: 'Local de observação', it: 'Luogo di osservazione')),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                DsButton(
                  secondary: true,
                  label: _locating ? tr(zh: '定位中…', en: 'Locating…', zht: '定位中…', ja: '位置を取得中…', ko: '위치 확인 중…', de: 'Ortung läuft …', fr: 'Localisation…', es: 'Localizando…', pt: 'Localizando…', it: 'Localizzazione…') : tr(zh: '使用 GPS 位置', en: 'Use GPS location', zht: '使用 GPS 位置', ja: 'GPS の位置を使う', ko: 'GPS 위치 사용', de: 'GPS-Standort verwenden', fr: 'Utiliser le GPS', es: 'Usar ubicación GPS', pt: 'Usar localização GPS', it: 'Usa posizione GPS'),
                  icon: Icons.location_on_outlined,
                  onPressed: _locating ? null : _gps,
                ),
                const SizedBox(height: 24),
                Row(children: [
                  Expanded(child: Text(tr(zh: '坐标', en: 'Coordinates', zht: '座標', ja: '座標', ko: '좌표', de: 'Koordinaten', fr: 'Coordonnées', es: 'Coordenadas', pt: 'Coordenadas', it: 'Coordinate'), style: display(19, FontWeight.w700, color: c.ink))),
                  Text(tr(zh: '十进制度', en: 'Decimal degrees', zht: '十進位度數', ja: '10 進数の度', ko: '십진수 도', de: 'Dezimalgrad', fr: 'Degrés décimaux', es: 'Grados decimales', pt: 'Graus decimais', it: 'Gradi decimali'), style: sys(12, FontWeight.w400, color: c.muted)),
                ]),
                const SizedBox(height: 12),
                DsField(label: tr(zh: '观测点名称', en: 'Site name', zht: '觀測點名稱', ja: '観測地の名前', ko: '관측지 이름', de: 'Name des Standorts', fr: 'Nom du lieu', es: 'Nombre del lugar', pt: 'Nome do local', it: 'Nome del luogo'), controller: _name, textInputAction: TextInputAction.next),
                const SizedBox(height: 10),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: DsField(label: tr(zh: '纬度', en: 'Latitude', zht: '緯度', ja: '緯度', ko: '위도', de: 'Breitengrad', fr: 'Latitude', es: 'Latitud', pt: 'Latitude', it: 'Latitudine'), controller: _lat, error: _latErr, keyboardType: numKb)),
                  const SizedBox(width: 10),
                  Expanded(child: DsField(label: tr(zh: '经度', en: 'Longitude', zht: '經度', ja: '経度', ko: '경도', de: 'Längengrad', fr: 'Longitude', es: 'Longitud', pt: 'Longitude', it: 'Longitudine'), controller: _lon, error: _lonErr, keyboardType: numKb)),
                ]),
                const SizedBox(height: 10),
                DsField(label: tr(zh: '磁偏角（可选）', en: 'Magnetic declination (optional)', zht: '磁偏角（選填）', ja: '磁気偏角(任意)', ko: '자기 편각(선택)', de: 'Missweisung (optional)', fr: 'Déclinaison magnétique (facultatif)', es: 'Declinación magnética (opcional)', pt: 'Declinação magnética (opcional)', it: 'Declinazione magnetica (facoltativa)'), controller: _decl, error: _declErr, keyboardType: numKb),
                const SizedBox(height: 8),
                Text(
                  tr(zh: '东偏为正。不知道就留空，指向页会说明它的参照。', en: 'East is positive. Leave blank if unknown; the pointing view will explain the reference.', zht: '東偏為正。不知道就留空，指向頁會說明它的參照。', ja: '東が正です。わからなければ空欄で構いません。方向合わせの画面で基準を説明します。', ko: '동쪽이 양수입니다. 모르면 비워 두세요. 방향 화면에서 기준을 알려 줍니다.', de: 'Ost ist positiv. Leer lassen, wenn unbekannt; die Ausrichtungsansicht erklärt dann die Bezugsrichtung.', fr: 'L’est est positif. Laissez vide si vous ne savez pas ; l’écran de visée expliquera la référence.', es: 'El este es positivo. Déjalo vacío si no lo sabes; la vista de orientación explicará la referencia.', pt: 'Leste é positivo. Deixe em branco se não souber; a tela de direção explica a referência.', it: 'L’est è positivo. Lascia vuoto se non lo sai: la schermata di puntamento spiegherà il riferimento.'),
                  style: sys(12, FontWeight.w400, color: c.muted),
                ),
                const SizedBox(height: 18),
                DsNote(text: tr(zh: '坐标和轨道数据都只存在你的手机上。只有你点「使用 GPS 位置」时才会请求定位。', en: 'Coordinates and orbit data stay on your phone. GPS is requested only when you use it.', zht: '座標與軌道資料都只存在你的手機上。只有你點「使用 GPS 位置」時才會請求定位。', ja: '座標と軌道データはスマホの中だけに保存されます。位置情報は GPS を使うときだけ求めます。', ko: '좌표와 궤도 데이터는 휴대폰에만 저장됩니다. GPS는 사용할 때만 요청합니다.', de: 'Koordinaten und Bahndaten bleiben auf deinem Telefon. GPS wird nur abgefragt, wenn du es nutzt.', fr: 'Coordonnées et données orbitales restent sur votre téléphone. Le GPS n’est sollicité que si vous l’utilisez.', es: 'Las coordenadas y los datos orbitales se quedan en tu teléfono. El GPS solo se pide cuando lo usas.', pt: 'Coordenadas e dados orbitais ficam no seu celular. O GPS só é pedido quando você o usa.', it: 'Coordinate e dati orbitali restano sul telefono. Il GPS viene richiesto solo quando lo usi.')),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: DsButton(label: tr(zh: '使用这个观测点', en: 'Use this observing site', zht: '使用這個觀測點', ja: 'この観測地を使う', ko: '이 관측지 사용', de: 'Diesen Standort verwenden', fr: 'Utiliser ce lieu', es: 'Usar este lugar', pt: 'Usar este local', it: 'Usa questo luogo'), onPressed: _apply),
          ),
        ]),
      ),
    );
  }
}
