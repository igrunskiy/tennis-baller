import 'dart:ffi';
import 'dart:io' show Platform;

import 'protocol.dart';

// ---- Exact C-ABI Struct Mirrors of core/include/tennisbot/protocol.hpp ----

final class NativeVisionBall extends Struct {
  @Float()
  external double lx;
  @Float()
  external double ly;
  @Uint8()
  external int isFar;
}

final class NativeVisionLine extends Struct {
  @Float()
  external double rho;
  @Float()
  external double alpha;
  @Uint8()
  external int cls;
}

final class NativeSensorInput extends Struct {
  @Float()
  external double t;
  @Float()
  external double dt;
  @Float()
  external double estDv;
  @Float()
  external double estDth;
  @Float()
  external double estDlat;
  @Float()
  external double tofL;
  @Float()
  external double tofR;
  @Float()
  external double radarM;
  @Float()
  external double netLx;
  @Float()
  external double basketLx;
  @Float()
  external double basketLy;
  @Uint8()
  external int kwL;
  @Uint8()
  external int kwR;
  @Float()
  external double wingLDeg;
  @Float()
  external double wingRDeg;
  @Int32()
  external int irPickedTotal;
  external Pointer<NativeVisionBall> balls;
  @Int32()
  external int nBalls;
  external Pointer<NativeVisionLine> lines;
  @Int32()
  external int nLines;
}

final class NativeStepOutput extends Struct {
  @Float()
  external double vCmd;
  @Float()
  external double wCmd;
  @Int32()
  external int rollerPwm;
  @Int32()
  external int planEpoch;
  @Uint8()
  external int phase;
  @Uint8()
  external int chkEvent;
  @Int32()
  external int chkMatched;
}

final class NativeStateSnapshot extends Struct {
  @Float()
  external double ekfX;
  @Float()
  external double ekfY;
  @Float()
  external double ekfTh;
  @Float()
  external double ekfSigXy;
  @Float()
  external double learnedXmax;
  @Float()
  external double learnedYleft;
  @Float()
  external double learnedYright;
  @Float()
  external double coveragePct;
  @Int32()
  external int nTrackedBalls;
  @Int32()
  external int nPlanWps;
  @Int32()
  external int tourIdx;
  @Int32()
  external int planEpoch;
  @Int32()
  external int nChkInview;
  @Int32()
  external int nChkLook;
  @Int32()
  external int nChkFail;
  @Int32()
  external int nClamp;
  @Int32()
  external int nNetUpd;
  @Int32()
  external int nCornerOps;
  @Int32()
  external int nMissRecov;
  @Int32()
  external int nCteReplan;
  @Uint8()
  external int phase;
  @Uint8()
  external int basketKnown;
  @Float()
  external double basketWx;
  @Float()
  external double basketWy;
}

final class NativeConfig extends Struct {
  @Float()
  external double priorX;
  @Float()
  external double priorY;
  @Float()
  external double priorTh;
  @Float()
  external double mapXmax;
  @Float()
  external double mapYmax;
  @Float()
  external double vHwMax;
  @Float()
  external double transitV;
  @Float()
  external double sprintV;
  @Float()
  external double wallV;
  @Float()
  external double ballV;
  @Float()
  external double cornerV;
  @Float()
  external double hugFenceM;
  @Float()
  external double stepoffM;
  @Float()
  external double stepoffMinLeg;
  @Float()
  external double qScale;
  @Int32()
  external int basketCapacity;
  @Uint8()
  external int enableRecon;
  @Uint8()
  external int enableReloc;
  @Uint8()
  external int enableClamp;
  @Uint8()
  external int learnFences;
  @Uint8()
  external int netMode;
  @Uint8()
  external int disableStepoff;
  @Uint8()
  external int requireSelfLocalize;
}

// ---- High-level Dart Value Types ----

class BrainBallObs {
  final double lx;
  final double ly;
  final int isFar;
  const BrainBallObs(this.lx, this.ly, {this.isFar = 0});
}

class BrainLineObs {
  final double rho;
  final double alpha;
  final int cls; // 0=painted court line, 1=fence base, 2=net base
  const BrainLineObs(this.rho, this.alpha, this.cls);
}

class BrainStepResult {
  static const int phaseRecon = 0;
  static const int phaseCollect = 1;
  static const int phaseFrontier = 2;
  static const int phaseDone = 3;
  static const int phaseLocalize = 4;
  static const int phaseNeedOperatorPose = 5;

