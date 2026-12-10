import CoreImage
import CoreML
import Foundation
import Vision

/// The two downloadable packs (see lib/tool/packs.dart): GFPGAN v1.4 face
/// restoration and DDColor tiny colorization, as Core ML models the app
/// compiles once after download. Everything runs on this device.
enum PackModels {
  /// Unzipped packs live here (written by the Dart pack manager).
  static func packageURL(_ id: String) throws -> URL {
    let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                              appropriateFor: nil, create: true)
    return support.appendingPathComponent("packs/\(id).mlpackage", isDirectory: true)
  }

  /// Compiles the package on first use and caches the .mlmodelc next to it.
  static func load(_ id: String) throws -> MLModel {
    let fm = FileManager.default
    let pkg = try packageURL(id)
    guard fm.fileExists(atPath: pkg.appendingPathComponent("Manifest.json").path) else {
      throw PackError.notInstalled(id)
    }
    let compiled = pkg.deletingLastPathComponent().appendingPathComponent("\(id).mlmodelc", isDirectory: true)
    if !fm.fileExists(atPath: compiled.path) {
      let tmp = try MLModel.compileModel(at: pkg)
      try? fm.removeItem(at: compiled)
      try fm.moveItem(at: tmp, to: compiled)
    }
    let config = MLModelConfiguration()
    config.computeUnits = .all
    return try MLModel(contentsOf: compiled, configuration: config)
  }
}

enum PackError: Error {
  case notInstalled(String)
  case failed(String)
}

/// RGBX 8-bit image buffer (tightly packed rows of `stride` bytes).
struct RGBXImage {
  let data: UnsafeMutablePointer<UInt8>
  let width: Int
  let height: Int
  let stride: Int
}

// MARK: - Colorization (DDColor)

/// Colorizes a black-and-white photo in place: the model predicts Lab chroma
/// at 512 x 512 from the luminance; the chroma is upsampled and recombined
/// with the photo's own full-resolution luminance, so no detail is lost.
final class Colorizer {
  private let model: MLModel
  private static let size = 512

  init() throws { model = try PackModels.load("color-ddcolor-tiny") }

  func run(_ img: RGBXImage) throws {
    let n = Self.size
    let w = img.width, h = img.height
    // Full-resolution L, and a 512 x 512 gray-RGB rendering of it for the model.
    var L = [Float](repeating: 0, count: w * h)
    for y in 0..<h {
      let row = img.data + y * img.stride
      for x in 0..<w {
        let p = row + x * 4
        L[y * w + x] = Lab.lightness(p[0], p[1], p[2])
      }
    }
    let input = try MLMultiArray(shape: [1, 3, NSNumber(value: n), NSNumber(value: n)], dataType: .float32)
    let ip = input.dataPointer.assumingMemoryBound(to: Float.self)
    for y in 0..<n {
      let sy = min(h - 1, Int((Float(y) + 0.5) * Float(h) / Float(n)))
      for x in 0..<n {
        let sx = min(w - 1, Int((Float(x) + 0.5) * Float(w) / Float(n)))
        let g = Lab.grayRGB(L[sy * w + sx])
        ip[(0 * n + y) * n + x] = g
        ip[(1 * n + y) * n + x] = g
        ip[(2 * n + y) * n + x] = g
      }
    }
    let out = try model.prediction(from: MLDictionaryFeatureProvider(dictionary: ["gray": input]))
    guard let ab = out.featureValue(for: "ab")?.multiArrayValue, ab.dataType == .float32 else {
      throw PackError.failed("colorize output")
    }
    let st = ab.strides.map { $0.intValue }
    let ap = ab.dataPointer.assumingMemoryBound(to: Float.self)
    func sample(_ c: Int, _ fx: Float, _ fy: Float) -> Float {
      // Bilinear, half-pixel centres, clamped at the edges.
      let x = max(0, min(Float(n - 1), fx)), y = max(0, min(Float(n - 1), fy))
      let x0 = Int(x), y0 = Int(y), x1 = min(n - 1, x0 + 1), y1 = min(n - 1, y0 + 1)
      let tx = x - Float(x0), ty = y - Float(y0)
      let base = c * st[1]
      let a = ap[base + y0 * st[2] + x0 * st[3]], b = ap[base + y0 * st[2] + x1 * st[3]]
      let cc = ap[base + y1 * st[2] + x0 * st[3]], d = ap[base + y1 * st[2] + x1 * st[3]]
      return (a * (1 - tx) + b * tx) * (1 - ty) + (cc * (1 - tx) + d * tx) * ty
    }
    let sxF = Float(n) / Float(w), syF = Float(n) / Float(h)
    for y in 0..<h {
      let fy = (Float(y) + 0.5) * syF - 0.5
      let row = img.data + y * img.stride
      for x in 0..<w {
        let fx = (Float(x) + 0.5) * sxF - 0.5
        let (r, g, b) = Lab.toRGB(L[y * w + x], sample(0, fx, fy), sample(1, fx, fy))
        let p = row + x * 4
        p[0] = r; p[1] = g; p[2] = b
      }
    }
  }
}

