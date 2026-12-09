import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';

/// Per-run scratch directory. A 32-frame full-resolution run writes about a
/// gigabyte of aligned frames here, so it is cleared on the next launch as
/// well as at the end of every run — a force-quit must not leave that behind.
class WorkDirs {
  WorkDirs._();

  static Directory? _root;

  static Future<Directory> root() async {
    if (_root != null) return _root!;
    final tmp = await getTemporaryDirectory();
    final d = Directory('${tmp.path}/astropile');
    if (!await d.exists()) await d.create(recursive: true);
    _root = d;
    return d;
  }

  static int _seq = 0;

  /// A directory nothing else is using. The counter matters: two runs
  /// started in the same millisecond would otherwise share a directory and
  /// overwrite each other's aligned frames.
  static Future<Directory> fresh(String kind) async {
    final r = await root();
    final d = Directory(
        '${r.path}/$kind-${DateTime.now().millisecondsSinceEpoch}-${_seq++}');
    await d.create(recursive: true);
    return d;
  }

  /// Best-effort delete of everything from previous sessions.
  static Future<void> clearAll() async {
    try {
      final r = await root();
      await for (final e in r.list()) {
        try {
          await e.delete(recursive: true);
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('workdir cleanup skipped: $e');
    }
  }

  /// Total bytes currently held in the scratch tree.
  static Future<int> usedBytes() async {
    var total = 0;
    try {
      final r = await root();
      await for (final e in r.list(recursive: true, followLinks: false)) {
        if (e is File) {
          try {
            total += await e.length();
          } catch (_) {}
        }
      }
    } catch (e) {
      debugPrint('workdir size skipped: $e');
    }
    return total;
  }
}

/// Where the share sheet should anchor (iPad presents it as a popover and
/// share_plus refuses to open one without an origin rect).
Rect shareOriginOf(BuildContext context) {
  final box = context.findRenderObject() as RenderBox?;
  if (box == null || !box.hasSize) {
    final size = MediaQuery.sizeOf(context);
    return Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2), width: 1, height: 1);
  }
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Outcome of a save-to-Photos attempt, already localised.
class SaveOutcome {
  const SaveOutcome({required this.saved, this.error, this.permanentlyDenied = false});
  final bool saved;

  /// Set when the save failed; null on success.
  final String? error;

