import CoreML
import ImageIO
import UIKit
import UniformTypeIdentifiers

/// Shared by the Photos editing extension and the share extension: restore
/// one photo on this device with the bundled Core ML Real-ESRGAN models.
///
/// Restoring from Photos or the share sheet is a PixelLift Pro feature: the
/// app writes its Pro state to a shared keychain group (SharedPro, written by
/// MediaBridge `syncShared`) and the extensions read it here. A free user sees what the
/// feature does and where to unlock it, never a half-working tool.
enum PixelLiftShared {
  static var isPro: Bool { SharedPro.isPro }

  /// Extensions run under a tighter memory ceiling than the app, so the
  /// output is capped well below the app's 24 MP.
  static let maxOutPixels = 16_000_000
  static let modelTile: Int32 = 256
  static let overlap: Int32 = 12
}

/// Short UI strings in the app's eight languages.
enum L {
  private static let lang: String = {
    let p = Locale.preferredLanguages.first?.lowercased() ?? "en"
    if p.hasPrefix("zh-hant") || p.hasPrefix("zh-tw") || p.hasPrefix("zh-hk") || p.hasPrefix("zh-mo") { return "zht" }
    if p.hasPrefix("zh") { return "zh" }
    for code in ["ja", "ko", "es", "pt", "de", "fr", "it"] where p.hasPrefix(code) { return code }
    return "en"
  }()

  private static func t(_ m: [String: String]) -> String { m[lang] ?? m["en"]! }