  final double vCmdMps;
  final double wCmdRadps;
  final int rollerPwm;
  final int planEpoch;
  final int phase;
  final int chkEvent;
  final int chkMatched;

  bool get isLocalizing => phase == phaseLocalize;
  bool get needsOperatorPose => phase == phaseNeedOperatorPose;

  const BrainStepResult({
    required this.vCmdMps,
    required this.wCmdRadps,
    required this.rollerPwm,
    required this.planEpoch,
    required this.phase,
    required this.chkEvent,
    required this.chkMatched,
  });

  /// Convert (v_cmd m/s, w_cmd rad/s, roller_pwm) into a 4-byte ESP32 BLE CmdPacket
  /// for Rev Q/R 200-220 RPM drive motors (1.10 m/s max, 0.380 m track width).
  /// Guarantees `|leftPct|, |rightPct| <= driveMaxSpeedPct` even when linear + yaw combine.
  CmdPacket toCmdPacket({
    double maxLinearMps = 1.10,
    double trackWidthM = 0.380,
    int driveMaxSpeedPct = 100,
    int maxIntakePct = 100,
    int flags = BleSpec.cmdFlagAutoUnjamEn,
  }) {
    final cap = driveMaxSpeedPct.clamp(30, 100);
    final intakeCap = maxIntakePct.clamp(0, 100);
    final halfW = 0.5 * trackWidthM;
    final vl = vCmdMps - wCmdRadps * halfW;
    final vr = vCmdMps + wCmdRadps * halfW;
    final scale = cap / maxLinearMps;
    final lPct = (vl * scale).round().clamp(-cap, cap);
    final rPct = (vr * scale).round().clamp(-cap, cap);
    final roller = rollerPwm.clamp(-intakeCap, intakeCap);
    return CmdPacket(
      leftPct: lPct,
      rightPct: rPct,
      intakePct: roller,
      flags: flags,
    );
  }
}

class BrainStateSnapshot {
  final double ekfX;
  final double ekfY;
  final double ekfTh;
  final double ekfSigXy;
  final double learnedXmax;
  final double learnedYleft;
  final double learnedYright;
  final double coveragePct;
  final int nTrackedBalls;
  final int planEpoch;
  final int phase;
  final bool basketKnown;
  final double basketWx;
  final double basketWy;

  bool get isLocalizing => phase == BrainStepResult.phaseLocalize;
  bool get needsOperatorPose => phase == BrainStepResult.phaseNeedOperatorPose;

  const BrainStateSnapshot({
    required this.ekfX,
    required this.ekfY,
    required this.ekfTh,
    required this.ekfSigXy,
    required this.learnedXmax,
    required this.learnedYleft,
    required this.learnedYright,
    required this.coveragePct,
    required this.nTrackedBalls,
    required this.planEpoch,
    required this.phase,
    required this.basketKnown,
    required this.basketWx,
    required this.basketWy,
  });
}

// ---- Native Function Typedefs ----

typedef _AllocNative = Pointer<Void> Function(Int32);
typedef _AllocDart = Pointer<Void> Function(int);
typedef _FreeNative = Void Function(Pointer<Void>);
typedef _FreeDart = void Function(Pointer<Void>);
typedef _CreateNative = Pointer<Void> Function();
typedef _CreateDart = Pointer<Void> Function();
typedef _DestroyNative = Void Function(Pointer<Void>);
typedef _DestroyDart = void Function(Pointer<Void>);
typedef _DefCfgNative = Void Function(Pointer<NativeConfig>);
typedef _DefCfgDart = void Function(Pointer<NativeConfig>);
typedef _ResetNative = Void Function(Pointer<Void>, Pointer<NativeConfig>);
typedef _ResetDart = void Function(Pointer<Void>, Pointer<NativeConfig>);
typedef _SetOpPoseNative = Void Function(Pointer<Void>, Float, Float, Float);
typedef _SetOpPoseDart = void Function(Pointer<Void>, double, double, double);
typedef _StepNative = NativeStepOutput Function(
    Pointer<Void>, Pointer<NativeSensorInput>);
typedef _StepDart = NativeStepOutput Function(
    Pointer<Void>, Pointer<NativeSensorInput>);
