import Flutter
import CoreML
import CryptoKit
import Foundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

/// iOS half of the `photolift/upscale` channel — the counterpart of
/// android/.../UpscaleBridge.kt, speaking the same contract so the Dart side
/// (lib/tool/native_upscaler.dart) does not know which platform it is on.
///
/// Methods:
///  - `capabilities` -> {native: Bool}
///  - `upscale` {jobId, inputPath, outputPath, scale(2|4), model, useGpu, tag,
///               tagText, maxOutPixels, maxOutLongEdge}
///       -> {outputPath, outWidth, outHeight, inWidth, inHeight, downscaled,
///           engine: "ncnn-cpu", elapsedMs}
///       errors: busy | engine_load_failed | decode_failed | too_large |
///               inference_failed | write_failed | cancelled
///  - `cancel` -> nil
/// Events on `photolift/upscale/progress`: {jobId, done, total, stage}
///
/// Core ML (Neural Engine / GPU) runs the job when the bundled model loads;
/// otherwise the CPU-only ncnn build does. `engine` reports "coreml" or
/// "ncnn-cpu"; `useGpu` is accepted and ignored.
final class UpscaleBridge: NSObject, FlutterStreamHandler {
  private static let methodChannelName = "photolift/upscale"
  private static let eventChannelName = "photolift/upscale/progress"

  /// Un-padded tile edge in input pixels; overlap is replicated context.
  private static let tileCpu = 192
  private static let overlap = 12
  private static let jpegQuality = 0.94

  private let methodChannel: FlutterMethodChannel
  private let eventChannel: FlutterEventChannel
  private var sink: FlutterEventSink?
  private let queue = DispatchQueue(label: "com.noobclaw.photolift.upscale", qos: .userInitiated)

  private var busy = false
  private var cancelRequested = false
  private var engine: PhotoLiftEngine?
  private var engineKey: String?
  private var coreml: PhotoLiftCoreML?
  private var coremlKey: String?
  /// Set once Core ML failed to load or run on this device; the session
  /// then stays on ncnn instead of retrying a broken path every job.
  private var coremlBroken = false

  /// Fixed input edge of the bundled Core ML models (scripts/convert_coreml.py).
  private static let coremlTile = 256

  private struct JobError: Error {
    let code: String
    let message: String
  }

  init(messenger: FlutterBinaryMessenger) {
    methodChannel = FlutterMethodChannel(name: Self.methodChannelName, binaryMessenger: messenger)
    eventChannel = FlutterEventChannel(name: Self.eventChannelName, binaryMessenger: messenger)
    super.init()
    methodChannel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    eventChannel.setStreamHandler(self)
  }

  func dispose() {
    cancelRequested = true
    engine?.cancel()
    methodChannel.setMethodCallHandler(nil)
    eventChannel.setStreamHandler(nil)
  }

  // MARK: FlutterStreamHandler

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  private func emit(_ jobId: String, _ done: Int, _ total: Int, _ stage: String) {
    DispatchQueue.main.async { [weak self] in
      self?.sink?(["jobId": jobId, "done": done, "total": total, "stage": stage])
    }
  }

