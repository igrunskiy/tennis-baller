import AVFoundation
import CoreImage
import CoreML
import CoreMotion
import Flutter
import Foundation
import Photos
import ReplayKit
import UIKit
import Vision

/// Native iOS 0.5x/1x camera + CoreMotion IMU + Core ML ANE (with Day-1 YCbCr optic-yellow fallback).
/// - Supports both headless OLED Auto mode (zero preview layer attached) and live Court Vision Test
///   preview via `FlutterPlatformView` (`com.tennisbot/camera_preview`).
/// - Locks `.builtInUltraWideCamera` (0.5x) or `.builtInWideAngleCamera` (1x) at >= 1920x1440 (4:3),
///   <= 1/500 s exposure cap, and `.scaleFill` (never `.centerCrop`).
/// - Runs Core ML near pass @ ~15 Hz + rotating 3-tile IMU-horizon far strip @ ~3.75 Hz, or falls
///   back automatically to a fast (<1.5 ms) native YCbCr optic-yellow tennis ball detector when no
///   Core ML `.mlmodelc` is bundled yet.
final class TennisBotVisionManager: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, FlutterStreamHandler {
  private let captureQueue = DispatchQueue(label: "com.tennisbot.vision.capture", qos: .userInitiated)
  private let motionManager = CMMotionManager()
  private let speech = AVSpeechSynthesizer()
  private var savedScreenBrightness: CGFloat?
  private let ciContext = CIContext()
  private var session: AVCaptureSession?
  private var activeDevice: AVCaptureDevice?
  private var isVirtualDualWide: Bool = false
  private var wideSwitchZoomFactor: CGFloat = 2.0
  private var baseHfovDeg: Double = 106.0
  private var baseAspect: Double = 0.75
  private var videoOutput: AVCaptureVideoDataOutput?
  private var eventSink: FlutterEventSink?
  fileprivate weak var activePreviewView: CameraPreviewContainerView?
  private var isLandscapeLeft: Bool = false

  // Reusable buffers for 320x240 YCbCr optic-yellow detector (zero per-frame heap allocs)
  private let ycbcrGridW = 320
  private let ycbcrGridH = 240
  private var ycbcrMask = [Bool](repeating: false, count: 320 * 240)
  private var ycbcrVisited = [Bool](repeating: false, count: 320 * 240)

  private var vnModel: VNCoreMLModel?
  private var useUltraWide: Bool = true
  private var detectorMode: String = "auto" // "auto" (hybrid CoreML+YCbCr) | "coreml" | "optic_yellow"
  private var yellowPreset: String = "auto" // "auto" (court-adaptive) | "sun" | "normal" | "shade"

  // State-aware & thermal-governed inference scheduler (sim_model_efficiency.py verified)
  // Modes: "court_test" | "idle" | "chase" | "scan_turn" | "scan_pause" | "avoid" | "person_alert"
  private var visionHint: String = "court_test"
  private var scanPauseBurstDone: Bool = false
  private var lastCoreMlTime: CFTimeInterval = 0
  private var lastPersonSeenTime: CFTimeInterval = -10.0
  private var cachedContextDetections: [[String: Any]] = [] // fresh person/net boxes carried over on YCbCr frames
  private var cachedContextTime: CFTimeInterval = -10.0

  private var seq: Int = 0
  private var farTileIndex: Int = 0
  private var lastProcessedTime: CFTimeInterval = 0
  private var prevEmitTime: CFTimeInterval = 0
  private var targetFps: Double = 15.0

  // Pending full-res snapshot request (E1 / Gate 1 dataset capture, R18)
  private var pendingSnapshotTag: String?
  private var pendingSnapshotResult: FlutterResult?

  // Background hard-example auto-capture (zero captureQueue/main-thread lag)
  private let hardExampleQueue = DispatchQueue(label: "com.tennisbot.hard_examples", qos: .utility)
  private var pendingHardExampleReason: String?
  private var pendingHardExampleMeta: String?

  // Latest IMU attitude (degrees) — defaults to V10-Low 27 deg
  private var latestPitchDownDeg: Double = 27.0
  private var latestRollDeg: Double = 0.0
  private let motionLock = NSLock()
  private var latestYawRad: Double = 0.0
  private var lastMotionTimestamp: TimeInterval = 0.0
  private var lastStepTimestamp: TimeInterval = 0.0
  private var pendingStepMeters: Double = 0.0

  // Nominal 4:3 FOV (updated dynamically from activeFormat.videoFieldOfView)
  private var hfovDeg: Double = 106.0
  private var vfovDeg: Double = 86.0

  func previewFactory() -> FlutterPlatformViewFactory {
    return TennisBotCameraPreviewFactory(manager: self)
  }

  fileprivate func attachPreview(_ view: CameraPreviewContainerView) {
    activePreviewView = view
    captureQueue.async { [weak self] in
      guard let self = self, let sess = self.session else { return }
      DispatchQueue.main.async {
        view.attach(session: sess)
        self.syncOrientation()
      }
    }
  }

