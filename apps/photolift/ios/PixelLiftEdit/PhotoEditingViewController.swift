import Photos
import PhotosUI
import UIKit

/// "PixelLift" in the Photos app's Edit > ⋯ menu: restore the photo in
/// place, on this device. Photos keeps the original, so Revert always works.
final class PhotoEditingViewController: UIViewController, PHContentEditingController {
  private var input: PHContentEditingInput?
  private let panel = RestorePanelViewController()
  private var lastScale = 2

  private static let formatIdentifier = "com.noobclaw.photolift.restore"
  private static let formatVersion = "1"

  override func viewDidLoad() {
    super.viewDidLoad()
    addChild(panel)
    panel.view.frame = view.bounds
    panel.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.addSubview(panel.view)
    panel.didMove(toParent: self)
  }

  // MARK: PHContentEditingController

  /// Each edit starts from the original; an earlier PixelLift edit is not
  /// re-applied on top of itself.
  func canHandle(_ adjustmentData: PHAdjustmentData) -> Bool { false }

  func startContentEditing(with contentEditingInput: PHContentEditingInput, placeholderImage: UIImage) {
    input = contentEditingInput
    panel.source = placeholderImage.cgImage
    if let url = contentEditingInput.fullSizeImageURL {
      panel.waitingForFullImage = true
      DispatchQueue.global(qos: .userInitiated).async { [weak self] in
        let full = ExtensionUpscaler.loadUpright(url)
        DispatchQueue.main.async {
          if let full = full { self?.panel.source = full }
          // Unreadable full-size file: fall back to the preview Photos gave us.
          self?.panel.waitingForFullImage = false
        }
      }
    }
  }

  func finishContentEditing(completionHandler: @escaping (PHContentEditingOutput?) -> Void) {
    guard let input = input, let image = panel.result else {
      // Done without restoring: nothing changed.
      completionHandler(nil)
      return
    }
    DispatchQueue.global(qos: .userInitiated).async {
      let output = PHContentEditingOutput(contentEditingInput: input)
      let info = ["app": "PixelLift", "width": image.width, "height": image.height] as [String: Any]
      output.adjustmentData = PHAdjustmentData(
        formatIdentifier: Self.formatIdentifier,
        formatVersion: Self.formatVersion,
        data: (try? JSONSerialization.data(withJSONObject: info)) ?? Data())
      let ok = ExtensionUpscaler.writeJPEG(image, to: output.renderedContentURL)
      completionHandler(ok ? output : nil)
    }
  }

  var shouldShowCancelConfirmation: Bool { panel.result != nil }

  func cancelContentEditing() {}
}