/// sRGB (D65) <-> CIE Lab, the same conversion OpenCV uses for float images.
enum Lab {
  private static func lin(_ c: Float) -> Float { c <= 0.04045 ? c / 12.92 : powf((c + 0.055) / 1.055, 2.4) }
  private static func gam(_ c: Float) -> Float { c <= 0.0031308 ? 12.92 * c : 1.055 * powf(c, 1 / 2.4) - 0.055 }
  private static func f(_ t: Float) -> Float { t > 0.008856 ? cbrtf(t) : 7.787 * t + 16 / 116 }
  private static func finv(_ t: Float) -> Float { t > 0.206893 ? t * t * t : (t - 16 / 116) / 7.787 }

  static func lightness(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> Float {
    let R = lin(Float(r) / 255), G = lin(Float(g) / 255), B = lin(Float(b) / 255)
    let Y = 0.212671 * R + 0.715160 * G + 0.072169 * B
    return Y > 0.008856 ? 116 * cbrtf(Y) - 16 : 903.3 * Y
  }

  /// The gray (a = b = 0) sRGB value of lightness L, in 0...1.
  static func grayRGB(_ L: Float) -> Float {
    let fy = (L + 16) / 116
    return max(0, min(1, gam(finv(fy))))
  }

  static func toRGB(_ L: Float, _ a: Float, _ b: Float) -> (UInt8, UInt8, UInt8) {
    let fy = (L + 16) / 116, fx = fy + a / 500, fz = fy - b / 200
    let X = 0.950456 * finv(fx), Y = finv(fy), Z = 1.088754 * finv(fz)
    let R = 3.240479 * X - 1.537150 * Y - 0.498535 * Z
    let G = -0.969256 * X + 1.875992 * Y + 0.041556 * Z
    let B = 0.055648 * X - 0.204043 * Y + 1.057311 * Z
    func q(_ v: Float) -> UInt8 { UInt8(max(0, min(255, (gam(max(0, min(1, v))) * 255).rounded()))) }
    return (q(R), q(G), q(B))
  }
}

// MARK: - Face restoration (GFPGAN)

/// Finds faces with Vision, aligns each to GFPGAN's 512 x 512 FFHQ template
/// with a similarity transform, restores it and blends it back through a
/// feathered mask. `strength` (0...1) scales the blend: the default keeps
/// the person's own features and only removes blur and noise.
final class FaceRestorer {
  private let model: MLModel
  private static let size = 512
  /// facexlib's five-point FFHQ template for 512 px faces (eyes, nose, mouth corners).
  private static let template: [(Float, Float)] = [
    (192.98138, 239.94708), (318.90277, 240.1936), (256.63416, 314.01935),
    (201.26117, 371.41043), (313.08905, 371.15118),
  ]

  init() throws { model = try PackModels.load("faces-gfpgan-v14") }