typedef _StateNative = NativeStateSnapshot Function(Pointer<Void>, Float);
typedef _StateDart = NativeStateSnapshot Function(Pointer<Void>, double);

/// Zero-dependency Dart FFI bridge to the frozen V7.3b C++17 `libtennisbot` brain.
/// Works on iOS (`DynamicLibrary.process()` via static XCFramework), Android (`libtennisbot.so`),
/// and Linux/macOS host unit & integration tests.
class NativeTennisBotBrain {
  static const int _maxBalls = 64;
  static const int _maxLines = 24;

  final DynamicLibrary _lib;
  late final _AllocDart _alloc;
  late final _FreeDart _free;
  late final _CreateDart _create;
  late final _DestroyDart _destroy;
  late final _DefCfgDart _defaultConfig;
  late final _ResetDart _reset;
  late final _SetOpPoseDart _setOperatorPose;
  late final _StepDart _step;
  late final _StateDart _getState;

  late Pointer<Void> _handle;
  late Pointer<NativeConfig> _cfgPtr;
  late Pointer<NativeSensorInput> _inPtr;
  late Pointer<NativeVisionBall> _ballsPtr;
  late Pointer<NativeVisionLine> _linesPtr;
  bool _disposed = false;

  NativeTennisBotBrain._(this._lib) {
    _alloc = _lib.lookupFunction<_AllocNative, _AllocDart>('tb_alloc');
    _free = _lib.lookupFunction<_FreeNative, _FreeDart>('tb_free');
    _create = _lib.lookupFunction<_CreateNative, _CreateDart>('tb_create');
    _destroy = _lib.lookupFunction<_DestroyNative, _DestroyDart>('tb_destroy');
    _defaultConfig =
        _lib.lookupFunction<_DefCfgNative, _DefCfgDart>('tb_default_config');
    _reset = _lib.lookupFunction<_ResetNative, _ResetDart>('tb_reset');
    _setOperatorPose = _lib.lookupFunction<_SetOpPoseNative, _SetOpPoseDart>(
        'tb_set_operator_pose');
    _step = _lib.lookupFunction<_StepNative, _StepDart>('tb_step');
    _getState = _lib.lookupFunction<_StateNative, _StateDart>('tb_get_state');

    _handle = _create();
    _cfgPtr = _alloc(sizeOf<NativeConfig>()).cast<NativeConfig>();
    _inPtr = _alloc(sizeOf<NativeSensorInput>()).cast<NativeSensorInput>();
    _ballsPtr =
        _alloc(sizeOf<NativeVisionBall>() * _maxBalls).cast<NativeVisionBall>();
    _linesPtr =
        _alloc(sizeOf<NativeVisionLine>() * _maxLines).cast<NativeVisionLine>();

    _defaultConfig(_cfgPtr);
    _reset(_handle, _cfgPtr);
  }

  /// Opens `libtennisbot` from an explicit path or platform default.
  /// Returns `null` cleanly if the native binary is not linked in this build.
  static NativeTennisBotBrain? tryOpen({String? libraryPath}) {
    try {
      final DynamicLibrary lib;
      if (libraryPath != null && libraryPath.isNotEmpty) {
        lib = DynamicLibrary.open(libraryPath);
      } else if (Platform.isIOS || Platform.isMacOS) {
        lib = DynamicLibrary.process();
      } else if (Platform.isAndroid || Platform.isLinux) {
        lib = DynamicLibrary.open('libtennisbot.so');
      } else {
        return null;
      }
      // Verify symbol availability before constructing
      lib.lookup<NativeFunction<_CreateNative>>('tb_create');
      return NativeTennisBotBrain._(lib);
    } catch (_) {
      return null;
    }
  }

  /// Reset brain with V7.3b defaults (360-deg self-localization first, parallel net-hug, flex wings).
  void reset({
    double priorX = 1.85,
    double priorY = 7.85,
    double priorTh = 0.0,
    int basketCapacity = 30,
    bool parallelNetHug = true,
    bool enableRecon = false,
    bool requireSelfLocalize = true,
  }) {
    if (_disposed) return;
    _defaultConfig(_cfgPtr);
    final c = _cfgPtr.ref;
    c.priorX = priorX;
    c.priorY = priorY;
    c.priorTh = priorTh;
    c.basketCapacity = basketCapacity;
    c.netMode = parallelNetHug ? 1 : 0;
    c.enableRecon = enableRecon ? 1 : 0;
    c.disableStepoff = 1;
    c.requireSelfLocalize = requireSelfLocalize ? 1 : 0;
    _reset(_handle, _cfgPtr);
  }