  static var restore: String { t(["en": "Restore", "zh": "修复", "zht": "修復", "ja": "復元", "es": "Restaurar", "pt": "Restaurar", "de": "Restaurieren", "fr": "Restaurer", "ko": "복원", "it": "Restaura"]) }
  static var restoring: String { t(["en": "Restoring on this device…", "zh": "正在本机修复…", "zht": "正在本機修復…", "ja": "この端末で復元中…", "es": "Restaurando en este dispositivo…", "pt": "Restaurando neste aparelho…", "de": "Wird auf diesem Gerät restauriert …", "fr": "Restauration sur l'appareil…", "ko": "이 기기에서 복원 중…", "it": "Restauro sul dispositivo…"]) }
  static var done: String { t(["en": "Restored. Tap Done to keep it.", "zh": "修复完成，点「完成」保留。", "zht": "修復完成，點「完成」保留。", "ja": "復元しました。「完了」で保存します。", "es": "Listo. Toca Listo para conservarla.", "pt": "Pronto. Toque em OK para manter.", "de": "Fertig. Tippe auf „Fertig“, um es zu behalten.", "fr": "Terminé. Touchez OK pour la garder.", "ko": "복원했습니다. \"완료\"를 눌러 저장하세요.", "it": "Fatto. Tocca Fine per tenerla."]) }
  static var save: String { t(["en": "Save to Photos", "zh": "存到相册", "zht": "存到相簿", "ja": "写真に保存", "es": "Guardar en Fotos", "pt": "Salvar em Fotos", "de": "In Fotos sichern", "fr": "Enregistrer dans Photos", "ko": "사진에 저장", "it": "Salva in Foto"]) }
  static var saved: String { t(["en": "Saved to Photos", "zh": "已存到相册", "zht": "已存到相簿", "ja": "写真に保存しました", "es": "Guardada en Fotos", "pt": "Salva em Fotos", "de": "In Fotos gesichert", "fr": "Enregistrée dans Photos", "ko": "사진에 저장했습니다", "it": "Salvata in Foto"]) }
  static var scale: String { t(["en": "Scale", "zh": "放大", "zht": "放大", "ja": "倍率", "es": "Escala", "pt": "Escala", "de": "Skalierung", "fr": "Échelle", "ko": "배율", "it": "Scala"]) }
  static var denoise: String { t(["en": "Denoise", "zh": "降噪", "zht": "降噪", "ja": "ノイズ除去", "es": "Reducir ruido", "pt": "Reduzir ruído", "de": "Entrauschen", "fr": "Débruitage", "ko": "노이즈 제거", "it": "Riduzione rumore"]) }
  static var off: String { t(["en": "Off", "zh": "关", "zht": "關", "ja": "オフ", "es": "No", "pt": "Não", "de": "Aus", "fr": "Non", "ko": "끔", "it": "No"]) }
  static var light: String { t(["en": "Light", "zh": "轻度", "zht": "輕度", "ja": "弱", "es": "Suave", "pt": "Leve", "de": "Leicht", "fr": "Léger", "ko": "약하게", "it": "Leggera"]) }
  static var strong: String { t(["en": "Strong", "zh": "强", "zht": "強", "ja": "強", "es": "Fuerte", "pt": "Forte", "de": "Stark", "fr": "Fort", "ko": "강하게", "it": "Forte"]) }
  static var cancel: String { t(["en": "Cancel", "zh": "取消", "zht": "取消", "ja": "キャンセル", "es": "Cancelar", "pt": "Cancelar", "de": "Abbrechen", "fr": "Annuler", "ko": "취소", "it": "Annulla"]) }
  static var proTitle: String { t(["en": "A PixelLift Pro feature", "zh": "这是 PixelLift Pro 功能", "zht": "這是 PixelLift Pro 功能", "ja": "PixelLift Pro の機能です", "es": "Función de PixelLift Pro", "pt": "Recurso do PixelLift Pro", "de": "Eine Funktion von PixelLift Pro", "fr": "Une fonction PixelLift Pro", "ko": "PixelLift Pro 기능입니다", "it": "Una funzione di PixelLift Pro"]) }
  static var proBody: String { t(["en": "Restore photos right from Photos and the share sheet, on this device, at 2× or 4×. Unlock Pro once in the PixelLift app — no subscription.", "zh": "在「照片」和分享菜单里直接修复照片，在本机完成，2 倍或 4 倍。在 PixelLift App 里一次买断解锁 Pro，不是订阅。", "zht": "在「照片」和分享選單裡直接修復照片，在本機完成，2 倍或 4 倍。在 PixelLift App 裡一次買斷解鎖 Pro，不是訂閱。", "ja": "「写真」や共有メニューから直接、この端末で 2 倍・4 倍に復元。PixelLift アプリで Pro を一度購入するだけ。サブスクではありません。", "es": "Restaura fotos desde Fotos y el menú Compartir, en tu dispositivo, a 2× o 4×. Desbloquea Pro una vez en la app PixelLift, sin suscripción.", "pt": "Restaure fotos direto do app Fotos e do menu Compartilhar, no aparelho, em 2× ou 4×. Desbloqueie o Pro uma vez no app PixelLift, sem assinatura.", "de": "Fotos direkt aus Fotos und dem Teilen-Menü restaurieren, auf dem Gerät, 2× oder 4×. Pro einmal in der PixelLift-App freischalten – kein Abo.", "fr": "Restaurez vos photos depuis Photos et le menu Partager, sur l'appareil, en 2× ou 4×. Débloquez Pro une fois dans l'app PixelLift, sans abonnement.", "ko": "사진 앱과 공유 시트에서 바로, 이 기기에서 2배 또는 4배로 사진을 복원하세요. PixelLift 앱에서 Pro를 한 번만 구매하면 됩니다. 구독이 아닙니다.", "it": "Restaura le foto direttamente da Foto e dal foglio di condivisione, sul dispositivo, a 2× o 4×. Sblocca Pro una volta nell’app PixelLift, senza abbonamento."]) }
  static var failed: String { t(["en": "Restoration failed on this photo.", "zh": "这张照片修复失败。", "zht": "這張照片修復失敗。", "ja": "この写真は復元できませんでした。", "es": "No se pudo restaurar esta foto.", "pt": "Não foi possível restaurar esta foto.", "de": "Dieses Foto konnte nicht restauriert werden.", "fr": "Échec de la restauration de cette photo.", "ko": "이 사진은 복원하지 못했습니다.", "it": "Impossibile restaurare questa foto."]) }
}

enum RestoreError: Error { case model, memory, cancelled, failed }

/// Runs the bundled Core ML model over a CGImage. The compiled models ship in
/// the extension bundle (Xcode compiles the .mlpackage sources).
final class ExtensionUpscaler {
  private var engine: PhotoLiftCoreML?
  private var engineModel: String?