  // MARK: Method calls

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "capabilities":
      // packs: face restoration / colorization models can be downloaded and
      // run here; 8x, PNG/HEIC output and kept metadata are supported.
      result(["native": true, "packs": true, "formats": ["jpeg", "png", "heic"], "maxScale": 8])
    case "detectFaces":
      guard let path = (call.arguments as? [String: Any])?["path"] as? String else {
        result(FlutterError(code: "bad_args", message: "path required", details: nil))
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let boxes: [[Double]] = (try? Self.detectFaces(path: path)) ?? []
        DispatchQueue.main.async { result(boxes) }
      }
    #if DEBUG
    case "diagnoseFaceLandmarks":
      guard let path = (call.arguments as? [String: Any])?["path"] as? String else {
        result(FlutterError(code: "bad_args", message: "path required", details: nil))
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let report: [String]
        do { report = try Self.diagnoseFaceLandmarks(path: path) }
        catch { report = ["error: \(error)"] }
        DispatchQueue.main.async { result(report) }
      }
    #endif
    case "sha256":
      guard let path = (call.arguments as? [String: Any])?["path"] as? String else {
        result(FlutterError(code: "bad_args", message: "path required", details: nil))
        return
      }
      DispatchQueue.global(qos: .utility).async {
        let hex = Self.sha256(path: path)
        DispatchQueue.main.async { result(hex) }
      }
    case "cancel":
      cancelRequested = true
      engine?.cancel()
      coreml?.cancel()
      result(nil)
    case "upscale":
      startJob(call, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func startJob(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard !busy else {
      result(FlutterError(code: "busy", message: "another upscale is running", details: nil))
      return
    }
    guard let args = call.arguments as? [String: Any],
          let inputPath = args["inputPath"] as? String,
          let outputPath = args["outputPath"] as? String,
          let scale = args["scale"] as? Int, scale == 2 || scale == 4 || scale == 8 else {
      result(FlutterError(code: "bad_args", message: "inputPath/outputPath/scale required", details: nil))
      return
    }
    let jobId = args["jobId"] as? String ?? "job"
    let model = args["model"] as? String ?? "general-x4v3-dn0"
    let tag = args["tag"] as? Bool ?? false
    let tagText = args["tagText"] as? String ?? "PhotoLift"
    let maxOutPixels = (args["maxOutPixels"] as? NSNumber)?.int64Value ?? 24_000_000
    let maxOutLongEdge = args["maxOutLongEdge"] as? Int ?? 8192
    // "ncnn" / "coreml" force one engine (the simulator check compares
    // them); anything else means Core ML when it loads, else ncnn.
    let forceEngine = args["engine"] as? String
    var options = JobOptions()
    options.colorize = args["colorize"] as? Bool ?? false
    options.faces = args["faces"] as? Bool ?? false
    options.faceStrength = (args["faceStrength"] as? NSNumber)?.floatValue ?? 0.6
    options.faceBoxes = (args["faceBoxes"] as? [[NSNumber]])?.map { $0.map { $0.doubleValue } }
    options.mode = args["mode"] as? String ?? "photo"
    options.format = args["format"] as? String ?? "jpeg"
    options.keepMetadata = args["keepMetadata"] as? Bool ?? true

    busy = true
    cancelRequested = false

    // A job is minutes of CPU on a phone whose default auto-lock is 30 s.
    // Locked means suspended: inference stops where it is, and if the system
    // then reclaims the memory the user comes back to the home screen with no
    // result and no message. So the screen stays awake for the length of the
    // job, and a background task buys the grace period that covers a brief
    // switch to another app. Both are undone in the completion block below.
    UIApplication.shared.isIdleTimerDisabled = true
    var backgroundTask = UIBackgroundTaskIdentifier.invalid
    backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "photolift.upscale") {
      // Out of background time: let go of the task; the job itself resumes
      // when the app is brought forward again.
      UIApplication.shared.endBackgroundTask(backgroundTask)
      backgroundTask = .invalid
    }

    queue.async { [weak self] in
      guard let self = self else { return }
      let outcome: Result<[String: Any], Error> = Result {
        try self.runJob(jobId: jobId, inputPath: inputPath, outputPath: outputPath, scale: scale,
                        model: model, tag: tag, tagText: tagText,
                        maxOutPixels: maxOutPixels, maxOutLongEdge: maxOutLongEdge,
                        forceEngine: forceEngine, options: options)
      }
      DispatchQueue.main.async {
        self.busy = false
        UIApplication.shared.isIdleTimerDisabled = false
        if backgroundTask != .invalid {
          UIApplication.shared.endBackgroundTask(backgroundTask)
          backgroundTask = .invalid
        }
        switch outcome {
        case .success(let map):
          result(map)
        case .failure(let e):
          if let je = e as? JobError {
            result(FlutterError(code: je.code, message: je.message, details: nil))
          } else {
            result(FlutterError(code: "inference_failed", message: "\(e)", details: nil))
          }
        }
      }
    }
  }

  // MARK: Helpers for the packs