  /// Returns how many faces were restored. `keep` (normalised [x, y, w, h],
  /// top-left origin) limits the work to the faces the user left switched
  /// on; a face is kept when the midpoint of its eyes falls in one of them.
  /// Detections whose landmarks do not look like a face (see `plausible`)
  /// are skipped: pasting a restored face through a degenerate alignment
  /// smears it over the whole photo.
  @discardableResult
  ///
  /// `source` carries the faces found on the photo before upscaling and the
  /// factor to the output. Vision fits landmarks more reliably there: on the
  /// upscaled picture the upscaler's own texture on small or compressed faces
  /// often throws the landmarks off the face; both are searched and merged.
  func run(_ img: RGBXImage, strength: Float, keep: [[Double]]? = nil, maxFaces: Int = 12,
           source: (faces: [Face], dropped: Int, scale: Float)? = nil,
           isCancelled: () -> Bool) throws -> Int {
    // Prefer the original photo when it supplies a safe alignment. An
    // upscaled detection can have an overlapping box but warped landmarks;
    // let it fill missing faces without replacing a usable source detection.
    let fromOutput = try Self.detect(img)
    var faces = fromOutput.0
    var seen = fromOutput.0.count + fromOutput.1
    if let src = source {
      let k = src.scale, kc = CGFloat(src.scale)
      let scaled = src.faces.map { f in
        Face(points: f.points.map { ($0.0 * k, $0.1 * k) },
             box: CGRect(x: f.box.minX * kc, y: f.box.minY * kc, width: f.box.width * kc, height: f.box.height * kc),
             confidence: f.confidence)
      }
      let usableSource = scaled.filter { f in
        guard let (forward, _) = f.alignment() else { return false }
        return Self.plausible(f, forward: forward)
      }
      faces = usableSource
      for f in fromOutput.0 {
        let centre = CGPoint(x: f.box.midX, y: f.box.midY)
        if !usableSource.contains(where: { $0.box.contains(centre) }) {
          faces.append(f)
        }
      }
      seen = max(seen, src.faces.count + src.dropped, faces.count)
    }
    // Biggest faces first, so maxFaces keeps the ones that matter.
    faces.sort { $0.box.width * $0.box.height > $1.box.width * $1.box.height }
    let droppedByDetect = max(0, seen - faces.count)
    if let keep = keep {
      let W = Double(img.width), H = Double(img.height)
      faces = faces.filter { f in
        let pts = f.points
        let cx = Double(pts[0].0 + pts[1].0) / 2 / W, cy = Double(pts[0].1 + pts[1].1) / 2 / H
        return keep.contains { b in b.count == 4 && cx >= b[0] && cx <= b[0] + b[2] && cy >= b[1] && cy <= b[1] + b[3] }
      }
    }
    var done = 0
    info = []
    rejectedInfo = []
    rejected = droppedByDetect
    for f in faces.prefix(maxFaces) {
      if isCancelled() { break }
      guard let (a, inv) = f.alignment() else {
        rejected += 1
        continue
      }
      let sh = Self.shape(f, forward: a)
      let row = [Double(f.box.minX) / Double(img.width), Double(f.box.minY) / Double(img.height),
                 Double(f.box.width) / Double(img.width), Double(f.box.height) / Double(img.height),
                 Double(f.confidence), Double(sh.eye), Double(sh.drop), Double(sh.footprint)]
      guard Self.plausible(f, forward: a) else {
        rejected += 1
        rejectedInfo.append(row)
        continue
      }
      try restoreOne(img, forward: a, inverse: inv, strength: strength)
      done += 1
      info.append(row)
    }
    return done
  }

  /// Faces restored by the last run: normalised [x, y, w, h], confidence,
  /// then the three `shape` figures.
  private(set) var info: [[Double]] = []
  /// The same for the detections the last run skipped.
  private(set) var rejectedInfo: [[Double]] = []
  /// Detections the last run skipped as implausible.
  private(set) var rejected = 0

  struct Face {
    /// Eyes (image-left first), nose tip, mouth corners, in image pixels.
    let points: [(Float, Float)]
    /// Vision's face box in image pixels, top-left origin.
    let box: CGRect
    let confidence: Float

    var mouthCenter: (Float, Float) {
      if points.count == 3 { return points[2] }
      return ((points[3].0 + points[4].0) / 2, (points[3].1 + points[4].1) / 2)
    }

    func alignment() -> ([Float], [Float])? {
      let template = FaceRestorer.template
      if points.count == 3 {
        let mouth = ((template[3].0 + template[4].0) / 2, (template[3].1 + template[4].1) / 2)
        return FaceRestorer.similarity(from: points, to: [template[0], template[1], mouth])
      }
      return FaceRestorer.similarity(from: points, to: template)
    }
  }

  /// Shape figures of a detection: eye distance / box width, eyes-to-mouth
  /// distance / box height, and the 512-px template's footprint in the image
  /// / the box's larger side (a real face is about 1.6).
  static func shape(_ f: Face, forward a: [Float]) -> (eye: Float, drop: Float, footprint: Float) {
    let bw = max(1, Float(f.box.width)), bh = max(1, Float(f.box.height))
    let p = f.points
    let eye = hypotf(p[1].0 - p[0].0, p[1].1 - p[0].1)
    let eyeMid = ((p[0].0 + p[1].0) / 2, (p[0].1 + p[1].1) / 2)
    let mouthMid = f.mouthCenter
    let drop = hypotf(mouthMid.0 - eyeMid.0, mouthMid.1 - eyeMid.1)
    let scale = hypotf(a[0], a[3])  // template px per image px
    let footprint = scale > 0 ? Float(size) / scale : .infinity
    return (eye / bw, drop / bh, footprint / max(bw, bh))
  }

  /// A face worth restoring. The decisive test is the footprint: a
  /// degenerate alignment maps the template over far more than the face
  /// (up to the whole photo), and blending through it smears a ghost face
  /// across the picture. The other bounds only drop nonsense landmarks.
  static func plausible(_ f: Face, forward a: [Float]) -> Bool {
    guard f.box.width >= 12, f.box.height >= 12 else { return false }
    let s = shape(f, forward: a)
    return s.eye >= 0.1 && s.eye <= 1.0 && s.drop >= 0.05 && s.drop <= 1.5
      && s.footprint >= 0.5 && s.footprint <= 4
  }