  func cancel() { engine?.cancel() }

  /// [model] is general-x4v3-dn0 / -dn05 / -dn1; [scale] is 2 or 4.
  func run(_ image: CGImage, scale: Int, model: String, progress: @escaping (Double) -> Void) throws -> CGImage {
    if engine == nil || engineModel != model {
      guard let url = Bundle.main.url(forResource: model, withExtension: "mlmodelc") else { throw RestoreError.model }
      engine = try PhotoLiftCoreML(compiledModelURL: url, modelTile: PixelLiftShared.modelTile)
      engineModel = model
    }
    guard let engine = engine else { throw RestoreError.model }

    // Fit the input so the output stays inside the extension's budget.
    var w = image.width, h = image.height
    let maxIn = Double(PixelLiftShared.maxOutPixels) / Double(scale * scale)
    if Double(w * h) > maxIn {
      let f = (maxIn / Double(w * h)).squareRoot()
      w = max(1, Int(Double(w) * f)); h = max(1, Int(Double(h) * f))
    }
    let inStride = w * 4
    guard let inBuf = calloc(h, inStride) else { throw RestoreError.memory }
    defer { free(inBuf) }
    let space = CGColorSpaceCreateDeviceRGB()
    let rgbx = CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    guard let inCtx = CGContext(data: inBuf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: inStride,
                                space: space, bitmapInfo: rgbx) else { throw RestoreError.memory }
    inCtx.interpolationQuality = .high
    inCtx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))

    let ow = w * scale, oh = h * scale, outStride = ow * 4
    guard let outBuf = calloc(oh, outStride) else { throw RestoreError.memory }
    defer { free(outBuf) }
    let rc = engine.processRGBA(inBuf.assumingMemoryBound(to: UInt8.self), width: Int32(w), height: Int32(h),
                                inStride: Int32(inStride), output: outBuf.assumingMemoryBound(to: UInt8.self),
                                outStride: Int32(outStride), scale: Int32(scale), overlap: PixelLiftShared.overlap) { done, total in
      progress(total > 0 ? Double(done) / Double(total) : 0)
    }
    if rc == PhotoLiftCoreMLCancelled { throw RestoreError.cancelled }
    if rc != PhotoLiftCoreMLOk { throw RestoreError.failed }
    guard let outCtx = CGContext(data: outBuf, width: ow, height: oh, bitsPerComponent: 8, bytesPerRow: outStride,
                                 space: space, bitmapInfo: rgbx),
          let out = outCtx.makeImage() else { throw RestoreError.memory }
    return out
  }

  /// Decodes a file upright (EXIF orientation applied) at full size.
  static func loadUpright(_ url: URL) -> CGImage? {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
          let pw = props[kCGImagePropertyPixelWidth] as? Int,
          let ph = props[kCGImagePropertyPixelHeight] as? Int else { return nil }
    let opts: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: max(pw, ph),
    ]
    return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
  }

  static func writeJPEG(_ image: CGImage, to url: URL) -> Bool {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { return false }
    CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.94] as CFDictionary)
    return CGImageDestinationFinalize(dest)
  }
}

/// The extension screen: preview, scale and denoise choices, Restore with
/// progress and Cancel. The host (Photos or the share sheet) decides what
/// happens with the result through [onRestored].
final class RestorePanelViewController: UIViewController {
  /// Once a result is on screen a late-arriving source must not replace it.
  var source: CGImage? { didSet { if isViewLoaded && result == nil { imageView.image = source.map { UIImage(cgImage: $0) } } } }
  /// True while only a screen-sized preview is loaded (Photos hands the
  /// extension a placeholder first): Restore waits for the full-size photo so
  /// the edit is never made from the small preview.
  var waitingForFullImage = false { didSet { if isViewLoaded { button.isEnabled = !waitingForFullImage } } }
  private(set) var result: CGImage?
  var onRestored: ((CGImage) -> Void)?
  /// Share extension: an extra primary action after restoring.
  var finishTitle: String?
  var onFinish: ((CGImage) -> Void)?

