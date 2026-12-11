// G8e feature acceptance for PicWorks: every user-facing feature, driven
// through the UI on the simulator, then checked against the real output
// (file format, pixel size, pixels, EXIF, persisted state) and against the
// wording on the result screen. Run by store-shots.yml with
// target=features_e2e_test.dart; one PASS/FAIL line per check, then
// "E2E SUMMARY:".
//
// FEATURES (from PLAN.md, store/listing.md, store-aso/spec.json and the UI)
//  F01 Home: six tool tiles open the matching tool.
//  F02 Compress by quality: smaller JPEG, same pixel size, "X saved." and
//      −% equal to an independent sum of the file sizes.
//  F03 Compress to a target size (500 KB): every output ≤ 500 KB.
//  F04 Compress "Keep photo info (EXIF)" off: GPS and camera make gone.
//  F05 Resize, longest side 1920: exactly 1920×1440 (independent maths).
//  F06 Resize by percent (50 %): half the pixel size.
//  F07 Resize by pixels, keep aspect (width 800): 800×600.
//  F08 Resize by pixels, stretch (800×800): 800×800.
//  F09 Resize never upscales by default; "Allow upscaling" does.
//  F10 Convert PNG → JPEG; JPEG → PNG (same pixels).
//  F11 Convert transparent PNG → JPEG: transparency filled with white, and
//      the row says so.
//  F12 HEIC import (Files-style HEIC) → JPEG working copy; HEIC → JPG
//      result says "HEIC → JPEG".
//  F13 Crop 1:1 applies to the whole batch (both photos square).
//  F14 Crop rotate +90° applies to the whole batch; pixels = rotated source.
//  F15 Crop flip horizontal: pixels = mirrored source.
//  F16 Crop: dragging the box changes only the photo on screen.
//  F17 Crop Reset clears the edit on every photo; with no edit the start
//      button is blocked (nothing would be cropped).
//  F18 Phone photos with EXIF orientation 6 are put upright before cropping.
//  F19 Remove metadata: banner counts photos with a location; output has no
//      EXIF/GPS and identical pixels (no recompression); row says how many
//      tags were removed.
//  F20 Watermark single, bottom-right, red: change only in the bottom-right,
//      and the changed pixels are red.
//  F21 Watermark tiled: change in all four quadrants.
//  F22 Result screen wording: every non-size tool names what it did and
//      never says "saved"; screenshot of every result screen.
//  F23 Compare screen: before/after opens from a result row, layout toggle,
//      size/pixel/format rows match the files.
//  F24 Stop after this one: the run stops early and says "cancelled".
//  F25 Free tier: 4 photos → 3 processed, the 4th row says why, and every
//      free gate (locked thumbnail, result link, WebP chip, Save preset,
//      Settings "Explore Pro") opens the paywall, never a purchase.
//  F26 Paywall: price, Unlock, Restore, Terms and Privacy pages.
//  F27 Pro (unlocked synthetically: no StoreKit sandbox on CI): whole batch
//      of 4, WebP export (real WebP file), watermark preset saved and
//      persisted, each tool remembers its last settings across a reload.
//  F28 Home "Last batch" describes the tool that ran (a crop is not "−X MB"),
//      also after a restart (persisted).
//  F29 Settings: Clear temporary files, Privacy policy, About, Restore
//      purchases gives visible feedback.
//  F30 Camera "Take photo" (untested on the simulator, see below).
//  F31 Dark mode: home and a result screen render (screenshots).
//  F32 Language switch in Settings: the whole app switches at once and back.
//
// NOT DRIVABLE HERE (said in the audit report): the system photo picker UI
// (its follow-up import step is exercised through ImageImporter.ingestPaths),
// Save to Photos (system permission alert), the share sheet, the StoreKit
// purchase sheet, the system review prompt and "Rate this app".
//
// Inputs are synthetic: an illustrative demo photo (demo_photo.dart) resized
// to camera-like sizes with camera-like EXIF/GPS written by package:image;
// a transparent PNG drawn here; a HEIC encoded by the system codec.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:picbox/core/branding.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:picbox/core/l10n.dart';
import 'package:picbox/main.dart' as app;
import 'package:picbox/tool/engine/picker.dart';
import 'package:picbox/tool/engine/resize_math.dart';
import 'package:picbox/tool/models.dart';
import 'package:picbox/tool/pro.dart';
import 'package:picbox/tool/store.dart';
import 'package:picbox/tool/ui/compress_screen.dart';
import 'package:picbox/tool/ui/convert_screen.dart';
import 'package:picbox/tool/ui/crop_screen.dart';
import 'package:picbox/tool/ui/metadata_screen.dart';
import 'package:picbox/tool/ui/resize_screen.dart';
import 'package:picbox/tool/ui/result_screen.dart';
import 'package:picbox/tool/ui/settings_screen.dart';
import 'package:picbox/tool/ui/watermark_screen.dart';
import 'package:picbox/tool/ui/widgets.dart';