  /// Face boxes for the picker UI: normalised [x, y, w, h], top-left origin,
  /// biggest first. Needs no pack (Vision only).
  static func boxes(in cg: CGImage) throws -> [[Double]] {
    let req = VNDetectFaceRectanglesRequest()
    try VNImageRequestHandler(cgImage: cg, options: [:]).perform([req])
    return (req.results ?? [])
      .map { r -> [Double] in
        let b = r.boundingBox
        // Pad so the box covers hair and chin like the restored region does.
        let pad = 0.25
        let x = Double(b.minX) - Double(b.width) * pad, w = Double(b.width) * (1 + 2 * pad)
        let y = 1 - Double(b.maxY) - Double(b.height) * pad, h = Double(b.height) * (1 + 2 * pad)
        return [max(0, x), max(0, y), min(1 - max(0, x), w), min(1 - max(0, y), h)]
      }
      .sorted { $0[2] * $0[3] > $1[2] * $1[3] }
  }

  /// Five landmarks per face in image pixels (origin top-left).
  /// Faces with five landmarks each, and how many detections were dropped
  /// because their landmarks left the face box.
  static func detect(_ img: RGBXImage) throws -> ([Face], Int) {
    guard let cg = makeCGImage(img) else { return ([], 0) }
    return try detect(cg, trace: { _ in })
  }

  static func detect(_ cg: CGImage, trace: (String) -> Void) throws -> ([Face], Int) {
    let handler = VNImageRequestHandler(cgImage: cg, options: [:])
    let rects = VNDetectFaceRectanglesRequest()
    try handler.perform([rects])
    let detections = rects.results ?? []
    trace("raster \(cg.width) x \(cg.height), rectangles \(detections.count)")
    guard !detections.isEmpty else { return ([], 0) }

    let W = Float(cg.width), H = Float(cg.height)
    func imageBox(_ box: CGRect) -> CGRect {
      CGRect(x: CGFloat(Float(box.minX) * W), y: CGFloat((1 - Float(box.maxY)) * H),
             width: CGFloat(Float(box.width) * W), height: CGFloat(Float(box.height) * H))
    }
    func findFit(in observations: [VNFaceObservation], for rect: CGRect, confidence: Float) -> Face? {
      for observation in observations {
        let box = imageBox(observation.boundingBox)
        guard rect.contains(CGPoint(x: box.midX, y: box.midY)) else { continue }
        let pts = points(observation, imageW: W, imageH: H, offset: (0, 0))
        let raw = observation.landmarks?.leftEye?.normalizedPoints.first
        trace("raw left eye \(String(describing: raw))")
        trace("whole: box \(rect), observation \(box), points \(String(describing: pts))")
        if let candidate = validatedFace(pts, box: rect, confidence: confidence) { return candidate }
      }
      return nil
    }

    let seeded = VNDetectFaceLandmarksRequest()
    seeded.inputFaceObservations = detections
    do { try handler.perform([seeded]) } catch { trace("seeded error: \(error)") }
    trace("seeded revision \(seeded.revision), results \(seeded.results?.count ?? 0)")
    var faces: [Face] = []
    var unresolved: [(box: CGRect, confidence: Float)] = []
    // Vision may omit a seeded observation entirely. Start from the face
    // rectangles so the fallback still runs for every unresolved face.
    for detection in detections {
      let rect = imageBox(detection.boundingBox)
      if let fitted = findFit(in: seeded.results ?? [], for: rect, confidence: detection.confidence)
        ?? cropLandmarks(cg, rect: rect, confidence: detection.confidence, trace: trace) {
        faces.append(fitted)
      } else {
        unresolved.append((rect, detection.confidence))
      }
    }

    guard !unresolved.isEmpty else { return (faces, 0) }
    let independent = VNDetectFaceLandmarksRequest()
    do { try handler.perform([independent]) } catch { trace("whole independent error: \(error)") }
    trace("whole independent revision \(independent.revision), results \(independent.results?.count ?? 0)")
    var remaining: [(box: CGRect, confidence: Float)] = []
    for detection in unresolved {
      if let face = findFit(in: independent.results ?? [], for: detection.box, confidence: detection.confidence) {
        faces.append(face)
      } else {
        remaining.append(detection)
      }
    }

    if !remaining.isEmpty {
      let recovered = coreImageLandmarks(in: cg, for: remaining)
      trace("Core Image recovered \(recovered.count) of \(remaining.count)")
      return (faces + recovered, remaining.count - recovered.count)
    }
    return (faces, 0)
  }

