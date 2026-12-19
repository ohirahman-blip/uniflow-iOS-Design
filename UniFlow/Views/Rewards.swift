import AVFoundation
import SwiftUI

struct UFSkeleton: View {
  @Environment(\.accessibilityReduceMotion) var reduce
  @UFState var pulse = false
  var body: some View {
    HStack(spacing: 12) {
      Circle().frame(width: 42, height: 42)
      VStack(alignment: .leading, spacing: 9) {
        Capsule().frame(maxWidth: 200).frame(height: 12)
        Capsule().frame(maxWidth: 110).frame(height: 10)
      }
    }.foregroundStyle(UFTheme.hover).opacity(pulse ? 0.45 : 1).ufCard(radius: 22)
      .accessibilityLabel("Wird geladen").onAppear {
        if !reduce { withAnimation(.easeInOut(duration: 0.8).repeatForever()) { pulse = true } }
      }
  }
}

struct UFPrize: Identifiable {
  let id: String
  var moduleID = ""
  var points = 0
  var count: Int?
}
struct UFRewards: ViewModifier {
  @EnvironmentObject var store: AppStore
  @UFState private var queue: [UFPrize] = []
  var token: String {
    "uniflow-streak-celebrated:" + (store.localMode ? "local" : store.client.userID)
  }
  func check() {
    guard store.ready, store.workspace["streakDays"].array.contains(.string(Dates.today)),
      UserDefaults.standard.string(forKey: token) != Dates.today
    else { return }
    UserDefaults.standard.set(Dates.today, forKey: token)
    queue.append(
      UFPrize(id: "streak-" + Dates.today, count: LearningEngine.streak(store.workspace)))
  }
  func body(content: Content) -> some View {
    content.overlay {
      if let prize = queue.first {
        UFReward(prize: prize) { if queue.first?.id == prize.id { queue.removeFirst() } }.id(
          prize.id)
      }
    }.onAppear { check() }.onChange(of: store.prize?.id) { _, _ in
      if let prize = store.prize { queue.append(prize) }
      check()
    }.onChange(of: store.workspace["streakDays"]) { _, _ in
      Task { @MainActor in
        await Task.yield()
        check()
      }
    }
  }
}
struct UFReward: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.accessibilityReduceMotion) var reduce
  let prize: UFPrize
  let close: () -> Void
  @UFState private var start = Date()
  @UFState private var player: AVAudioPlayer?
  var accent: Color { Color(hex: store.workspace.module(prize.moduleID).s("color", "#a5d9bb")) }
  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: reduce)) { tick in
      let elapsed = reduce ? 1.8 : max(0, tick.date.timeIntervalSince(start))
      ZStack {
        UFTheme.page.opacity(0.96).ignoresSafeArea()
        if let n = prize.count {
          VStack(spacing: 10) {
            UFFire(elapsed: elapsed, purple: n >= 7).frame(width: 160, height: 200)
            Text(String(n)).font(UFTheme.font(72)).monospacedDigit()
            Text(n == 1 ? "Deine Serie beginnt" : "\(n) Tage in Folge").font(UFTheme.font(19))
            if n >= 7 { Text("1,5× Punkte").foregroundStyle(Color(hex: "#c08aff")) }
          }
        } else {
          if !reduce { confetti(elapsed) }
          let amount = 1 - pow(1 - min(1, max(0, elapsed - 0.1) / 1.6), 3)
          VStack(spacing: 14) {
            Text(store.workspace.module(prize.moduleID).name).foregroundStyle(accent)
            Text(prize.id.hasPrefix("content-study:") ? "Stoff gelernt!" : "Lernsession geschafft!")
              .font(UFTheme.font(24))
            Text("+\(Int((Double(prize.points)*amount).rounded()))").font(UFTheme.font(68))
              .monospacedDigit().foregroundStyle(accent)
            Capsule().fill(UFTheme.control).frame(width: 210, height: 7).overlay {
              Capsule().fill(accent).scaleEffect(x: amount, anchor: .leading)
            }
          }.multilineTextAlignment(.center).padding(20)
        }
      }
    }.contentShape(Rectangle()).onTapGesture(perform: close).accessibilityAction(.escape, close)
      .task(id: prize.id) {
        do {
          try await Task.sleep(for: .milliseconds(280))
          start = Date()
          if store.workspace["soundEffects"].boolValueOrTrue,
            let url = Bundle.main.url(
              forResource: prize.count == nil ? "success" : "swoosh-fire",
              withExtension: prize.count == nil ? "wav" : "mp3")
          {
            player = try? AVAudioPlayer(contentsOf: url)
            player?.play()
          }
          try await Task.sleep(for: .milliseconds(prize.count == nil ? 2600 : 2300))
          close()
        } catch {}
      }.onDisappear { player?.stop() }
  }
  func confetti(_ elapsed: Double) -> some View {
    Canvas { context, size in
      for i in 0..<54 {
        let t = (elapsed * 1000 - Double(i % 9) * 65) / (1500 + Double(i % 7) * 110)
        if !(0...1).contains(t) { continue }
        let sign: Double = i % 2 == 0 ? 1 : -1
        let dx = Double(i * 37 % 101) * size.width / 100 + sign * Double(24 + i * 17 % 110) * t
        var piece = context
        piece.translateBy(x: dx, y: t * size.height)
        piece.rotate(by: .degrees(sign * Double(180 + (i % 5) * 135) * t))
        piece.fill(
          Path(CGRect(x: -3, y: -5, width: 6, height: 10)),
          with: .color([accent, .orange, .white, .pink][i % 4]))
      }
    }
  }
}
extension JSONValue {
  fileprivate var boolValueOrTrue: Bool { self == .null || bool }
}
struct UFFire: View {
  let elapsed: Double, purple: Bool
  static let layers: [[CGFloat]] = [
    [
      102, 10, 111, 54, 160, 66, 148, 111, 165, 103, 170, 89, 170, 80, 204, 128, 201, 192, 159, 222,
      127, 246, 75, 246, 43, 220, 3, 188, 8, 137, 29, 105, 27, 135, 43, 148, 54, 151, 44, 103, 94,
      76, 102, 10,
    ],
    [
      105, 65, 109, 108, 146, 122, 133, 157, 151, 145, 156, 130, 157, 119, 183, 161, 172, 207, 143,
      229, 118, 246, 82, 247, 59, 225, 32, 200, 36, 169, 51, 145, 51, 170, 63, 181, 70, 183, 59,
      141, 99, 119, 105, 65,
    ],
    [
      102, 134, 108, 163, 134, 171, 128, 192, 140, 185, 143, 177, 144, 170, 159, 207, 135, 239, 106,
      244, 77, 247, 58, 226, 66, 204, 71, 216, 79, 219, 84, 216, 73, 189, 99, 174, 102, 134,
    ],
  ]
  var body: some View {
    Canvas { ctx, size in
      ctx.scaleBy(x: size.width / 200, y: size.height / 250)
      for (i, a) in Self.layers.enumerated() {
        var path = Path()
        path.move(to: CGPoint(x: a[0], y: a[1]))
        for j in stride(from: 2, to: a.count, by: 6) {
          path.addCurve(
            to: CGPoint(x: a[j + 4], y: a[j + 5]), control1: CGPoint(x: a[j], y: a[j + 1]),
            control2: CGPoint(x: a[j + 2], y: a[j + 3]))
        }
        path.closeSubpath()
        let t = max(0, min(1, (elapsed - [0.12, 0.26, 0.42][i]) / 0.65))
        let color = (purple ? ["8652e6", "c08aff", "f3dcff"] : ["f06a25", "ffae45", "fff0b7"])[i]
        var layer = ctx
        layer.clip(to: Path(CGRect(x: 0, y: 250 * pow(1 - t, 3), width: 200, height: 250)))
        let flicker = sin(elapsed * Double.pi / [1.1, 0.78, 0.63][i])
        layer.translateBy(x: 0, y: 4 * flicker)
        layer.scaleBy(x: 1, y: 1 - 0.016 * flicker)
        layer.fill(path, with: .color(Color(hex: color)))
      }
    }
  }
}
