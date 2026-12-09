import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../geo_format.dart';
import '../models.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'paywall_screen.dart';
import 'projects_screen.dart';

/// Settings in the required order: Pro → Language → Privacy → app controls
/// (coordinates, altitude, projects, how the stamp works) → Rate → Restore →
/// About.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});
  final FieldStampStore store;

  Future<void> _pickLanguage(BuildContext context, String? current) async {
    final c = DsColors.of(context);
    const system = '_system';
    final chosen = await dsSheet<String>(
      context,
      title: tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        for (final code in <String?>[null, ...AppLanguage.choices])
          DsRow(
            title: AppLanguage.label(code),
            onTap: () => Navigator.pop(ctx, code ?? system),
            trailing: code == current ? Icon(Icons.check, color: c.accent) : null,
          ),
      ]),
    );
    if (chosen == null) return;
    await AppLanguage.set(chosen == system ? null : chosen);
  }

  Future<void> _pickCoords(BuildContext context) async {
    final c = DsColors.of(context);
    final f = await dsSheet<CoordFormat>(
      context,
      title: tr(zh: '坐标格式', en: 'Coordinate format', zht: '座標格式', ja: '座標の形式', ko: '좌표 형식', de: 'Koordinatenformat', fr: 'Format des coordonnées', es: 'Formato de coordenadas', pt: 'Formato das coordenadas', it: 'Formato coordinate'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        DsRow(
          title: tr(zh: '十进制度', en: 'Decimal degrees', zht: '十進位度數', ja: '10 進数の度', ko: '십진 도', de: 'Dezimalgrad', fr: 'Degrés décimaux', es: 'Grados decimales', pt: 'Graus decimais', it: 'Gradi decimali'),
          subtitle: formatLatLon(37.8064, -122.4747, CoordFormat.decimal),
          trailing: store.coordFormat == CoordFormat.decimal ? Icon(Icons.check, color: c.accent) : null,
          onTap: () => Navigator.pop(ctx, CoordFormat.decimal),
        ),
        DsRow(
          title: store.pro ? tr(zh: '度分秒', en: 'Degrees, minutes, seconds', zht: '度分秒', ja: '度分秒', ko: '도분초', de: 'Grad, Minuten, Sekunden', fr: 'Degrés, minutes, secondes', es: 'Grados, minutos, segundos', pt: 'Graus, minutos, segundos', it: 'Gradi, minuti, secondi') : tr(zh: '度分秒（Pro）', en: 'Degrees, minutes, seconds (Pro)', zht: '度分秒（Pro）', ja: '度分秒（Pro）', ko: '도분초 (Pro)', de: 'Grad, Minuten, Sekunden (Pro)', fr: 'Degrés, minutes, secondes (Pro)', es: 'Grados, minutos, segundos (Pro)', pt: 'Graus, minutos, segundos (Pro)', it: 'Gradi, minuti, secondi (Pro)'),
          subtitle: formatLatLon(37.8064, -122.4747, CoordFormat.dms),
          trailing: store.coordFormat == CoordFormat.dms
              ? Icon(Icons.check, color: c.accent)
              : store.pro
                  ? null
                  : Icon(Icons.lock_outline, color: c.muted),
          onTap: () => Navigator.pop(ctx, CoordFormat.dms),
        ),
      ]),
    );
    if (f == null || !context.mounted) return;
    if (f == CoordFormat.dms && !store.pro) {
      await showPaywall(context, store, reason: tr(zh: '度分秒坐标是 Pro 功能。', en: 'DMS coordinates are part of Pro.', zht: '度分秒座標是 Pro 功能。', ja: '度分秒の座標は Pro の機能です。', ko: '도분초 좌표는 Pro 기능입니다.', de: 'Koordinaten in Grad/Minuten/Sekunden gehören zu Pro.', fr: 'Les coordonnées DMS font partie de Pro.', es: 'Las coordenadas GMS forman parte de Pro.', pt: 'Coordenadas GMS fazem parte do Pro.', it: 'Le coordinate GMS fanno parte di Pro.'));
      if (!store.pro) return;
    }
    store.setCoordFormat(f);
  }

  Future<void> _pickAltitude(BuildContext context) async {
    final c = DsColors.of(context);
    final u = await dsSheet<AltUnit>(
      context,
      title: tr(zh: '海拔单位', en: 'Altitude unit', zht: '海拔單位', ja: '標高の単位', ko: '고도 단위', de: 'Höheneinheit', fr: 'Unité d’altitude', es: 'Unidad de altitud', pt: 'Unidade de altitude', it: 'Unità di altitudine'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        for (final (unit, label) in [(AltUnit.meters, tr(zh: '米', en: 'Metres', zht: '公尺', ja: 'メートル', ko: '미터', de: 'Meter', fr: 'Mètres', es: 'Metros', pt: 'Metros', it: 'Metri')), (AltUnit.feet, tr(zh: '英尺', en: 'Feet', zht: '英尺', ja: 'フィート', ko: '피트', de: 'Fuß', fr: 'Pieds', es: 'Pies', pt: 'Pés', it: 'Piedi'))])
          DsRow(
            title: label,
            trailing: store.altUnit == unit ? Icon(Icons.check, color: c.accent) : null,
            onTap: () => Navigator.pop(ctx, unit),
          ),
      ]),
    );
    if (u != null) store.setAltUnit(u);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget icon(IconData i) => Icon(i, color: c.ink, size: 22);
    void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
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
                subtitle: tr(zh: '数据只留在这台手机上', en: 'Your data stays on this device', zht: '資料只留在這台手機上', ja: 'データはこの端末にだけ保存されます', ko: '데이터는 이 기기에만 남습니다', de: 'Deine Daten bleiben auf diesem Gerät', fr: 'Vos données restent sur cet appareil', es: 'Tus datos se quedan en este dispositivo', pt: 'Seus dados ficam neste aparelho', it: 'I tuoi dati restano su questo dispositivo'),
                trailing: icon(Icons.lock_outline),
                onTap: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), Branding.privacyPolicy),
              ),
              DsRow(
                title: tr(zh: '坐标格式', en: 'Coordinate format', zht: '座標格式', ja: '座標の形式', ko: '좌표 형식', de: 'Koordinatenformat', fr: 'Format des coordonnées', es: 'Formato de coordenadas', pt: 'Formato das coordenadas', it: 'Formato coordinate'),
                subtitle: store.coordFormat == CoordFormat.decimal
                    ? tr(zh: '十进制度 · 度分秒需 Pro', en: 'Decimal degrees · DMS with Pro', zht: '十進位度數 · 度分秒需 Pro', ja: '10 進数の度 · 度分秒は Pro', ko: '십진 도 · 도분초는 Pro', de: 'Dezimalgrad · GMS mit Pro', fr: 'Degrés décimaux · DMS avec Pro', es: 'Grados decimales · GMS con Pro', pt: 'Graus decimais · GMS com Pro', it: 'Gradi decimali · GMS con Pro')
                    : tr(zh: '度分秒', en: 'Degrees, minutes, seconds', zht: '度分秒', ja: '度分秒', ko: '도분초', de: 'Grad, Minuten, Sekunden', fr: 'Degrés, minutes, secondes', es: 'Grados, minutos, segundos', pt: 'Graus, minutos, segundos', it: 'Gradi, minuti, secondi'),
                trailing: icon(Icons.chevron_right),
                onTap: () => _pickCoords(context),
              ),
              DsRow(
                title: tr(zh: '海拔单位', en: 'Altitude unit', zht: '海拔單位', ja: '標高の単位', ko: '고도 단위', de: 'Höheneinheit', fr: 'Unité d’altitude', es: 'Unidad de altitud', pt: 'Unidade de altitude', it: 'Unità di altitudine'),
                subtitle: store.altUnit == AltUnit.meters ? tr(zh: '米', en: 'Metres', zht: '公尺', ja: 'メートル', ko: '미터', de: 'Meter', fr: 'Mètres', es: 'Metros', pt: 'Metros', it: 'Metri') : tr(zh: '英尺', en: 'Feet', zht: '英尺', ja: 'フィート', ko: '피트', de: 'Fuß', fr: 'Pieds', es: 'Pies', pt: 'Pés', it: 'Piedi'),
                trailing: icon(Icons.chevron_right),
                onTap: () => _pickAltitude(context),
              ),
              DsRow(
                title: tr(zh: '项目', en: 'Projects', zht: '專案', ja: 'プロジェクト', ko: '프로젝트', de: 'Projekte', fr: 'Projets', es: 'Proyectos', pt: 'Projetos', it: 'Progetti'),
                subtitle: tr(zh: '${store.projects.length} 个项目', en: store.projects.length == 1 ? '1 project' : '${store.projects.length} projects', zht: '${store.projects.length} 個專案', ja: '${store.projects.length} 件のプロジェクト', ko: '프로젝트 ${store.projects.length}개', de: store.projects.length == 1 ? '1 Projekt' : '${store.projects.length} Projekte', fr: store.projects.length == 1 ? '1 projet' : '${store.projects.length} projets', es: store.projects.length == 1 ? '1 proyecto' : '${store.projects.length} proyectos', pt: store.projects.length == 1 ? '1 projeto' : '${store.projects.length} projetos', it: store.projects.length == 1 ? '1 progetto' : '${store.projects.length} progetti'),
                trailing: icon(Icons.chevron_right),
                onTap: () => push(ProjectsScreen(store: store)),
              ),
              DsRow(
                title: tr(zh: '水印是怎么烧进去的', en: 'How the stamp works', zht: '浮水印是怎麼燒進去的', ja: 'スタンプのしくみ', ko: '스탬프 작동 방식', de: 'So funktioniert der Stempel', fr: 'Fonctionnement du tampon', es: 'Cómo funciona el sello', pt: 'Como funciona o carimbo', it: 'Come funziona il timbro'),
                subtitle: tr(zh: '拍摄数据直接写进像素', en: 'Captured data is burned into pixels', zht: '拍攝資料直接寫進像素', ja: '撮影データを画素に焼き込みます', ko: '촬영 데이터를 픽셀에 새깁니다', de: 'Aufnahmedaten werden in die Pixel eingebrannt', fr: 'Les données sont incrustées dans les pixels', es: 'Los datos se graban en los píxeles', pt: 'Os dados são gravados nos pixels', it: 'I dati vengono impressi nei pixel'),
                trailing: icon(Icons.chevron_right),
                onTap: () => push(const HowItWorksScreen()),
              ),
              DsRow(
                title: tr(zh: '给我们评分', en: 'Rate this app', zht: '為我們評分', ja: 'このアプリを評価', ko: '앱 평가하기', de: 'App bewerten', fr: 'Noter l’app', es: 'Valorar la app', pt: 'Avaliar o app', it: 'Valuta l’app'),
                trailing: icon(Icons.star_outline),
                // Opens the App Store review page; no reward, no fake stars.
                onTap: () => InAppReview.instance.openStoreListing(appStoreId: Branding.appStoreId),
              ),
              DsRow(
                title: tr(zh: '恢复购买', en: 'Restore purchases', zht: '回復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'),
                subtitle: store.pro ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro は解除済みです', ko: 'Pro 잠금 해제됨', de: 'Pro ist freigeschaltet', fr: 'Pro est débloqué', es: 'Pro está desbloqueado', pt: 'Pro desbloqueado', it: 'Pro è sbloccato') : null,
                trailing: icon(Icons.restore),
                onTap: () => PurchaseService.instance.restore(),
              ),
              DsRow(
                title: tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Info'),
                subtitle: tr(zh: '${Branding.appName} · 版本 ${Branding.version}', en: '${Branding.appName} · Version ${Branding.version}', zht: '${Branding.appName} · 版本 ${Branding.version}', ja: '${Branding.appName} · バージョン ${Branding.version}', ko: '${Branding.appName} · 버전 ${Branding.version}', de: '${Branding.appName} · Version ${Branding.version}', fr: '${Branding.appName} · Version ${Branding.version}', es: '${Branding.appName} · Versión ${Branding.version}', pt: '${Branding.appName} · Versão ${Branding.version}', it: '${Branding.appName} · Versione ${Branding.version}'),
                trailing: icon(Icons.info_outline),
                onTap: () => openTextPage(context, tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Info'), Branding.aboutText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProCard extends StatelessWidget {
  const _ProCard({required this.store});
  final FieldStampStore store;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.card),
        border: Border.all(color: c.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('SiteStamp Pro', style: display(22, FontWeight.w700, color: c.ink))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
            child: store.pro
                ? Text(tr(zh: '已解锁', en: 'Unlocked', zht: '已解鎖', ja: '解除済み', ko: '잠금 해제됨', de: 'Freigeschaltet', fr: 'Débloqué', es: 'Desbloqueado', pt: 'Desbloqueado', it: 'Sbloccato'), style: sys(12, FontWeight.w700, color: c.accent))
                : ProPriceText(fallback: r'$6.99', style: sys(12, FontWeight.w700, color: c.accent, tabular: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          store.pro
              ? tr(zh: '报告、多个项目、无角标。谢谢支持。', en: 'Reports, unlimited projects and no corner tag. Thank you.', zht: '報告、多個專案、無角標。謝謝支持。', ja: 'レポート、無制限のプロジェクト、ロゴなし。ありがとうございます。', ko: '보고서, 무제한 프로젝트, 모서리 표시 없음. 감사합니다.', de: 'Berichte, unbegrenzt Projekte, keine Eckmarke. Danke!', fr: 'Rapports, projets illimités, sans mention. Merci.', es: 'Informes, proyectos ilimitados y sin marca. Gracias.', pt: 'Relatórios, projetos ilimitados e sem marca. Obrigado.', it: 'Report, progetti illimitati e nessun marchio. Grazie.')
              : tr(zh: '报告、多个项目、去掉角标。', en: 'Reports, unlimited projects and no corner tag.', zht: '報告、多個專案、去掉角標。', ja: 'レポート、無制限のプロジェクト、ロゴなし。', ko: '보고서, 무제한 프로젝트, 모서리 표시 없음.', de: 'Berichte, unbegrenzt Projekte, keine Eckmarke.', fr: 'Rapports, projets illimités, sans mention.', es: 'Informes, proyectos ilimitados y sin marca.', pt: 'Relatórios, projetos ilimitados e sem marca.', it: 'Report, progetti illimitati e nessun marchio.'),
          style: sys(15, FontWeight.w400, height: 21, color: c.muted),
        ),
        if (!store.pro)
          Transform.translate(
            offset: const Offset(-6, 0),
            child: DsLink(label: tr(zh: '了解 Pro', en: 'Explore Pro', zht: '了解 Pro', ja: 'Pro を見る', ko: 'Pro 알아보기', de: 'Pro ansehen', fr: 'Découvrir Pro', es: 'Ver Pro', pt: 'Conhecer o Pro', it: 'Scopri Pro'), trailingIcon: Icons.chevron_right, onPressed: () => showPaywall(context, store)),
          )
        else
          const SizedBox(height: 8),
      ]),
    );
  }
}