  /// Five points (image-left eye, image-right eye, nose tip, mouth corners)
  /// from a landmarks observation, in pixels of the image the observation
  /// was made on (imageW x imageH), shifted by `offset`.
  private static func points(_ face: VNFaceObservation, imageW W: Float, imageH H: Float,
                             offset: (Float, Float), scale: Float = 1) -> [(Float, Float)]? {
    guard let lm = face.landmarks else { return nil }
    let imageSize = CGSize(width: CGFloat(W), height: CGFloat(H))
    // Vision image coordinates have a bottom-left origin; the upscaler's
    // raster has a top-left origin.
    func rasterPoints(_ region: VNFaceLandmarkRegion2D?) -> [(Float, Float)] {
      guard let region = region, region.pointCount > 0 else { return [] }
      return region.pointsInImage(imageSize: imageSize).map {
        (Float($0.x) / scale + offset.0, (H - Float($0.y)) / scale + offset.1)
      }
    }
    func centre(_ region: VNFaceLandmarkRegion2D?) -> (Float, Float)? {
      let ps = rasterPoints(region)
      guard !ps.isEmpty else { return nil }
      return (ps.map { $0.0 }.reduce(0, +) / Float(ps.count), ps.map { $0.1 }.reduce(0, +) / Float(ps.count))
    }
    // Eye contours first: a single-point pupil estimate is the least
    // reliable landmark on small or blurred faces.
    let outerLips = rasterPoints(lm.outerLips)
    let lips = outerLips.count >= 4 ? outerLips : rasterPoints(lm.innerLips)
    let crest = rasterPoints(lm.noseCrest)
    let nose = crest.isEmpty ? rasterPoints(lm.nose) : crest
    guard let le = centre(lm.leftEye) ?? centre(lm.leftPupil),
          let re = centre(lm.rightEye) ?? centre(lm.rightPupil), lips.count >= 4,
          let ml = lips.min(by: { $0.0 < $1.0 }),
          let mr = lips.max(by: { $0.0 < $1.0 }),
          let nt = nose.max(by: { $0.1 < $1.1 }) else { return nil }
    // Vision's "left" is the person's left = image right; the template
    // lists the image-left eye first.
    let (eyeL, eyeR) = le.0 < re.0 ? (le, re) : (re, le)
    return [eyeL, eyeR, nt, ml, mr]
  }

  /// Landmarks that fall outside their own face box (seen on small faces on
  /// the simulator: eyes three box-widths apart) describe no face; aligning
  /// through them pasted a restored face across the photo.
  private static func validatedFace(_ pts: [(Float, Float)]?, box: CGRect, confidence: Float) -> Face? {
    guard let pts = pts else { return nil }
    let slack = box.insetBy(dx: -box.width * 0.25, dy: -box.height * 0.25)
    guard pts.allSatisfy({ slack.contains(CGPoint(x: CGFloat($0.0), y: CGFloat($0.1))) }) else { return nil }
    let face = Face(points: pts, box: box, confidence: confidence)
    guard let (forward, _) = face.alignment() else { return nil }
    return plausible(face, forward: forward) ? face : nil
  }

  /// Fits landmarks independently on a padded crop scaled to give the target
  /// face more pixels. Keep only candidates aligned to the original face box.
  private static func cropLandmarks(_ cg: CGImage, rect: CGRect, confidence: Float, trace: (String) -> Void) -> Face? {
    let pad = rect.insetBy(dx: -rect.width * 0.6, dy: -rect.height * 0.6)
      .intersection(CGRect(x: 0, y: 0, width: cg.width, height: cg.height)).integral
    guard pad.width >= 8, pad.height >= 8, let crop = cg.cropping(to: pad) else { return nil }
    let scale = Float(max(1, min(4, 320 / max(1, rect.width))))
    let w = Int(Float(pad.width) * scale), h = Int(Float(pad.height) * scale)
    let space = CGColorSpaceCreateDeviceRGB()
    let info = CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                              space: space, bitmapInfo: info) else { return nil }
    ctx.interpolationQuality = .high
    ctx.draw(crop, in: CGRect(x: 0, y: 0, width: w, height: h))
    guard let big = ctx.makeImage() else { return nil }
    let handler = VNImageRequestHandler(cgImage: big, options: [:])
    let centre = CGPoint(x: (rect.midX - pad.minX) / pad.width,
                         y: 1 - (rect.midY - pad.minY) / pad.height)
    let offset = (Float(pad.minX), Float(pad.minY))
    func fit(_ request: VNDetectFaceLandmarksRequest) -> Face? {
      do { try handler.perform([request]) } catch { trace("crop error: \(error)"); return nil }
      trace("crop revision \(request.revision), box \(rect), pad \(pad), results \(request.results?.count ?? 0)")
      // A crop may include another person's face. Search nearest first, using
      // the source face centre even when the crop was clipped at an image edge.
      let observations = (request.results ?? []).sorted {
        let a = $0.boundingBox, b = $1.boundingBox
        return hypot(a.midX - centre.x, a.midY - centre.y) < hypot(b.midX - centre.x, b.midY - centre.y)
      }
      for observation in observations {
        let pts = points(observation, imageW: Float(w), imageH: Float(h), offset: offset, scale: scale)
        let features = observation.landmarks.map { [$0.leftEye?.pointCount ?? 0, $0.rightEye?.pointCount ?? 0, $0.outerLips?.pointCount ?? 0, $0.nose?.pointCount ?? 0] }
        trace("crop points \(String(describing: pts)), feature counts \(String(describing: features))")
        if let candidate = validatedFace(pts, box: rect, confidence: confidence) {
          return candidate
        }
      }
      return nil
    }