  /// Faces in the photo at `path` (decoded at <= 2048 px, upright).
  private static func detectFaces(path: String) throws -> [[Double]] {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) else { return [] }
    let opts: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: 2048,
    ]
    guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return [] }
    return try FaceRestorer.boxes(in: cg)
  }

  #if DEBUG
  private static func diagnoseFaceLandmarks(path: String) throws -> [String] {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
          let width = properties[kCGImagePropertyPixelWidth] as? Int,
          let height = properties[kCGImagePropertyPixelHeight] as? Int else { return ["decode failed"] }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: max(width, height),
    ]
    guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return ["thumbnail failed"] }
    let rgbx = CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    let colour = CGColorSpaceCreateDeviceRGB()
    guard let context = CGContext(data: nil, width: cg.width, height: cg.height, bitsPerComponent: 8,
                                  bytesPerRow: cg.width * 4, space: colour, bitmapInfo: rgbx) else { return ["raster failed"] }
    context.interpolationQuality = .high
    context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
    guard let raster = context.makeImage() else { return ["snapshot failed"] }
    var report: [String] = []
    let result = try FaceRestorer.detect(raster, trace: { report.append($0) })
    report.append("accepted \(result.0.count), dropped \(result.1)")
    return report
  }
  #endif

  /// Hex SHA-256 of a file, streamed (packs are hundreds of MB).
  private static func sha256(path: String) -> String? {
    guard let h = FileHandle(forReadingAtPath: path) else { return nil }
    defer { try? h.close() }
    var hasher = SHA256()
    while true {
      let chunk = autoreleasepool { h.readData(ofLength: 4 << 20) }
      if chunk.isEmpty { break }
      hasher.update(data: chunk)
    }
    return hasher.finalize().map { String(format: "%02x", $0) }.joined()
  }

  // MARK: Engine

  private func ensureEngine(model: String) throws -> PhotoLiftEngine {
    let key = model
    if let e = engine, engineKey == key { return e }
    engine = nil
    let paramKey = FlutterDartProject.lookupKey(forAsset: "assets/models/\(model).param")
    let binKey = FlutterDartProject.lookupKey(forAsset: "assets/models/\(model).bin")
    guard let paramPath = Bundle.main.path(forResource: paramKey, ofType: nil),
          let binPath = Bundle.main.path(forResource: binKey, ofType: nil) else {
      throw JobError(code: "engine_load_failed", message: "model assets missing for \(model)")
    }
    let e = PhotoLiftEngine()
    guard e.loadParam(paramPath, bin: binPath, preferGpu: false) else {
      throw JobError(code: "engine_load_failed", message: "could not load \(model)")
    }
    engine = e
    engineKey = key
    return e
  }

  /// The Core ML build of `model`, compiled once per app build and cached in
  /// Application Support (compiling an .mlpackage takes a moment; doing it
  /// per job would add that to every run).
  private func ensureCoreML(model: String) throws -> PhotoLiftCoreML {
    if let c = coreml, coremlKey == model { return c }
    coreml = nil
    let fm = FileManager.default
    let support = try fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
      .appendingPathComponent("coreml", isDirectory: true)
    try fm.createDirectory(at: support, withIntermediateDirectories: true)
    let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
    let compiled = support.appendingPathComponent("\(model)-\(build).mlmodelc", isDirectory: true)
    if !fm.fileExists(atPath: compiled.path) {
      let key = FlutterDartProject.lookupKey(forAsset: "assets/models/coreml/\(model).mlpackage")
      guard let pkg = Bundle.main.path(forResource: key, ofType: nil) else {
        throw JobError(code: "engine_load_failed", message: "Core ML package missing for \(model)")
      }
      let tmp = try MLModel.compileModel(at: URL(fileURLWithPath: pkg))
      // Drop compiled copies from older builds of the app.
      for old in (try? fm.contentsOfDirectory(at: support, includingPropertiesForKeys: nil)) ?? []
      where old.lastPathComponent.hasPrefix("\(model)-") {
        try? fm.removeItem(at: old)
      }
      try fm.moveItem(at: tmp, to: compiled)
    }
    let c = try PhotoLiftCoreML(compiledModelURL: compiled, modelTile: Int32(Self.coremlTile))
    coreml = c
    coremlKey = model
    return c
  }

  /// Fit the input so the output stays inside the pixel / long-edge caps.
  private func fitInput(w: Int, h: Int, scale: Int, maxOutPixels: Int64, maxOutLongEdge: Int) -> (Int, Int) {
    let maxInLong = maxOutLongEdge / scale
    let maxInPixels = maxOutPixels / Int64(scale * scale)
    var f = 1.0
    let longEdge = max(w, h)
    if longEdge > maxInLong { f = min(f, Double(maxInLong) / Double(longEdge)) }
    let px = Int64(w) * Int64(h)
    if px > maxInPixels { f = min(f, (Double(maxInPixels) / Double(px)).squareRoot()) }
    if f >= 1.0 { return (w, h) }
    return (max(1, Int(Double(w) * f)), max(1, Int(Double(h) * f)))
  }

  /// One pass of the network over a tightly packed RGBX buffer: Core ML first,
  /// ncnn when Core ML is unavailable. Returns the new buffer (caller frees)
  /// and the engine that ran. Progress is reported as `offset + done` of
  /// `grandTotal` so multi-pass jobs (8x) show one continuous bar.
  private func upscalePass(jobId: String, input: UnsafeMutablePointer<UInt8>, w inW: Int, h inH: Int,
                           scale: Int, model: String, forceEngine: String?,
                           offset: Int, grandTotal: Int) throws -> (UnsafeMutableRawPointer, String) {
    let outW = inW * scale, outH = inH * scale
    let outStride = outW * 4
    guard let outBuf = calloc(outH, outStride) else {
      throw JobError(code: "too_large", message: "not enough memory for \(outW)x\(outH)")
    }
    var ok = false
    defer { if !ok { free(outBuf) } }
    let inStride = inW * 4

    if forceEngine != "ncnn" && !coremlBroken {
      do {
        let ml = try ensureCoreML(model: model)
        if cancelRequested { throw JobError(code: "cancelled", message: "cancelled") }
        let rc = ml.processRGBA(input, width: Int32(inW), height: Int32(inH), inStride: Int32(inStride),
                                output: outBuf.assumingMemoryBound(to: UInt8.self), outStride: Int32(outStride),
                                scale: Int32(scale), overlap: Int32(Self.overlap)) { [weak self] done, t in
          guard let self = self else { return }
          if self.cancelRequested { self.coreml?.cancel() }
          self.emit(jobId, offset + Int(done), max(grandTotal, offset + Int(t)), "infer")
        }
        if rc == PhotoLiftErrCancelled || cancelRequested {
          throw JobError(code: "cancelled", message: "cancelled")
        }
        if rc == PhotoLiftErrOk {
          ok = true
          return (outBuf, "coreml")
        }
        NSLog("PhotoLift: Core ML run failed (%@), using ncnn", PhotoLiftEngine.describeError(rc))
        coremlBroken = true
      } catch let e as JobError where e.code == "cancelled" {
        throw e
      } catch {
        NSLog("PhotoLift: Core ML unavailable (%@), using ncnn", "\(error)")
        coremlBroken = true
      }
      if forceEngine == "coreml" {
        throw JobError(code: "engine_load_failed", message: "Core ML engine unavailable")
      }
    }

    // ncnn ships only the general model; the illustration model is Core ML only.
    let ncnnModel = model.hasPrefix("general-") ? model : "general-x4v3-dn0"
    let engine = try ensureEngine(model: ncnnModel)
    let tile = Self.tileCpu
    // The engine clears its own cancel flag when a run begins, so a Cancel
    // tapped before this point would otherwise be wiped; check once more here.
    if cancelRequested { throw JobError(code: "cancelled", message: "cancelled") }
    let rc = engine.processRGBA(input, width: Int32(inW), height: Int32(inH), inStride: Int32(inStride),
                                output: outBuf.assumingMemoryBound(to: UInt8.self), outStride: Int32(outStride),
                                scale: Int32(scale), tile: Int32(tile), overlap: Int32(Self.overlap)) { [weak self] done, t in
      guard let self = self else { return }
      if self.cancelRequested { self.engine?.cancel() }
      self.emit(jobId, offset + Int(done), max(grandTotal, offset + Int(t)), "infer")
    }
    if rc == PhotoLiftErrCancelled || cancelRequested {
      throw JobError(code: "cancelled", message: "cancelled")
    }
    if rc != PhotoLiftErrOk {
      throw JobError(code: "inference_failed", message: PhotoLiftEngine.describeError(rc))
    }
    ok = true
    return (outBuf, "ncnn-cpu")
  }

  /// Tiles a pass over w x h will take on the engine that is going to run it.
  private func passTiles(w: Int, h: Int, model: String, forceEngine: String?) -> Int {
    if forceEngine != "ncnn" && !coremlBroken, let ml = try? ensureCoreML(model: model) {
      return max(1, Int(ml.tileCount(forWidth: Int32(w), height: Int32(h), overlap: Int32(Self.overlap))))
    }
    let ncnnModel = model.hasPrefix("general-") ? model : "general-x4v3-dn0"
    if let e = try? ensureEngine(model: ncnnModel) {
      return max(1, Int(e.tileCount(forWidth: Int32(w), height: Int32(h), tile: Int32(Self.tileCpu))))
    }
    return 1
  }

  struct JobOptions {
    var colorize = false
    var faces = false
    var faceStrength: Float = 0.6
    /// Normalised [x, y, w, h] (top-left origin) of the faces the user kept;
    /// nil = every face found.
    var faceBoxes: [[Double]]?
    /// photo | art | document
    var mode = "photo"
    /// jpeg | png | heic
    var format = "jpeg"
    var keepMetadata = true
  }

  private func runJob(jobId: String, inputPath: String, outputPath: String, scale: Int,
                      model: String, tag: Bool, tagText: String,
                      maxOutPixels: Int64, maxOutLongEdge: Int,
                      forceEngine: String?, options opt: JobOptions = JobOptions()) throws -> [String: Any] {
    let t0 = Date()
    emit(jobId, 0, 1, "decode")

    // ImageIO decodes straight to the fitted size with the EXIF transform
    // applied — no full-resolution UIImage ever sits in memory.
    let url = URL(fileURLWithPath: inputPath)
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
          var origW = props[kCGImagePropertyPixelWidth] as? Int,
          var origH = props[kCGImagePropertyPixelHeight] as? Int, origW > 0, origH > 0 else {
      throw JobError(code: "decode_failed", message: "not an image")
    }
    if let o = props[kCGImagePropertyOrientation] as? UInt32, o >= 5 { swap(&origW, &origH) }
    let (targetW, targetH) = fitInput(w: origW, h: origH, scale: scale,
                                      maxOutPixels: maxOutPixels, maxOutLongEdge: maxOutLongEdge)
    let downscaled = targetW != origW || targetH != origH
    let thumbOptions: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: max(targetW, targetH),
    ]
    guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) else {
      throw JobError(code: "decode_failed", message: "decode failed")
    }
    if cancelRequested { throw JobError(code: "cancelled", message: "cancelled") }

    // Draw into a tightly packed RGBX buffer — the layout the core expects.
    let inW = cg.width
    let inH = cg.height
    let inStride = inW * 4
    guard let inBuf = calloc(inH, inStride) else {
      throw JobError(code: "too_large", message: "input allocation failed")
    }
    var inOwned: UnsafeMutableRawPointer? = inBuf
    defer { if let p = inOwned { free(p) } }
    let space = CGColorSpaceCreateDeviceRGB()
    let rgbx = CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    guard let inCtx = CGContext(data: inBuf, width: inW, height: inH, bitsPerComponent: 8,
                                bytesPerRow: inStride, space: space, bitmapInfo: rgbx) else {
      throw JobError(code: "decode_failed", message: "context failed")
    }
    inCtx.interpolationQuality = .high
    inCtx.draw(cg, in: CGRect(x: 0, y: 0, width: inW, height: inH))
    let inPx = inBuf.assumingMemoryBound(to: UInt8.self)

    // 1. Colour comes first, on the small image: the upscaler then sharpens
    //    the colourised photo instead of the chroma being stretched later.
    if opt.colorize {
      emit(jobId, 0, 1, "colorize")
      do {
        try Colorizer().run(RGBXImage(data: inPx, width: inW, height: inH, stride: inStride))
      } catch PackError.notInstalled(_) {
        throw JobError(code: "pack_missing", message: "color")
      } catch {
        throw JobError(code: "inference_failed", message: "colorize: \(error)")
      }
      if cancelRequested { throw JobError(code: "cancelled", message: "cancelled") }
    }

    // Faces are found on the photo as it is now (after colour, before
    // upscaling): see FaceRestorer.run on why not on the upscaled picture.
    var sourceFaces: ([FaceRestorer.Face], Int)?
    if opt.faces {
      sourceFaces = try? FaceRestorer.detect(RGBXImage(data: inPx, width: inW, height: inH, stride: inStride))
    }

    // 2. Upscale: one pass for 2x/4x, x4 then x2 for 8x. The second pass uses
    //    the no-denoise weights — the first pass already removed the noise.
    let passes: [(Int, String)] = scale == 8 ? [(4, model), (2, model.hasPrefix("general-") ? "general-x4v3-dn0" : model)]
                                             : [(scale, model)]
    var curW = inW, curH = inH
    var tileTotals: [Int] = []
    do {
      var w = inW, h = inH
      for (s, m) in passes {
        tileTotals.append(passTiles(w: w, h: h, model: m, forceEngine: forceEngine))
        w *= s; h *= s
      }
    }
    let grand = tileTotals.reduce(0, +)
    emit(jobId, 0, grand, "infer")
    var engineName = "ncnn-cpu"
    var cur = inPx
    var offset = 0
    for (i, (s, m)) in passes.enumerated() {
      let (buf, name) = try upscalePass(jobId: jobId, input: cur, w: curW, h: curH, scale: s, model: m,
                                        forceEngine: forceEngine, offset: offset, grandTotal: grand)
      if let p = inOwned { free(p) }
      inOwned = buf
      cur = buf.assumingMemoryBound(to: UInt8.self)
      curW *= s; curH *= s
      offset += tileTotals[i]
      engineName = i == 0 ? name : (engineName == "coreml" && name == "coreml" ? "coreml" : "ncnn-cpu")
    }
    let outW = curW, outH = curH, outStride = outW * 4
    let out = RGBXImage(data: cur, width: outW, height: outH, stride: outStride)

    // 3. Faces on the upscaled image, where they are big enough to restore.
    var facesRestored = 0
    var faceInfo: [[Double]] = []
    var facesRejected = 0
    var faceRejectedInfo: [[Double]] = []
    if opt.faces {
      emit(jobId, 0, 1, "faces")
      do {
        let fr = try FaceRestorer()
        facesRestored = try fr.run(out, strength: opt.faceStrength, keep: opt.faceBoxes,
                                   source: sourceFaces.map { (faces: $0.0, dropped: $0.1, scale: Float(outW) / Float(inW)) },
                                   isCancelled: { [weak self] in self?.cancelRequested ?? true })
        faceInfo = fr.info
        facesRejected = fr.rejected
        faceRejectedInfo = fr.rejectedInfo
      } catch PackError.notInstalled(_) {
        throw JobError(code: "pack_missing", message: "faces")
      } catch {
        throw JobError(code: "inference_failed", message: "faces: \(error)")
      }
      if cancelRequested { throw JobError(code: "cancelled", message: "cancelled") }
    }

    // 4. Documents: flatten uneven lighting to white paper and firm up ink.
    if opt.mode == "document" { DocumentCleaner.run(out) }

    guard let outCtx = CGContext(data: cur, width: outW, height: outH, bitsPerComponent: 8,
                                 bytesPerRow: outStride, space: space, bitmapInfo: rgbx) else {
      throw JobError(code: "write_failed", message: "output context failed")
    }
    if tag { drawTag(in: outCtx, width: outW, height: outH, text: tagText) }

    emit(jobId, 1, 1, "encode")
    guard let outImage = outCtx.makeImage() else {
      throw JobError(code: "write_failed", message: "makeImage failed")
    }
    try writeImage(outImage, to: outputPath, format: opt.format,
                   sourceProps: opt.keepMetadata ? props : nil)

    return [
      "outputPath": outputPath,
      "outWidth": outW,
      "outHeight": outH,
      "inWidth": inW,
      "inHeight": inH,
      "downscaled": downscaled,
      "engine": engineName,
      "elapsedMs": Int(Date().timeIntervalSince(t0) * 1000),
      "faces": facesRestored,
      // Diagnostics (the app ignores them): where faces were restored and
      // how many detections were skipped as implausible.
      "faceInfo": faceInfo,
      "facesRejected": facesRejected,
      "faceRejectedInfo": faceRejectedInfo,
    ]
  }

  /// Encodes atomically (tmp + rename). Keeps the photo's own capture date,
  /// camera and location (EXIF / GPS / TIFF) unless asked not to, resets the
  /// orientation (pixels are already upright) and tags 300 dpi so print
  /// dialogs size the result sensibly.
  private func writeImage(_ image: CGImage, to outputPath: String, format: String,
                          sourceProps: [CFString: Any]?) throws {
    let type: UTType = format == "png" ? .png : (format == "heic" ? .heic : .jpeg)
    var meta: [CFString: Any] = [
      kCGImagePropertyOrientation: 1,
      kCGImagePropertyDPIWidth: 300,
      kCGImagePropertyDPIHeight: 300,
    ]
    if let src = sourceProps {
      for key in [kCGImagePropertyExifDictionary, kCGImagePropertyGPSDictionary, kCGImagePropertyIPTCDictionary] {
        if var d = src[key] as? [CFString: Any] {
          if key == kCGImagePropertyExifDictionary {
            d[kCGImagePropertyExifPixelXDimension] = image.width
            d[kCGImagePropertyExifPixelYDimension] = image.height
          }
          meta[key] = d
        }
      }
      if var tiff = src[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
        tiff[kCGImagePropertyTIFFOrientation] = 1
        tiff[kCGImagePropertyTIFFXResolution] = 300
        tiff[kCGImagePropertyTIFFYResolution] = 300
        meta[kCGImagePropertyTIFFDictionary] = tiff
      }
    }
    if type != .png { meta[kCGImageDestinationLossyCompressionQuality] = Self.jpegQuality }
    let outURL = URL(fileURLWithPath: outputPath)
    let tmpURL = URL(fileURLWithPath: outputPath + ".tmp")
    try? FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(),
                                             withIntermediateDirectories: true)
    guard let dest = CGImageDestinationCreateWithURL(tmpURL as CFURL, type.identifier as CFString, 1, nil) else {
      throw JobError(code: "write_failed", message: "destination failed")
    }
    CGImageDestinationAddImage(dest, image, meta as CFDictionary)
    guard CGImageDestinationFinalize(dest) else {
      try? FileManager.default.removeItem(at: tmpURL)
      throw JobError(code: "write_failed", message: "\(format) encode failed")
    }
    do {
      if FileManager.default.fileExists(atPath: outputPath) {
        try FileManager.default.removeItem(at: outURL)
      }
      try FileManager.default.moveItem(at: tmpURL, to: outURL)
    } catch {
      throw JobError(code: "write_failed", message: "\(error)")
    }
  }

  /// Free-tier corner tag: a small translucent pill with the app name.
  private func drawTag(in ctx: CGContext, width: Int, height: Int, text: String) {
    let textSize = max(18.0, Double(width) * 0.022)
    let font = UIFont.systemFont(ofSize: textSize, weight: .semibold)
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.white]
    let str = NSAttributedString(string: text, attributes: attrs)
    let size = str.size()
    let padX = textSize * 0.7
    let padY = textSize * 0.45
    let margin = Double(width) * 0.02
    let rect = CGRect(x: Double(width) - margin - size.width - padX * 2,
                      y: Double(height) - margin - size.height - padY * 2,
                      width: size.width + padX * 2, height: size.height + padY * 2)
    UIGraphicsPushContext(ctx)
    // CGContext is bottom-up; flip so UIKit text draws upright.
    ctx.saveGState()
    ctx.translateBy(x: 0, y: CGFloat(height))
    ctx.scaleBy(x: 1, y: -1)
    ctx.setFillColor(UIColor.black.withAlphaComponent(0.55).cgColor)
    UIBezierPath(roundedRect: rect, cornerRadius: textSize * 0.6).fill()
    str.draw(at: CGPoint(x: rect.minX + padX, y: rect.minY + padY))
    ctx.restoreGState()
    UIGraphicsPopContext()
  }
}