import 'demo_photo.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');
// UI strings below go through the app's own tr(), so every SHOT_LANG value
// (en, zh, zht, ja, ko, de, fr, es, pt, it) finds the text the app shows.

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Wait (pumping) until [f] finds something, up to [seconds].
Future<bool> waitFor(WidgetTester t, Finder f, {int seconds = 20}) async {
  for (var i = 0; i < seconds * 10; i++) {
    if (f.evaluate().isNotEmpty) return true;
    await t.pump(const Duration(milliseconds: 100));
  }
  return f.evaluate().isNotEmpty;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('PicWorks: every feature does what it says', timeout: const Timeout(Duration(minutes: 45)), (t) async {
    await AppLanguage.set(lang);
    app.main();
    await settle(t, 3000);
    final store = app.tool.store;
    for (var i = 0; i < 50 && !store.loaded; i++) {
      await settle(t, 200);
    }

    final failures = <String>[];
    void check(bool ok, String what) {
      debugPrint('${ok ? 'PASS' : 'FAIL'} $what');
      if (!ok) failures.add(what);
    }

    // ---------------------------------------------------------------- inputs
    final dir = await getTemporaryDirectory();
    final base = img.decodeJpg(base64Decode(demoPhotoBase64))!;
    img.Image camera(int w, int h) {
      final m = img.copyResize(base, width: w, height: h, interpolation: img.Interpolation.cubic);
      m.exif.imageIfd['Make'] = img.IfdValueAscii('Apple');
      m.exif.imageIfd['Model'] = img.IfdValueAscii('iPhone 15');
      m.exif.imageIfd['DateTime'] = img.IfdValueAscii('2026:08:14 18:42:07');
      m.exif.gpsIfd[0x0001] = img.IfdValueAscii('N');
      m.exif.gpsIfd[0x0002] = _rat3(46, 1, 33, 1, 1800, 100);
      m.exif.gpsIfd[0x0003] = img.IfdValueAscii('E');
      m.exif.gpsIfd[0x0004] = _rat3(8, 1, 1, 1, 4200, 100);
      return m;
    }

    final big = camera(4000, 3000); // 12 MP camera-sized
    final bigJpg = img.encodeJpg(big, quality: 96);
    final mid = camera(2400, 1800);
    final midJpg = img.encodeJpg(mid, quality: 96);
    final midPix = img.decodeJpg(midJpg)!; // what the app decodes
    final small = img.copyResize(base, width: 1600, height: 1200);
    final smallPng = img.encodePng(small);
    // Transparent left half, opaque blue right half.
    final clear = img.Image(width: 800, height: 600, numChannels: 4);
    for (final p in clear) {
      if (p.x < 400) {
        p
          ..r = 0
          ..g = 0
          ..b = 0
          ..a = 0;
      } else {
        p
          ..r = 20
          ..g = 60
          ..b = 220
          ..a = 255;
      }
    }
    final clearPng = img.encodePng(clear);

    var seq = 0;
    Future<List<SourceImage>> files(String tag, List<int> bytes, int w, int h, ImageFormat f, {int n = 2}) async {
      final out = <SourceImage>[];
      for (var i = 0; i < n; i++) {
        final file = File('${dir.path}/${tag}_${seq++}.${f.extension}');
        await file.writeAsBytes(bytes, flush: true);
        out.add(SourceImage(
          id: '$tag${seq}_$i',
          path: file.path,
          name: 'IMG_${tag.toUpperCase()}_$i.${f.extension.toUpperCase()}',
          bytes: bytes.length,
          width: w,
          height: h,
          format: f,
        ));
      }
      return out;
    }

    Future<List<SourceImage>> bigs(String tag, {int n = 2}) => files(tag, bigJpg, 4000, 3000, ImageFormat.jpeg, n: n);
    Future<List<SourceImage>> mids(String tag, {int n = 2}) => files(tag, midJpg, 2400, 1800, ImageFormat.jpeg, n: n);

    NavigatorState nav() => t.state<NavigatorState>(find.byType(Navigator).first);

    Future<void> tapText(String s, {bool last = false}) async {
      final f = last ? find.text(s).last : find.text(s).first;
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await settle(t, 700);
    }

    Future<void> setSwitch(String label, bool value) async {
      final sw = find.descendant(of: find.widgetWithText(SwitchRow, label), matching: find.byType(Switch));
      await t.ensureVisible(sw.first);
      final cur = t.widget<Switch>(sw.first).value;
      if (cur != value) {
        await t.tap(sw.first);
        await settle(t, 500);
      }
    }

    Future<void> enterField(String label, String value) async {
      final f = find.widgetWithText(TextField, label);
      await t.ensureVisible(f.first);
      await t.enterText(f.first, value);
      await settle(t, 400);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t, 400);
    }

    bool paywallOpen() => find.byType(PaywallScreen).evaluate().isNotEmpty;
    Future<void> closePaywall() async {
      if (!paywallOpen()) return;
      await t.tap(find.descendant(of: find.byType(PaywallScreen), matching: find.byIcon(Icons.close)).first);
      await settle(t, 1000);
    }

    /// Open [page] with [src] pending, apply [edit], tap the start button and
    /// wait for the result screen. Returns this run's results (empty when no
    /// result screen appeared).
    Future<List<JobResult>> run(ToolKind kind, Widget page, List<SourceImage> src, String shot,
        {Future<void> Function()? edit, int? expectN, bool popAfter = true}) async {
      store.lastResults = null; // never judge a tool by the previous tool's files
      store.setPendingImages(src);
      nav().push(MaterialPageRoute(builder: (_) => page));
      await settle(t, 2500);
      if (edit != null) await edit();
      final n = expectN ?? (store.pro ? src.length : (src.length > kFreeBatchLimit ? kFreeBatchLimit : src.length));
      final action = ToolMeta.of(kind).action(n);
      final btn = find.text(action);
      check(btn.evaluate().isNotEmpty, '$shot: start button reads "$action"');
      if (btn.evaluate().isEmpty) {
        nav().popUntil((r) => r.isFirst);
        await settle(t);
        return const [];
      }
      // A notice left over from an earlier step (e.g. "no previous purchase"
      // after Restore) can sit over the start button; clear it first.
      for (final m in t.stateList<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))) {
        m.clearSnackBars();
      }
      await settle(t, 600);
      await t.tap(btn);
      final shown = await waitFor(t, find.byType(ResultScreen), seconds: 240);
      await settle(t, 1500);
      check(shown, '$shot: result screen shown');
      await binding.takeScreenshot('e2e-$shot');
      final res = List<JobResult>.of(store.lastResults ?? const []);
      final okN = res.where((r) => r.ok).length;
      // F22: the headline names this tool; only size tools may say "saved".
      final saved = find.textContaining(tr(zh: '省下', en: 'saved.', zht: '省下', ja: '削減。', ko: '절약.', de: 'gespart.', fr: 'gagnés.', es: 'ahorrados.', pt: 'economizados.', it: 'risparmiati.'));
      if (!isSizeTool(kind)) {
        check(saved.evaluate().isEmpty, '$shot: no "saved" headline for ${kind.name}');
        check(find.text(doneHeadline(kind, okN)).evaluate().isNotEmpty, '$shot: headline "${doneHeadline(kind, okN)}"');
      }
      final suffix = ToolMeta.of(kind).suffix;
      check(res.where((r) => r.ok).every((r) => r.outputPath!.contains('_$suffix')), '$shot: outputs named *_$suffix*');
      for (final r in res.where((r) => r.ok)) {
        final f = File(r.outputPath!);
        check(f.existsSync() && f.lengthSync() == r.outputBytes, '$shot: ${r.source.name} file exists, ${r.outputBytes} bytes as shown');
      }
      if (popAfter) {
        nav().popUntil((r) => r.isFirst);
        await settle(t, 1200);
      }
      return res;
    }

    img.Image? decode(JobResult r) => img.decodeImage(File(r.outputPath!).readAsBytesSync());
    String magic(JobResult r) {
      final b = File(r.outputPath!).readAsBytesSync();
      if (b.length > 3 && b[0] == 0xFF && b[1] == 0xD8) return 'jpeg';
      if (b.length > 8 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) return 'png';
      if (b.length > 12 && ascii.decode(b.sublist(0, 4)) == 'RIFF' && ascii.decode(b.sublist(8, 12)) == 'WEBP') return 'webp';
      return 'other';
    }

    /// Mean absolute RGB difference on a grid (both images same size).
    double meanDiff(img.Image a, img.Image b, {int step = 8}) {
      if (a.width != b.width || a.height != b.height) return 999;
      var d = 0.0;
      var n = 0;
      for (var y = 0; y < a.height; y += step) {
        for (var x = 0; x < a.width; x += step) {
          final p = a.getPixel(x, y), q = b.getPixel(x, y);
          d += ((p.r - q.r).abs() + (p.g - q.g).abs() + (p.b - q.b).abs()) / 3;
          n++;
        }
      }
      return d / n;
    }

    /// Fraction of sampled pixels in a quadrant (0 TL, 1 TR, 2 BL, 3 BR)
    /// whose summed RGB change exceeds [thr].
    double strong(img.Image out, img.Image src, int quad, {int thr = 90}) {
      final x0 = (quad % 2) * out.width ~/ 2, y0 = (quad ~/ 2) * out.height ~/ 2;
      var hit = 0, n = 0;
      for (var y = y0; y < y0 + out.height ~/ 2; y += 4) {
        for (var x = x0; x < x0 + out.width ~/ 2; x += 4) {
          final p = out.getPixel(x, y), q = src.getPixel(x, y);
          if ((p.r - q.r).abs() + (p.g - q.g).abs() + (p.b - q.b).abs() > thr) hit++;
          n++;
        }
      }
      return hit / n;
    }

    // ================================================================ F01
    for (final k in ToolKind.values) {
      final tile = switch (k) {
        ToolKind.compress => tr(zh: '压缩到指定大小', en: 'Compress to size', zht: '壓縮到指定大小', ja: '容量を指定して圧縮', ko: '용량 지정 압축', de: 'Auf Zielgröße komprimieren', fr: 'Compresser à une taille', es: 'Comprimir a un tamaño', pt: 'Comprimir para um tamanho', it: 'Comprimi a una dimensione'),
        ToolKind.resize => tr(zh: '缩放与转换', en: 'Resize & convert', zht: '縮放與轉換', ja: 'リサイズ・変換', ko: '크기 조정·변환', de: 'Skalieren & konvertieren', fr: 'Redimensionner et convertir', es: 'Redimensionar y convertir', pt: 'Redimensionar e converter', it: 'Ridimensiona e converti'),
        ToolKind.convert => tr(zh: 'HEIC 转 JPG', en: 'HEIC to JPG', zht: 'HEIC 轉 JPG', ja: 'HEIC を JPG に', ko: 'HEIC를 JPG로', de: 'HEIC in JPG', fr: 'HEIC en JPG', es: 'HEIC a JPG', pt: 'HEIC para JPG', it: 'Da HEIC a JPG'),
        ToolKind.crop => tr(zh: '裁剪与旋转', en: 'Crop & rotate', zht: '裁切與旋轉', ja: '切り抜き・回転', ko: '자르기·회전', de: 'Zuschneiden & drehen', fr: 'Recadrer et pivoter', es: 'Recortar y girar', pt: 'Cortar e girar', it: 'Ritaglia e ruota'),
        ToolKind.metadata => tr(zh: '去除 EXIF / GPS', en: 'Remove EXIF / GPS', zht: '移除 EXIF / GPS', ja: 'EXIF / GPS を削除', ko: 'EXIF / GPS 제거', de: 'EXIF / GPS entfernen', fr: 'Supprimer EXIF / GPS', es: 'Quitar EXIF / GPS', pt: 'Remover EXIF / GPS', it: 'Rimuovi EXIF / GPS'),
        ToolKind.watermark => tr(zh: '水印', en: 'Watermark', zht: '浮水印', ja: '透かし', ko: '워터마크', de: 'Wasserzeichen', fr: 'Filigrane', es: 'Marca de agua', pt: 'Marca d’água', it: 'Filigrana'),
      };
      await tapText(tile);
      await settle(t, 800);
      final title = ToolMeta.of(k).title;
      check(find.descendant(of: find.byType(AppBar), matching: find.text(title)).evaluate().isNotEmpty,
          'F01 home tile "$tile" opens "$title"');
      if (k == ToolKind.compress) await binding.takeScreenshot('e2e-00-tool-empty');
      nav().popUntil((r) => r.isFirst);
      await settle(t, 800);
    }
    await binding.takeScreenshot('e2e-00-home');

    // ================================================================ F30
    // Not drivable: on the simulator image_picker's camera path raises the
    // system camera-permission alert (outside Flutter) and never returns,
    // so the "no camera / permission denied" notice cannot be reached here.
    debugPrint('UNTESTED F30 Take photo: system camera alert on the simulator');

    // ================================================================ F02 + F25
    // Free: four photos picked, three processed, the fourth says why.
    var src = await bigs('cmp', n: 4);
    var res = await run(ToolKind.compress, CompressScreen(store: store), src, '02-compress-quality', popAfter: false, edit: () async {
      // F25: a locked thumbnail opens the paywall.
      final lock = find.byIcon(Icons.lock_outline);
      check(lock.evaluate().isNotEmpty, 'F25 4th thumbnail shows a lock (free limit $kFreeBatchLimit)');
      if (lock.evaluate().isNotEmpty) {
        await t.tap(lock.first);
        await settle(t, 1500);
        check(paywallOpen(), 'F25 locked thumbnail opens the paywall');
        await closePaywall();
      }
    });
    {
      final ok = res.where((r) => r.ok).toList();
      check(ok.length == 3 && res.length == 4, 'F25 free run: ${ok.length} of 4 processed (expect 3)');
      check(res.length == 4 && res[3].error == freeLimitReason(), 'F25 4th row says the free limit: "${res.length == 4 ? res[3].error : ''}"');
      for (final r in ok) {
        final d = decode(r);
        check(magic(r) == 'jpeg' && r.outputBytes! < r.source.bytes && d?.width == 4000 && d?.height == 3000,
            'F02 compress by quality: ${r.source.bytes} -> ${r.outputBytes} B, ${d?.width}x${d?.height} JPEG');
      }
      final before = ok.fold<int>(0, (a, r) => a + r.source.bytes);
      final after = ok.fold<int>(0, (a, r) => a + File(r.outputPath!).lengthSync());
      final pct = ((before - after) / before * 100).round();
      final sv = formatBytes(before - after);
      final head = tr(zh: '省下 $sv。', en: '$sv saved.', zht: '省下 $sv。', ja: '$sv 削減。', ko: '$sv 절약.', de: '$sv gespart.', fr: '$sv gagnés.', es: '$sv ahorrados.', pt: '$sv economizados.', it: '$sv risparmiati.');
      check(find.text(head).evaluate().isNotEmpty, 'F02 headline "$head" matches the files');
      check(find.text('−$pct%').evaluate().isNotEmpty, 'F02 badge −$pct% matches the files');
      // F25: the result link opens the paywall.
      final link = find.text(tr(zh: '解锁 Pro,整批处理', en: 'Unlock Pro for whole batches', zht: '解鎖 Pro,整批處理', ja: 'Pro でまとめて全部処理', ko: 'Pro로 전체 일괄 처리', de: 'Pro für ganze Stapel', fr: 'Débloquez Pro pour tout le lot', es: 'Desbloquea Pro para lotes completos', pt: 'Desbloqueie o Pro para lotes inteiros', it: 'Sblocca Pro per lotti interi'));
      check(link.evaluate().isNotEmpty, 'F25 result offers "Unlock Pro for whole batches"');
      if (link.evaluate().isNotEmpty) {
        await t.ensureVisible(link);
        await t.tap(link);
        await settle(t, 1500);
        check(paywallOpen(), 'F25 result link opens the paywall');
        await binding.takeScreenshot('e2e-25-paywall');
        // F26: paywall content.
        check(find.text(tr(zh: 'PicWorks Pro', en: 'PicWorks Pro', zht: 'PicWorks Pro', ja: 'PicWorks Pro', ko: 'PicWorks Pro', de: 'PicWorks Pro', fr: 'PicWorks Pro', es: 'PicWorks Pro', pt: 'PicWorks Pro', it: 'PicWorks Pro')).evaluate().isNotEmpty, 'F26 paywall title');
        check(find.textContaining(RegExp(r'[\$¥€£]\s?\d')).evaluate().isNotEmpty, 'F26 paywall shows a price');
        check(find.text(tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', ko: 'Pro 잠금 해제', de: 'Pro freischalten', fr: 'Débloquer Pro', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', it: 'Sblocca Pro')).evaluate().isNotEmpty, 'F26 paywall has Unlock Pro');
        check(find.text(tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti')).evaluate().isNotEmpty, 'F26 paywall has Restore purchases');
        await tapText(tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Términos de uso', pt: 'Termos de uso', it: 'Termini d’uso'));
        check(find.textContaining('stdeula').evaluate().isNotEmpty, 'F26 Terms page opens with the EULA link');
        nav().pop();
        await settle(t, 800);
        await tapText(tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'));
        check(find.textContaining(tr(zh: '不收集', en: 'does not collect', zht: '不會收集', ja: '収集・保存・送信しません', ko: '수집, 저장, 전송하지 않습니다', de: 'erfasst, speichert', fr: 'ne collecte', es: 'no recopila', pt: 'não coleta', it: 'non raccoglie')).evaluate().isNotEmpty, 'F26 Privacy page opens');
        check(find.byIcon(Icons.open_in_new).evaluate().length == 1, 'F26 official privacy link is available');
        final policyLanguage = {'zh': 'zh-Hans', 'zht': 'zh-Hant', 'pt': 'pt-BR'}[lang] ?? lang;
        check(
          Branding.privacyPolicyUri.host == '256btc.com' &&
              Branding.privacyPolicyUri.path == '/privacy/picbox/' &&
              Branding.privacyPolicyUri.queryParameters['lang'] == policyLanguage,
          'F26 official policy uses the current language',
        );
        nav().pop();
        await settle(t, 800);
        await closePaywall();
      }
      // F23: compare screen from a row.
      if (ok.isNotEmpty) {
        final r = ok.first;
        await t.tap(find.text(r.source.name).first);
        await settle(t, 2000);
        check(find.text(tr(zh: '原图 / 结果', en: 'Original / result', zht: '原圖 / 結果', ja: '元画像 / 結果', ko: '원본 / 결과', de: 'Original / Ergebnis', fr: 'Original / résultat', es: 'Original / resultado', pt: 'Original / resultado', it: 'Originale / risultato')).evaluate().isNotEmpty, 'F23 compare screen opens from a row');
        check(find.text('${formatBytes(r.source.bytes)} → ${formatBytes(r.outputBytes!)}').evaluate().isNotEmpty, 'F23 size row matches the files');
        check(find.text('4000×3000 → 4000×3000').evaluate().isNotEmpty, 'F23 pixel row matches the file');
        await binding.takeScreenshot('e2e-23-compare');
        await tapText(tr(zh: '切换布局', en: 'Toggle layout', zht: '切換版面', ja: 'レイアウト切替', ko: '레이아웃 전환', de: 'Ansicht wechseln', fr: 'Changer la disposition', es: 'Cambiar vista', pt: 'Alternar layout', it: 'Cambia layout'));
        check(find.byIcon(Icons.tune).evaluate().isEmpty && find.text(tr(zh: '处理后', en: 'After', zht: '處理後', ja: '処理後', ko: '후', de: 'Nachher', fr: 'Après', es: 'Después', pt: 'Depois', it: 'Dopo')).evaluate().isNotEmpty,
            'F23 toggle switches the swipe divider to side-by-side');
        await binding.takeScreenshot('e2e-23-compare-side');
        await tapText(tr(zh: '返回批处理结果', en: 'Back to batch results', zht: '返回批次結果', ja: '一括結果に戻る', ko: '일괄 결과로 돌아가기', de: 'Zurück zu den Ergebnissen', fr: 'Retour aux résultats', es: 'Volver a los resultados', pt: 'Voltar aos resultados', it: 'Torna ai risultati'));
        check(find.byType(ResultScreen).evaluate().isNotEmpty, 'F23 back returns to the batch result');
      }
    }
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1200);

    // ================================================================ F03 + F04
    src = await bigs('cmpsize');
    res = await run(ToolKind.compress, CompressScreen(store: store), src, '03-compress-target', edit: () async {
      await tapText(tr(zh: '指定大小', en: 'Target size', zht: '指定大小', ja: 'サイズ指定', ko: '용량 지정', de: 'Zielgröße', fr: 'Taille cible', es: 'Tamaño objetivo', pt: 'Tamanho-alvo', it: 'Dimensione'));
      await tapText('500 KB');
      await setSwitch(tr(zh: '保留拍摄信息 (EXIF)', en: 'Keep photo info (EXIF)', zht: '保留拍攝資訊 (EXIF)', ja: '撮影情報を残す (EXIF)', ko: '촬영 정보 유지 (EXIF)', de: 'Fotoinfos behalten (EXIF)', fr: 'Garder les infos photo (EXIF)', es: 'Conservar datos de la foto (EXIF)', pt: 'Manter dados da foto (EXIF)', it: 'Mantieni info foto (EXIF)'), false);
    });
    for (final r in res.where((r) => r.ok)) {
      final b = File(r.outputPath!).readAsBytesSync();
      check(b.length <= 500 * 1024, 'F03 target 500 KB: ${b.length} B (${(b.length / 1024).toStringAsFixed(0)} KB)');
      final ex = img.decodeJpgExif(b);
      check((ex?.gpsIfd.isEmpty ?? true) && ex?.imageIfd['Make'] == null, 'F04 EXIF off: no GPS, no camera make');
    }
    check(res.isNotEmpty && res.every((r) => r.ok), 'F03 ${res.where((r) => r.ok).length}/${res.length} ok');

    // ================================================================ F05-F09
    src = await bigs('rszlong', n: 1);
    res = await run(ToolKind.resize, ResizeScreen(store: store), src, '05-resize-longest');
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      check(d?.width == 1920 && d?.height == 1440, 'F05 longest side 1920: ${d?.width}x${d?.height} (expect 1920x1440)');
      check(r.outputWidth == d?.width && r.outputHeight == d?.height, 'F05 shown size = file size');
    }
    src = await bigs('rszpct', n: 1);
    res = await run(ToolKind.resize, ResizeScreen(store: store), src, '06-resize-percent', edit: () async {
      await tapText(tr(zh: '百分比', en: 'Percent', zht: '百分比', ja: '割合', ko: '비율(%)', de: 'Prozent', fr: 'Pourcent.', es: 'Porcentaje', pt: 'Percentual', it: 'Percentuale'));
    });
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      check(d?.width == 2000 && d?.height == 1500, 'F06 50 %: ${d?.width}x${d?.height} (expect 2000x1500)');
    }
    src = await bigs('rszpx', n: 1);
    res = await run(ToolKind.resize, ResizeScreen(store: store), src, '07-resize-pixels', edit: () async {
      await tapText(tr(zh: '像素', en: 'Pixels', zht: '像素', ja: 'ピクセル', ko: '픽셀', de: 'Pixel', fr: 'Pixels', es: 'Píxeles', pt: 'Pixels', it: 'Pixel'));
      await enterField(tr(zh: '宽', en: 'Width', zht: '寬', ja: '幅', ko: '너비', de: 'Breite', fr: 'Largeur', es: 'Ancho', pt: 'Largura', it: 'Larghezza'), '800');
    });
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      check(d?.width == 800 && d?.height == 600, 'F07 width 800 keep aspect: ${d?.width}x${d?.height} (expect 800x600)');
    }
    src = await mids('rszst', n: 1);
    res = await run(ToolKind.resize, ResizeScreen(store: store), src, '08-resize-stretch', edit: () async {
      await tapText(tr(zh: '像素', en: 'Pixels', zht: '像素', ja: 'ピクセル', ko: '픽셀', de: 'Pixel', fr: 'Pixels', es: 'Píxeles', pt: 'Pixels', it: 'Pixel'));
      await enterField(tr(zh: '宽', en: 'Width', zht: '寬', ja: '幅', ko: '너비', de: 'Breite', fr: 'Largeur', es: 'Ancho', pt: 'Largura', it: 'Larghezza'), '800');
      await setSwitch(tr(zh: '保持宽高比', en: 'Keep aspect ratio', zht: '保持長寬比', ja: '縦横比を維持', ko: '가로세로 비율 유지', de: 'Seitenverhältnis beibehalten', fr: 'Conserver les proportions', es: 'Mantener proporción', pt: 'Manter proporção', it: 'Mantieni proporzioni'), false);
      await enterField(tr(zh: '高', en: 'Height', zht: '高', ja: '高さ', ko: '높이', de: 'Höhe', fr: 'Hauteur', es: 'Alto', pt: 'Altura', it: 'Altezza'), '800');
    });
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      check(d?.width == 800 && d?.height == 800, 'F08 stretch 800x800: ${d?.width}x${d?.height}');
    }
    src = await files('rszup', smallPng, 1600, 1200, ImageFormat.png, n: 1);
    res = await run(ToolKind.resize, ResizeScreen(store: store), src, '09-resize-no-upscale', edit: () async {
      await tapText('2560');
    });
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      check(d?.width == 1600 && d?.height == 1200, 'F09 default never upscales: ${d?.width}x${d?.height} (expect 1600x1200)');
      check(magic(r) == 'png', 'F09 "Keep format" keeps PNG (${magic(r)})');
    }
    src = await files('rszup2', smallPng, 1600, 1200, ImageFormat.png, n: 1);
    res = await run(ToolKind.resize, ResizeScreen(store: store), src, '09-resize-upscale', edit: () async {
      await tapText('2560');
      await setSwitch(tr(zh: '允许放大', en: 'Allow upscaling', zht: '允許放大', ja: '拡大を許可', ko: '확대 허용', de: 'Vergrößern erlauben', fr: 'Autoriser l’agrandissement', es: 'Permitir ampliar', pt: 'Permitir ampliar', it: 'Consenti ingrandimento'), true);
    });
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      check(d?.width == 2560 && d?.height == 1920, 'F09 allow upscaling: ${d?.width}x${d?.height} (expect 2560x1920)');
    }

    // ================================================================ F10-F12
    src = await files('cnvpng', smallPng, 1600, 1200, ImageFormat.png, n: 1);
    res = await run(ToolKind.convert, ConvertScreen(store: store), src, '10-convert-png-jpg');
    for (final r in res.where((r) => r.ok)) {
      check(magic(r) == 'jpeg' && r.outputPath!.endsWith('.jpg'), 'F10 PNG -> JPEG file (${magic(r)})');
      final d = decode(r);
      check(d != null && meanDiff(d, small) < 6, 'F10 same picture (mean diff ${d == null ? '-' : meanDiff(d, small).toStringAsFixed(2)})');
    }
    src = await mids('cnvjpg', n: 1);
    res = await run(ToolKind.convert, ConvertScreen(store: store), src, '10-convert-jpg-png', edit: () async {
      await tapText('PNG');
    });
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      check(magic(r) == 'png' && d?.width == 2400 && d?.height == 1800, 'F10 JPEG -> PNG ${d?.width}x${d?.height} (${magic(r)})');
      check(d != null && meanDiff(d, midPix) < 3, 'F10 PNG keeps the pixels (mean diff ${d == null ? '-' : meanDiff(d, midPix).toStringAsFixed(2)})');
    }
    src = await files('cnvalpha', clearPng, 800, 600, ImageFormat.png, n: 1);
    res = await run(ToolKind.convert, ConvertScreen(store: store), src, '11-convert-transparent', popAfter: false);
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      final lp = d?.getPixel(100, 300), rp = d?.getPixel(700, 300);
      check(magic(r) == 'jpeg' && lp != null && lp.r > 240 && lp.g > 240 && lp.b > 240,
          'F11 transparent area is white: ${lp?.r},${lp?.g},${lp?.b}');
      check(rp != null && rp.b > 180 && rp.r < 70, 'F11 opaque area kept: ${rp?.r},${rp?.g},${rp?.b}');
      check(find.textContaining(tr(zh: '透明区域已填白', en: 'Transparency filled with white', zht: '透明區域已填白', ja: '透明部分は白で塗りつぶし', ko: '투명 영역을 흰색으로 채움', de: 'Transparenz weiß gefüllt', fr: 'Transparence remplie de blanc', es: 'Transparencia rellena de blanco', pt: 'Transparência preenchida de branco', it: 'Trasparenza riempita di bianco')).evaluate().isNotEmpty, 'F11 row says transparency was filled white');
    }
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1000);

    // F12: a HEIC file (as the Files app hands it over) goes through the
    // import step and comes out of "HEIC to JPG" as a JPEG.
    Uint8List? heic;
    try {
      heic = await FlutterImageCompress.compressWithList(midJpg, format: CompressFormat.heic, quality: 90, minWidth: 1 << 20, minHeight: 1 << 20);
    } catch (e) {
      debugPrint('UNTESTED F12: the simulator could not encode a HEIC input ($e)');
    }
    if (heic != null && heic.isNotEmpty) {
      final hp = '${dir.path}/IMG_HEIC_0.heic';
      await File(hp).writeAsBytes(heic, flush: true);
      final imp = await ImageImporter().ingestPaths([hp]);
      check(imp.images.length == 1 && imp.skipped.isEmpty, 'F12 HEIC import: ${imp.images.length} imported, skipped ${imp.skipped}');
      if (imp.images.length == 1) {
        final s = imp.images.first;
        check(s.originalFormat == ImageFormat.heic && s.format == ImageFormat.jpeg && s.width == 2400 && s.height == 1800,
            'F12 HEIC working copy: ${s.shownFormat.label} -> ${s.format.label} ${s.width}x${s.height}');
        res = await run(ToolKind.convert, ConvertScreen(store: store), [s], '12-convert-heic', popAfter: false);
        for (final r in res.where((r) => r.ok)) {
          check(magic(r) == 'jpeg', 'F12 HEIC -> JPEG file (${magic(r)})');
          check(find.textContaining('HEIC → JPEG').evaluate().isNotEmpty, 'F12 result says "HEIC → JPEG"');
        }
        nav().popUntil((r) => r.isFirst);
        await settle(t, 1000);
      }
    }

    // ================================================================ F13-F18
    final cropEditor = find.byWidgetPredicate(
        (w) => w is RawGestureDetector && w.gestures.keys.any((k) => k.toString() == '_EagerPanRecognizer'));
    src = await mids('crp11');
    res = await run(ToolKind.crop, CropScreen(store: store), src, '13-crop-1x1', edit: () async {
      // F17: nothing edited yet → the start button is blocked.
      check(find.text(tr(zh: '先选一个比例、拖动裁剪框,或旋转/翻转。', en: 'Pick a ratio, drag the crop box, or rotate or flip first.', zht: '先選一個比例、拖曳裁切框,或旋轉/翻轉。', ja: '先に比率を選ぶか、枠をドラッグするか、回転・反転してください。', ko: '먼저 비율을 고르거나, 자르기 상자를 끌거나, 회전·뒤집기를 하세요.', de: 'Erst ein Format wählen, den Rahmen ziehen oder drehen bzw. spiegeln.', fr: 'Choisissez un format, déplacez le cadre, ou pivotez/retournez d’abord.', es: 'Elige una proporción, arrastra el marco o gira/voltea primero.', pt: 'Escolha uma proporção, arraste o quadro ou gire/espelhe primeiro.', it: 'Scegli un formato, trascina il riquadro o ruota/rifletti prima.')).evaluate().isNotEmpty,
          'F17 no edit: start is blocked with a reason');
      await binding.takeScreenshot('e2e-17-crop-blocked');
      await tapText('1:1');
    });
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      check(d?.width == 1800 && d?.height == 1800, 'F13 1:1 on every photo: ${r.source.name} -> ${d?.width}x${d?.height}');
      if (d != null) {
        final ref = img.copyCrop(midPix, x: 300, y: 0, width: 1800, height: 1800);
        check(meanDiff(d, ref) < 6, 'F13 centred square crop (mean diff ${meanDiff(d, ref).toStringAsFixed(2)})');
      }
      final ex = img.decodeJpgExif(File(r.outputPath!).readAsBytesSync());
      check(ex?.gpsIfd.isEmpty ?? true, 'F13 crop drops GPS by default (Keep EXIF off)');
    }
    src = await mids('crprot');
    res = await run(ToolKind.crop, CropScreen(store: store), src, '14-crop-rotate', edit: () async {
      await tapText('+90°');
    });
    final rotRef = img.copyRotate(midPix, angle: 90);
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      check(d?.width == 1800 && d?.height == 2400, 'F14 +90° on every photo: ${r.source.name} -> ${d?.width}x${d?.height}');
      if (d != null) check(meanDiff(d, rotRef) < 6, 'F14 pixels = source rotated clockwise (diff ${meanDiff(d, rotRef).toStringAsFixed(2)})');
    }
    src = await mids('crpflip', n: 1);
    res = await run(ToolKind.crop, CropScreen(store: store), src, '15-crop-flip', edit: () async {
      await tapText(tr(zh: '水平', en: 'Horiz.', zht: '水平', ja: '左右', ko: '좌우', de: 'Horiz.', fr: 'Horiz.', es: 'Horiz.', pt: 'Horiz.', it: 'Orizz.'));
    });
    final flipRef = img.flipHorizontal(img.Image.from(midPix));
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      check(d != null && meanDiff(d, flipRef) < 6 && meanDiff(d, midPix) > 10,
          'F15 flip: diff to mirrored ${d == null ? '-' : meanDiff(d, flipRef).toStringAsFixed(2)}, to source ${d == null ? '-' : meanDiff(d, midPix).toStringAsFixed(2)}');
    }
    src = await mids('crpdrag');
    res = await run(ToolKind.crop, CropScreen(store: store), src, '16-crop-drag', edit: () async {
      final ed = cropEditor.first;
      await t.ensureVisible(ed);
      await settle(t, 500);
      final rect = t.getRect(ed);
      final g = await t.startGesture(rect.bottomRight - const Offset(4, 4));
      for (var i = 1; i <= 10; i++) {
        await g.moveBy(Offset(-rect.width * 0.05, -rect.height * 0.05));
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await settle(t, 600);
      await binding.takeScreenshot('e2e-16-crop-dragged');
    });
    if (res.length == 2) {
      final a = decode(res[0]), b = decode(res[1]);
      check(a != null && a.width < 1400 && a.width > 1000 && a.height < 1050 && a.height > 750,
          'F16 dragged photo cropped to about half: ${a?.width}x${a?.height}');
      check(b?.width == 2400 && b?.height == 1800, 'F16 other photo untouched by the drag: ${b?.width}x${b?.height}');
    }
    // F17: Reset clears every photo.
    src = await mids('crpreset');
    store.setPendingImages(src);
    nav().push(MaterialPageRoute(builder: (_) => CropScreen(store: store)));
    await settle(t, 2500);
    await tapText('+90°');
    await tapText(tr(zh: '重置', en: 'Reset', zht: '重設', ja: 'リセット', ko: '초기화', de: 'Zurücksetzen', fr: 'Réinitialiser', es: 'Restablecer', pt: 'Redefinir', it: 'Reimposta'));
    check(find.text(tr(zh: '先选一个比例、拖动裁剪框,或旋转/翻转。', en: 'Pick a ratio, drag the crop box, or rotate or flip first.', zht: '先選一個比例、拖曳裁切框,或旋轉/翻轉。', ja: '先に比率を選ぶか、枠をドラッグするか、回転・反転してください。', ko: '먼저 비율을 고르거나, 자르기 상자를 끌거나, 회전·뒤집기를 하세요.', de: 'Erst ein Format wählen, den Rahmen ziehen oder drehen bzw. spiegeln.', fr: 'Choisissez un format, déplacez le cadre, ou pivotez/retournez d’abord.', es: 'Elige una proporción, arrastra el marco o gira/voltea primero.', pt: 'Escolha uma proporção, arraste o quadro ou gire/espelhe primeiro.', it: 'Scegli un formato, trascina il riquadro o ruota/rifletti prima.')).evaluate().isNotEmpty,
        'F17 Reset clears the rotation on every photo (start blocked again)');
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1000);

    // F18: portrait phone photo stored landscape with EXIF orientation 6.
    {
      final stored = img.Image.from(mid)..exif.imageIfd.orientation = 6;
      final p = '${dir.path}/IMG_ORIENT_6.jpg';
      await File(p).writeAsBytes(img.encodeJpg(stored, quality: 95), flush: true);
      final imp = await ImageImporter().ingestPaths([p]);
      final s = imp.images.isEmpty ? null : imp.images.first;
      check(s != null && s.width == 1800 && s.height == 2400 && s.orientation == 6,
          'F18 import reports the upright size: ${s?.width}x${s?.height} orientation ${s?.orientation}');
      if (s != null) {
        res = await run(ToolKind.crop, CropScreen(store: store), [s], '18-crop-orientation', edit: () async {
          await tapText('9:16');
        });
        for (final r in res.where((r) => r.ok)) {
          final d = decode(r);
          final ex = img.decodeJpgExif(File(r.outputPath!).readAsBytesSync());
          check(d != null && d.height > d.width && (d.width - 1350).abs() <= 2 && (d.height - 2400).abs() <= 2,
              'F18 9:16 crop of an upright portrait: ${d?.width}x${d?.height} (expect 1350x2400)');
          check((ex?.imageIfd.orientation ?? 1) == 1, 'F18 no orientation tag left to rotate it twice');
        }
      }
    }

    // ================================================================ F19
    src = await bigs('meta');
    res = await run(ToolKind.metadata, MetadataScreen(store: store), src, '19-metadata', popAfter: false, edit: () async {
      await settle(t, 2500); // inspection runs in an isolate
      final banner = tr(zh: '2 张图片带有拍摄地点', en: '2 pictures carry a location', zht: '2 張照片帶有拍攝地點', ja: '2枚に位置情報があります', ko: '2장에 위치 정보가 있습니다', de: '2 Bilder enthalten einen Ort', fr: '2 images contiennent un lieu', es: '2 imágenes tienen ubicación', pt: '2 imagens têm localização', it: '2 immagini contengono una posizione');
      check(find.text(banner).evaluate().isNotEmpty, 'F19 banner "$banner"');
      check(find.text(tr(zh: '位置', en: 'Location', zht: '位置', ja: '位置情報', ko: '위치', de: 'Ort', fr: 'Lieu', es: 'Ubicación', pt: 'Localização', it: 'Posizione')).evaluate().isNotEmpty, 'F19 card lists the location');
      await binding.takeScreenshot('e2e-19-metadata-inspect');
    });
    final bigPix = img.decodeJpg(bigJpg)!;
    for (final r in res.where((r) => r.ok)) {
      final b = File(r.outputPath!).readAsBytesSync();
      final ex = img.decodeJpgExif(b);
      check((ex?.gpsIfd.isEmpty ?? true) && ex?.imageIfd['Make'] == null && ex?.imageIfd['Model'] == null && ex?.imageIfd['DateTime'] == null,
          'F19 no GPS / make / model / time left');
      final d = img.decodeJpg(b);
      check(d != null && meanDiff(d, bigPix, step: 4) == 0, 'F19 pixels identical (no recompression)');
      check(r.outputBytes! < r.source.bytes, 'F19 file smaller by the metadata: ${r.source.bytes} -> ${r.outputBytes}');
      check(r.note != null && r.note!.contains(lang == 'en' ? 'incl. GPS' : 'GPS') && find.textContaining(r.note!).evaluate().isNotEmpty,
          'F19 row says what was removed: "${r.note}"');
    }
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1000);

    // ================================================================ F20-F21
    src = await mids('wm', n: 1);
    res = await run(ToolKind.watermark, WatermarkScreen(store: store), src, '20-watermark-single', edit: () async {
      check(find.text(tr(zh: '请输入水印文字', en: 'Enter the watermark text', zht: '請輸入浮水印文字', ja: '透かしの文字を入力してください', ko: '워터마크 문구를 입력하세요', de: 'Text für das Wasserzeichen eingeben', fr: 'Saisissez le texte du filigrane', es: 'Escribe el texto de la marca de agua', pt: 'Digite o texto da marca d’água', it: 'Inserisci il testo della filigrana')).evaluate().isNotEmpty, 'F20 empty text blocks the start button');
      await t.enterText(find.byType(TextField).first, '© 2026 PicWorks');
      await settle(t, 600);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t, 400);
      final red = find.byWidgetPredicate((w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).shape == BoxShape.circle &&
          (w.decoration as BoxDecoration).color?.toARGB32() == 0xFFE53935);
      check(red.evaluate().length == 1, 'F20 one red colour swatch (${red.evaluate().length})');
      // Centre it: aligned to the bottom edge the tap landed off-screen.
      await Scrollable.ensureVisible(t.element(red.first), alignment: 0.5);
      await settle(t, 600);
      await t.tap(red.first);
      await settle(t, 600);
      final redSel = t.widget<Container>(red.first).decoration as BoxDecoration;
      check((redSel.border as Border?)?.top.width == 3, 'F20 red swatch shows as selected');
      await t.ensureVisible(find.byType(TextField).first);
      await settle(t, 400);
      await binding.takeScreenshot('e2e-20-watermark-preview');
    });
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      if (d == null || d.width != 2400) {
        check(false, 'F20 output decodes at 2400 wide (${d?.width})');
        continue;
      }
      final q = [for (var i = 0; i < 4; i++) strong(d, midPix, i)];
      check(q[3] > 0.004 && q[0] < q[3] / 10 && q[1] < q[3] / 10 && q[2] < q[3] / 10,
          'F20 bottom-right only: TL ${q[0].toStringAsFixed(4)} TR ${q[1].toStringAsFixed(4)} BL ${q[2].toStringAsFixed(4)} BR ${q[3].toStringAsFixed(4)}');
      var rs = 0.0, gs = 0.0, n = 0;
      for (var y = 900; y < 1800; y += 2) {
        for (var x = 1200; x < 2400; x += 2) {
          final p = d.getPixel(x, y), s = midPix.getPixel(x, y);
          if ((p.r - s.r).abs() + (p.g - s.g).abs() + (p.b - s.b).abs() > 90) {
            rs += p.r;
            gs += p.g;
            n++;
          }
        }
      }
      check(n > 0 && rs / n > gs / n + 25, 'F20 mark is red: mean R ${n == 0 ? 0 : (rs / n).round()} vs G ${n == 0 ? 0 : (gs / n).round()}');
    }
    src = await mids('wmtile', n: 1);
    res = await run(ToolKind.watermark, WatermarkScreen(store: store), src, '21-watermark-tiled', edit: () async {
      await t.enterText(find.byType(TextField).first, 'PicWorks');
      await settle(t, 600);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t, 400);
      await tapText(tr(zh: '平铺', en: 'Tiled', zht: '平鋪', ja: 'タイル', ko: '바둑판', de: 'Gekachelt', fr: 'Mosaïque', es: 'Mosaico', pt: 'Mosaico', it: 'Ripetuta'));
    });
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      if (d == null || d.width != 2400) continue;
      final q = [for (var i = 0; i < 4; i++) strong(d, midPix, i)];
      check(q.every((v) => v > 0.004), 'F21 tiled covers every quadrant: ${q.map((v) => v.toStringAsFixed(4)).join(' ')}');
    }

    // ================================================================ F24
    src = await bigs('stop', n: 3);
    store.lastResults = null;
    store.setPendingImages(src);
    nav().push(MaterialPageRoute(builder: (_) => CropScreen(store: store)));
    await settle(t, 2500);
    await tapText('1:1');
    await t.tap(find.text(ToolMeta.of(ToolKind.crop).action(3)));
    final stop = find.text(tr(zh: '完成当前这张后停止', en: 'Stop after this one', zht: '完成目前這張後停止', ja: 'この1枚で停止', ko: '이번 사진 후 중지', de: 'Nach diesem stoppen', fr: 'Arrêter après celle-ci', es: 'Parar tras esta', pt: 'Parar após esta', it: 'Ferma dopo questa'));
    // The bottom sheet builds before its controls slide on-screen.
    final visibleStop = stop.hitTestable();
    expect(await waitFor(t, visibleStop, seconds: 10), isTrue,
        reason: 'F24 the stop control becomes tappable during the batch');
    await t.tap(visibleStop);
    final stopped = await waitFor(t, find.byType(ResultScreen), seconds: 240);
    await settle(t, 1500);
    res = List.of(store.lastResults ?? const <JobResult>[]);
    final okStop = res.where((r) => r.ok).length;
    check(stopped && okStop >= 1 && okStop < 3, 'F24 stopped early: $okStop of 3 done');
    check(find.textContaining(tr(zh: ' · 已取消', en: ' · cancelled', zht: ' · 已取消', ja: ' · 中止', ko: ' · 취소됨', de: ' · abgebrochen', fr: ' · annulé', es: ' · cancelado', pt: ' · cancelado', it: ' · annullato')).evaluate().isNotEmpty, 'F24 result says cancelled');
    check(find.text(doneHeadline(ToolKind.crop, okStop)).evaluate().isNotEmpty, 'F24 headline counts what finished: "${doneHeadline(ToolKind.crop, okStop)}"');
    await binding.takeScreenshot('e2e-24-stopped');
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1500);

    // ================================================================ F28
    // The last batch was a crop: the home card must say so, now and after a
    // restart (a fresh store read from disk).
    check(find.text(tr(zh: '上一批', en: 'Last batch', zht: '上一批', ja: '前回の処理', ko: '지난 작업', de: 'Letzter Stapel', fr: 'Dernier lot', es: 'Último lote', pt: 'Último lote', it: 'Ultimo lotto')).evaluate().isNotEmpty, 'F28 home shows the last batch');
    check(find.text(doneHeadline(ToolKind.crop, okStop)).evaluate().isNotEmpty && find.textContaining(RegExp(r'^−\d')).evaluate().isEmpty,
        'F28 home card says "${doneHeadline(ToolKind.crop, okStop)}", not bytes saved');
    await binding.takeScreenshot('e2e-28-home-last-batch');
    await settle(t, 1500); // the JSON write is asynchronous
    {
      final reread = PicboxStore();
      await reread.load();
      PicboxStore.current = store;
      check(reread.lastKind == ToolKind.crop && reread.lastBatch.length == okStop,
          'F28 after a restart the last batch is still a crop (${reread.lastKind?.name}, ${reread.lastBatch.length})');
    }

    // ================================================================ F25 (other gates) + F29
    src = await mids('gate', n: 1);
    store.setPendingImages(src);
    nav().push(MaterialPageRoute(builder: (_) => ConvertScreen(store: store)));
    await settle(t, 2000);
    await tapText('WebP · Pro');
    check(paywallOpen() && find.text(tr(zh: 'WebP 导出是 Pro 功能。', en: 'WebP export is a Pro feature.', zht: 'WebP 匯出是 Pro 功能。', ja: 'WebP 書き出しは Pro の機能です。', ko: 'WebP 내보내기는 Pro 기능입니다.', de: 'WebP-Export ist eine Pro-Funktion.', fr: 'L’export WebP est une fonction Pro.', es: 'Exportar a WebP es una función Pro.', pt: 'Exportar em WebP é um recurso Pro.', it: 'L’esportazione WebP è una funzione Pro.')).evaluate().isNotEmpty,
        'F25 WebP chip opens the paywall with the reason');
    await closePaywall();
    nav().popUntil((r) => r.isFirst);
    await settle(t, 800);
    store.setPendingImages(src);
    nav().push(MaterialPageRoute(builder: (_) => WatermarkScreen(store: store)));
    await settle(t, 2000);
    await tapText(tr(zh: '存为预设', en: 'Save preset', zht: '存為預設', ja: 'プリセット保存', ko: '프리셋 저장', de: 'Als Vorlage', fr: 'Enregistrer', es: 'Guardar ajuste', pt: 'Salvar predefinição', it: 'Salva preset'));
    check(paywallOpen() && find.text(tr(zh: '保存水印预设是 Pro 功能。', en: 'Watermark presets are a Pro feature.', zht: '儲存浮水印預設是 Pro 功能。', ja: '透かしプリセットは Pro の機能です。', ko: '워터마크 프리셋은 Pro 기능입니다.', de: 'Wasserzeichen-Vorlagen sind eine Pro-Funktion.', fr: 'Les préréglages de filigrane sont une fonction Pro.', es: 'Los preajustes de marca de agua son una función Pro.', pt: 'Predefinições de marca d’água são um recurso Pro.', it: 'I preset di filigrana sono una funzione Pro.')).evaluate().isNotEmpty,
        'F25 Save preset opens the paywall with the reason');
    await closePaywall();
    nav().popUntil((r) => r.isFirst);
    await settle(t, 800);

    nav().push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store)));
    await settle(t, 2000);
    await binding.takeScreenshot('e2e-29-settings');
    await tapText(tr(zh: '了解 Pro', en: 'Explore Pro', zht: '了解 Pro', ja: 'Pro について', ko: 'Pro 알아보기', de: 'Pro ansehen', fr: 'Découvrir Pro', es: 'Ver Pro', pt: 'Conhecer o Pro', it: 'Scopri Pro'));
    check(paywallOpen(), 'F25 Settings "Explore Pro" opens the paywall');
    await closePaywall();
    await tapText(tr(zh: '清理临时文件', en: 'Clear temporary files', zht: '清除暫存檔', ja: '一時ファイルを削除', ko: '임시 파일 지우기', de: 'Temporäre Dateien löschen', fr: 'Effacer les fichiers temporaires', es: 'Borrar archivos temporales', pt: 'Limpar arquivos temporários', it: 'Elimina file temporanei'));
    check(await waitFor(t, find.text(tr(zh: '已清理', en: 'Cleared', zht: '已清除', ja: '削除しました', ko: '지웠습니다', de: 'Gelöscht', fr: 'Effacé', es: 'Borrado', pt: 'Limpo', it: 'Eliminati')), seconds: 5), 'F29 Clear temporary files confirms');
    await settle(t, 1500);
    check(find.textContaining(tr(zh: '0 B · 原图不受影响', en: '0 B · originals remain untouched', zht: '0 B · 原圖不受影響', ja: '0 B · 元の写真はそのまま', ko: '0 B · 원본은 그대로', de: '0 B · Originale bleiben unberührt', fr: '0 B · originaux intacts', es: '0 B · los originales no se tocan', pt: '0 B · originais intactos', it: '0 B · originali intatti')).evaluate().isNotEmpty,
        'F29 temporary files now 0 B');
    await tapText(tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'));
    check(find.textContaining(tr(zh: '不收集', en: 'does not collect', zht: '不會收集', ja: '収集・保存・送信しません', ko: '수집, 저장, 전송하지 않습니다', de: 'erfasst, speichert', fr: 'ne collecte', es: 'no recopila', pt: 'não coleta', it: 'non raccoglie')).evaluate().isNotEmpty, 'F29 Privacy policy opens');
    nav().pop();
    await settle(t, 800);
    await tapText(tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Info'));
    check(find.textContaining('ImageToolbox').evaluate().isNotEmpty, 'F29 About shows the Apache attribution');
    nav().pop();
    await settle(t, 800);
    t.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first).clearSnackBars();
    await settle(t, 600);
    await tapText(tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'), last: true);
    check(await waitFor(t, find.byType(SnackBar), seconds: 8), 'F29 Restore purchases gives visible feedback');
    await settle(t, 6500);
    await binding.takeScreenshot('e2e-29-restore');
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1500);
    // Results were cleared: the home card can no longer open them.
    check(find.text(tr(zh: '打开结果', en: 'Open results', zht: '開啟結果', ja: '結果を開く', ko: '결과 열기', de: 'Ergebnisse öffnen', fr: 'Voir les résultats', es: 'Ver resultados', pt: 'Ver resultados', it: 'Apri risultati')).evaluate().isEmpty, 'F29 after clearing, "Open results" is gone');
    check(find.text(doneHeadline(ToolKind.crop, okStop)).evaluate().isNotEmpty, 'F28 after clearing the card still names the crop');

    // ================================================================ F27 Pro
    // Synthetic unlock: the purchase callback (PurchaseService.onUnlocked)
    // calls exactly this; StoreKit itself is not available on CI.
    store.unlockPro();
    await settle(t, 800);
    src = await mids('pro', n: 4);
    res = await run(ToolKind.compress, CompressScreen(store: store), src, '27-pro-webp', edit: () async {
      check(find.byIcon(Icons.lock_outline).evaluate().isEmpty, 'F27 Pro: no locked thumbnails');
      await tapText('WebP');
      check(!paywallOpen(), 'F27 Pro: WebP selectable');
      await tapText(tr(zh: '指定大小', en: 'Target size', zht: '指定大小', ja: 'サイズ指定', ko: '용량 지정', de: 'Zielgröße', fr: 'Taille cible', es: 'Tamaño objetivo', pt: 'Tamanho-alvo', it: 'Dimensione'));
      await tapText('200 KB');
    });
    check(res.length == 4 && res.every((r) => r.ok), 'F27 Pro processes the whole batch: ${res.where((r) => r.ok).length}/4');
    for (final r in res.where((r) => r.ok)) {
      check(magic(r) == 'webp' && r.outputPath!.endsWith('.webp'), 'F27 WebP file (${magic(r)})');
      check(r.outputBytes! <= 200 * 1024, 'F27 WebP under 200 KB: ${r.outputBytes}');
    }
    // Remembered settings: reopen the tool, then read them back from disk.
    nav().push(MaterialPageRoute(builder: (_) => CompressScreen(store: store)));
    await settle(t, 1500);
    check(find.widgetWithText(TextField, tr(zh: '每张不超过', en: 'Each image under', zht: '每張不超過', ja: '1枚あたり最大', ko: '장당 최대', de: 'Jedes Bild unter', fr: 'Chaque image sous', es: 'Cada imagen por debajo de', pt: 'Cada imagem abaixo de', it: 'Ogni immagine sotto')).evaluate().isNotEmpty &&
            t.widget<TextField>(find.widgetWithText(TextField, tr(zh: '每张不超过', en: 'Each image under', zht: '每張不超過', ja: '1枚あたり最大', ko: '장당 최대', de: 'Jedes Bild unter', fr: 'Chaque image sous', es: 'Cada imagen por debajo de', pt: 'Cada imagem abaixo de', it: 'Ogni immagine sotto')).first).controller?.text == '200',
        'F27 compress reopens on "Target size 200 KB"');
    nav().popUntil((r) => r.isFirst);
    await settle(t, 800);
    src = await mids('prowm', n: 1);
    store.setPendingImages(src);
    nav().push(MaterialPageRoute(builder: (_) => WatermarkScreen(store: store)));
    await settle(t, 2000);
    await t.enterText(find.byType(TextField).first, '© Studio Nine');
    await settle(t, 500);
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(t, 400);
    await tapText(tr(zh: '存为预设', en: 'Save preset', zht: '存為預設', ja: 'プリセット保存', ko: '프리셋 저장', de: 'Als Vorlage', fr: 'Enregistrer', es: 'Guardar ajuste', pt: 'Salvar predefinição', it: 'Salva preset'));
    check(!paywallOpen() && find.byType(AlertDialog).evaluate().isNotEmpty, 'F27 Pro: Save preset asks for a name');
    if (find.byType(AlertDialog).evaluate().isNotEmpty) {
      await t.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'Studio');
      await tapText(tr(zh: '保存', en: 'Save', zht: '儲存', ja: '保存', ko: '저장', de: 'Speichern', fr: 'Enregistrer', es: 'Guardar', pt: 'Salvar', it: 'Salva'), last: true);
      await settle(t, 1000);
    }
    check(find.widgetWithText(InputChip, 'Studio').evaluate().isNotEmpty, 'F27 preset chip "Studio" appears');
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1500);
    {
      final reread = PicboxStore();
      await reread.load();
      PicboxStore.current = store;
      check(reread.pro, 'F27 Pro persists');
      check(reread.presets.any((p) => p.name == 'Studio' && p.spec.text == '© Studio Nine'), 'F27 preset persisted');
      final cs = reread.settings['compress'];
      check(cs?['mode'] == 'size' && cs?['target'] == 200 && cs?['format'] == 'webp', 'F27 compress settings persisted: $cs');
    }
    // Pro preset applies with one tap in a fresh watermark screen.
    store.setPendingImages(src);
    nav().push(MaterialPageRoute(builder: (_) => WatermarkScreen(store: store)));
    await settle(t, 2000);
    await t.enterText(find.byType(TextField).first, '');
    await settle(t, 400);
    FocusManager.instance.primaryFocus?.unfocus(); // the keyboard pushes the start button over the chips
    await settle(t, 800);
    await Scrollable.ensureVisible(t.element(find.widgetWithText(InputChip, 'Studio')), alignment: 0.5);
    await settle(t, 600);
    await t.tap(find.widgetWithText(InputChip, 'Studio'));
    await settle(t, 800);
    check(t.widget<TextField>(find.byType(TextField).first).controller?.text == '© Studio Nine', 'F27 tapping the preset fills its text');
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1000);

    // ================================================================ F31
    binding.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await settle(t, 1500);
    await binding.takeScreenshot('e2e-31-dark-home');
    src = await mids('dark', n: 1);
    await run(ToolKind.resize, ResizeScreen(store: store), src, '31-dark-result', popAfter: true);
    binding.platformDispatcher.clearPlatformBrightnessTestValue();
    await settle(t, 1000);

    // ================================================================ F32
    nav().push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store)));
    await settle(t, 1500);
    // Switch to the "other" language (English, or Simplified Chinese when
    // the run is in English), check the home changed, then switch back to
    // the run's own language by its native label.
    final other = lang == 'en' ? 'zh' : 'en';
    await tapText(tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'));
    await tapText(AppLanguage.label(other), last: true);
    await settle(t, 2000);
    final otherHome = other == 'zh' ? '这些照片需要什么?' : 'What do these photos need?';
    check(find.text(otherHome).evaluate().isNotEmpty, 'F32 switching language changes the whole app at once');
    await binding.takeScreenshot('e2e-32-language-switched');
    nav().push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store)));
    await settle(t, 1500);
    await tapText(other == 'zh' ? '语言' : 'Language');
    await tapText(AppLanguage.label(lang), last: true);
    await settle(t, 2000);
    check(find.text(tr(zh: '这些照片需要什么?', en: 'What do these photos need?', zht: '這些照片需要什麼處理?', ja: 'この写真をどうしますか?', ko: '이 사진들, 무엇을 할까요?', de: 'Was brauchen diese Fotos?', fr: 'Que faire de ces photos ?', es: '¿Qué necesitan estas fotos?', pt: 'Do que estas fotos precisam?', it: 'Cosa serve a queste foto?')).evaluate().isNotEmpty, 'F32 and back again');

    debugPrint('E2E SUMMARY: ${failures.isEmpty ? 'ALL PASS' : 'FAILED ${failures.length}: ${failures.join(' | ')}'}');
    expect(failures, isEmpty);
  });
}

img.IfdValueRational _rat3(int n1, int d1, int n2, int d2, int n3, int d3) {
  final b = ByteData(24);
  for (final (i, v) in [n1, d1, n2, d2, n3, d3].indexed) {
    b.setUint32(i * 4, v, Endian.little);
  }
  return img.IfdValueRational.data(img.InputBuffer(b.buffer.asUint8List()), 3);
}