    let independent = VNDetectFaceLandmarksRequest()
    if let candidate = fit(independent) { return candidate }
    let fallbackRevision = VNDetectFaceLandmarksRequestRevision2
    guard independent.revision != fallbackRevision,
          VNDetectFaceLandmarksRequest.supportedRevisions.contains(fallbackRevision) else { return nil }
    let fallback = VNDetectFaceLandmarksRequest()
    fallback.revision = fallbackRevision
    return fit(fallback)
  }

  private static func coreImageLandmarks(in cg: CGImage, for faces: [(box: CGRect, confidence: Float)]) -> [Face] {
    let options = [CIDetectorAccuracy: CIDetectorAccuracyHigh]
    guard let detector = CIDetector(ofType: CIDetectorTypeFace, context: nil, options: options) else { return [] }
    let whole = CIImage(cgImage: cg)
    let full = detector.features(in: whole).compactMap { $0 as? CIFaceFeature }
    func fit(_ candidates: [CIFaceFeature], to box: CGRect, confidence: Float, height: CGFloat,
             offset: CGPoint = .zero, scale: CGFloat = 1) -> Face? {
      func convert(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x / scale + offset.x, y: (height - point.y) / scale + offset.y)
      }

      for candidate in candidates {
        guard candidate.hasLeftEyePosition, candidate.hasRightEyePosition, candidate.hasMouthPosition,
              box.contains(convert(CGPoint(x: candidate.bounds.midX, y: candidate.bounds.midY))) else { continue }
        let left = convert(candidate.leftEyePosition), right = convert(candidate.rightEyePosition)
        let (a, b) = left.x < right.x ? (left, right) : (right, left)
        let m = convert(candidate.mouthPosition)
        let d = hypot(b.x - a.x, b.y - a.y)
        guard d >= box.width * 0.16,
              (b.x - a.x) * (m.y - a.y) - (b.y - a.y) * (m.x - a.x) >= d * box.height * 0.12 else { continue }
        let landmarks = [a, b, m].map { (Float($0.x), Float($0.y)) }
        if let f = validatedFace(landmarks, box: box, confidence: confidence) { return f }
      }
      return nil
    }

