import SwiftUI

/// Sweat-proof, no-look 2-Half Apple Watch control UI for OP-COURT POCKET.
///
/// - Top Half (Optic Yellow): giant `BALL` button + 3 ball dots.
///   Supports Apple Watch Double-Tap finger pinch (`.handGestureShortcut(.primaryAction)` on watchOS 11+)
///   so you can summon a ball completely hands-free while holding your racket!
/// - Bottom Half (Safety Orange / Charcoal): `CLEAR` tap (scoop net or cancel mid-run)
///   and `0.8 s` long-press = instant `FREEZE / E-STOP`.
/// - Top Slim Header: tap to switch between `Phone` (WCSession) and `Direct BLE` (spare phone mode).
struct ContentView: View {
  @ObservedObject var controller: WatchSessionManager
  @State private var holdingClear: Bool = false

  private let opticYellow = Color(red: 0.80, green: 1.00, blue: 0.00)
  private let safetyOrange = Color(red: 1.00, green: 0.42, blue: 0.10)
  private let dangerRed = Color(red: 1.00, green: 0.23, blue: 0.19)

  var body: some View {
    VStack(spacing: 6) {
      // Slim status header (tap to switch Phone <-> Direct BLE)
      Button {
        controller.toggleTransportMode()
      } label: {
        HStack(spacing: 5) {
          Circle()
            .fill(controller.isLinkReady ? opticYellow : dangerRed)
            .frame(width: 7, height: 7)
          Text(controller.linkLabel)
            .font(.system(size: 11, weight: .bold))
            .lineLimit(1)
          Spacer()
          Text(controller.statusLabel)
            .font(.system(size: 11, weight: .heavy))
            .foregroundColor(statusColor)
            .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(Color.white.opacity(0.08))
        .clipShape(Capsule())
      }
      .buttonStyle(.plain)

      // TOP HALF: Giant BALL button (knuckle-tap + watchOS 11 Double-Tap finger pinch!)
      ballButton

      // BOTTOM HALF: CLEAR (Tap) / FREEZE (Hold 0.8s)
      clearFreezeButton
    }
    .padding(.horizontal, 4)
    .padding(.bottom, 2)
    .background(Color.black)
  }

  @ViewBuilder
  private var ballButton: some View {
    let base = Button {
      controller.tapBall()
    } label: {
      VStack(spacing: 6) {
        HStack(spacing: 7) {
          ForEach(0..<controller.magazineCapacity, id: \.self) { idx in
            Circle()
              .fill(idx < controller.ballCount ? Color.black : Color.black.opacity(0.16))
              .overlay(
                Circle().stroke(Color.black.opacity(0.55), lineWidth: 1.5)
              )
              .frame(width: 14, height: 14)
          }
        }
        Text(controller.paused ? "PAUSED" : (controller.ballCount > 0 ? "BALL" : "SCOOP"))
          .font(.system(size: 24, weight: .black, design: .rounded))
          .foregroundColor(controller.paused ? .white : .black)
        Text(controller.paused ? "Hold below to resume" : (controller.ballCount > 0 ? "Tap or pinch • 1 ball" : "Empty • tap to scoop"))
          .font(.system(size: 10, weight: .semibold))
          .foregroundColor(controller.paused ? .white.opacity(0.75) : .black.opacity(0.75))
          .lineLimit(1)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(controller.paused ? Color.gray.opacity(0.35) : opticYellow)
      .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
    .buttonStyle(.plain)

    if #available(watchOS 11.0, *) {
      base.handGestureShortcut(.primaryAction)
    } else {
      base
    }
  }

  private var clearFreezeButton: some View {
    VStack(spacing: 2) {
      Text(controller.paused ? "HOLD TO RESUME" : (controller.dartActive ? "CANCEL" : "CLEAR NET"))
        .font(.system(size: 16, weight: .black, design: .rounded))
        .foregroundColor(.white)
      Text(controller.paused ? "Robot frozen safely" : "Tap scoop • Hold = STOP")
        .font(.system(size: 10, weight: .semibold))
        .foregroundColor(.white.opacity(0.8))
        .lineLimit(1)
    }
    .frame(maxWidth: .infinity)
    .frame(height: 54)
    .background(
      holdingClear
        ? dangerRed
        : (controller.paused ? dangerRed.opacity(0.85) : safetyOrange.opacity(0.24))
    )
    .overlay(
      RoundedRectangle(cornerRadius: 14, style: .continuous)
        .stroke(controller.paused ? dangerRed : safetyOrange, lineWidth: 2)
    )
    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    .onTapGesture {
      controller.tapClearOrCancel()
    }
    .onLongPressGesture(
      minimumDuration: 0.75,
      pressing: { isPressing in
        holdingClear = isPressing
      },
      perform: {
        holdingClear = false
        controller.holdFreezeToggle()
      }
    )
  }

  private var statusColor: Color {
    if controller.jamLatched || controller.paused { return dangerRed }
    if controller.limp11v1 { return safetyOrange }
    if controller.dartActive { return .cyan }
    return opticYellow
  }
}