  /// Synchronizes preview layer, video data output buffer, and CoreMotion roll sign
  /// to the live UIInterfaceOrientation so camera preview, boxes, and snapshots are
  /// always 100% upright and pixel-aligned in either landscape orientation.
  fileprivate func syncOrientation() {
    let applyOnMain = { [weak self] in
      guard let self = self else { return }
      let sceneOrientation = UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .first?.interfaceOrientation
      let videoOrientation: AVCaptureVideoOrientation =
        (sceneOrientation == .landscapeLeft) ? .landscapeLeft : .landscapeRight
      let leftFlag = (videoOrientation == .landscapeLeft)
      self.activePreviewView?.updateOrientation(videoOrientation)
      self.captureQueue.async {
        self.isLandscapeLeft = leftFlag
        if let conn = self.videoOutput?.connection(with: .video), conn.isVideoOrientationSupported {
          conn.videoOrientation = videoOrientation
        }
      }
    }
    if Thread.isMainThread {
      applyOnMain()
    } else {
      DispatchQueue.main.async(execute: applyOnMain)
    }
  }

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
    case "setLens":
      let ultra = (call.arguments as? Bool) ?? true
      captureQueue.async { [weak self] in
        guard let self = self else { return }
        let wasRunning = (self.session?.isRunning == true)
        self.useUltraWide = ultra
        if wasRunning {
          if self.isVirtualDualWide, let dev = self.activeDevice {
            self.applyDualWideZoom(device: dev, ultraWide: ultra)
          } else {
            self.stopPipeline()
            try? self.startPipeline()
          }
        }
        DispatchQueue.main.async { result(true) }
      }
    case "setDetectorMode":
      let mode = (call.arguments as? String) ?? "auto"
      captureQueue.async { [weak self] in
        guard let self = self else { return }
        if self.detectorMode != mode {
          self.detectorMode = mode
          self.cachedBallDetections = []
          self.cachedBallTime = -10.0
          self.cachedContextDetections = []
          self.cachedContextTime = -10.0
        }
        DispatchQueue.main.async { result(true) }
      }
    case "setVisionHint":
      let hint = (call.arguments as? String) ?? "court_test"
      captureQueue.async { [weak self] in
        guard let self = self else { return }
        if self.visionHint != hint {
          self.visionHint = hint
          if hint == "scan_pause" {
            self.scanPauseBurstDone = false
          }
          let activeAutonomous = (hint == "chase" || hint == "scan_turn" || hint == "scan_pause" || hint == "avoid")
          DispatchQueue.main.async {
            if activeAutonomous {
              if self.savedScreenBrightness == nil {
                self.savedScreenBrightness = UIScreen.main.brightness
              }
              UIScreen.main.brightness = 0.06
            } else if let prev = self.savedScreenBrightness {
              UIScreen.main.brightness = prev
              self.savedScreenBrightness = nil
            }
          }
        }
        DispatchQueue.main.async { result(true) }
      }
    case "setYellowPreset":
      let preset = (call.arguments as? String) ?? "normal"
      captureQueue.async { [weak self] in
        self?.yellowPreset = preset
        DispatchQueue.main.async { result(true) }
      }
    case "speak":
      if let text = call.arguments as? String, !text.isEmpty {
        DispatchQueue.main.async { [weak self] in
          let session = AVAudioSession.sharedInstance()
          try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
          try? session.setActive(true)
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
    case "saveHardExample":
      let args = call.arguments as? [String: Any]
      let reason = (args?["reason"] as? String) ?? "hard_example"
      let metaJson = (args?["metaJson"] as? String) ?? "{}"
      captureQueue.async { [weak self] in
        guard let self = self, self.session?.isRunning == true else {
          DispatchQueue.main.async { result(false) }
          return
        }
        self.pendingHardExampleReason = reason
        self.pendingHardExampleMeta = metaJson
        DispatchQueue.main.async { result(true) }
      }
    case "startArRecording":
      DispatchQueue.main.async { [weak self] in
        self?.startArClipRecording(result: result)
      }
    case "stopArRecording":
      DispatchQueue.main.async { [weak self] in
        self?.stopArClipRecording(result: result)
      }
    case "getIntrinsics":
      let detLabel: String
      if vnModel == nil || detectorMode == "optic_yellow" {
        detLabel = "optic_yellow"
      } else if detectorMode == "coreml" {
        detLabel = "coreml"
      } else {
        detLabel = "hybrid"
      }
      result([
        "lens": useUltraWide ? "0.5x" : "1x",
        "hfovDeg": hfovDeg,
        "vfovDeg": vfovDeg,
        "modelLoaded": vnModel != nil,
        "detector": detLabel,
        "visionHint": visionHint,
        "thermalState": ProcessInfo.processInfo.thermalState.rawValue,
        "batteryPct": Int(round(UIDevice.current.batteryLevel * 100.0)),
      ])
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private var modelInputW: Double = 640.0
  private var modelInputH: Double = 480.0
  private var modelConfThreshold: Double = 0.30
  private var modelIouThreshold: Double = 0.45
  private var modelUsesYoloxRawGrids: Bool = false
  private var modelBoxFormatIsXyxy: Bool = false
  private var yoloxGrids: [(gx: Double, gy: Double, stride: Double)] = []
  private var cachedBallDetections: [[String: Any]] = []
  private var cachedBallTime: CFTimeInterval = -10.0

  private func loadOptionalCoreMlModel() {
    if vnModel != nil { return }
    guard let url = Bundle.main.url(forResource: "TennisBotDetector", withExtension: "mlmodelc") else {
      return
    }
    let cfg = MLModelConfiguration()
    cfg.computeUnits = .all
    if let mlModel = try? MLModel(contentsOf: url, configuration: cfg),
       let wrapped = try? VNCoreMLModel(for: mlModel) {
      var hasImageConstraint = false
      if let imgConstraint = mlModel.modelDescription.inputDescriptionsByName.values
        .compactMap({ $0.imageConstraint }).first {
        modelInputW = Double(imgConstraint.pixelsWide)
        modelInputH = Double(imgConstraint.pixelsHigh)
        hasImageConstraint = true
      }
      if let meta = mlModel.modelDescription.metadata[.creatorDefinedKey] as? [String: String] {
        if !hasImageConstraint {
          if let wStr = meta["input_width"], let wVal = Double(wStr), wVal.isFinite, wVal > 0 {
            modelInputW = wVal
          }
          if let hStr = meta["input_height"], let hVal = Double(hStr), hVal.isFinite, hVal > 0 {
            modelInputH = hVal
          }
        }
        if let cStr = meta["confidence_threshold"], let cVal = Double(cStr), cVal.isFinite, cVal > 0.0, cVal < 1.0 {
          modelConfThreshold = cVal
        }
        if let iStr = meta["iou_threshold"], let iVal = Double(iStr), iVal.isFinite, iVal > 0.0, iVal < 1.0 {
          modelIouThreshold = iVal
        }
        modelBoxFormatIsXyxy = (meta["box_format"]?.lowercased() == "xyxy")
        if meta["yolox_raw_grids"] == "true" {
          modelUsesYoloxRawGrids = true
          let strides = (meta["strides"] ?? "8,16,32")
            .split(separator: ",")
            .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
          yoloxGrids = Self.buildYoloxGrids(
            width: Int(modelInputW),
            height: Int(modelInputH),
            strides: strides.isEmpty ? [8, 16, 32] : strides
          )
        }
      }
      vnModel = wrapped
    }
  }

  private static func buildYoloxGrids(
    width: Int,
    height: Int,
    strides: [Int]
  ) -> [(gx: Double, gy: Double, stride: Double)] {
    var out: [(gx: Double, gy: Double, stride: Double)] = []
    for s in strides where s > 0 {
      let gw = width / s
      let gh = height / s
      let sd = Double(s)
      for gy in 0..<gh {
        let gyd = Double(gy)
        for gx in 0..<gw {
          out.append((gx: Double(gx), gy: gyd, stride: sd))
        }
      }
    }
    return out
  }

  private func startMotion() {
    guard motionManager.isDeviceMotionAvailable else { return }
    motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
    motionManager.startDeviceMotionUpdates(to: OperationQueue()) { [weak self] motion, _ in
      guard let self = self, let m = motion else { return }
      let g = m.gravity
      // Camera faces -Z; tilting camera downward gives negative g.z in any landscape orientation.
      let pitchRad = atan2(-g.z, max(0.01, sqrt(g.x * g.x + g.y * g.y)))
      let rollRad = self.isLandscapeLeft
        ? atan2(g.y, max(0.01, -g.x))
        : atan2(-g.y, max(0.01, g.x))
      self.latestPitchDownDeg = pitchRad * 180.0 / .pi
      self.latestRollDeg = rollRad * 180.0 / .pi

      // Gravity-projected horizontal yaw rate (+ = CCW / turning left, invariant to pitch & landscape side)
      let r = m.rotationRate
      let yawRate = -(r.x * g.x + r.y * g.y + r.z * g.z)
      let ua = m.userAcceleration
      let vertAccG = -(ua.x * g.x + ua.y * g.y + ua.z * g.z)
      let ts = m.timestamp

      self.motionLock.lock()
      if self.lastMotionTimestamp > 0.0 {
        let dt = max(0.0, min(0.25, ts - self.lastMotionTimestamp))
        if abs(yawRate) > 0.015 {
          self.latestYawRad += yawRate * dt
        }
      }
      self.lastMotionTimestamp = ts
      if vertAccG > 0.22 && (ts - self.lastStepTimestamp) >= 0.36 {
        self.lastStepTimestamp = ts
        self.pendingStepMeters += 0.65
      }
      self.motionLock.unlock()
    }
  }

  private func applyDualWideZoom(device: AVCaptureDevice, ultraWide: Bool) {
    let targetZoom: CGFloat = ultraWide ? 1.0 : wideSwitchZoomFactor
    let clampedZoom = max(device.minAvailableVideoZoomFactor, min(device.activeFormat.videoMaxZoomFactor, targetZoom))
    do {
      try device.lockForConfiguration()
      device.videoZoomFactor = clampedZoom
      device.unlockForConfiguration()
      let effTanHalfH = tan(0.5 * baseHfovDeg * .pi / 180.0) / Double(clampedZoom)
      hfovDeg = 2.0 * atan(effTanHalfH) * 180.0 / .pi
      vfovDeg = 2.0 * atan(effTanHalfH * baseAspect) * 180.0 / .pi
    } catch {
      // Keep previous FOV if lock fails
    }
  }

  private func startPipeline() throws {
    if session?.isRunning == true { return }
    loadOptionalCoreMlModel()
    startMotion()

    let device: AVCaptureDevice
    if let dualWide = AVCaptureDevice.default(.builtInDualWideCamera, for: .video, position: .back) {
      device = dualWide
      isVirtualDualWide = true
      if let sw = dualWide.virtualDeviceSwitchOverVideoZoomFactors.first {
        wideSwitchZoomFactor = CGFloat(sw.doubleValue)
      } else {
        wideSwitchZoomFactor = 2.0
      }
    } else {
      isVirtualDualWide = false
      let preferredType: AVCaptureDevice.DeviceType = useUltraWide ? .builtInUltraWideCamera : .builtInWideAngleCamera
      guard let fallback = AVCaptureDevice.default(preferredType, for: .video, position: .back)
        ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
        throw NSError(domain: "TennisBotVision", code: 1, userInfo: [NSLocalizedDescriptionKey: "No rear camera found"])
      }
      device = fallback
    }
    activeDevice = device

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
        baseHfovDeg = fovH
        baseAspect = Double(dims.height) / Double(dims.width)
        hfovDeg = fovH
        vfovDeg = 2.0 * atan(tan(0.5 * fovH * .pi / 180.0) * baseAspect) * 180.0 / .pi
      }
    }
    if isVirtualDualWide {
      let targetZoom: CGFloat = useUltraWide ? 1.0 : wideSwitchZoomFactor
      let clampedZoom = max(device.minAvailableVideoZoomFactor, min(device.activeFormat.videoMaxZoomFactor, targetZoom))
      device.videoZoomFactor = clampedZoom
      let effTanHalfH = tan(0.5 * baseHfovDeg * .pi / 180.0) / Double(clampedZoom)
      hfovDeg = 2.0 * atan(effTanHalfH) * 180.0 / .pi
      vfovDeg = 2.0 * atan(effTanHalfH * baseAspect) * 180.0 / .pi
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
    if let conn = output.connection(with: .video), conn.isVideoOrientationSupported {
      conn.videoOrientation = isLandscapeLeft ? .landscapeLeft : .landscapeRight
    }

    captureSession.commitConfiguration()
    captureSession.startRunning()
    session = captureSession
    videoOutput = output

    DispatchQueue.main.async { [weak self] in
      self?.activePreviewView?.attach(session: captureSession)
      self?.syncOrientation()
    }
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
    videoOutput = nil
    motionManager.stopDeviceMotionUpdates()
    cachedBallDetections = []
    cachedBallTime = -10.0
    cachedContextDetections = []
    cachedContextTime = -10.0
    lastCoreMlTime = 0
    lastPersonSeenTime = -10.0
    scanPauseBurstDone = false
  }

  // MARK: - AVCaptureVideoDataOutputSampleBufferDelegate

  /// Returns effective emit FPS & thermal scale factor for the current FSM hint and iOS thermal state.
  /// Enforces >= 6.0 Hz (<= 167 ms) in active autonomous modes so visionFreshnessMs (250 ms) never trips.
  private func computeSchedule(now: CFTimeInterval, thermal: ProcessInfo.ThermalState) -> (
    emitFps: Double,
    coreMlFps: Double,
    allowHybridYcbcr: Bool,
    maxFarTiles: Int
  ) {
    let govScale: Double
    let thermalTileCap: Int
    switch thermal {
    case .nominal:
      govScale = 1.0
      thermalTileCap = 3
    case .fair:
      govScale = 0.85
      thermalTileCap = 2
    case .serious:
      govScale = 0.60
      thermalTileCap = 1
    case .critical:
      govScale = 0.0
      thermalTileCap = 0
    @unknown default:
      govScale = 0.85
      thermalTileCap = 2
    }

    let personAlertActive = (visionHint == "person_alert") || ((now - lastPersonSeenTime) <= 1.0)
    let isIdle = (visionHint == "idle")

    if isIdle {
      return (emitFps: 2.0, coreMlFps: 2.0, allowHybridYcbcr: false, maxFarTiles: 0)
    }

    // Person-Alert Boost: snap Core ML immediately to 15 Hz (or thermal-scaled floor >= 8 Hz)
    // and disable YCbCr interleaving so 2-of-3 PersonGuard confirms in ~100 ms.
    if personAlertActive {
      let fps = max(8.0, targetFps * govScale)
      return (emitFps: fps, coreMlFps: fps, allowHybridYcbcr: false, maxFarTiles: 0)
    }

    switch visionHint {
    case "parked_watch":
      // BallBoy OP-COURT POCKET parked 3 Hz low-power net watch with 1 far horizon tile on 1x lens.
      return (emitFps: 3.0, coreMlFps: 3.0, allowHybridYcbcr: false, maxFarTiles: min(1, thermalTileCap))
    case "chase":
      let useHybrid = (detectorMode == "auto")
      let emit = max(6.0, targetFps * (useHybrid ? 1.0 : govScale))
      let ml = useHybrid ? max(4.0, 5.0 * govScale) : max(6.0, 10.0 * govScale)
      return (emitFps: emit, coreMlFps: ml, allowHybridYcbcr: useHybrid, maxFarTiles: 0)
    case "scan_turn":
      let fps = max(6.0, 6.0 * govScale)
      return (emitFps: fps, coreMlFps: fps, allowHybridYcbcr: false, maxFarTiles: 0)
    case "scan_pause":
      let fps = max(8.0, targetFps * govScale)
      return (emitFps: fps, coreMlFps: fps, allowHybridYcbcr: false, maxFarTiles: thermalTileCap)
    case "avoid":
      let fps = max(6.0, 8.0 * govScale)
      return (emitFps: fps, coreMlFps: fps, allowHybridYcbcr: false, maxFarTiles: 0)
    default: // "court_test"
      let fps = max(6.0, targetFps * govScale)
      return (emitFps: fps, coreMlFps: fps, allowHybridYcbcr: false, maxFarTiles: min(1, thermalTileCap))
    }
  }