    return faces.compactMap { detection in
      let box = detection.box
      if let face = fit(full, to: box, confidence: detection.confidence, height: CGFloat(cg.height)) { return face }

      let imageBounds = CGRect(x: 0, y: 0, width: cg.width, height: cg.height)
      let pad = box.insetBy(dx: -box.width * 0.6, dy: -box.height * 0.6).intersection(imageBounds).integral
      guard pad.width >= 8, pad.height >= 8, let crop = cg.cropping(to: pad) else { return nil }
      let scale = max(1, min(4, 240 / box.width))
      let enlarged = CIImage(cgImage: crop).transformed(by: CGAffineTransform(scaleX: scale, y: scale))
      let features = detector.features(in: enlarged).compactMap { $0 as? CIFaceFeature }
      return fit(features, to: box, confidence: detection.confidence, height: enlarged.extent.height,
                 offset: pad.origin, scale: scale)
    }
  }

  static func makeCGImage(_ img: RGBXImage) -> CGImage? {
    let space = CGColorSpaceCreateDeviceRGB()
    let info = CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    guard let ctx = CGContext(data: img.data, width: img.width, height: img.height, bitsPerComponent: 8,
                              bytesPerRow: img.stride, space: space, bitmapInfo: info) else { return nil }
    return ctx.makeImage()
  }

  /// Least-squares similarity (rotation, uniform scale, translation) mapping
  /// `src` onto `dst`. Returns forward [a, b, tx, c, d, ty] (x' = a x + b y + tx,
  /// y' = c x + d y + ty) and its inverse.
  static func similarity(from src: [(Float, Float)], to dst: [(Float, Float)]) -> ([Float], [Float])? {
    let n = Float(src.count)
    let sx = src.map { $0.0 }.reduce(0, +) / n, sy = src.map { $0.1 }.reduce(0, +) / n
    let dx = dst.map { $0.0 }.reduce(0, +) / n, dy = dst.map { $0.1 }.reduce(0, +) / n
    var num1: Float = 0, num2: Float = 0, den: Float = 0
    for (p, q) in zip(src, dst) {
      let ax = p.0 - sx, ay = p.1 - sy, bx = q.0 - dx, by = q.1 - dy
      num1 += ax * bx + ay * by
      num2 += ax * by - ay * bx
      den += ax * ax + ay * ay
    }
    guard den > 1e-6 else { return nil }
    let a = num1 / den, b = num2 / den  // scale*cos, scale*sin
    let tx = dx - (a * sx - b * sy), ty = dy - (b * sx + a * sy)
    let fwd: [Float] = [a, -b, tx, b, a, ty]
    let det = a * a + b * b
    guard det > 1e-12 else { return nil }
    // Inverse of [[a,-b],[b,a]] is [[a,b],[-b,a]] / det.
    let ia = a / det, ib = b / det
    let inv: [Float] = [ia, ib, -(ia * tx + ib * ty), -ib, ia, -(-ib * tx + ia * ty)]
    return (fwd, inv)
  }

  private func restoreOne(_ img: RGBXImage, forward a: [Float], inverse inv: [Float], strength: Float) throws {
    let n = Self.size, W = img.width, H = img.height
    // Warp the face into the template frame (bilinear, edge-clamped).
    let input = try MLMultiArray(shape: [1, 3, NSNumber(value: n), NSNumber(value: n)], dataType: .float32)
    let ip = input.dataPointer.assumingMemoryBound(to: Float.self)
    for y in 0..<n {
      for x in 0..<n {
        let fx = Float(x) + 0.5, fy = Float(y) + 0.5
        let sx = inv[0] * fx + inv[1] * fy + inv[2] - 0.5
        let sy = inv[3] * fx + inv[4] * fy + inv[5] - 0.5
        let (r, g, b) = bilinear(img, sx, sy)
        ip[(0 * n + y) * n + x] = r / 127.5 - 1
        ip[(1 * n + y) * n + x] = g / 127.5 - 1
        ip[(2 * n + y) * n + x] = b / 127.5 - 1
      }
    }
    let out = try model.prediction(from: MLDictionaryFeatureProvider(dictionary: ["face": input]))
    guard let res = out.featureValue(for: "restored")?.multiArrayValue, res.dataType == .float32 else {
      throw PackError.failed("face output")
    }
    let st = res.strides.map { $0.intValue }
    let rp = res.dataPointer.assumingMemoryBound(to: Float.self)
    func rs(_ c: Int, _ x: Float, _ y: Float) -> Float {
      let xc = max(0, min(Float(n - 1), x)), yc = max(0, min(Float(n - 1), y))
      let x0 = Int(xc), y0 = Int(yc), x1 = min(n - 1, x0 + 1), y1 = min(n - 1, y0 + 1)
      let tx = xc - Float(x0), ty = yc - Float(y0)
      let base = c * st[1]
      let v00 = rp[base + y0 * st[2] + x0 * st[3]], v01 = rp[base + y0 * st[2] + x1 * st[3]]
      let v10 = rp[base + y1 * st[2] + x0 * st[3]], v11 = rp[base + y1 * st[2] + x1 * st[3]]
      return ((v00 * (1 - tx) + v01 * tx) * (1 - ty) + (v10 * (1 - tx) + v11 * tx) * ty + 1) * 127.5
    }
    // Paste back over the face's footprint in the image.
    var minX = Float.greatestFiniteMagnitude, minY = minX, maxX = -minX, maxY = -minX
    for (cx, cy) in [(0, 0), (n, 0), (0, n), (n, n)] {
      let px = inv[0] * Float(cx) + inv[1] * Float(cy) + inv[2]
      let py = inv[3] * Float(cx) + inv[4] * Float(cy) + inv[5]
      minX = min(minX, px); maxX = max(maxX, px); minY = min(minY, py); maxY = max(maxY, py)
    }
    let x0 = max(0, Int(minX.rounded(.down))), x1 = min(W - 1, Int(maxX.rounded(.up)))
    let y0 = max(0, Int(minY.rounded(.down))), y1 = min(H - 1, Int(maxY.rounded(.up)))
    guard x0 < x1, y0 < y1 else { return }
    let feather = Float(n) * 0.08
    let s = max(0, min(1, strength))
    for y in y0...y1 {
      let row = img.data + y * img.stride
      for x in x0...x1 {
        let fx = Float(x) + 0.5, fy = Float(y) + 0.5
        let u = a[0] * fx + a[1] * fy + a[2], v = a[3] * fx + a[4] * fy + a[5]
        if u < 0 || v < 0 || u >= Float(n) || v >= Float(n) { continue }
        let edge = min(min(u, Float(n) - u), min(v, Float(n) - v))
        let t = max(0, min(1, edge / feather))
        let m = t * t * (3 - 2 * t) * s
        if m <= 0 { continue }
        let p = row + x * 4
        let uu = u - 0.5, vv = v - 0.5
        for c in 0..<3 {
          let blended = Float(p[c]) * (1 - m) + rs(c, uu, vv) * m
          p[c] = UInt8(max(0, min(255, blended.rounded())))
        }
      }
    }
  }

  private func bilinear(_ img: RGBXImage, _ x: Float, _ y: Float) -> (Float, Float, Float) {
    let xc = max(0, min(Float(img.width - 1), x)), yc = max(0, min(Float(img.height - 1), y))
    let x0 = Int(xc), y0 = Int(yc)
    let x1 = min(img.width - 1, x0 + 1), y1 = min(img.height - 1, y0 + 1)
    let tx = xc - Float(x0), ty = yc - Float(y0)
    func px(_ xx: Int, _ yy: Int, _ c: Int) -> Float { Float(img.data[yy * img.stride + xx * 4 + c]) }
    func ch(_ c: Int) -> Float {
      (px(x0, y0, c) * (1 - tx) + px(x1, y0, c) * tx) * (1 - ty) + (px(x0, y1, c) * (1 - tx) + px(x1, y1, c) * tx) * ty
    }
    return (ch(0), ch(1), ch(2))
  }
}