  /// True when the OS will not show the prompt again — offer "open settings".
  final bool permanentlyDenied;
}

/// Save one finished image to the system Photos library.
///
/// Permission flow (PIPELINE G2): ask → on denial return a visible reason →
/// on permanent denial the caller offers the system settings page.
Future<SaveOutcome> saveToPhotos(String path) async {
  try {
    var access = await Gal.hasAccess();
    if (!access) access = await Gal.requestAccess();
    if (!access) {
      return SaveOutcome(
        saved: false,
        error: tr(
          zh: '没有相册写入权限,无法保存。你可以在系统设置里允许「添加照片」,或改用「分享」。',
          en: 'Photos permission was denied, so nothing was saved. Allow "Add Photos" in system settings, or use Share instead.', zht: '沒有相簿寫入權限，因此沒有儲存。你可以在系統設定中允許「加入照片」，或改用「分享」。', ja: '写真への追加が許可されていないため、保存していません。設定で「写真を追加」を許可するか、「共有」を使ってください。', ko: '사진 추가 권한이 없어 저장하지 않았습니다. 설정에서 ‘사진 추가’를 허용하거나 ‘공유’를 사용하세요.', de: 'Kein Zugriff auf Fotos, daher wurde nichts gesichert. Erlaube „Fotos hinzufügen“ in den Einstellungen oder nutze „Teilen“.', fr: 'Accès aux Photos refusé : rien n’a été enregistré. Autorisez « Ajouter des photos » dans Réglages, ou utilisez Partager.', es: 'Se denegó el permiso de Fotos, así que no se guardó nada. Permite «Añadir fotos» en Ajustes o usa Compartir.', pt: 'A permissão de Fotos foi negada, então nada foi salvo. Permita “Adicionar Fotos” em Ajustes ou use Compartilhar.', it: 'Permesso Foto negato: non è stato salvato nulla. Consenti «Aggiungi foto» in Impostazioni o usa Condividi.',
        ),
        permanentlyDenied: true,
      );
    }
  } on GalException catch (e) {
    return SaveOutcome(
        saved: false,
        error: _galMessage(e),
        permanentlyDenied: e.type == GalExceptionType.accessDenied);
  } catch (e) {
    return SaveOutcome(
        saved: false, error: '${tr(zh: '无法访问相册', en: 'Could not access Photos', zht: '無法存取照片', ja: '写真にアクセスできません', ko: '사진에 접근할 수 없습니다', de: 'Kein Zugriff auf Fotos', fr: 'Impossible d’accéder aux Photos', es: 'No se puede acceder a Fotos', pt: 'Não foi possível acessar Fotos', it: 'Impossibile accedere a Foto')}: $e');
  }

  try {
    await Gal.putImage(path);
    return const SaveOutcome(saved: true);
  } on GalException catch (e) {
    return SaveOutcome(
        saved: false,
        error: _galMessage(e),
        permanentlyDenied: e.type == GalExceptionType.accessDenied);
  } catch (e) {
    return SaveOutcome(saved: false, error: '${tr(zh: '保存失败', en: 'Save failed', zht: '儲存失敗', ja: '保存できませんでした', ko: '저장하지 못했습니다', de: 'Sichern fehlgeschlagen', fr: 'Échec de l’enregistrement', es: 'No se pudo guardar', pt: 'Falha ao salvar', it: 'Salvataggio non riuscito')}: $e');
  }
}

/// Save a whole burst to Photos, asking for access once rather than per file.
///
/// Reports the first failure and stops: thirty identical "permission denied"
/// snackbars help nobody, and once the library refuses one frame it will
/// refuse the rest. A partial save is still reported as an error, with the
/// count, so the user knows the burst is only half there.
Future<SaveOutcome> saveManyToPhotos(List<String> paths) async {
  if (paths.isEmpty) return const SaveOutcome(saved: true);
  try {
    var access = await Gal.hasAccess();
    if (!access) access = await Gal.requestAccess();
    if (!access) {
      return SaveOutcome(
        saved: false,
        error: tr(
          zh: '没有相册写入权限,拍下的原片没有存进相册(叠加不受影响)。可以在系统设置里允许「添加照片」。',
          en: 'Photos permission was denied, so the frames you shot were not added to your library. Stacking is unaffected. You can allow "Add Photos" in system settings.', zht: '沒有相簿寫入權限，拍下的原片沒有存進相簿（疊加不受影響）。你可以在系統設定中允許「加入照片」。', ja: '写真への追加が許可されていないため、撮影したフレームはライブラリに入っていません(重ね合わせには影響しません)。設定で「写真を追加」を許可できます。', ko: '사진 추가 권한이 없어 찍은 프레임을 보관함에 넣지 못했습니다(합성에는 영향 없음). 설정에서 ‘사진 추가’를 허용할 수 있습니다.', de: 'Kein Zugriff auf Fotos, daher wurden die aufgenommenen Bilder nicht in die Mediathek gelegt. Das Stapeln ist nicht betroffen. Du kannst „Fotos hinzufügen“ in den Einstellungen erlauben.', fr: 'Accès aux Photos refusé : les images prises n’ont pas été ajoutées à la photothèque. L’empilement n’est pas concerné. Vous pouvez autoriser « Ajouter des photos » dans Réglages.', es: 'Se denegó el permiso de Fotos, así que los fotogramas no se añadieron a tu fototeca. El apilado no se ve afectado. Puedes permitir «Añadir fotos» en Ajustes.', pt: 'A permissão de Fotos foi negada, então os quadros não foram para a sua biblioteca. O empilhamento não é afetado. Você pode permitir “Adicionar Fotos” em Ajustes.', it: 'Permesso Foto negato: i fotogrammi scattati non sono stati aggiunti alla libreria. L’impilamento non cambia. Puoi consentire «Aggiungi foto» in Impostazioni.',
        ),
        permanentlyDenied: true,
      );
    }
  } on GalException catch (e) {
    return SaveOutcome(
        saved: false,
        error: _galMessage(e),
        permanentlyDenied: e.type == GalExceptionType.accessDenied);
  } catch (e) {
    return SaveOutcome(
        saved: false, error: '${tr(zh: '无法访问相册', en: 'Could not access Photos', zht: '無法存取照片', ja: '写真にアクセスできません', ko: '사진에 접근할 수 없습니다', de: 'Kein Zugriff auf Fotos', fr: 'Impossible d’accéder aux Photos', es: 'No se puede acceder a Fotos', pt: 'Não foi possível acessar Fotos', it: 'Impossibile accedere a Foto')}: $e');
  }

  var done = 0;
  for (final p in paths) {
    try {
      await Gal.putImage(p);
      done++;
    } on GalException catch (e) {
      return SaveOutcome(
        saved: false,
        error: '${tr(zh: '原片存了 $done/${paths.length} 张就失败了', en: 'Saved $done of ${paths.length} frames, then failed', zht: '原片存了 $done/${paths.length} 張就失敗了', ja: '$done/${paths.length} 枚保存したところで失敗しました', ko: '$done/${paths.length}장 저장 후 실패했습니다', de: '$done von ${paths.length} Bildern gesichert, dann Fehler', fr: '$done images sur ${paths.length} enregistrées, puis échec', es: 'Se guardaron $done de ${paths.length} fotogramas y luego falló', pt: '$done de ${paths.length} quadros salvos e depois falhou', it: 'Salvati $done fotogrammi su ${paths.length}, poi errore')}: ${_galMessage(e)}',
        permanentlyDenied: e.type == GalExceptionType.accessDenied,
      );
    } catch (e) {
      return SaveOutcome(
        saved: false,
        error: '${tr(zh: '原片存了 $done/${paths.length} 张就失败了', en: 'Saved $done of ${paths.length} frames, then failed', zht: '原片存了 $done/${paths.length} 張就失敗了', ja: '$done/${paths.length} 枚保存したところで失敗しました', ko: '$done/${paths.length}장 저장 후 실패했습니다', de: '$done von ${paths.length} Bildern gesichert, dann Fehler', fr: '$done images sur ${paths.length} enregistrées, puis échec', es: 'Se guardaron $done de ${paths.length} fotogramas y luego falló', pt: '$done de ${paths.length} quadros salvos e depois falhou', it: 'Salvati $done fotogrammi su ${paths.length}, poi errore')}: $e',
      );
    }
  }
  return const SaveOutcome(saved: true);
}

String _galMessage(GalException e) => switch (e.type) {
      GalExceptionType.accessDenied => tr(
          zh: '没有相册写入权限,无法保存。你可以在系统设置里允许「添加照片」,或改用「分享」。',
          en: 'Photos permission was denied. Allow "Add Photos" in system settings, or use Share instead.', zht: '沒有相簿寫入權限。請在系統設定中允許「加入照片」，或改用「分享」。', ja: '写真への追加が許可されていません。設定で「写真を追加」を許可するか、「共有」を使ってください。', ko: '사진 추가 권한이 없습니다. 설정에서 ‘사진 추가’를 허용하거나 ‘공유’를 사용하세요.', de: 'Kein Zugriff auf Fotos. Erlaube „Fotos hinzufügen“ in den Einstellungen oder nutze „Teilen“.', fr: 'Accès aux Photos refusé. Autorisez « Ajouter des photos » dans Réglages, ou utilisez Partager.', es: 'Se denegó el permiso de Fotos. Permite «Añadir fotos» en Ajustes o usa Compartir.', pt: 'A permissão de Fotos foi negada. Permita “Adicionar Fotos” em Ajustes ou use Compartilhar.', it: 'Permesso Foto negato. Consenti «Aggiungi foto» in Impostazioni o usa Condividi.'),
      GalExceptionType.notEnoughSpace =>
        tr(zh: '设备存储空间不足,无法保存。', en: 'Not enough storage space to save.', zht: '裝置儲存空間不足，無法儲存。', ja: '空き容量が足りず、保存できません。', ko: '저장 공간이 부족해 저장할 수 없습니다.', de: 'Nicht genug Speicherplatz zum Sichern.', fr: 'Espace de stockage insuffisant.', es: 'No hay espacio suficiente para guardar.', pt: 'Espaço insuficiente para salvar.', it: 'Spazio di archiviazione insufficiente.'),
      GalExceptionType.notSupportedFormat => tr(
          zh: '系统相册不支持这个格式,请改用「分享」保存到文件。',
          en: 'The Photos app does not accept this format; use Share to save it as a file.', zht: '照片 App 不支援這個格式，請改用「分享」存成檔案。', ja: '写真アプリはこの形式に対応していません。「共有」からファイルとして保存してください。', ko: '사진 앱이 이 형식을 받지 않습니다. ‘공유’로 파일로 저장하세요.', de: 'Die Fotos-App nimmt dieses Format nicht an; sichere es über „Teilen“ als Datei.', fr: 'L’app Photos n’accepte pas ce format ; utilisez Partager pour l’enregistrer comme fichier.', es: 'La app Fotos no acepta este formato; usa Compartir para guardarlo como archivo.', pt: 'O app Fotos não aceita este formato; use Compartilhar para salvar como arquivo.', it: 'L’app Foto non accetta questo formato: usa Condividi per salvarlo come file.'),
      GalExceptionType.unexpected =>
        '${tr(zh: '保存失败', en: 'Save failed', zht: '儲存失敗', ja: '保存できませんでした', ko: '저장하지 못했습니다', de: 'Sichern fehlgeschlagen', fr: 'Échec de l’enregistrement', es: 'No se pudo guardar', pt: 'Falha ao salvar', it: 'Salvataggio non riuscito')}: ${e.platformException.message ?? ''}'.trim(),
    };

/// Open the app's page in system settings (permanent permission denial).
Future<void> openSystemSettings() async {
  try {
    await openAppSettings();
  } catch (e) {
    debugPrint('openAppSettings failed: $e');
  }
}

/// Hand the finished image to the system share sheet.
Future<String?> shareFile(String path, {Rect? origin}) async {
  try {
    await SharePlus.instance
        .share(ShareParams(files: [XFile(path)], sharePositionOrigin: origin));
    return null;
  } catch (e) {
    return '${tr(zh: '分享失败', en: 'Share failed', zht: '分享失敗', ja: '共有できませんでした', ko: '공유하지 못했습니다', de: 'Teilen fehlgeschlagen', fr: 'Échec du partage', es: 'No se pudo compartir', pt: 'Falha ao compartilhar', it: 'Condivisione non riuscita')}: $e';
  }
}