  func captureOutput(
    _ output: AVCaptureOutput,
    didOutput sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    let now = CACurrentMediaTime()
    let thermalState = ProcessInfo.processInfo.thermalState
    let thermalRaw = thermalState.rawValue
    let thermalCritical = (thermalState == .critical)
    let sched = computeSchedule(now: now, thermal: thermalState)

    let minInterval = 1.0 / max(1.0, sched.emitFps)
    if (now - lastProcessedTime) < minInterval { return }
    lastProcessedTime = now

    guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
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

    if let hardReason = pendingHardExampleReason {
      let hardMeta = pendingHardExampleMeta ?? "{}"
      pendingHardExampleReason = nil
      pendingHardExampleMeta = nil
      // Dispatch encoding + disk I/O off captureQueue onto a low-priority utility queue (0 ms live lag).
      let bufRef = pixelBuffer
      let ctx = ciContext
      hardExampleQueue.async {
        let ciImage = CIImage(cvPixelBuffer: bufRef)
        guard let cgImage = ctx.createCGImage(ciImage, from: ciImage.extent),
              let jpeg = UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.88),
              let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
          return
        }
        let dir = docs.appendingPathComponent("hard_examples", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safeReason = hardReason.replacingOccurrences(of: " ", with: "_")
        let baseName = "\(tsMs)_\(safeReason)"
        let jpgUrl = dir.appendingPathComponent("\(baseName).jpg")
        let jsonUrl = dir.appendingPathComponent("\(baseName).json")
        try? jpeg.write(to: jpgUrl)
        try? hardMeta.write(to: jsonUrl, atomically: true, encoding: .utf8)
      }
    }

    var detections: [[String: Any]] = []
    var courtLines: [[String: Any]] = []
    var farBearingRad: Double? = nil
    let coreMlAvailable = (vnModel != nil && detectorMode != "optic_yellow")
    var frameDetectorLabel = "optic_yellow"
    let t0 = CACurrentMediaTime()

    if !thermalCritical {
      let horizonTopDownY = computeHorizonTopDownY(pitchDownDeg: latestPitchDownDeg)
      if let model = vnModel, coreMlAvailable {
        let mlDue = !sched.allowHybridYcbcr || ((now - lastCoreMlTime) >= (1.0 / max(1.0, sched.coreMlFps)))
        if mlDue {
          lastCoreMlTime = now
          frameDetectorLabel = "coreml"
          // Near pass: full frame with .scaleFill (NEVER .centerCrop — preserves full HFOV)
          let nearDets = runDetection(
            pixelBuffer: pixelBuffer,
            model: model,
            roi: CGRect(x: 0, y: 0, width: 1, height: 1),
            fromFarStrip: false
          )
          let nearKeepouts = nearDets.filter {
            let c = $0["cls"] as? String
            return c == "person" || c == "ballBasket"
          }
          let filteredNear = nearDets.filter { det in
            guard (det["cls"] as? String) == "tennisBall",
                  let bl = det["l"] as? Double, let bt = det["t"] as? Double,
                  let br = det["r"] as? Double, let bb = det["b"] as? Double else {
              return true
            }
            let bcx = 0.5 * (bl + br)
            let bcy = 0.5 * (bt + bb)
            for ko in nearKeepouts {
              guard let kl = ko["l"] as? Double, let kt = ko["t"] as? Double,
                    let kr = ko["r"] as? Double, let kb = ko["b"] as? Double else { continue }
              if bcx >= kl - 0.02 && bcx <= kr + 0.02 && bcy >= kt - 0.02 && bcy <= kb + 0.02 {
                return false
              }
            }
            return true
          }
          detections.append(contentsOf: filteredNear)

          // Complement CoreML sports-ball detections with <1.8 ms optic-yellow blobs so tiny/shadowed
          // tennis balls are never missed, while rejecting any yellow blob overlapping a person or bag/basket.
          let yellowDets = detectOpticYellowBalls(pixelBuffer: pixelBuffer, horizonY: horizonTopDownY)
          for yd in yellowDets {
            guard let yl = yd["l"] as? Double, let yt = yd["t"] as? Double,
                  let yr = yd["r"] as? Double, let yb = yd["b"] as? Double else { continue }
            let ycx = 0.5 * (yl + yr)
            let ycy = 0.5 * (yt + yb)
            var overlapsExisting = false
            for ed in detections {
              guard let el = ed["l"] as? Double, let et = ed["t"] as? Double,
                    let er = ed["r"] as? Double, let eb = ed["b"] as? Double else { continue }
              let ec = ed["cls"] as? String
              if ec == "person" || ec == "ballBasket" {
                if ycx >= el - 0.02 && ycx <= er + 0.02 && ycy >= et - 0.02 && ycy <= eb + 0.02 {
                  overlapsExisting = true
                  break
                }
              } else if ec == "tennisBall" {
                let ix0 = max(yl, el), iy0 = max(yt, et)
                let ix1 = min(yr, er), iy1 = min(yb, eb)
                if ix1 > ix0 && iy1 > iy0 {
                  overlapsExisting = true
                  break
                }
              }
            }
            if !overlapsExisting {
              detections.append(yd)
            }
          }

          // Update Person-Alert Boost, context cache (person + tennisNet + ballBasket), and ball cache
          let contextDets = detections.filter {
            let c = $0["cls"] as? String
            return c == "person" || c == "tennisNet" || c == "ballBasket"
          }
          cachedContextDetections = contextDets
          cachedContextTime = now
          cachedBallDetections = detections.filter { ($0["cls"] as? String) == "tennisBall" }
          cachedBallTime = now
          if contextDets.contains(where: { ($0["cls"] as? String) == "person" }) {
            lastPersonSeenTime = now
          }

          let sawNearBall = !cachedBallDetections.isEmpty

          // Early-Exit Center-First Far-Strip ([1, 0, 2]):
          // - In scan_pause: burst up to maxFarTiles ONCE on the crisp stationary frame,
          //   skipping completely if near-pass already saw a ball, and stopping on 1st tile hit.
          // - In court_test: gentle 1-tile rotation every 6th frame when no near ball is seen.
          // - In chase / scan_turn / avoid / idle: 0 far tiles (saves ~30-50% ANE!).
          var tilesToRun: [Int] = []
          if visionHint == "scan_pause" && !scanPauseBurstDone && !sawNearBall && sched.maxFarTiles > 0 {
            scanPauseBurstDone = true
            let centerFirst = [1, 0, 2]
            tilesToRun = Array(centerFirst.prefix(sched.maxFarTiles))
          } else if visionHint == "court_test" && !sawNearBall && sched.maxFarTiles > 0 && (seq % 6 == 0) {
            tilesToRun = [farTileIndex]
            farTileIndex = (farTileIndex + 1) % 3
          }

          for tileIdx in tilesToRun {
            let roi = computeVisionHorizonTileRoi(tileIndex: tileIdx, pitchDownDeg: latestPitchDownDeg)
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
              break // Early-exit: first tile found a far ball, skip remaining tiles!
            }
          }
        } else {
          // Hybrid intermediate frame during CHASE: <1.8 ms CPU YCbCr tracks ball at 15 Hz.
          // If YCbCr misses a shadowed/occluded wall/corner ball, carry forward fresh Core ML ball boxes (<=250ms)
          // alongside fresh Core ML person/net/basket context (<=250ms).
          frameDetectorLabel = "hybrid_ycbcr"
          detections = detectOpticYellowBalls(pixelBuffer: pixelBuffer, horizonY: horizonTopDownY)
          if detections.isEmpty && (now - cachedBallTime) <= 0.25 && !cachedBallDetections.isEmpty {
            detections.append(contentsOf: cachedBallDetections)
          }
          if (now - cachedContextTime) <= 0.25 && !cachedContextDetections.isEmpty {
            detections.append(contentsOf: cachedContextDetections)
          }
        }
      } else {
        // Day-1 built-in native YCbCr optic-yellow tennis ball detector (<1.8 ms, zero weights needed!)
        frameDetectorLabel = "optic_yellow"
        detections = detectOpticYellowBalls(pixelBuffer: pixelBuffer, horizonY: horizonTopDownY)
      }

