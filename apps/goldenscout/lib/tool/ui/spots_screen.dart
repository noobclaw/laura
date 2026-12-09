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
        dsToast(context, tr(zh: '已使用你的当前位置', en: 'Using your current location'));
        widget.onDone();
      }
    } on LocationFailure catch (e) {
      if (!mounted) return;
      final (label, action) = switch (e.kind) {
        LocationFailureKind.deniedForever => (tr(zh: '去设置', en: 'Settings'), SensorHub.openAppSettings),
        LocationFailureKind.serviceOff => (tr(zh: '打开定位', en: 'Turn on'), SensorHub.openLocationSettings),
        LocationFailureKind.denied => (tr(zh: '重新申请', en: 'Ask again'), () async => _useCurrent()),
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
          reason: tr(zh: '免费版可保存一个机位。Pro 不限数量，当前的机位照常可用。', en: 'The free plan keeps one saved spot. Pro removes the limit; your current spot remains available.'));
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
      _nameErr = name.isEmpty ? tr(zh: '给机位起个名字，比如「贝克海滩」。', en: 'Add a name, like “Baker Beach”.') : null;
      _latErr = lat == null || lat < -90 || lat > 90 ? tr(zh: '纬度要在 −90 到 90 之间。', en: 'Latitude must be between −90 and 90.') : null;
      _lonErr = lon == null || lon < -180 || lon > 180 ? tr(zh: '经度要在 −180 到 180 之间。', en: 'Longitude must be between −180 and 180.') : null;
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
    dsToast(context, tr(zh: '已保存在这台手机上', en: 'Saved on this device'));
    widget.onDone();
  }

  Future<void> _rename(SavedLocation s) async {
    final ctrl = TextEditingController(text: s.name);
    final name = await dsSheet<String>(
      context,
      title: tr(zh: '重命名机位', en: 'Rename spot'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DsField(label: tr(zh: '机位名称', en: 'Place name'), controller: ctrl, autofocus: true, onSubmitted: (v) => Navigator.pop(ctx, v)),
        const SizedBox(height: 16),
        DsButton(label: tr(zh: '保存', en: 'Save'), onPressed: () => Navigator.pop(ctx, ctrl.text)),
      ]),
    );
    if (name != null) store.renameSaved(s, name);
  }

  Future<void> _delete(SavedLocation s) async {
    final c = DsColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(zh: '删除「${s.name}」？', en: 'Delete “${s.name}”?')),
        content: Text(tr(zh: '只删除这个保存的机位，不影响别的。', en: 'Only this saved spot is removed.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(zh: '保留', en: 'Keep'), style: sys(16, FontWeight.w600, color: c.ink))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr(zh: '删除', en: 'Delete'), style: sys(16, FontWeight.w600, color: c.danger))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final at = store.deleteSaved(s);
    dsToast(context, tr(zh: '已删除「${s.name}」', en: 'Deleted “${s.name}”'),
        action: tr(zh: '撤销', en: 'Undo'), onAction: () => store.restoreSaved(s, at), long: true);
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
            child: Center(child: Text(tr(zh: '拍摄机位', en: 'Shooting spots'), style: sys(17, FontWeight.w600, color: c.ink))),
          ),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                DsButton(
                  secondary: true,
                  label: _locating ? tr(zh: '定位中…', en: 'Locating…') : tr(zh: '使用当前位置', en: 'Use current location'),
                  icon: Icons.location_on_outlined,
                  onPressed: _locating ? null : _useCurrent,
                ),
                const SizedBox(height: 22),
                Row(children: [
                  Expanded(child: Text(tr(zh: '保存的机位', en: 'Saved spots'), style: display(19, FontWeight.w600, color: c.ink))),
                  if (!store.pro)
                    Text(tr(zh: '${store.saved.length} / ${LocationStore.freeSavedLimit} 免费', en: '${store.saved.length} of ${LocationStore.freeSavedLimit} free'), style: sys(12, FontWeight.w400, color: c.muted)),
                ]),
                const SizedBox(height: 6),
                if (store.saved.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(tr(zh: '还没有保存的机位。', en: 'No saved spots yet.'), style: sys(14, FontWeight.w400, color: c.muted)),
                  ),
                for (final s in store.saved) _spot(c, s),
                const SizedBox(height: 24),
                Text(tr(zh: '添加拍摄机位', en: 'Add a shooting spot'), style: display(19, FontWeight.w600, color: c.ink)),
                const SizedBox(height: 12),
                DsField(label: tr(zh: '机位名称', en: 'Place name'), controller: _name, error: _nameErr, textInputAction: TextInputAction.next),
                const SizedBox(height: 10),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: DsField(
                      label: tr(zh: '纬度', en: 'Latitude'),
                      controller: _lat,
                      error: _latErr,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DsField(
                      label: tr(zh: '经度', en: 'Longitude'),
                      controller: _lon,
                      error: _lonErr,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    ),
                  ),
                ]),
                const SizedBox(height: 10),
                Text(tr(zh: '输入坐标，或用手机的当前位置。所有数据只存在这台手机上。', en: 'Enter coordinates or use the phone’s current position. Everything is stored on this device.'),
                    style: sys(12, FontWeight.w400, color: c.muted)),
                if (limit) ...[
                  const SizedBox(height: 14),
                  DsNote(
                    icon: Icons.lock_outline,
                    text: tr(zh: 'Pro 取消保存机位的数量限制。当前机位照常可用。', en: 'Pro removes the saved-spot limit. Your current spot will remain available.'),
                  ),
                ],
                const SizedBox(height: 14),
                DsButton(label: limit ? tr(zh: '用 Pro 保存机位', en: 'Save spot with Pro') : tr(zh: '保存机位', en: 'Save spot'), onPressed: _save),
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
                  Text('${s.lat.toStringAsFixed(5)}, ${s.lon.toStringAsFixed(5)}', style: display(12, FontWeight.w400, color: c.muted, tabular: true)),
                ]),
              ),
              if (selected) ...[
                Text(tr(zh: '已选', en: 'Selected'), style: sys(13, FontWeight.w400, color: c.ink)),
                const SizedBox(width: 6),
                Icon(Icons.check, size: 18, color: c.ink),
              ],
            ]),
          ),
        ),
        Row(children: [
          Transform.translate(
            offset: const Offset(-6, 0),
            child: DsLink(label: tr(zh: '重命名', en: 'Rename'), icon: Icons.edit_outlined, color: c.ink, onPressed: () => _rename(s)),
          ),
          const Spacer(),
          DsLink(label: tr(zh: '删除', en: 'Delete'), icon: Icons.delete_outline, color: c.ink, onPressed: () => _delete(s)),
        ]),
      ]),
    );
  }
}