  private let upscaler = ExtensionUpscaler()
  private let imageView = UIImageView()
  private let scaleControl = UISegmentedControl(items: ["2×", "4×"])
  private lazy var denoiseControl = UISegmentedControl(items: [L.off, L.light, L.strong])
  private let progress = UIProgressView(progressViewStyle: .default)
  private let status = UILabel()
  private let button = UIButton(type: .system)
  private var running = false

  private let accent = UIColor(red: 0xB8 / 255.0, green: 0x26 / 255.0, blue: 0x5B / 255.0, alpha: 1)

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    imageView.contentMode = .scaleAspectFit
    imageView.image = source.map { UIImage(cgImage: $0) }
    imageView.backgroundColor = .secondarySystemBackground
    imageView.layer.cornerRadius = 12
    imageView.clipsToBounds = true
    scaleControl.selectedSegmentIndex = 0
    denoiseControl.selectedSegmentIndex = 1
    progress.progressTintColor = accent
    progress.isHidden = true
    status.font = .preferredFont(forTextStyle: .footnote)
    status.textColor = .secondaryLabel
    status.numberOfLines = 0
    status.textAlignment = .center
    var cfg = UIButton.Configuration.filled()
    cfg.baseBackgroundColor = accent
    cfg.cornerStyle = .large
    cfg.title = L.restore
    button.configuration = cfg
    button.addTarget(self, action: #selector(tap), for: .touchUpInside)
    button.isEnabled = !waitingForFullImage

    let scaleLabel = label(L.scale), denoiseLabel = label(L.denoise)
    let stack = UIStackView(arrangedSubviews: [imageView, scaleLabel, scaleControl, denoiseLabel, denoiseControl, progress, status, button])
    stack.axis = .vertical
    stack.spacing = 10
    stack.setCustomSpacing(18, after: imageView)
    stack.setCustomSpacing(18, after: denoiseControl)
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
      stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
      stack.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
      imageView.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.42),
      button.heightAnchor.constraint(equalToConstant: 50),
    ])

    if !PixelLiftShared.isPro {
      [scaleLabel, scaleControl, denoiseLabel, denoiseControl].forEach { $0.isHidden = true }
      status.text = L.proTitle + "\n" + L.proBody
      status.font = .preferredFont(forTextStyle: .callout)
      status.textColor = .label
      button.isHidden = true
    }
  }

  private func label(_ text: String) -> UILabel {
    let l = UILabel()
    l.text = text
    l.font = .preferredFont(forTextStyle: .subheadline)
    return l
  }

  private var model: String {
    ["general-x4v3-dn0", "general-x4v3-dn05", "general-x4v3-dn1"][max(0, min(2, denoiseControl.selectedSegmentIndex))]
  }

  @objc private func tap() {
    if running { upscaler.cancel(); return }
    if let r = result, let finish = onFinish { finish(r); return }
    guard !waitingForFullImage, let src = source else { return }
    running = true
    result = nil
    progress.isHidden = false
    progress.progress = 0
    status.text = L.restoring
    setButton(L.cancel)
    scaleControl.isEnabled = false
    denoiseControl.isEnabled = false
    let scale = scaleControl.selectedSegmentIndex == 1 ? 4 : 2
    let model = self.model
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      guard let self = self else { return }
      let outcome = Result { try self.upscaler.run(src, scale: scale, model: model) { p in
        DispatchQueue.main.async { self.progress.setProgress(Float(p), animated: true) }
      } }
      DispatchQueue.main.async {
        self.running = false
        self.progress.isHidden = true
        self.scaleControl.isEnabled = true
        self.denoiseControl.isEnabled = true
        switch outcome {
        case .success(let img):
          self.result = img
          self.imageView.image = UIImage(cgImage: img)
          self.status.text = self.finishTitle == nil ? L.done : nil
          self.setButton(self.finishTitle ?? L.restore)
          self.onRestored?(img)
        case .failure(let e):
          self.status.text = (e as? RestoreError) == .cancelled ? nil : L.failed
          self.setButton(L.restore)
        }
      }
    }
  }

  func showMessage(_ text: String) { status.text = text }

  private func setButton(_ title: String) {
    var cfg = button.configuration
    cfg?.title = title
    button.configuration = cfg
  }
}
