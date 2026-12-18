import 'protocol.dart';

class BrainBallObs {
  final double lx;
  final double ly;
  final int isFar;
  const BrainBallObs(this.lx, this.ly, {this.isFar = 0});
}

class BrainLineObs {
  final double rho;
  final double alpha;
  final int cls;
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

  CmdPacket toCmdPacket({
    double maxLinearMps = 1.10,
    double trackWidthM = 0.380,
    int driveMaxSpeedPct = 100,
    int maxIntakePct = 100,
    int flags = BleSpec.cmdFlagAutoUnjamEn,
  }) =>
      CmdPacket.stop(autoUnjamEn: (flags & BleSpec.cmdFlagAutoUnjamEn) != 0);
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

/// Web / non-FFI fallback stub (returns null from tryOpen so pure-Dart FSM runs seamlessly).
class NativeTennisBotBrain {
  static NativeTennisBotBrain? tryOpen({String? libraryPath}) => null;

  void reset({
    double priorX = 1.85,
    double priorY = 7.85,
    double priorTh = 0.0,
    int basketCapacity = 30,
    bool parallelNetHug = true,
    bool enableRecon = false,
    bool requireSelfLocalize = true,
  }) {}

  void setOperatorPose({
    required double xM,
    required double yM,
    required double thetaRad,
  }) {}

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
  }) =>
      const BrainStepResult(
        vCmdMps: 0.0,
        wCmdRadps: 0.0,
        rollerPwm: 0,
        planEpoch: 0,
        phase: 3,
        chkEvent: 0,
        chkMatched: 0,
      );

  BrainStateSnapshot snapshot(double tSec) => const BrainStateSnapshot(
        ekfX: 0,
        ekfY: 0,
        ekfTh: 0,
        ekfSigXy: 0,
        learnedXmax: 18.3,
        learnedYleft: 9.0,
        learnedYright: -9.0,
        coveragePct: 0,
        nTrackedBalls: 0,
        planEpoch: 0,
        phase: 3,
        basketKnown: false,
        basketWx: 0,
        basketWy: 0,
      );

  void dispose() {}
}
