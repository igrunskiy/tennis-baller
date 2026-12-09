import AVFoundation
import CoreImage
import CoreML
import CoreMotion
import Flutter
import Foundation
import UIKit
import Vision

/// Native iOS headless 0.5x ultra-wide camera + CoreMotion IMU + Core ML ANE pipeline.
/// - Zero preview layer (pure-black OLED power/thermal savings).
/// - Locks `.builtInUltraWideCamera` at 1920x1440 (4:3), landscape, <= 1/500 s exposure cap.
/// - Uses `.scaleFill` (never `.centerCrop`) so 106 deg HFOV is preserved.
/// - Runs near pass (full frame) @ ~15 Hz + rotating 3-tile IMU-horizon far strip @ ~3.75 Hz.
/// - Supports full-res 1920x1440 snapshot capture + metadata JSONL for Gate 0a E1 & Gate 1.
final class TennisBotVisionManager: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, FlutterStreamHandler {
  private let captureQueue = DispatchQueue(label: "com.tennisbot.vision.capture", qos: .userInitiated)
  private let motionManager = CMMotionManager()
  private let speech = AVSpeechSynthesizer()
  private let ciContext = CIContext()
  private var session: AVCaptureSession?
  private var eventSink: FlutterEventSink?

  private var vnModel: VNCoreMLModel?
  private var seq: Int = 0
  private var farTileIndex: Int = 0
  private var lastProcessedTime: CFTimeInterval = 0
  private var targetFps: Double = 15.0

  // Pending full-res snapshot request (E1 / Gate 1 dataset capture, R18)
  private var pendingSnapshotTag: String?
  private var pendingSnapshotResult: FlutterResult?

  // Latest IMU attitude (degrees)
  private var latestPitchDownDeg: Double = 21.0
  private var latestRollDeg: Double = 0.0

  // Nominal 4:3 ultra-wide FOV (updated from intrinsics when available)
  private var hfovDeg: Double = 106.0
  private var vfovDeg: Double = 86.0

  func register(with messenger: FlutterBinaryMessenger) {
    let method = FlutterMethodChannel(name: "com.tennisbot/vision", binaryMessenger: messenger)
    method.setMethodCallHandler { [weak self] call, result in
      self?.handleCall(call, result: result)
    }
    let events = FlutterEventChannel(name: "com.tennisbot/vision/frames", binaryMessenger: messenger)
    events.setStreamHandler(self)
  }

  private func handleCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "start":
      DispatchQueue.main.async {
        UIDevice.current.isBatteryMonitoringEnabled = true
      }
      captureQueue.async { [weak self] in
        guard let self = self else { return }
        do {
          try self.startPipeline()
          DispatchQueue.main.async { result(true) }
        } catch {
          DispatchQueue.main.async {
            result(FlutterError(code: "VISION_START", message: error.localizedDescription, details: nil))
          }
        }
      }
    case "stop":
      captureQueue.async { [weak self] in
        self?.stopPipeline()
        DispatchQueue.main.async { result(true) }
      }
    case "speak":
      if let text = call.arguments as? String, !text.isEmpty {
        DispatchQueue.main.async { [weak self] in
          let utt = AVSpeechUtterance(string: text)
          utt.rate = AVSpeechUtteranceDefaultSpeechRate
          self?.speech.speak(utt)
        }
      }
      result(true)
    case "captureSnapshot":
      let tag = (call.arguments as? String) ?? "court"
      captureQueue.async { [weak self] in
        guard let self = self, self.session?.isRunning == true else {
          DispatchQueue.main.async {
            result(FlutterError(code: "NOT_RUNNING", message: "Start vision pipeline first", details: nil))
          }
          return
        }
        self.pendingSnapshotTag = tag
        self.pendingSnapshotResult = result
      }
    case "getIntrinsics":
      result([
        "hfovDeg": hfovDeg,
        "vfovDeg": vfovDeg,
        "modelLoaded": vnModel != nil,
        "thermalState": ProcessInfo.processInfo.thermalState.rawValue,
        "batteryPct": Int(round(UIDevice.current.batteryLevel * 100.0)),
      ])
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func loadOptionalCoreMlModel() {
    if vnModel != nil { return }
    guard let url = Bundle.main.url(forResource: "TennisBotDetector", withExtension: "mlmodelc") else {
      return
    }
    let cfg = MLModelConfiguration()
    cfg.computeUnits = .all
    if let mlModel = try? MLModel(contentsOf: url, configuration: cfg),
       let wrapped = try? VNCoreMLModel(for: mlModel) {
      vnModel = wrapped
    }
  }