      // Fast (<1 ms) painted court-line RANSAC + fence-base boundary RANSAC + Day-1 net & standing-basket fallbacks
      courtLines = detectCourtLines(pixelBuffer: pixelBuffer, horizonY: horizonTopDownY)
      let fenceLines = detectFenceBaseLines(pixelBuffer: pixelBuffer, horizonY: horizonTopDownY)
      if !fenceLines.isEmpty {
        courtLines.append(contentsOf: fenceLines)
      }
      let hasCoreMlNet = detections.contains { ($0["cls"] as? String) == "tennisNet" }
      if !hasCoreMlNet, let netHit = detectTennisNetFallback(
        pixelBuffer: pixelBuffer,
        horizonY: horizonTopDownY
      ) {
        detections.append(netHit.box)
        courtLines.append(netHit.baseLine)
      }
      let hasCoreMlBasket = detections.contains { ($0["cls"] as? String) == "ballBasket" }
      if !hasCoreMlBasket, let basketDet = detectStandingBasketFallback(
        pixelBuffer: pixelBuffer,
        detections: detections,
        horizonY: horizonTopDownY
      ) {
        detections.append(basketDet)
      }
    }

    let t1 = CACurrentMediaTime()
    let inferMs = (t1 - t0) * 1000.0
    let fps = prevEmitTime > 0 ? min(60.0, 1.0 / max(0.001, t1 - prevEmitTime)) : sched.emitFps
    prevEmitTime = t1

    motionLock.lock()
    let frameYawRad = latestYawRad
    let frameStepDeltaM = pendingStepMeters
    pendingStepMeters = 0.0
    motionLock.unlock()

    var payload: [String: Any] = [
      "seq": seq,
      "tsMs": tsMs,
      "pitchDownDeg": latestPitchDownDeg,
      "rollDeg": latestRollDeg,
      "yawRad": frameYawRad,
      "stepDeltaM": frameStepDeltaM,
      "lens": useUltraWide ? "0.5x" : "1x",
      "hfovDeg": hfovDeg,
      "vfovDeg": vfovDeg,
      "detector": frameDetectorLabel,
      "inferMs": inferMs,
      "fps": fps,
      "thermalState": thermalRaw,
      "thermalCritical": thermalCritical,
      "detections": detections,
      "courtLines": courtLines,
    ]
    if let fb = farBearingRad {
      payload["farBallBearingRad"] = fb
    }
    DispatchQueue.main.async { [weak self] in
      payload["batteryPct"] = Int(round(UIDevice.current.batteryLevel * 100.0))
      self?.eventSink?(payload)
    }
  }

  /// Fast (<2 ms) pure-Swift 320x240 YCbCr optic-yellow tennis ball detector for Day-1 court testing
  /// before a fine-tuned Core ML `.mlpackage` is bundled. Reads bi-planar Y + CbCr directly with
  /// zero RGB conversion and pre-allocated buffers.
  private func detectOpticYellowBalls(
    pixelBuffer: CVPixelBuffer,
    horizonY: Double? = nil
  ) -> [[String: Any]] {
    CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

    guard let yBase = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0),
          let uvBase = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 1) else {
      return []
    }
    let yWidth = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
    let yHeight = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
    let yStride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
    let uvStride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 1)

    let gridW = ycbcrGridW
    let gridH = ycbcrGridH
    let totalCells = gridW * gridH
    let stepX = max(1, yWidth / gridW)
    let stepY = max(1, yHeight / gridH)

    let yPtr = yBase.assumingMemoryBound(to: UInt8.self)
    let uvPtr = uvBase.assumingMemoryBound(to: UInt8.self)

    // Calibrated full-range BT.601 YCbCr presets:
    // - "auto" (default): adapts to backlit glare, golden-hour dappled shadows, and overcast dusk
    //   using live lower-court (courtY, courtCb) plus local ring-contrast verification.
    let minY: UInt8
    let maxCb: UInt8
    let minCr: UInt8
    let maxCr: UInt8
    let requireRingContrast: Bool
    switch yellowPreset {
    case "sun":
      minY = 150; maxCb = 94; minCr = 116; maxCr = 142; requireRingContrast = false
    case "shade":
      minY = 82; maxCb = 106; minCr = 114; maxCr = 148; requireRingContrast = false
    case "normal":
      minY = 115; maxCb = 100; minCr = 115; maxCr = 145; requireRingContrast = false
    default:
      // Measure live lower-court luminance & Cb on a fast stride (zero allocations)
      var sumY = 0
      var sumCb = 0
      var nCourt = 0
      for gy in stride(from: gridH / 2, to: gridH, by: 4) {
        let py = min(yHeight - 1, gy * stepY)
        let yRow = py * yStride
        let uvRow = (py >> 1) * uvStride
        for gx in stride(from: 0, to: gridW, by: 4) {
          let px = min(yWidth - 1, gx * stepX)
          sumY += Int(yPtr[yRow + px])
          sumCb += Int(uvPtr[uvRow + ((px >> 1) << 1)])
          nCourt += 1
        }
      }
      let courtY = nCourt > 0 ? (sumY / nCourt) : 115
      let courtCb = nCourt > 0 ? (sumCb / nCourt) : 130
      if courtY < 78 {
        minY = 58
        maxCb = UInt8(max(106, min(118, courtCb - 14)))
        minCr = 112; maxCr = 140
      } else {
        minY = 74
        maxCb = UInt8(max(100, min(112, courtCb - 14)))
        minCr = 112; maxCr = 142
      }
      requireRingContrast = true
    }

    for gy in 0..<gridH {
      let py = min(yHeight - 1, gy * stepY)
      let uvRow = (py >> 1) * uvStride
      let yRow = py * yStride
      let rowOffset = gy * gridW
      for gx in 0..<gridW {
        let px = min(yWidth - 1, gx * stepX)
        let yVal = yPtr[yRow + px]
        let uvIdx = uvRow + ((px >> 1) << 1)
        let cb = uvPtr[uvIdx]
        let cr = uvPtr[uvIdx + 1]
        let idx = rowOffset + gx
        ycbcrMask[idx] = (yVal >= minY && cb <= maxCb && cr >= minCr && cr <= maxCr)
        ycbcrVisited[idx] = false
      }
    }

    var results: [[String: Any]] = []
    var queue = [Int]()
    queue.reserveCapacity(128)

    for idx in 0..<totalCells {
      if !ycbcrMask[idx] || ycbcrVisited[idx] { continue }
      ycbcrVisited[idx] = true
      queue.removeAll(keepingCapacity: true)
      queue.append(idx)

      var minX = idx % gridW
      var maxX = minX
      var minY = idx / gridW
      var maxY = minY
      var count = 0
      var cbSum = 0
      var crSum = 0
      var head = 0

      while head < queue.count {
        let cur = queue[head]
        head += 1
        count += 1
        let cx = cur % gridW
        let cy = cur / gridW
        if requireRingContrast {
          let py = min(yHeight - 1, cy * stepY)
          let px = min(yWidth - 1, cx * stepX)
          let uvIdx = (py >> 1) * uvStride + ((px >> 1) << 1)
          cbSum += Int(uvPtr[uvIdx])
          crSum += Int(uvPtr[uvIdx + 1])
        }
        if cx < minX { minX = cx }
        if cx > maxX { maxX = cx }
        if cy < minY { minY = cy }
        if cy > maxY { maxY = cy }

        if cx > 0 {
          let n = cur - 1
          if ycbcrMask[n] && !ycbcrVisited[n] { ycbcrVisited[n] = true; queue.append(n) }
        }
        if cx + 1 < gridW {
          let n = cur + 1
          if ycbcrMask[n] && !ycbcrVisited[n] { ycbcrVisited[n] = true; queue.append(n) }
        }
        if cy > 0 {
          let n = cur - gridW
          if ycbcrMask[n] && !ycbcrVisited[n] { ycbcrVisited[n] = true; queue.append(n) }
        }
        if cy + 1 < gridH {
          let n = cur + gridW
          if ycbcrMask[n] && !ycbcrVisited[n] { ycbcrVisited[n] = true; queue.append(n) }
        }
      }

      let bw = maxX - minX + 1
      let bh = maxY - minY + 1
      let maxDim = requireRingContrast ? 28 : 96
      if count < (requireRingContrast ? 3 : 2) || bw > maxDim || bh > maxDim { continue }
      let aspect = Double(bw) / Double(max(1, bh))
      if requireRingContrast {
        if aspect < 0.62 || aspect > 1.58 { continue }
      } else if aspect < 0.45 || aspect > 2.2 {
        continue
      }
      let fillRatio = Double(count) / Double(bw * bh)
      if fillRatio < (requireRingContrast ? 0.42 : 0.35) { continue }

      if requireRingContrast {
        // Verify candidate blob is genuinely yellower (lower Cb) than its 3-cell border ring
        let rx0 = max(0, minX - 3), rx1 = min(gridW - 1, maxX + 3)
        let ry0 = max(0, minY - 3), ry1 = min(gridH - 1, maxY + 3)
        var ringCbSum = 0
        var ringCount = 0
        for gy in ry0...ry1 {
          let py = min(yHeight - 1, gy * stepY)
          let uvRow = (py >> 1) * uvStride
          for gx in rx0...rx1 {
            if gx >= minX && gx <= maxX && gy >= minY && gy <= maxY { continue }
            let px = min(yWidth - 1, gx * stepX)
            ringCbSum += Int(uvPtr[uvRow + ((px >> 1) << 1)])
            ringCount += 1
          }
        }
        if ringCount < 4 { continue }
        let blobCb = Double(cbSum) / Double(max(1, count))
        let blobCr = Double(crSum) / Double(max(1, count))
        let ringCb = Double(ringCbSum) / Double(ringCount)
        let cbDrop = ringCb - blobCb
        if cbDrop < 12.0 || (blobCr > 135.0 && cbDrop < 22.0) { continue }
      }

      let bottomNorm = Double(maxY + 1) / Double(gridH)
      if let hY = horizonY, bottomNorm <= hY + 0.02 { continue }

      let conf = min(0.95, 0.50 + 0.45 * fillRatio)
      results.append([
        "cls": "tennisBall",
        "l": Double(minX) / Double(gridW),
        "t": Double(minY) / Double(gridH),
        "r": Double(maxX + 1) / Double(gridW),
        "b": bottomNorm,
        "conf": conf,
        "far": false,
        "colorOnly": true,
        "source": "ycbcr",
      ])
    }

    // Keep top 16 most confident candidates
    results.sort { (($0["conf"] as? Double) ?? 0) > (($1["conf"] as? Double) ?? 0) }
    if results.count > 16 {
      results.removeSubrange(16..<results.count)
    }
    return results
  }

  /// Normalized top-down horizon Y (0 = top, 1 = bottom) from live CoreMotion pitch.
  private func computeHorizonTopDownY(pitchDownDeg: Double) -> Double {
    let tanHalfV = tan(0.5 * vfovDeg * .pi / 180.0)
    guard tanHalfV > 1e-4 else { return 0.35 }
    return max(0.05, min(0.85, 0.5 - tan(pitchDownDeg * .pi / 180.0) / (2.0 * tanHalfV)))
  }

  /// Fast (<1 ms) pure-Swift painted court-line detector on a 160x120 YCbCr sub-grid
  /// below the IMU horizon. Uses a symmetric 1D ridge filter (rejects wide glare/walls)
  /// followed by deterministic multi-line RANSAC + 2D PCA refit, emitting up to 4 normalized
  /// image-space segments `[x0, y0, x1, y1, cls: 0]` for exact ground projection in Dart.
  private func detectCourtLines(pixelBuffer: CVPixelBuffer, horizonY: Double) -> [[String: Any]] {
    CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

    guard let yBase = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0),
          let uvBase = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 1) else {
      return []
    }
    let yWidth = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
    let yHeight = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
    guard yWidth >= 32, yHeight >= 32 else { return [] }
    let yStride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
    let uvStride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 1)

    let yPtr = yBase.assumingMemoryBound(to: UInt8.self)
    let uvPtr = uvBase.assumingMemoryBound(to: UInt8.self)

    let gridW = 160
    let gridH = 120
    let stepX = max(1, yWidth / gridW)
    let stepY = max(1, yHeight / gridH)

    let minWhiteY: Int
    switch yellowPreset {
    case "sun":
      minWhiteY = 205
    case "shade":
      minWhiteY = 155
    default:
      minWhiteY = 185
    }

    let startGy = max(4, min(gridH - 6, Int(floor((horizonY + 0.03) * Double(gridH)))))
    let endGy = gridH - 4
    if startGy >= endGy { return [] }

    var ptsX: [Double] = []
    var ptsY: [Double] = []
    ptsX.reserveCapacity(512)
    ptsY.reserveCapacity(512)

    let invW = 1.0 / Double(gridW)
    let invH = 1.0 / Double(gridH)

    // Scan bottom-to-top (nearest painted court lines first) so distant bleachers/fences
    // near the horizon can never exhaust the 800-point budget before crisp nearby lines.
    outerLoop: for gy in stride(from: endGy - 1, through: startGy, by: -1) {
      let py = min(yHeight - 1, gy * stepY)
      let pyUp = max(0, (gy - 4) * stepY)
      let pyDn = min(yHeight - 1, (gy + 4) * stepY)
      let yRow = py * yStride
      let yRowUp = pyUp * yStride
      let yRowDn = pyDn * yStride
      let uvRow = (py >> 1) * uvStride

      for gx in 4..<(gridW - 4) {
        let px = min(yWidth - 1, gx * stepX)
        let yVal = Int(yPtr[yRow + px])
        if yVal < minWhiteY { continue }

        let uvIdx = uvRow + ((px >> 1) << 1)
        let cb = Int(uvPtr[uvIdx])
        let cr = Int(uvPtr[uvIdx + 1])
        if abs(cb - 128) > 18 || abs(cr - 128) > 18 { continue }

        // Symmetric ridge check rejects broad glare patches / bright walls while keeping 5 cm painted lines.
        let pxL = max(0, (gx - 4) * stepX)
        let pxR = min(yWidth - 1, (gx + 4) * stepX)
        let horizRidge = (yVal - Int(yPtr[yRow + pxL]) >= 24) && (yVal - Int(yPtr[yRow + pxR]) >= 24)
        let vertRidge = (yVal - Int(yPtr[yRowUp + px]) >= 24) && (yVal - Int(yPtr[yRowDn + px]) >= 24)
        if !horizRidge && !vertRidge { continue }

        ptsX.append((Double(gx) + 0.5) * invW)
        ptsY.append((Double(gy) + 0.5) * invH)
        if ptsX.count >= 800 { break outerLoop }
      }
    }

    if ptsX.count < 16 { return [] }

    var active = Array(0..<ptsX.count)
    var outLines: [[String: Any]] = []
    var rng: UInt32 = 2463534242

    for _ in 0..<4 {
      if active.count < 16 { break }
      let nAct = active.count
      var bestCount = 0
      var bestNx = 0.0
      var bestNy = 0.0
      var bestC = 0.0

      for _ in 0..<40 {
        rng = rng &* 1664525 &+ 1013904223
        let i1 = Int(rng % UInt32(nAct))
        rng = rng &* 1664525 &+ 1013904223
        let i2 = Int(rng % UInt32(nAct))
        if i1 == i2 { continue }

        let p1 = active[i1]
        let p2 = active[i2]
        let dx = ptsX[p2] - ptsX[p1]
        let dy = ptsY[p2] - ptsY[p1]
        let segLen = hypot(dx, dy)
        if segLen < 0.08 { continue }

        let nx = -dy / segLen
        let ny = dx / segLen
        let c = nx * ptsX[p1] + ny * ptsY[p1]

        var count = 0
        for idx in active {
          if abs(nx * ptsX[idx] + ny * ptsY[idx] - c) <= 0.012 {
            count += 1
          }
        }
        if count > bestCount {
          bestCount = count
          bestNx = nx
          bestNy = ny
          bestC = c
        }
      }

      if bestCount < 16 { break }

      // Exact 2D PCA refit on inliers
      var inliers: [Int] = []
      inliers.reserveCapacity(bestCount)
      var sumX = 0.0
      var sumY = 0.0
      for idx in active {
        if abs(bestNx * ptsX[idx] + bestNy * ptsY[idx] - bestC) <= 0.014 {
          inliers.append(idx)
          sumX += ptsX[idx]
          sumY += ptsY[idx]
        }
      }
      if inliers.count < 16 { break }

      let invN = 1.0 / Double(inliers.count)
      let meanX = sumX * invN
      let meanY = sumY * invN
      var cxx = 0.0
      var cxy = 0.0
      var cyy = 0.0
      for idx in inliers {
        let vx = ptsX[idx] - meanX
        let vy = ptsY[idx] - meanY
        cxx += vx * vx
        cxy += vx * vy
        cyy += vy * vy
      }
      let angle = 0.5 * atan2(2.0 * cxy, cxx - cyy)
      let ux = cos(angle)
      let uy = sin(angle)

      var proj: [Double] = []
      proj.reserveCapacity(inliers.count)
      for idx in inliers {
        proj.append((ptsX[idx] - meanX) * ux + (ptsY[idx] - meanY) * uy)
      }
      proj.sort()

      // Find longest contiguous run along the line so disjoint collinear specks are not bridged
      var runStart = 0
      var bestRunStart = 0
      var bestRunEnd = 0
      for k in 1..<proj.count {
        if (proj[k] - proj[k - 1]) > 0.055 {
          if (k - 1 - runStart) > (bestRunEnd - bestRunStart) {
            bestRunStart = runStart
            bestRunEnd = k - 1
          }
          runStart = k
        }
      }
      if (proj.count - 1 - runStart) > (bestRunEnd - bestRunStart) {
        bestRunStart = runStart
        bestRunEnd = proj.count - 1
      }

      let runCount = bestRunEnd - bestRunStart + 1
      let tStart = proj[bestRunStart]
      let tEnd = proj[bestRunEnd]
      let span = tEnd - tStart

      // Remove inliers around this fitted line regardless so RANSAC advances cleanly
      let fNx = -uy
      let fNy = ux
      active.removeAll { idx in
        abs(fNx * (ptsX[idx] - meanX) + fNy * (ptsY[idx] - meanY)) <= 0.022
      }

      if runCount >= 14 && span >= 0.14 {
        let x0 = max(0.0, min(1.0, meanX + tStart * ux))
        let y0 = max(0.0, min(1.0, meanY + tStart * uy))
        let x1 = max(0.0, min(1.0, meanX + tEnd * ux))
        let y1 = max(0.0, min(1.0, meanY + tEnd * uy))
        outLines.append([
          "x0": x0,
          "y0": y0,
          "x1": x1,
          "y1": y1,
          "cls": 0,
        ])
      }
    }

    return outLines
  }

  /// Fast (<1 ms) pure-Swift fence/windscreen/wall-base detector on a 128x96 YCbCr grid
  /// below the IMU horizon. Scans upward column-by-column to find the lowest persistent
  /// transition from smooth court surface into vertical fence mesh, dark windscreen, or curb,
  /// skipping narrow painted white lines and smooth two-tone court borders. Emits up to 2
  /// normalized image-space segments with `cls: 1` (fence base).
  private func detectFenceBaseLines(pixelBuffer: CVPixelBuffer, horizonY: Double) -> [[String: Any]] {
    CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

    guard let yBase = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0),
          let uvBase = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 1) else {
      return []
    }
    let yWidth = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
    let yHeight = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
    guard yWidth >= 64, yHeight >= 48 else { return [] }
    let yStride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
    let uvStride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 1)

    let yPtr = yBase.assumingMemoryBound(to: UInt8.self)
    let uvPtr = uvBase.assumingMemoryBound(to: UInt8.self)

    let gridW = 128
    let gridH = 96
    let stepX = max(1, yWidth / gridW)
    let stepY = max(1, yHeight / gridH)

    let startGy = max(8, min(gridH - 14, Int(floor((horizonY + 0.015) * Double(gridH)))))
    let endGy = gridH - 6
    if startGy >= endGy - 6 { return [] }

    var ptsX: [Double] = []
    var ptsY: [Double] = []
    ptsX.reserveCapacity(64)
    let invW = 1.0 / Double(gridW)
    let invH = 1.0 / Double(gridH)

    // Scan 60 evenly spaced columns upward from near-ground toward horizon
    for gx in stride(from: 4, to: gridW - 4, by: 2) {
      let px = min(yWidth - 2, max(1, gx * stepX))
      let pxL = max(0, px - stepX)
      let pxR = min(yWidth - 1, px + stepX)

      var foundGy: Int? = nil
      var gy = endGy
      while gy >= startGy {
        let py = min(yHeight - 1, gy * stepY)
        let pyBelow = min(yHeight - 1, (gy + 3) * stepY)
        let pyAbove = max(0, (gy - 3) * stepY)

        let yCur = Int(yPtr[py * yStride + px])
        let yBelow = Int(yPtr[pyBelow * yStride + px])
        let yAbove = Int(yPtr[pyAbove * yStride + px])

        let uvRowBelow = (pyBelow >> 1) * uvStride
        let uvRowAbove = (pyAbove >> 1) * uvStride
        let uvCol = (px >> 1) << 1
        let cbBelow = Int(uvPtr[uvRowBelow + uvCol])
        let crBelow = Int(uvPtr[uvRowBelow + uvCol + 1])
        let cbAbove = Int(uvPtr[uvRowAbove + uvCol])
        let crAbove = Int(uvPtr[uvRowAbove + uvCol + 1])

        // Skip narrow white painted court lines (both below and above return to similar court color)
        let chromaDiff = abs(cbAbove - cbBelow) + abs(crAbove - crBelow)
        let lumaDiff = abs(yAbove - yBelow)
        let edgeStep = abs(yCur - yAbove)

        if lumaDiff >= 26 || chromaDiff >= 22 || edgeStep >= 24 {
          // Measure vertical/horizontal texture above vs below to reject smooth flat two-tone paint
          var texAbove = 0
          var texBelow = 0
          var persistDiff = 0
          for k in 1...6 {
            let gyA = max(0, gy - k)
            let pyA = min(yHeight - 1, gyA * stepY)
            let rowA = pyA * yStride
            let yA = Int(yPtr[rowA + px])
            texAbove += abs(Int(yPtr[rowA + pxR]) - Int(yPtr[rowA + pxL]))
            let uvRowA = (pyA >> 1) * uvStride
            let cbA = Int(uvPtr[uvRowA + uvCol])
            let crA = Int(uvPtr[uvRowA + uvCol + 1])
            if abs(yA - yBelow) >= 22 || (abs(cbA - cbBelow) + abs(crA - crBelow)) >= 18 {
              persistDiff += 1
            }

            let gyB = min(gridH - 1, gy + k)
            let pyB = min(yHeight - 1, gyB * stepY)
            let rowB = pyB * yStride
            texBelow += abs(Int(yPtr[rowB + pxR]) - Int(yPtr[rowB + pxL]))
          }
          let avgTexAbove = texAbove / 6
          let avgTexBelow = texBelow / 6

          // Fence/windscreen/wall base: persistent divergence for >=4 of 6 rows above AND
          // either chain-link/pole texture above, dark windscreen drop (with chroma/texture
          // shift so smooth tree/building shadows on court paint do not hallucinate fences),
          // or crisp wall curb.
          let isTexturedFence = (avgTexAbove >= 10 && avgTexAbove >= avgTexBelow + 4)
          let isDarkWindscreen = (yBelow - yAbove >= 34 && yAbove <= 95 && (chromaDiff >= 10 || avgTexAbove >= 5))
          let isSolidWallCurb = (lumaDiff >= 34 && avgTexAbove >= 5 && edgeStep >= 20)

          if persistDiff >= 4 && (isTexturedFence || isDarkWindscreen || isSolidWallCurb) {
            foundGy = gy
            break
          }
        }
        gy -= 1
      }

      if let hitGy = foundGy {
        ptsX.append((Double(gx) + 0.5) * invW)
        ptsY.append((Double(hitGy) + 0.5) * invH)
      }
    }

    if ptsX.count < 10 { return [] }

    var active = Array(0..<ptsX.count)
    var outLines: [[String: Any]] = []
    var rng: UInt32 = 1357924681

    for _ in 0..<2 {
      if active.count < 10 { break }
      let nAct = active.count
      var bestCount = 0
      var bestNx = 0.0
      var bestNy = 0.0
      var bestC = 0.0

      for _ in 0..<36 {
        rng = rng &* 1664525 &+ 1013904223
        let i1 = Int(rng % UInt32(nAct))
        rng = rng &* 1664525 &+ 1013904223
        let i2 = Int(rng % UInt32(nAct))
        if i1 == i2 { continue }

        let p1 = active[i1]
        let p2 = active[i2]
        let dx = ptsX[p2] - ptsX[p1]
        let dy = ptsY[p2] - ptsY[p1]
        let segLen = hypot(dx, dy)
        if segLen < 0.10 { continue }
        // Ground fence base is predominantly horizontal/diagonal in perspective, never near-vertical
        if abs(dy) > 0.72 * segLen { continue }

        let nx = -dy / segLen
        let ny = dx / segLen
        let c = nx * ptsX[p1] + ny * ptsY[p1]

        var count = 0
        for idx in active {
          if abs(nx * ptsX[idx] + ny * ptsY[idx] - c) <= 0.024 {
            count += 1
          }
        }
        if count > bestCount {
          bestCount = count
          bestNx = nx
          bestNy = ny
          bestC = c
        }
      }

      if bestCount < 10 { break }

      var inliers: [Int] = []
      inliers.reserveCapacity(bestCount)
      var sumX = 0.0
      var sumY = 0.0
      for idx in active {
        if abs(bestNx * ptsX[idx] + bestNy * ptsY[idx] - bestC) <= 0.028 {
          inliers.append(idx)
          sumX += ptsX[idx]
          sumY += ptsY[idx]
        }
      }
      if inliers.count < 10 { break }

      let invN = 1.0 / Double(inliers.count)
      let meanX = sumX * invN
      let meanY = sumY * invN
      var cxx = 0.0
      var cxy = 0.0
      var cyy = 0.0
      for idx in inliers {
        let vx = ptsX[idx] - meanX
        let vy = ptsY[idx] - meanY
        cxx += vx * vx
        cxy += vx * vy
        cyy += vy * vy
      }
      let angle = 0.5 * atan2(2.0 * cxy, cxx - cyy)
      let ux = cos(angle)
      let uy = sin(angle)

      var proj: [Double] = []
      proj.reserveCapacity(inliers.count)
      for idx in inliers {
        proj.append((ptsX[idx] - meanX) * ux + (ptsY[idx] - meanY) * uy)
      }
      proj.sort()

      var runStart = 0
      var bestRunStart = 0
      var bestRunEnd = 0
      for k in 1..<proj.count {
        if (proj[k] - proj[k - 1]) > 0.09 {
          if (k - 1 - runStart) > (bestRunEnd - bestRunStart) {
            bestRunStart = runStart
            bestRunEnd = k - 1
          }
          runStart = k
        }
      }
      if (proj.count - 1 - runStart) > (bestRunEnd - bestRunStart) {
        bestRunStart = runStart
        bestRunEnd = proj.count - 1
      }

      let runCount = bestRunEnd - bestRunStart + 1
      let tStart = proj[bestRunStart]
      let tEnd = proj[bestRunEnd]
      let span = tEnd - tStart

      let fNx = -uy
      let fNy = ux
      active.removeAll { idx in
        abs(fNx * (ptsX[idx] - meanX) + fNy * (ptsY[idx] - meanY)) <= 0.036
      }

      if runCount >= 9 && span >= 0.20 && abs(uy) <= 0.72 {
        let x0 = max(0.0, min(1.0, meanX + tStart * ux))
        let y0 = max(0.0, min(1.0, meanY + tStart * uy))
        let x1 = max(0.0, min(1.0, meanX + tEnd * ux))
        let y1 = max(0.0, min(1.0, meanY + tEnd * uy))
        outLines.append([
          "x0": x0,
          "y0": y0,
          "x1": x1,
          "y1": y1,
          "cls": 1,
        ])
      }
    }

    return outLines
  }

  /// Fast (<1 ms) Day-1 visual tennis-net detector used when Core ML runs COCO-80 (which has no
  /// `tennisNet` class) or optic-yellow fallback. Looks for the signature horizontal white net
  /// headband directly above dark high-texture woven net mesh, then estimates the ground-contact
  /// net base so BOTH `Net-Stealth` (`tennisNet` box) and `GlobalLocalizer` (`cls == 2` net ray)
  /// work out of the box on Day 1.
  private func detectTennisNetFallback(
    pixelBuffer: CVPixelBuffer,
    horizonY: Double
  ) -> (box: [String: Any], baseLine: [String: Any])? {
    CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

    guard CVPixelBufferGetPlaneCount(pixelBuffer) >= 2,
          let yBase = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0),
          let uvBase = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 1) else {
      return nil
    }

    let yWidth = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
    let yHeight = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
    guard yWidth >= 64, yHeight >= 48 else { return nil }

    let yStride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
    let uvStride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 1)
    let yPtr = yBase.assumingMemoryBound(to: UInt8.self)
    let uvPtr = uvBase.assumingMemoryBound(to: UInt8.self)

    let gridW = 96
    let gridH = 72
    let stepX = max(1, yWidth / gridW)
    let stepY = max(1, yHeight / gridH)
    let invW = 1.0 / Double(gridW)
    let invH = 1.0 / Double(gridH)

    // Tennis net headband sits near/slightly below horizon (top 15%..72% of frame).
    let startGy = max(4, min(gridH - 18, Int(floor(max(0.08, horizonY - 0.14) * Double(gridH)))))
    let endGy = max(startGy + 4, min(gridH - 14, Int(ceil(0.72 * Double(gridH)))))

    var bestScore = 0
    var bestGy = -1
    var bestMinGx = gridW
    var bestMaxGx = 0
    var bestBaseGy = -1

    for gy in startGy..<endGy {
      let py = min(yHeight - 1, gy * stepY)
      let yRow = py * yStride
      let uvRow = (py >> 1) * uvStride

      var hitCount = 0
      var minGx = gridW
      var maxGx = 0
      var baseSum = 0

      for gx in 4..<(gridW - 4) {
        let px = min(yWidth - 1, gx * stepX)
        let yVal = Int(yPtr[yRow + px])
        if yVal < 175 { continue }

        let uvIdx = uvRow + ((px >> 1) << 1)
        let cb = Int(uvPtr[uvIdx])
        let cr = Int(uvPtr[uvIdx + 1])
        if abs(cb - 128) > 20 || abs(cr - 128) > 20 { continue }

        // Directly below a white net headband sits dark, textured woven net mesh (3..9 grid rows down)
        let pxL = max(0, (gx - 1) * stepX)
        let pxR = min(yWidth - 1, (gx + 1) * stepX)
        var meshLuma = 0
        var meshTex = 0
        let sampleRows = min(6, gridH - 2 - gy)
        if sampleRows < 4 { continue }
        for k in 2..<(2 + sampleRows) {
          let rowM = min(yHeight - 1, (gy + k) * stepY) * yStride
          let ym = Int(yPtr[rowM + px])
          meshLuma += ym
          meshTex += abs(Int(yPtr[rowM + pxR]) - Int(yPtr[rowM + pxL]))
        }
        let avgMeshY = meshLuma / sampleRows
        let avgMeshTex = meshTex / sampleRows
        // Must drop significantly darker than the white headband AND show woven-mesh texture
        if yVal - avgMeshY < 55 || avgMeshY > 125 || avgMeshTex < 9 { continue }

        // Walk downward from mesh until luma rises back onto bright painted court floor (net base)
        var baseGy = min(gridH - 2, gy + 10)
        let maxWalk = min(gridH - 2, gy + 26)
        for ky in (gy + 4)..<maxWalk {
          let rowK = min(yHeight - 1, ky * stepY) * yStride
          let yk = Int(yPtr[rowK + px])
          let texK = abs(Int(yPtr[rowK + pxR]) - Int(yPtr[rowK + pxL]))
          if yk >= avgMeshY + 24 && texK <= 7 {
            baseGy = ky
            break
          }
        }
        if baseGy <= gy + 4 { continue }

        hitCount += 1
        if gx < minGx { minGx = gx }
        if gx > maxGx { maxGx = gx }
        baseSum += baseGy
      }

      let span = maxGx - minGx
      if hitCount >= 16 && span >= 20 && hitCount > bestScore {
        bestScore = hitCount
        bestGy = gy
        bestMinGx = minGx
        bestMaxGx = maxGx
        bestBaseGy = baseSum / hitCount
      }
    }

    guard bestGy >= 0, bestBaseGy > bestGy + 4 else { return nil }
    let l = max(0.0, Double(bestMinGx) * invW)
    let r = min(1.0, Double(bestMaxGx + 1) * invW)
    let t = max(0.0, Double(bestGy) * invH)
    let b = min(0.96, Double(bestBaseGy) * invH)
    guard (r - l) >= 0.22, b > horizonY + 0.02 else { return nil }

    let conf = min(0.88, 0.55 + Double(bestScore) * 0.008)
    let box: [String: Any] = [
      "cls": "tennisNet",
      "l": l,
      "t": t,
      "r": r,
      "b": b,
      "conf": conf,
      "far": false,
    ]
    let baseLine: [String: Any] = [
      "x0": l,
      "y0": b,
      "x1": r,
      "y1": b,
      "cls": 2,
    ]
    return (box: box, baseLine: baseLine)
  }

  /// Day-1 standing-basket / ball-hopper fallback detector when Core ML does not yet emit
  /// a `ballBasket` class. Looks for a tight elevated cluster of >=3 yellow balls sitting
  /// above a distinct wire/leg support column extending down to the court plane.
  private func detectStandingBasketFallback(
    pixelBuffer: CVPixelBuffer,
    detections: [[String: Any]],
    horizonY: Double
  ) -> [String: Any]? {
    struct BallBox {
      let l: Double
      let t: Double
      let r: Double
      let b: Double
      var cx: Double { 0.5 * (l + r) }
      var cy: Double { 0.5 * (t + b) }
    }

    var balls: [BallBox] = []
    for d in detections {
      guard (d["cls"] as? String) == "tennisBall",
            let l = d["l"] as? Double,
            let t = d["t"] as? Double,
            let r = d["r"] as? Double,
            let b = d["b"] as? Double else { continue }
      if b >= max(0.05, horizonY - 0.05) && b <= 0.85 {
        balls.append(BallBox(l: l, t: t, r: r, b: b))
      }
    }
    if balls.count < 3 { return nil }

    // Find tightest horizontal/vertical cluster of >=3 balls
    var bestCluster: [BallBox] = []
    for i in 0..<balls.count {
      let seed = balls[i]
      var cluster: [BallBox] = []
      for j in 0..<balls.count {
        let other = balls[j]
        if abs(other.cx - seed.cx) <= 0.14 && abs(other.cy - seed.cy) <= 0.12 {
          cluster.append(other)
        }
      }
      if cluster.count > bestCluster.count {
        bestCluster = cluster
      }
    }
    if bestCluster.count < 3 { return nil }

    var clL = 1.0
    var clT = 1.0
    var clR = 0.0
    var clB = 0.0
    for b in bestCluster {
      if b.l < clL { clL = b.l }
      if b.t < clT { clT = b.t }
      if b.r > clR { clR = b.r }
      if b.b > clB { clB = b.b }
    }
    let clW = clR - clL
    let clH = clB - clT
    if clW < 0.04 || clW > 0.26 || clH > 0.22 || clB > 0.82 { return nil }

    // Verify a standing hopper/leg support column directly beneath the yellow ball cluster
    CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
    guard let yBase = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0) else { return nil }
    let yWidth = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
    let yHeight = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
    guard yWidth >= 32, yHeight >= 32 else { return nil }
    let yStride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
    let yPtr = yBase.assumingMemoryBound(to: UInt8.self)

    let scanTopNorm = min(0.92, clB + 0.01)
    let scanBotNorm = min(0.96, clB + max(0.14, 2.2 * max(clH, clW * 0.6)))
    let xStart = max(4, Int(floor(clL * Double(yWidth))))
    let xEnd = min(yWidth - 5, Int(ceil(clR * Double(yWidth))))
    if xEnd <= xStart + 4 { return nil }

    let flankSpan = max(8, Int(0.05 * Double(yWidth)))
    let xFlankL = max(0, xStart - flankSpan)
    let xFlankR = min(yWidth - 1, xEnd + flankSpan)

    let yStart = max(0, Int(floor(scanTopNorm * Double(yHeight))))
    let yEnd = min(yHeight - 1, Int(ceil(scanBotNorm * Double(yHeight))))
    let yStep = max(1, (yEnd - yStart) / 24)
    let xStep = max(1, (xEnd - xStart) / 12)

    var supportRows = 0
    var lowestSupportY = yStart
    var py = yStart
    while py <= yEnd {
      let rowBase = py * yStride
      let refY = (Int(yPtr[rowBase + xFlankL]) + Int(yPtr[rowBase + xFlankR])) / 2
      var diffSum = 0
      var samples = 0
      var px = xStart
      while px <= xEnd {
        diffSum += abs(Int(yPtr[rowBase + px]) - refY)
        samples += 1
        px += xStep
      }
      if samples > 0 && (diffSum / samples) >= 16 {
        supportRows += 1
        lowestSupportY = py
      }
      py += yStep
    }

    let groundNormY = Double(lowestSupportY) / Double(yHeight)
    if supportRows < 4 || (groundNormY - clB) < 0.06 {
      return nil
    }

    return [
      "cls": "ballBasket",
      "l": max(0.0, clL - 0.01),
      "t": max(0.0, clT - 0.01),
      "r": min(1.0, clR + 0.01),
      "b": min(0.99, groundNormY),
      "conf": 0.65,
      "far": false,
    ]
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
        "lens": useUltraWide ? "0.5x" : "1x",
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

  /// Starts ReplayKit screen recording so the saved MP4 captures both the live 0.5x/1x camera
  /// preview and all real-time Flutter AR floor overlays + live top-down court map.
  private func startArClipRecording(result: @escaping FlutterResult) {
    let recorder = RPScreenRecorder.shared()
    if recorder.isRecording {
      result(true)
      return
    }
    guard recorder.isAvailable else {
      result(FlutterError(code: "REC_UNAVAILABLE", message: "Screen recorder is not available on this device", details: nil))
      return
    }
    recorder.isMicrophoneEnabled = false
    recorder.startRecording { error in
      DispatchQueue.main.async {
        if let err = error {
          result(FlutterError(code: "REC_START_FAIL", message: err.localizedDescription, details: nil))
        } else {
          result(true)
        }
      }
    }
  }

  /// Stops ReplayKit recording, writes an H.264 MP4 into `Documents/recordings/` (accessible in
  /// the iPhone Files app), and copies the clip to the iPhone Photos library if authorized.
  private func stopArClipRecording(result: @escaping FlutterResult) {
    let recorder = RPScreenRecorder.shared()
    guard recorder.isRecording else {
      result(["file": "", "savedToPhotos": false])
      return
    }
    guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
      result(FlutterError(code: "REC_NO_DOCS", message: "Documents directory unavailable", details: nil))
      return
    }
    let dir = docs.appendingPathComponent("recordings", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let tsMs = Int(Date().timeIntervalSince1970 * 1000.0)
    let filename = "\(tsMs)_tennisbot_ar.mp4"
    let fileUrl = dir.appendingPathComponent(filename)
    try? FileManager.default.removeItem(at: fileUrl)

    recorder.stopRecording(withOutput: fileUrl) { error in
      if let err = error {
        DispatchQueue.main.async {
          result(FlutterError(code: "REC_STOP_FAIL", message: err.localizedDescription, details: nil))
        }
        return
      }

      PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
        if status == .authorized || status == .limited {
          PHPhotoLibrary.shared().performChanges({
            PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: fileUrl)
          }) { saved, _ in
            DispatchQueue.main.async {
              result(["file": filename, "savedToPhotos": saved])
            }
          }
        } else {
          DispatchQueue.main.async {
            result(["file": filename, "savedToPhotos": false])
          }
        }
      }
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
    let req = VNCoreMLRequest(model: model) { [weak self] request, _ in
      if let obs = request.results as? [VNRecognizedObjectObservation], !obs.isEmpty {
        for o in obs {
          guard let topLabel = o.labels.first else { continue }
          guard let mapped = Self.mapLabel(topLabel.identifier) else { continue }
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
      } else if let feats = request.results as? [VNCoreMLFeatureValueObservation],
                let arr = feats.first?.featureValue.multiArrayValue,
                let self = self {
        out = self.decodeRawYoloMultiArray(arr, roi: roi, fromFarStrip: fromFarStrip)
      }
    }
    req.imageCropAndScaleOption = .scaleFill
    req.regionOfInterest = roi

    let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
    try? handler.perform([req])
    return out
  }

  /// Decodes raw YOLOX-Tiny / RTMDet / YOLOv9 Core ML `MLMultiArray` outputs (`[1, N, 7/8/84/85]`
  /// or transposed `[1, C, N]`, `cxcywh` or `xyxy` box formats) with per-class IoU NMS so models
  /// exported without a Core ML NMS Pipeline wrapper still work out of the box.
  private func decodeRawYoloMultiArray(
    _ arr: MLMultiArray,
    roi: CGRect,
    fromFarStrip: Bool
  ) -> [[String: Any]] {
    let shape = arr.shape.map { $0.intValue }
    let strides = arr.strides.map { $0.intValue }
    let rows: Int
    let cols: Int
    let rowStride: Int
    let colStride: Int
    let is3D: Bool
    let isTransposed: Bool
    let validCols: Set<Int> = [7, 8, 9, 84, 85]
    if shape.count == 3 && strides.count == 3 && shape[0] > 0 {
      is3D = true
      // Auto-detect transposed [1, C, N] layout (e.g. YOLOv9 / anchor-free exports)
      if validCols.contains(shape[1]) && !validCols.contains(shape[2]) {
        isTransposed = true
        rows = shape[2]; cols = shape[1]
        rowStride = strides[2]; colStride = strides[1]
      } else {
        isTransposed = false
        rows = shape[1]; cols = shape[2]
        rowStride = strides[1]; colStride = strides[2]
      }
    } else if shape.count == 2 && strides.count == 2 {
      is3D = false
      if validCols.contains(shape[0]) && !validCols.contains(shape[1]) {
        isTransposed = true
        rows = shape[1]; cols = shape[0]
        rowStride = strides[1]; colStride = strides[0]
      } else {
        isTransposed = false
        rows = shape[0]; cols = shape[1]
        rowStride = strides[0]; colStride = strides[1]
      }
    } else {
      return []
    }

    // Validate shape & non-negative strides (NEVER compare strided span against logical arr.count:
    // on iOS 16+ A15 ANE, padded rows/channels such as cols==7 or cols==85 have strided span > arr.count!)
    guard rows > 0, cols > 0, rowStride >= 0, colStride >= 0 else { return [] }

    // Supported layouts:
    //  - YOLOX with objectness:    cols == 9  [cx,cy,w,h,obj,ball,person,net,basket]
    //                              cols == 8  [cx,cy,w,h,obj,ball,person,net] or cols == 85 (COCO-80)
    //  - Anchor-free (RTMDet/v9):  cols == 7  [box4,ball,person,net]          or cols == 84 (COCO-80)
    let hasObjectness: Bool
    let classMap: [(col: Int, name: String)]
    if cols == 9 {
      hasObjectness = true
      classMap = [(5, "tennisBall"), (6, "person"), (7, "tennisNet"), (8, "ballBasket")]
    } else if cols == 8 {
      hasObjectness = true
      classMap = [(5, "tennisBall"), (6, "person"), (7, "tennisNet")]
    } else if cols == 85 {
      hasObjectness = true
      // COCO-80 Day-1 YOLOX-Tiny: sports ball (32), person (0), plus court bags/benches/chairs as keep-out obstacles
      classMap = [
        (5 + 32, "tennisBall"),
        (5 + 0, "person"),
        (5 + 13, "ballBasket"), // bench
        (5 + 24, "ballBasket"), // backpack / tennis bag
        (5 + 26, "ballBasket"), // handbag / tote
        (5 + 28, "ballBasket"), // suitcase / rolling ball cart
        (5 + 56, "ballBasket"), // courtside chair
      ]
    } else if cols == 7 {
      hasObjectness = false
      classMap = [(4, "tennisBall"), (5, "person"), (6, "tennisNet")]
    } else if cols == 84 {
      hasObjectness = false
      classMap = [
        (4 + 32, "tennisBall"),
        (4 + 0, "person"),
        (4 + 13, "ballBasket"),
        (4 + 24, "ballBasket"),
        (4 + 26, "ballBasket"),
        (4 + 28, "ballBasket"),
        (4 + 56, "ballBasket"),
      ]
    } else {
      return []
    }

    let fallbackRead: (Int, Int) -> Double = { r, c in
      let idx: [NSNumber] = is3D
        ? (isTransposed
            ? [0, NSNumber(value: c), NSNumber(value: r)]
            : [0, NSNumber(value: r), NSNumber(value: c)])
        : (isTransposed
            ? [NSNumber(value: c), NSNumber(value: r)]
            : [NSNumber(value: r), NSNumber(value: c)])
      return arr[idx].doubleValue
    }

    // Direct strided pointer reader handles ANE-padded MLMultiArray buffers safely at zero NSNumber overhead.
    let dataPtr = UnsafeRawPointer(arr.dataPointer)
    let readVal: (Int, Int) -> Double
    switch arr.dataType {
    case .float32:
      let ptr = dataPtr.assumingMemoryBound(to: Float.self)
      readVal = { r, c in Double(ptr[r * rowStride + c * colStride]) }
    case .double:
      let ptr = dataPtr.assumingMemoryBound(to: Double.self)
      readVal = { r, c in ptr[r * rowStride + c * colStride] }
    case .float16:
      #if arch(arm64)
      if #available(iOS 14.0, *) {
        let ptr = dataPtr.assumingMemoryBound(to: Float16.self)
        readVal = { r, c in Double(ptr[r * rowStride + c * colStride]) }
      } else {
        readVal = fallbackRead
      }
      #else
      readVal = fallbackRead
      #endif
    default:
      readVal = fallbackRead
    }

    struct RawBox {
      let cls: String
      let l: Double
      let t: Double
      let r: Double
      let b: Double
      let conf: Double
    }

    let roiTopDown = 1.0 - (roi.origin.y + roi.size.height)
    let minConf = modelConfThreshold
    let maxIou = modelIouThreshold
    var candidates: [RawBox] = []
    candidates.reserveCapacity(32)

    for r in 0..<rows {
      let obj = hasObjectness ? readVal(r, 4) : 1.0
      if hasObjectness && (!obj.isFinite || obj < 0.25) { continue }

      var bestCls: String? = nil
      var bestScore = minConf
      for entry in classMap {
        let rawCls = readVal(r, entry.col)
        guard rawCls.isFinite else { continue }
        let s = obj * rawCls
        guard s.isFinite else { continue }
        if s >= bestScore {
          bestScore = s
          bestCls = entry.name
        }
      }
      guard let cls = bestCls else { continue }
      let clampedConf = min(1.0, max(0.0, bestScore))

      var b0 = readVal(r, 0)
      var b1 = readVal(r, 1)
      var b2 = readVal(r, 2)
      var b3 = readVal(r, 3)
      guard b0.isFinite, b1.isFinite, b2.isFinite, b3.isFinite else { continue }

      let lNorm: Double
      let tNorm: Double
      let rNorm: Double
      let bNorm: Double
      if modelBoxFormatIsXyxy {
        if b0 > 1.5 || b1 > 1.5 || b2 > 1.5 || b3 > 1.5 {
          b0 /= max(1.0, modelInputW); b2 /= max(1.0, modelInputW)
          b1 /= max(1.0, modelInputH); b3 /= max(1.0, modelInputH)
        }
        lNorm = b0; tNorm = b1; rNorm = b2; bNorm = b3
      } else {
        var cx = b0, cy = b1, bw = b2, bh = b3
        if modelUsesYoloxRawGrids && yoloxGrids.count == rows {
          let g = yoloxGrids[r]
          cx = (cx + g.gx) * g.stride / max(1.0, modelInputW)
          cy = (cy + g.gy) * g.stride / max(1.0, modelInputH)
          bw = exp(min(6.0, bw)) * g.stride / max(1.0, modelInputW)
          bh = exp(min(6.0, bh)) * g.stride / max(1.0, modelInputH)
        } else if cx > 1.5 || cy > 1.5 || bw > 1.5 || bh > 1.5 {
          cx /= max(1.0, modelInputW)
          cy /= max(1.0, modelInputH)
          bw /= max(1.0, modelInputW)
          bh /= max(1.0, modelInputH)
        }
        lNorm = cx - 0.5 * bw; tNorm = cy - 0.5 * bh
        rNorm = cx + 0.5 * bw; bNorm = cy + 0.5 * bh
      }
      if (rNorm - lNorm) <= 0.002 || (bNorm - tNorm) <= 0.002 { continue }

      let l = max(0.0, min(1.0, roi.origin.x + lNorm * roi.size.width))
      let top = max(0.0, min(1.0, roiTopDown + tNorm * roi.size.height))
      let right = max(0.0, min(1.0, roi.origin.x + rNorm * roi.size.width))
      let bottom = max(0.0, min(1.0, roiTopDown + bNorm * roi.size.height))
      if right <= l || bottom <= top { continue }
      candidates.append(RawBox(cls: cls, l: l, t: top, r: right, b: bottom, conf: clampedConf))
    }

    candidates.sort { $0.conf > $1.conf }
    var kept: [RawBox] = []
    for c in candidates {
      var suppressed = false
      for k in kept where k.cls == c.cls {
        let ix1 = max(c.l, k.l)
        let iy1 = max(c.t, k.t)
        let ix2 = min(c.r, k.r)
        let iy2 = min(c.b, k.b)
        let iw = max(0.0, ix2 - ix1)
        let ih = max(0.0, iy2 - iy1)
        let inter = iw * ih
        if inter > 0 {
          let areaC = (c.r - c.l) * (c.b - c.t)
          let areaK = (k.r - k.l) * (k.b - k.t)
          let iou = inter / max(1e-6, areaC + areaK - inter)
          if iou > maxIou {
            suppressed = true
            break
          }
        }
      }
      if !suppressed {
        kept.append(c)
        if kept.count >= 20 { break }
      }
    }

    return kept.map {
      [
        "cls": $0.cls,
        "l": $0.l,
        "t": $0.t,
        "r": $0.r,
        "b": $0.b,
        "conf": $0.conf,
        "far": fromFarStrip,
      ]
    }
  }

  private static func mapLabel(_ raw: String) -> String? {
    switch raw.lowercased() {
    case "sports ball", "tennis_ball", "ball":
      return "tennisBall"
    case "person":
      return "person"
    case "tennis_net", "net":
      return "tennisNet"
    case "ball_basket", "basket", "hopper", "ball_hopper", "bucket":
      return "ballBasket"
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

// MARK: - Native Live Camera Preview PlatformView (Court Vision Test Mode)

final class CameraPreviewContainerView: UIView {
  private var previewLayer: AVCaptureVideoPreviewLayer?
  var onLayoutSync: (() -> Void)?

  func attach(session: AVCaptureSession) {
    if previewLayer?.session === session { return }
    previewLayer?.removeFromSuperlayer()
    let layer = AVCaptureVideoPreviewLayer(session: session)
    layer.videoGravity = .resize
    layer.frame = bounds
    self.layer.insertSublayer(layer, at: 0)
    previewLayer = layer
    onLayoutSync?()
  }

  func updateOrientation(_ orientation: AVCaptureVideoOrientation) {
    if let conn = previewLayer?.connection, conn.isVideoOrientationSupported {
      conn.videoOrientation = orientation
    }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    previewLayer?.frame = bounds
    onLayoutSync?()
  }
}

final class TennisBotCameraPreviewView: NSObject, FlutterPlatformView {
  private let container: CameraPreviewContainerView

  init(frame: CGRect, manager: TennisBotVisionManager) {
    container = CameraPreviewContainerView(frame: frame)
    container.backgroundColor = .black
    super.init()
    container.onLayoutSync = { [weak manager] in
      manager?.syncOrientation()
    }
    manager.attachPreview(container)
  }

  func view() -> UIView {
    return container
  }
}

final class TennisBotCameraPreviewFactory: NSObject, FlutterPlatformViewFactory {
  private weak var manager: TennisBotVisionManager?

  init(manager: TennisBotVisionManager) {
    self.manager = manager
    super.init()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    return TennisBotCameraPreviewView(frame: frame, manager: manager ?? TennisBotVisionManager())
  }
}