// MARK: - Documents

/// Scanned or photographed pages: divides out the uneven lighting (a coarse
/// estimate of the paper's brightness, the brightest values in each region)
/// so the paper reads white, then steepens the curve so faded ink reads dark.
/// Colour is kept: stamps and highlighter stay their colour.
enum DocumentCleaner {
  static func run(_ img: RGBXImage) {
    let w = img.width, h = img.height
    let cell = max(8, max(w, h) / 48)
    let gw = (w + cell - 1) / cell, gh = (h + cell - 1) / cell
    var grid = [Float](repeating: 255, count: gw * gh)
    for gy in 0..<gh {
      for gx in 0..<gw {
        var hist = [Int](repeating: 0, count: 256)
        var n = 0
        let y0 = gy * cell, x0 = gx * cell
        var y = y0
        while y < min(h, y0 + cell) {
          let row = img.data + y * img.stride
          var x = x0
          while x < min(w, x0 + cell) {
            let p = row + x * 4
            hist[Int(max(p[0], max(p[1], p[2])))] += 1
            n += 1
            x += 2
          }
          y += 2
        }
        // 90th percentile of brightness = the paper under any ink.
        var acc = 0, v = 255
        let target = n * 9 / 10
        for i in 0..<256 { acc += hist[i]; if acc >= target { v = i; break } }
        grid[gy * gw + gx] = Float(max(v, 40))
      }
    }
    // Spread the paper estimate over cells that were mostly ink.
    for _ in 0..<2 {
      var next = grid
      for gy in 0..<gh {
        for gx in 0..<gw {
          var m = grid[gy * gw + gx]
          for dy in -1...1 { for dx in -1...1 {
            let yy = gy + dy, xx = gx + dx
            if yy >= 0 && yy < gh && xx >= 0 && xx < gw { m = max(m, grid[yy * gw + xx]) }
          } }
          next[gy * gw + gx] = m
        }
      }
      grid = next
    }
    func paper(_ x: Int, _ y: Int) -> Float {
      let fx = max(0, min(Float(gw - 1), (Float(x) + 0.5) / Float(cell) - 0.5))
      let fy = max(0, min(Float(gh - 1), (Float(y) + 0.5) / Float(cell) - 0.5))
      let x0 = Int(fx), y0 = Int(fy), x1 = min(gw - 1, x0 + 1), y1 = min(gh - 1, y0 + 1)
      let tx = fx - Float(x0), ty = fy - Float(y0)
      return (grid[y0 * gw + x0] * (1 - tx) + grid[y0 * gw + x1] * tx) * (1 - ty)
        + (grid[y1 * gw + x0] * (1 - tx) + grid[y1 * gw + x1] * tx) * ty
    }
    var lut = [UInt8](repeating: 0, count: 256)
    for i in 0..<256 {
      // Gentle S-curve on the normalised value: ink darker, paper white.
      let t = Float(i) / 255
      let c = t < 0.85 ? powf(t / 0.85, 1.6) * 0.85 : 0.85 + (t - 0.85) * 1.0
      lut[i] = UInt8(max(0, min(255, (c * 255).rounded())))
    }
    for y in 0..<h {
      let row = img.data + y * img.stride
      for x in 0..<w {
        let k = 255 / paper(x, y)
        let p = row + x * 4
        for c in 0..<3 {
          p[c] = lut[Int(max(0, min(255, Float(p[c]) * k)))]
        }
      }
    }
  }
}
