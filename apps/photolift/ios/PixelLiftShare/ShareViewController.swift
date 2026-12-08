import Photos
import UIKit
import UniformTypeIdentifiers

/// "PixelLift" in the share sheet: restore the shared photo on this device
/// and save the result to Photos (add-only access), without opening the app.
final class ShareViewController: UIViewController {
  private let panel = RestorePanelViewController()

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    panel.finishTitle = L.save
    panel.onFinish = { [weak self] image in self?.save(image) }
    addChild(panel)
    panel.view.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(panel.view)

    let bar = UINavigationBar()
    bar.translatesAutoresizingMaskIntoConstraints = false
    let item = UINavigationItem(title: "PixelLift")
    item.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .close, target: self, action: #selector(close))
    bar.items = [item]
    view.addSubview(bar)
    NSLayoutConstraint.activate([
      bar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
      bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      panel.view.topAnchor.constraint(equalTo: bar.bottomAnchor),
      panel.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      panel.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      panel.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
    ])
    panel.didMove(toParent: self)
    loadSharedImage()
  }

  private func loadSharedImage() {
    let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
    guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }) else {
      panel.showMessage(L.failed)
      return
    }
    provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { [weak self] url, _ in
      // The URL is only valid inside this closure: decode here.
      let image = url.flatMap { ExtensionUpscaler.loadUpright($0) }
      DispatchQueue.main.async {
        if let image = image { self?.panel.source = image } else { self?.panel.showMessage(L.failed) }
      }
    }
  }

  private func save(_ image: CGImage) {
    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("PixelLift_\(Int(Date().timeIntervalSince1970)).jpg")
    guard ExtensionUpscaler.writeJPEG(image, to: tmp) else { panel.showMessage(L.failed); return }
    PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
      guard status == .authorized || status == .limited else {
        DispatchQueue.main.async { self.panel.showMessage(L.failed) }
        return
      }
      PHPhotoLibrary.shared().performChanges({
        PHAssetCreationRequest.forAsset().addResource(with: .photo, fileURL: tmp, options: nil)
      }) { ok, _ in
        try? FileManager.default.removeItem(at: tmp)
        DispatchQueue.main.async {
          if ok {
            self.panel.showMessage(L.saved)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { self.close() }
          } else {
            self.panel.showMessage(L.failed)
          }
        }
      }
    }
  }

  @objc private func close() {
    extensionContext?.completeRequest(returningItems: nil)
  }
}