  /// Applies a human-confirmed starting court pose when self-localization fails or is ambiguous.
  void setOperatorPose({
    required double xM,
    required double yM,
    required double thetaRad,
  }) {
    if (_disposed || !xM.isFinite || !yM.isFinite || !thetaRad.isFinite) return;
    _setOperatorPose(_handle, xM, yM, thetaRad);
  }

  /// Step the C++17 brain at ~15 Hz from fused BLE telemetry + vision detections.
  BrainStepResult step({
    required double tSec,
    required double dtSec,
    double estDvM = 0.0,
    double estDthRad = 0.0,
    double estDlatM = 0.0,
    TelemPacket? telem,
    double? radarM,
    double? netLxM,
    double? basketLxM,
    double? basketLyM,
    List<BrainBallObs> balls = const [],
    List<BrainLineObs> lines = const [],
  }) {
    if (_disposed) {
      return const BrainStepResult(
        vCmdMps: 0.0,
        wCmdRadps: 0.0,
        rollerPwm: 0,
        planEpoch: 0,
        phase: 3,
        chkEvent: 0,
        chkMatched: 0,
      );
    }
    final inp = _inPtr.ref;
    inp.t = tSec;
    inp.dt = dtSec;
    inp.estDv = estDvM;
    inp.estDth = estDthRad;
    inp.estDlat = estDlatM;
    inp.tofL = telem?.tofLeftM ?? -1.0;
    inp.tofR = telem?.tofRightM ?? -1.0;
    inp.radarM = radarM ?? ((telem?.radarClose ?? false) ? 0.35 : -1.0);
    inp.netLx = netLxM ?? -1.0;
    inp.basketLx = basketLxM ?? -99.0;
    inp.basketLy = basketLyM ?? 0.0;
    inp.kwL = (telem?.leftArmHit ?? false) ? 1 : 0;
    inp.kwR = (telem?.rightArmHit ?? false) ? 1 : 0;
    inp.wingLDeg = telem?.wingLeftDeg ?? 0.0;
    inp.wingRDeg = telem?.wingRightDeg ?? 0.0;
    inp.irPickedTotal = telem?.ballCount ?? 0;

    final nb = balls.length < _maxBalls ? balls.length : _maxBalls;
    for (int i = 0; i < nb; i++) {
      final dst = (_ballsPtr + i).ref;
      dst.lx = balls[i].lx;
      dst.ly = balls[i].ly;
      dst.isFar = balls[i].isFar;
    }
    inp.balls = _ballsPtr;
    inp.nBalls = nb;

    final nl = lines.length < _maxLines ? lines.length : _maxLines;
    for (int i = 0; i < nl; i++) {
      final dst = (_linesPtr + i).ref;
      dst.rho = lines[i].rho;
      dst.alpha = lines[i].alpha;
      dst.cls = lines[i].cls;
    }
    inp.lines = _linesPtr;
    inp.nLines = nl;

    final out = _step(_handle, _inPtr);
    return BrainStepResult(
      vCmdMps: out.vCmd,
      wCmdRadps: out.wCmd,
      rollerPwm: out.rollerPwm,
      planEpoch: out.planEpoch,
      phase: out.phase,
      chkEvent: out.chkEvent,
      chkMatched: out.chkMatched,
    );
  }

  BrainStateSnapshot snapshot(double tSec) {
    final s = _getState(_handle, tSec);
    return BrainStateSnapshot(
      ekfX: s.ekfX,
      ekfY: s.ekfY,
      ekfTh: s.ekfTh,
      ekfSigXy: s.ekfSigXy,
      learnedXmax: s.learnedXmax,
      learnedYleft: s.learnedYleft,
      learnedYright: s.learnedYright,
      coveragePct: s.coveragePct,
      nTrackedBalls: s.nTrackedBalls,
      planEpoch: s.planEpoch,
      phase: s.phase,
      basketKnown: s.basketKnown != 0,
      basketWx: s.basketWx,
      basketWy: s.basketWy,
    );
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _destroy(_handle);
    _free(_cfgPtr.cast());
    _free(_inPtr.cast());
    _free(_ballsPtr.cast());
    _free(_linesPtr.cast());
  }
}
