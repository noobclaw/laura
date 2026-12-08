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
      if (_name.text.trim().isEmpty) _name.text = tr(zh: '当前位置', en: 'Current location');
      await widget.store.setSite(ObserverSite(
        latitude: fix.lat,
        longitude: fix.lon,
        altitudeKm: fix.altKm.clamp(-0.5, 9.0),
        magneticDeclinationDeg: _num(_decl) ?? 0,
        name: _name.text.trim(),
      ));
      if (mounted) dsToast(context, tr(zh: '观测点已更新', en: 'Observing site updated'));
    } on LocationFailure catch (e) {
      if (!mounted) return;
      final (String? label, VoidCallback? act) = switch (e.kind) {
        LocationFailureKind.deniedForever => (tr(zh: '去设置', en: 'Settings'), () => Geolocator.openAppSettings()),
        LocationFailureKind.serviceOff => (tr(zh: '定位设置', en: 'Location settings'), () => Geolocator.openLocationSettings()),
        LocationFailureKind.denied => (tr(zh: '重新申请', en: 'Ask again'), () => _gps()),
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
      _latErr = lat == null || lat.abs() > 90 ? tr(zh: '纬度要在 −90 到 90 之间。', en: 'Latitude must be between −90 and 90.') : null;
      _lonErr = lon == null || lon.abs() > 180 ? tr(zh: '经度要在 −180 到 180 之间。', en: 'Longitude must be between −180 and 180.') : null;
      _declErr = decl == null || decl.abs() > 90 ? tr(zh: '填 −90 到 90 之间的数，东偏为正；不知道就留空。', en: 'Use a number from −90 to 90, east positive, or leave it blank.') : null;
    });
    if (_latErr != null || _lonErr != null || _declErr != null) return;
    await widget.store.setSite(ObserverSite(
      latitude: lat!,
      longitude: lon!,
      magneticDeclinationDeg: decl!,
      name: _name.text.trim().isEmpty ? tr(zh: '手动输入', en: 'Entered manually') : _name.text.trim(),
    ));
    if (!mounted) return;
    dsToast(context, tr(zh: '观测点已更新', en: 'Observing site updated'));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    const numKb = TextInputType.numberWithOptions(decimal: true, signed: true);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '观测点', en: 'Observing site')),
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
                  label: _locating ? tr(zh: '定位中…', en: 'Locating…') : tr(zh: '使用 GPS 位置', en: 'Use GPS location'),
                  icon: Icons.location_on_outlined,
                  onPressed: _locating ? null : _gps,
                ),
                const SizedBox(height: 24),
                Row(children: [
                  Expanded(child: Text(tr(zh: '坐标', en: 'Coordinates'), style: display(19, FontWeight.w700, color: c.ink))),
                  Text(tr(zh: '十进制度', en: 'Decimal degrees'), style: sys(12, FontWeight.w400, color: c.muted)),
                ]),
                const SizedBox(height: 12),
                DsField(label: tr(zh: '观测点名称', en: 'Site name'), controller: _name, textInputAction: TextInputAction.next),
                const SizedBox(height: 10),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: DsField(label: tr(zh: '纬度', en: 'Latitude'), controller: _lat, error: _latErr, keyboardType: numKb)),
                  const SizedBox(width: 10),
                  Expanded(child: DsField(label: tr(zh: '经度', en: 'Longitude'), controller: _lon, error: _lonErr, keyboardType: numKb)),
                ]),
                const SizedBox(height: 10),
                DsField(label: tr(zh: '磁偏角（可选）', en: 'Magnetic declination (optional)'), controller: _decl, error: _declErr, keyboardType: numKb),
                const SizedBox(height: 8),
                Text(
                  tr(zh: '东偏为正。不知道就留空，指向页会说明它的参照。', en: 'East is positive. Leave blank if unknown; the pointing view will explain the reference.'),
                  style: sys(12, FontWeight.w400, color: c.muted),
                ),
                const SizedBox(height: 18),
                DsNote(text: tr(zh: '坐标和轨道数据都只存在你的手机上。只有你点「使用 GPS 位置」时才会请求定位。', en: 'Coordinates and orbit data stay on your phone. GPS is requested only when you use it.')),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: DsButton(label: tr(zh: '使用这个观测点', en: 'Use this observing site'), onPressed: _apply),
          ),
        ]),
      ),
    );
  }
}