class HowItWorksScreen extends StatelessWidget {
  const HowItWorksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final body = tr(
      zh: '''
SiteStamp 把每张照片都变成一份小小的现场证据。

按下快门时,应用会读取设备的 GPS(经纬度、海拔和精度)、磁力计方位和当前时间,连同项目名一起直接烧入照片的像素里。因为水印是在拍摄瞬间合成的(不是事后叠加),照片本身就承载着这份记录。

这些数值也会随每张照片一起保存,之后可以导出 PDF 巡检报告或 CSV 台账。拍摄时间(含时区)和 GPS 位置还会写进照片的 EXIF 信息,相册和地图应用可以直接读出拍摄地点。

拍出好水印的小技巧:
• 在户外给 GPS 几秒钟时间,让精度(显示为 ±米)达到理想值。
• 如果方位看起来不对,把手机按"8"字形晃动以校准罗盘。
• 海拔来自 GPS,可能有波动,仅供参考。

隐私:一切都在本机完成。SiteStamp 不申请网络权限——你的照片和坐标永远不会离开你的手机。
''',
      en: '''
SiteStamp turns every photo into a small piece of field evidence.

When you tap the shutter, the app reads your device's GPS (latitude, longitude, altitude and accuracy), the magnetometer bearing, and the current time — then burns them, together with the project name, directly into the photo's pixels. Because the stamp is composited at the moment of capture (not added afterward), the image itself carries the record.

The same values are also saved alongside each photo so you can export a PDF inspection report or a CSV ledger later. The capture time (with its time zone) and the GPS position are also written into the photo's EXIF data, so photo and map apps can place it.

Tips for good stamps:
• Give the GPS a few seconds outdoors to reach good accuracy (shown as ±metres).
• Move the phone in a figure-8 to calibrate the compass if the bearing looks off.
• Altitude comes from GPS and can vary; treat it as approximate.

Privacy: everything happens on this device. SiteStamp requests no network permission — your photos and coordinates never leave your phone.
''', zht: '''
SiteStamp 把每張照片都變成一份小小的現場證據。

按下快門時，App 會讀取裝置的 GPS（經緯度、海拔和精度）、磁力計方位和目前時間，連同專案名稱一起直接燒進照片的像素裡。因為浮水印是在拍攝瞬間合成的（不是事後疊加），照片本身就承載著這份紀錄。

這些數值也會隨每張照片一起儲存，之後可以匯出 PDF 巡檢報告或 CSV 台帳。拍攝時間（含時區）和 GPS 位置還會寫進照片的 EXIF 資料，相簿和地圖 App 可以直接讀出拍攝地點。

拍出好浮水印的小技巧：
• 在戶外給 GPS 幾秒鐘，讓精度（顯示為 ±公尺）達到理想值。
• 方位看起來不對時，把手機按「8」字形晃動來校準指南針。
• 海拔來自 GPS，可能會浮動，僅供參考。

隱私：一切都在本機完成。SiteStamp 不使用網路——你的照片和座標永遠不會離開你的手機。
''', ja: '''
SiteStamp は、撮るたびに写真を小さな現場記録に変えます。

シャッターを押すと、端末の GPS（緯度・経度・標高・精度）、磁気センサーの方位、現在時刻を読み取り、プロジェクト名と一緒に写真の画素へ直接焼き込みます。撮影の瞬間に合成するため（後から重ねるのではなく）、画像そのものが記録になります。

同じ値は写真ごとに保存され、あとから PDF 点検レポートや CSV 台帳として書き出せます。撮影日時（タイムゾーン付き）と GPS 位置は写真の EXIF にも書き込まれるので、写真アプリや地図アプリで場所を表示できます。

上手に記録するコツ:
• 屋外で数秒待ち、GPS の精度（±メートル表示）を上げましょう。
• 方位がおかしいときは、スマホを 8 の字に動かしてコンパスを補正します。
• 標高は GPS 由来でばらつきがあります。目安として扱ってください。

プライバシー: すべてこの端末内で処理します。SiteStamp はネットワークを使いません。写真と座標がスマホの外に出ることはありません。
''', ko: '''
SiteStamp는 사진 한 장 한 장을 작은 현장 기록으로 만듭니다.

셔터를 누르면 기기의 GPS(위도, 경도, 고도, 정확도), 자력계 방위, 현재 시간을 읽어 프로젝트 이름과 함께 사진의 픽셀에 바로 새깁니다. 나중에 덧붙이는 것이 아니라 촬영 순간에 합성하므로 이미지 자체가 기록이 됩니다.

같은 값은 사진마다 함께 저장되어 나중에 PDF 점검 보고서나 CSV 대장으로 내보낼 수 있습니다. 촬영 시간(시간대 포함)과 GPS 위치는 사진의 EXIF에도 기록되어 사진 앱과 지도 앱에서 위치를 표시할 수 있습니다.

좋은 스탬프를 위한 팁:
• 야외에서 몇 초 기다려 GPS 정확도(±미터로 표시)를 높이세요.
• 방위가 이상하면 휴대폰을 8자로 움직여 나침반을 보정하세요.
• 고도는 GPS 값이라 변동이 있으니 참고용으로 보세요.

개인정보: 모든 처리는 이 기기에서 이루어집니다. SiteStamp는 네트워크를 쓰지 않으며 사진과 좌표는 휴대폰 밖으로 나가지 않습니다.
''', de: '''
SiteStamp macht aus jedem Foto ein kleines Stück Baustellendokumentation.

Beim Auslösen liest die App GPS (Breite, Länge, Höhe und Genauigkeit), die Kompassrichtung und die Uhrzeit des Geräts und brennt sie zusammen mit dem Projektnamen direkt in die Pixel des Fotos. Weil der Stempel im Moment der Aufnahme entsteht (nicht nachträglich), trägt das Bild die Daten selbst.

Dieselben Werte werden zu jedem Foto gespeichert, damit du später einen PDF-Prüfbericht oder eine CSV-Liste exportieren kannst. Aufnahmezeit (mit Zeitzone) und GPS-Position stehen außerdem in den EXIF-Daten, sodass Foto- und Karten-Apps den Ort anzeigen.

Tipps für gute Stempel:
• Gib dem GPS draußen ein paar Sekunden, bis die Genauigkeit (±Meter) gut ist.
• Wirkt die Richtung falsch, bewege das Telefon in einer Acht, um den Kompass zu kalibrieren.
• Die Höhe stammt vom GPS und schwankt; nimm sie als Näherung.

Datenschutz: Alles passiert auf diesem Gerät. SiteStamp nutzt kein Netzwerk – deine Fotos und Koordinaten verlassen dein Telefon nie.
''', fr: '''
SiteStamp fait de chaque photo une petite preuve de terrain.

Au déclenchement, l’app lit le GPS de l’appareil (latitude, longitude, altitude et précision), le cap du magnétomètre et l’heure, puis les incruste avec le nom du projet directement dans les pixels de la photo. Le tampon étant composé au moment de la prise de vue (et non ajouté ensuite), l’image porte elle-même le relevé.

Ces valeurs sont aussi enregistrées avec chaque photo pour exporter plus tard un rapport d’inspection PDF ou un registre CSV. L’heure de prise de vue (avec son fuseau) et la position GPS sont également écrites dans les données EXIF, pour que les apps photo et cartes situent l’image.

Conseils pour de bons tampons :
• À l’extérieur, laissez quelques secondes au GPS pour atteindre une bonne précision (affichée en ±mètres).
• Si le cap semble faux, décrivez un 8 avec le téléphone pour calibrer la boussole.
• L’altitude vient du GPS et peut varier ; considérez-la comme approximative.

Confidentialité : tout se passe sur cet appareil. SiteStamp n’utilise pas le réseau ; vos photos et coordonnées ne quittent jamais votre téléphone.
''', es: '''
SiteStamp convierte cada foto en una pequeña prueba de campo.

Al disparar, la app lee el GPS del dispositivo (latitud, longitud, altitud y precisión), el rumbo del magnetómetro y la hora actual, y los graba junto con el nombre del proyecto directamente en los píxeles de la foto. Como el sello se compone en el momento de la captura (no se añade después), la propia imagen lleva el registro.

Los mismos valores se guardan con cada foto para exportar después un informe de inspección en PDF o un registro CSV. La hora de captura (con su zona horaria) y la posición GPS también se escriben en los datos EXIF, para que las apps de fotos y mapas sitúen la imagen.

Consejos para buenos sellos:
• En exteriores, dale unos segundos al GPS para lograr buena precisión (se muestra en ±metros).
• Si el rumbo parece incorrecto, mueve el teléfono en forma de 8 para calibrar la brújula.
• La altitud viene del GPS y puede variar; tómala como aproximada.

Privacidad: todo ocurre en este dispositivo. SiteStamp no usa la red: tus fotos y coordenadas nunca salen de tu teléfono.
''', pt: '''
O SiteStamp transforma cada foto em uma pequena prova de campo.

Ao fotografar, o app lê o GPS do aparelho (latitude, longitude, altitude e precisão), a direção do magnetômetro e a hora atual, e grava tudo, junto com o nome do projeto, direto nos pixels da foto. Como o carimbo é composto no momento da captura (e não adicionado depois), a própria imagem carrega o registro.

Os mesmos valores ficam salvos com cada foto para você exportar depois um relatório de inspeção em PDF ou um registro CSV. A hora da captura (com o fuso horário) e a posição GPS também vão para os dados EXIF, para apps de fotos e mapas localizarem a imagem.

Dicas para bons carimbos:
• Ao ar livre, dê alguns segundos ao GPS para chegar a uma boa precisão (mostrada em ±metros).
• Se a direção parecer errada, mova o celular em formato de 8 para calibrar a bússola.
• A altitude vem do GPS e pode variar; considere-a aproximada.

Privacidade: tudo acontece neste aparelho. O SiteStamp não usa a internet; suas fotos e coordenadas nunca saem do seu celular.
''', it: '''
SiteStamp trasforma ogni foto in una piccola prova sul campo.

Allo scatto, l’app legge il GPS del dispositivo (latitudine, longitudine, altitudine e precisione), la direzione del magnetometro e l’ora, e li imprime con il nome del progetto direttamente nei pixel della foto. Poiché il timbro viene composto al momento dello scatto (non aggiunto dopo), l’immagine stessa porta i dati.

Gli stessi valori vengono salvati con ogni foto, così puoi esportare in seguito un report di ispezione PDF o un registro CSV. L’ora dello scatto (con il fuso orario) e la posizione GPS vengono scritte anche nei dati EXIF, così le app di foto e mappe collocano l’immagine.

Consigli per buoni timbri:
• All’aperto, lascia al GPS qualche secondo per una buona precisione (mostrata in ±metri).
• Se la direzione sembra sbagliata, muovi il telefono a forma di 8 per calibrare la bussola.
• L’altitudine viene dal GPS e può variare; considerala approssimativa.

Privacy: tutto avviene su questo dispositivo. SiteStamp non usa la rete: foto e coordinate non lasciano mai il tuo telefono.
''',
    );
    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '水印是怎么烧进去的', en: 'How the stamp works', zht: '浮水印是怎麼燒進去的', ja: 'スタンプのしくみ', ko: '스탬프 작동 방식', de: 'So funktioniert der Stempel', fr: 'Fonctionnement du tampon', es: 'Cómo funciona el sello', pt: 'Como funciona o carimbo', it: 'Come funziona il timbro')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          child: Text(body.trim(), style: DsText.body(c).copyWith(height: 1.55)),
        ),
      ),
    );
  }
}
