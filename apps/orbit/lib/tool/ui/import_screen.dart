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
        _result = tr(zh: '剪贴板是空的。', en: 'The clipboard is empty.');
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
        _result = tr(zh: '先粘贴一段轨道根数文本。', en: 'Paste some element-set text first.');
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
          en: 'All ${r.rejected} sets are deep-space objects (navigation or geostationary satellites). Their passes cannot be forecast here, so nothing was imported.',
        );
      } else if (r.parsed == 0) {
        _error = true;
        _result = tr(
          zh: '没认出任何轨道根数。每组三行：名称、以「1 」开头的一行、以「2 」开头的一行。',
          en: 'No element sets recognised. Each comes in threes: a name, a line starting “1 ”, a line starting “2 ”.',
        );
      } else {
        _error = false;
        // Line pairs that failed the checksum or format are dropped by the
        // parser; say how many instead of hiding them.
        final candidates = RegExp(r'^1 ', multiLine: true).allMatches(_text.text).length;
        final failed = (candidates - r.parsed - r.rejected).clamp(0, candidates);
        _result = [
          tr(zh: '${r.updated + r.added} 个已更新', en: '${r.updated + r.added} updated'),
          if (failed > 0) tr(zh: '$failed 组校验失败', en: '$failed failed the check'),
          if (r.added > 0) tr(zh: '其中新增 ${r.added}', en: '${r.added} new'),
          if (r.rejected > 0) tr(zh: '跳过 ${r.rejected} 个高轨目标', en: '${r.rejected} deep-space skipped'),
          if (r.needPro > 0) tr(zh: '${r.needPro} 个需要 Pro 才进入预报（已保存）', en: '${r.needPro} need Pro to enter the forecast (kept)'),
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
      appBar: DsTopBar(title: tr(zh: '更新轨道数据', en: 'Update orbital data'), close: true),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                Text(tr(zh: '粘贴一段 TLE。', en: 'Paste a TLE set.'), style: display(30, FontWeight.w700, color: c.ink)),
                const SizedBox(height: 6),
                Text(tr(zh: '每个目标一行名称加两行根数。全部在这台手机上解析。', en: 'One name line plus two element lines per target. All parsing happens on this device.'),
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
                        Expanded(child: Text(tr(zh: '轨道根数 · TLE 文本', en: 'Orbital elements · TLE text'), style: sys(12, FontWeight.w500, color: c.muted))),
                        DsLink(label: tr(zh: '粘贴', en: 'Paste'), icon: Icons.content_paste, onPressed: _paste),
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
                    Text(tr(zh: '保留上一份有效数据', en: 'Keep the last valid data'), style: display(18, FontWeight.w700, color: c.ink)),
                    const SizedBox(height: 6),
                    Text(
                      tr(zh: '校验失败的那一组不会替换它原有的轨道。改好那一行再导入即可。', en: 'A set that fails its checks never replaces the orbit it would update. Fix the line and import again.'),
                      style: sys(13, FontWeight.w400, height: 19, color: c.muted),
                    ),
                  ]),
                ),
                const SizedBox(height: 22),
                Text(tr(zh: '数据来源', en: 'Source URL'), style: display(18, FontWeight.w700, color: c.ink)),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: c.paper, borderRadius: BorderRadius.circular(DsRadius.control), border: Border.all(color: c.line)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr(zh: '你的来源 · 只复制，不会自动抓取', en: 'Your source · copied, not fetched automatically'), style: sys(11, FontWeight.w400, color: c.muted)),
                    const SizedBox(height: 4),
                    SelectableText(sourceUrl, style: sys(13, FontWeight.w400, color: c.ink)),
                  ]),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: DsLink(
                    label: tr(zh: '复制来源链接', en: 'Copy source URL'),
                    icon: Icons.copy_outlined,
                    onPressed: () async {
                      await Clipboard.setData(const ClipboardData(text: sourceUrl));
                      if (context.mounted) dsToast(context, tr(zh: '已复制链接', en: 'Link copied'));
                    },
                  ),
                ),
                if (widget.store.importedTleText.trim().isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: DsLink(
                      label: tr(zh: '清除导入的数据，回到内置快照', en: 'Clear imported data and use the bundled snapshot'),
                      icon: Icons.restart_alt,
                      color: c.muted,
                      onPressed: () async {
                        final ok = await dsSheet<bool>(
                          context,
                          title: tr(zh: '清除导入的数据?', en: 'Clear imported data?'),
                          builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Text(tr(zh: '粘贴导入的轨道根数会被删除,预报改回使用内置快照。', en: 'Pasted orbital elements are removed and forecasts use the bundled snapshot again.'),
                                style: sys(15, FontWeight.w400, height: 21, color: c.muted)),
                            const SizedBox(height: 20),
                            DsButton(label: tr(zh: '清除', en: 'Clear'), danger: true, secondary: true, onPressed: () => Navigator.pop(ctx, true)),
                            const SizedBox(height: 10),
                            DsButton(label: tr(zh: '保留', en: 'Keep'), onPressed: () => Navigator.pop(ctx, false)),
                          ]),
                        );
                        if (ok != true || !mounted) return;
                        await widget.store.clearImportedTle();
                        if (!mounted) return;
                        setState(() {
                          _error = false;
                          _result = tr(zh: '已清除导入的数据。', en: 'Imported data cleared.');
                        });
                      },
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: DsButton(label: tr(zh: '检查并导入', en: 'Check and import'), onPressed: _import),
          ),
        ]),
      ),
    );
  }
}