  private func startMotion() {
    guard motionManager.isDeviceMotionAvailable else { return }
    motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
    motionManager.startDeviceMotionUpdates(to: OperationQueue()) { [weak self] motion, _ in
      guard let self = self, let g = motion?.gravity else { return }
      // Keyed landscape-left: camera faces -Z; downward tilt puts gravity on +Z.
      // Pitch downward from horizontal (degrees):
      let pitchRad = atan2(-g.z, max(0.01, sqrt(g.x * g.x + g.y * g.y)))
      let rollRad = atan2(g.y, max(0.01, -g.x))
      self.latestPitchDownDeg = pitchRad * 180.0 / .pi
      self.latestRollDeg = rollRad * 180.0 / .pi
    }
  }

  private func startPipeline() throws {
    if session?.isRunning == true { return }
    loadOptionalCoreMlModel()
    startMotion()

    guard let device = AVCaptureDevice.default(.builtInUltraWideCamera, for: .video, position: .back)
      ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
      throw NSError(domain: "TennisBotVision", code: 1, userInfo: [NSLocalizedDescriptionKey: "No rear camera found"])
    }

    let captureSession = AVCaptureSession()
    captureSession.beginConfiguration()
    captureSession.sessionPreset = .inputPriority

    let input = try AVCaptureDeviceInput(device: device)
    guard captureSession.canAddInput(input) else {
      throw NSError(domain: "TennisBotVision", code: 2, userInfo: [NSLocalizedDescriptionKey: "Cannot add camera input"])
    }
    captureSession.addInput(input)

    // Pick closest 4:3 format >= 1920x1440 (ADR-0006)
    try device.lockForConfiguration()
    if let bestFmt = select4x3Format(for: device) {
      device.activeFormat = bestFmt
      let dims = CMVideoFormatDescriptionGetDimensions(bestFmt.formatDescription)
      let fovH = Double(bestFmt.videoFieldOfView)
      if fovH > 40.0 && dims.width > 0 && dims.height > 0 {
        hfovDeg = fovH
        let aspect = Double(dims.height) / Double(dims.width)
        vfovDeg = 2.0 * atan(tan(0.5 * fovH * .pi / 180.0) * aspect) * 180.0 / .pi
      }
    }
    // Cap shutter <= 1/500 s (clamped to format limits) to kill scan motion blur (R13)
    if device.isExposureModeSupported(.continuousAutoExposure) {
      device.exposureMode = .continuousAutoExposure
      let desired = CMTime(value: 1, timescale: 500)
      let clamped = CMTimeClampToRange(
        desired,
        range: CMTimeRangeFromTimeToTime(
          start: device.activeFormat.minExposureDuration,
          end: device.activeFormat.maxExposureDuration
        )
      )
      device.activeMaxExposureDuration = clamped
    }
    if device.isLockingFocusWithCustomLensPositionSupported {
      device.setFocusModeLocked(lensPosition: 0.88, completionHandler: nil)
    }
    device.unlockForConfiguration()

    let output = AVCaptureVideoDataOutput()
    output.alwaysDiscardsLateVideoFrames = true
    output.videoSettings = [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
    ]
    output.setSampleBufferDelegate(self, queue: captureQueue)
    guard captureSession.canAddOutput(output) else {
      throw NSError(domain: "TennisBotVision", code: 3, userInfo: [NSLocalizedDescriptionKey: "Cannot add video output"])
    }
    captureSession.addOutput(output)

