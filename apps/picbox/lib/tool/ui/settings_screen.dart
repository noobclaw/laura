import 'dart:io';

import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../engine/output.dart';
import '../engine/resize_math.dart';
import '../pro.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';

/// Settings in the required order: Pro → Language → Privacy → app controls
/// (temporary files, open-source credits) → Rate → Restore → About.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.store});
  final PicboxStore store;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Future<int> _temp = _tempBytes();

  static Future<int> _tempBytes() async {
    try {
      final root = await WorkDirs.root();
      if (!await root.exists()) return 0;
      var total = 0;
      await for (final e in root.list(recursive: true)) {
        if (e is File) total += await e.length();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _pickLanguage(String? current) async {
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

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final store = widget.store;
    Widget icon(IconData i) => Icon(i, color: c.ink, size: 22);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '设置', en: 'Settings', zht: '前往設定', ja: '設定を開く', ko: '설정 열기', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni')),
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
                  onTap: () => _pickLanguage(code),
                ),
              ),
              DsRow(
                title: tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'),
                subtitle: tr(zh: '数据只留在这台设备上', en: 'Your data stays on this device', zht: '資料只留在這台裝置上', ja: 'データはこの端末の中だけ', ko: '데이터는 이 기기에만 남습니다', de: 'Deine Daten bleiben auf diesem Gerät', fr: 'Vos données restent sur cet appareil', es: 'Tus datos se quedan en este dispositivo', pt: 'Seus dados ficam neste aparelho', it: 'I tuoi dati restano su questo dispositivo'),
                trailing: icon(Icons.lock_outline),
                onTap: () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), Branding.privacyPolicy),
              ),
              FutureBuilder<int>(
                future: _temp,
                builder: (context, snap) => DsRow(
                  title: tr(zh: '清理临时文件', en: 'Clear temporary files', zht: '清除暫存檔', ja: '一時ファイルを削除', ko: '임시 파일 지우기', de: 'Temporäre Dateien löschen', fr: 'Effacer les fichiers temporaires', es: 'Borrar archivos temporales', pt: 'Limpar arquivos temporários', it: 'Elimina file temporanei'),
                  subtitle: tr(
                    zh: '${formatBytes(snap.data ?? 0)} · 原图不受影响',
                    en: '${formatBytes(snap.data ?? 0)} · originals remain untouched',
                    zht: '${formatBytes(snap.data ?? 0)} · 原圖不受影響',
                    ja: '${formatBytes(snap.data ?? 0)} · 元の写真はそのまま',
                    ko: '${formatBytes(snap.data ?? 0)} · 원본은 그대로',
                    de: '${formatBytes(snap.data ?? 0)} · Originale bleiben unberührt',
                    fr: '${formatBytes(snap.data ?? 0)} · originaux intacts',
                    es: '${formatBytes(snap.data ?? 0)} · los originales no se tocan',
                    pt: '${formatBytes(snap.data ?? 0)} · originais intactos',
                    it: '${formatBytes(snap.data ?? 0)} · originali intatti',
                  ),
                  trailing: icon(Icons.chevron_right),
                  onTap: () async {
                    await WorkDirs.clearAll();
                    store.forgetLastResults();
                    if (!mounted) return;
                    setState(() {
                      _temp = _tempBytes();
                    });
                    dsToast(this.context, tr(zh: '已清理', en: 'Cleared', zht: '已清除', ja: '削除しました', ko: '지웠습니다', de: 'Gelöscht', fr: 'Effacé', es: 'Borrado', pt: 'Limpo', it: 'Eliminati'));
                  },
                ),
              ),
              DsRow(
                title: tr(zh: '开源致谢', en: 'Open-source credits', zht: '開放原始碼致謝', ja: 'オープンソースのクレジット', ko: '오픈소스 고지', de: 'Open-Source-Hinweise', fr: 'Crédits open source', es: 'Créditos de código abierto', pt: 'Créditos de código aberto', it: 'Crediti open source'),
                subtitle: tr(zh: 'Apache 等开源许可的依赖', en: 'Apache-licensed dependencies', zht: '採用 Apache 等開源授權的套件', ja: 'Apache ライセンスなどの依存ライブラリ', ko: 'Apache 라이선스 등 의존 라이브러리', de: 'Abhängigkeiten unter Apache-Lizenz', fr: 'Dépendances sous licence Apache', es: 'Dependencias con licencia Apache', pt: 'Dependências com licença Apache', it: 'Dipendenze con licenza Apache'),
                trailing: icon(Icons.chevron_right),
                onTap: () => showLicensePage(context: context, applicationName: Branding.appName, applicationVersion: Branding.version),
              ),
              DsRow(
                title: tr(zh: '给我们评分', en: 'Rate this app', zht: '為這個 App 評分', ja: 'このアプリを評価', ko: '앱 평가하기', de: 'App bewerten', fr: 'Noter l’app', es: 'Valorar la app', pt: 'Avaliar o app', it: 'Valuta l’app'),
                trailing: icon(Icons.star_outline),
                onTap: () => InAppReview.instance.openStoreListing(appStoreId: Branding.appStoreId),
              ),
              DsRow(
                title: tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'),
                subtitle: store.pro ? tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro は解除済み', ko: 'Pro 잠금 해제됨', de: 'Pro ist freigeschaltet', fr: 'Pro est débloqué', es: 'Pro está desbloqueado', pt: 'Pro desbloqueado', it: 'Pro è sbloccato') : null,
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
  final PicboxStore store;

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
          Expanded(child: Text(tr(zh: '图片万能箱 Pro', en: 'PicWorks Pro', zht: 'PicWorks Pro', ja: 'PicWorks Pro', ko: 'PicWorks Pro', de: 'PicWorks Pro', fr: 'PicWorks Pro', es: 'PicWorks Pro', pt: 'PicWorks Pro', it: 'PicWorks Pro'), style: display(21, FontWeight.w600, color: c.ink))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            color: c.soft,
            child: store.pro
                ? Text(tr(zh: '已解锁', en: 'Unlocked', zht: '已解鎖', ja: '解除済み', ko: '잠금 해제됨', de: 'Freigeschaltet', fr: 'Débloqué', es: 'Desbloqueado', pt: 'Desbloqueado', it: 'Sbloccato'), style: sys(12, FontWeight.w700, color: c.accent))
                : ProPriceText(fallback: kProFallbackPrice, style: sys(12, FontWeight.w700, color: c.accent, tabular: true)),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          tr(zh: '不限张数批处理、转成 WebP 和水印预设。', en: 'Unlimited batches, converting to WebP and watermark presets.', zht: '不限張數批次處理、轉成 WebP 和浮水印預設。', ja: '枚数無制限の一括処理、WebP 変換、透かしプリセット。', ko: '장수 제한 없는 일괄 처리, WebP 변환, 워터마크 프리셋.', de: 'Unbegrenzte Stapel, WebP-Konvertierung und Wasserzeichen-Vorlagen.', fr: 'Lots illimités, conversion en WebP et préréglages de filigrane.', es: 'Lotes ilimitados, conversión a WebP y preajustes de marca de agua.', pt: 'Lotes ilimitados, conversão para WebP e predefinições de marca d’água.', it: 'Lotti illimitati, conversione in WebP e preset di filigrana.'),
          style: sys(14, FontWeight.w400, height: 20, color: c.muted),
        ),
        if (!store.pro) ...[
          const SizedBox(height: 4),
          Transform.translate(
            offset: const Offset(-6, 0),
            child: DsLink(
              label: tr(zh: '了解 Pro', en: 'Explore Pro', zht: '了解 Pro', ja: 'Pro について', ko: 'Pro 알아보기', de: 'Pro ansehen', fr: 'Découvrir Pro', es: 'Ver Pro', pt: 'Conhecer o Pro', it: 'Scopri Pro'),
              trailingIcon: Icons.chevron_right,
              onPressed: () => showProSheet(context),
            ),
          ),
        ] else
          const SizedBox(height: 8),
      ]),
    );
  }
}