    captureSession.commitConfiguration()
    captureSession.startRunning()
    session = captureSession
  }

  private func select4x3Format(for device: AVCaptureDevice) -> AVCaptureDevice.Format? {
    var best: AVCaptureDevice.Format?
    var bestWidth: Int32 = Int32.max
    for fmt in device.formats {
      let dims = CMVideoFormatDescriptionGetDimensions(fmt.formatDescription)
      if dims.width >= 1920 && dims.height >= 1440 {
        let ratio = Double(dims.width) / Double(dims.height)
        if abs(ratio - (4.0 / 3.0)) < 0.05 && dims.width < bestWidth {
          best = fmt
          bestWidth = dims.width
        }
      }
    }
    return best
  }

  private func stopPipeline() {
    session?.stopRunning()
    session = nil
    motionManager.stopDeviceMotionUpdates()
  }

  // MARK: - AVCaptureVideoDataOutputSampleBufferDelegate

  func captureOutput(
    _ output: AVCaptureOutput,
    didOutput sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    let now = CACurrentMediaTime()
    let minInterval = 1.0 / targetFps
    if (now - lastProcessedTime) < minInterval { return }
    lastProcessedTime = now

    guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
    let thermalRaw = ProcessInfo.processInfo.thermalState.rawValue
    let thermalCritical = (ProcessInfo.processInfo.thermalState == .critical)
    let tsMs = Int(Date().timeIntervalSince1970 * 1000.0)
    seq += 1

    if let snapTag = pendingSnapshotTag, let snapCallback = pendingSnapshotResult {
      pendingSnapshotTag = nil
      pendingSnapshotResult = nil
      let saved = saveFullResSnapshot(pixelBuffer: pixelBuffer, tag: snapTag, tsMs: tsMs, thermalRaw: thermalRaw)
      DispatchQueue.main.async {
        if let filename = saved {
          snapCallback(filename)
        } else {
          snapCallback(FlutterError(code: "SNAP_FAIL", message: "Could not encode full-res JPEG", details: nil))
        }
      }
    }

    var detections: [[String: Any]] = []
    var farBearingRad: Double? = nil

    if let model = vnModel, !thermalCritical {
      // Near pass: full frame with .scaleFill (NEVER .centerCrop — preserves 106 deg HFOV)
      detections.append(contentsOf: runDetection(
        pixelBuffer: pixelBuffer,
        model: model,
        roi: CGRect(x: 0, y: 0, width: 1, height: 1),
        fromFarStrip: false
      ))

      // Rotating 3-tile IMU-horizon far strip every 4th frame (~3.75 Hz @ 15 FPS)
      if seq % 4 == 0 {
        let roi = computeVisionHorizonTileRoi(tileIndex: farTileIndex, pitchDownDeg: latestPitchDownDeg)
        farTileIndex = (farTileIndex + 1) % 3
        let farDets = runDetection(
          pixelBuffer: pixelBuffer,
          model: model,
          roi: roi,
          fromFarStrip: true
        )
        if let bestBall = farDets
          .filter({ ($0["cls"] as? String) == "tennisBall" })
          .max(by: { (($0["conf"] as? Double) ?? 0) < (($1["conf"] as? Double) ?? 0) }),
          let left = bestBall["l"] as? Double,
          let right = bestBall["r"] as? Double {
          let cx = 0.5 * (left + right)
          let u = (cx - 0.5) * 2.0 * tan(0.5 * hfovDeg * .pi / 180.0)
          farBearingRad = atan(u)
        }
      }
    }

    var payload: [String: Any] = [
      "seq": seq,
      "tsMs": tsMs,
      "pitchDownDeg": latestPitchDownDeg,
      "rollDeg": latestRollDeg,
      "thermalState": thermalRaw,
      "thermalCritical": thermalCritical,
      "detections": detections,
    ]
    if let fb = farBearingRad {
      payload["farBallBearingRad"] = fb
    }
    DispatchQueue.main.async { [weak self] in
      payload["batteryPct"] = Int(round(UIDevice.current.batteryLevel * 100.0))
      self?.eventSink?(payload)
    }
  }

  /// Saves full-resolution 1920x1440 JPEG (never downscaled, R18) + IMU/thermal metadata JSONL
  /// into Documents/captures/ (accessible from iOS Files app).
  private func saveFullResSnapshot(
    pixelBuffer: CVPixelBuffer,
    tag: String,
    tsMs: Int,
    thermalRaw: Int
  ) -> String? {
    let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
    guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent),
          let jpeg = UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.92),
          let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
      return nil
    }
    let dir = docs.appendingPathComponent("captures", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let safeTag = tag.replacingOccurrences(of: " ", with: "_")
    let filename = "\(tsMs)_\(safeTag).jpg"
    let fileUrl = dir.appendingPathComponent(filename)
    do {
      try jpeg.write(to: fileUrl)
      let meta: [String: Any] = [
        "file": filename,
        "tsMs": tsMs,
        "width": Int(ciImage.extent.width),
        "height": Int(ciImage.extent.height),
        "pitchDownDeg": latestPitchDownDeg,
        "rollDeg": latestRollDeg,
        "hfovDeg": hfovDeg,
        "vfovDeg": vfovDeg,
        "thermalState": thermalRaw,
        "tag": safeTag,
      ]
      if let jsonData = try? JSONSerialization.data(withJSONObject: meta),
         var line = String(data: jsonData, encoding: .utf8) {
        line += "\n"
        let metaUrl = dir.appendingPathComponent("metadata.jsonl")
        if FileManager.default.fileExists(atPath: metaUrl.path),
           let fh = try? FileHandle(forWritingTo: metaUrl) {
          fh.seekToEndOfFile()
          if let d = line.data(using: .utf8) { fh.write(d) }
          fh.closeFile()
        } else {
          try? line.write(to: metaUrl, atomically: true, encoding: .utf8)
        }
      }
      return filename
    } catch {
      return nil
    }
  }

  /// Computes a Vision-coordinate ROI (origin at bottom-left, 0..1) for one of 3
  /// horizon-strip tiles.
  private func computeVisionHorizonTileRoi(tileIndex: Int, pitchDownDeg: Double) -> CGRect {
    let tanHalfV = tan(0.5 * vfovDeg * .pi / 180.0)
    let horizonTopDown = max(0.0, min(1.0, 0.5 - tan(pitchDownDeg * .pi / 180.0) / (2.0 * tanHalfV)))
    let stripH = 192.0 / 1440.0
    let topDown = max(0.0, min(1.0 - stripH, horizonTopDown - 0.02))
    let visionY = 1.0 - topDown - stripH
    let overlap = 0.04
    let step = (1.0 - overlap) / 3.0
    let tileW = min(1.0, step + overlap)
    let left = min(1.0 - tileW, Double(tileIndex) * step)
    return CGRect(x: left, y: max(0.0, visionY), width: tileW, height: stripH)
  }

  private func runDetection(
    pixelBuffer: CVPixelBuffer,
    model: VNCoreMLModel,
    roi: CGRect,
    fromFarStrip: Bool
  ) -> [[String: Any]] {
    var out: [[String: Any]] = []
    let req = VNCoreMLRequest(model: model) { request, _ in
      guard let obs = request.results as? [VNRecognizedObjectObservation] else { return }
      for o in obs {
        guard let topLabel = o.labels.first else { continue }
        guard let mapped = Self.mapLabel(topLabel.identifier) else { continue }
        // Convert Vision bottom-left bbox inside ROI -> full-frame top-left normalized coords
        let bb = o.boundingBox
        let fx = roi.origin.x + bb.origin.x * roi.size.width
        let fyBottomLeft = roi.origin.y + bb.origin.y * roi.size.height
        let fw = bb.size.width * roi.size.width
        let fh = bb.size.height * roi.size.height
        let top = max(0.0, min(1.0, 1.0 - (fyBottomLeft + fh)))
        let bottom = max(0.0, min(1.0, 1.0 - fyBottomLeft))
        out.append([
          "cls": mapped,
          "l": max(0.0, min(1.0, fx)),
          "t": top,
          "r": max(0.0, min(1.0, fx + fw)),
          "b": bottom,
          "conf": Double(topLabel.confidence),
          "far": fromFarStrip,
        ])
      }
    }
    req.imageCropAndScaleOption = .scaleFill
    req.regionOfInterest = roi

    let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
    try? handler.perform([req])
    return out
  }

  private static func mapLabel(_ raw: String) -> String? {
    switch raw.lowercased() {
    case "sports ball", "tennis_ball", "ball":
      return "tennisBall"
    case "person":
      return "person"
    case "tennis_net", "net":
      return "tennisNet"
    default:
      return nil
    }
  }

  // MARK: - FlutterStreamHandler

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    self.eventSink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    self.eventSink = nil
    return nil
  }
}
