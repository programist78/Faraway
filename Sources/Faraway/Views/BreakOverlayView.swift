import SwiftUI

struct BreakOverlayView: View {
    @ObservedObject var model: AppModel
    let isPrimary: Bool

    var body: some View {
        ZStack {
            BreakSky(animationEnabled: model.settingsStore.settings.animationEnabled)

            if model.mode == .completed {
                completionContent
            } else if isPrimary {
                primaryContent
            } else {
                secondaryContent
            }

            if model.showsSkipReasons && isPrimary {
                Color.black.opacity(0.34)
                    .ignoresSafeArea()
                SkipReasonPanel(model: model)
                    .transition(.scale.combined(with: .opacity))
            }

            if showsBreakStartedNotice {
                VStack {
                    BreakStartedNotice()
                        .padding(.top, 24)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .allowsHitTesting(false)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.easeInOut(duration: 0.35), value: showsBreakStartedNotice)
    }

    private var showsBreakStartedNotice: Bool {
        guard model.mode == .breakScreen, model.breakTotalSeconds > 0 else { return false }
        return model.breakTotalSeconds - model.breakRemainingSeconds < 8
    }

    private var primaryContent: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 22) {
                Text("EYE BREAK")
                    .font(.caption.weight(.bold))
                    .tracking(3)
                    .foregroundStyle(.mint)

                Text("Look away from the screen")
                    .font(.system(size: 48, weight: .semibold, design: .rounded))

                Text("Let your gaze rest on something in the distance. Breathe slowly, lower your shoulders, and gently release your neck.")
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.68))
                    .multilineTextAlignment(.center)
                    .lineSpacing(5)
                    .frame(maxWidth: 680)

                BreathingTimer(seconds: model.breakRemainingSeconds, animationEnabled: model.settingsStore.settings.animationEnabled)
                    .padding(.vertical, 8)

                Text("Do not keep reading this screen—give your eyes a farther view.")
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.50))
            }

            Spacer()

            VStack(spacing: 18) {
                ProgressView(value: model.breakProgress)
                    .progressViewStyle(.linear)
                    .tint(.mint)
                    .frame(maxWidth: 620)

                HStack(spacing: 14) {
                    if model.cameraStatus == .active {
                        Button("Go to meeting") {
                            model.skipBreak(reason: "Camera turned on")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                    }

                    if model.skipIsAvailable {
                        HoldToSkipButton {
                            model.requestSkipReasons()
                        }
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    } else {
                        Text(skipAvailabilityText)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.42))
                    }
                }
                .frame(height: 44)
            }
            .padding(.bottom, 42)
        }
        .padding(.horizontal, 36)
    }

    private var secondaryContent: some View {
        VStack(spacing: 22) {
            Image(systemName: "eye.fill")
                .font(.system(size: 46, weight: .light))
                .foregroundStyle(.mint)
            Text("Look away from the screen")
                .font(.system(size: 40, weight: .semibold, design: .rounded))
            Text("Your break ends in \(model.breakRemainingSeconds) seconds.")
                .font(.title2.monospacedDigit())
                .foregroundStyle(.white.opacity(0.64))
        }
    }

    private var completionContent: some View {
        VStack(spacing: 18) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 62))
                .foregroundStyle(.mint)
            Text("Done. You can return to work.")
                .font(.system(size: 38, weight: .semibold, design: .rounded))
            Text("Carry the softer focus with you.")
                .font(.title3)
                .foregroundStyle(.white.opacity(0.62))
        }
        .transition(.opacity)
    }

    private var skipAvailabilityText: String {
        let delay = model.settingsStore.settings.skipMode.delay(for: model.breakTotalSeconds)
        let elapsed = model.breakTotalSeconds - model.breakRemainingSeconds
        return "Emergency skip available in \(max(0, delay - elapsed)) seconds"
    }
}

private struct BreakStartedNotice: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "eye.fill")
                .font(.headline)
                .foregroundStyle(.mint)

            VStack(alignment: .leading, spacing: 2) {
                Text("Break started")
                    .font(.headline)
                Text("Faraway has brought your eye break to the front.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.66))
            }
        }
        .padding(.horizontal, 18)
        .frame(height: 60)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay {
            Capsule()
                .strokeBorder(.white.opacity(0.14))
        }
        .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
        .accessibilityElement(children: .combine)
    }
}

private struct BreakSky: View {
    let animationEnabled: Bool

    var body: some View {
        TimelineView(.animation) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let movement = animationEnabled ? sin(time / 9) : 0

            GeometryReader { proxy in
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(red: 0.025, green: 0.14, blue: 0.18),
                            Color(red: 0.07, green: 0.26, blue: 0.28),
                            Color(red: 0.14, green: 0.24, blue: 0.30)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [.mint.opacity(0.42), .mint.opacity(0.0)],
                                center: .center,
                                startRadius: 0,
                                endRadius: proxy.size.height * 0.30
                            )
                        )
                        .frame(width: proxy.size.height * 0.58, height: proxy.size.height * 0.58)
                        .position(x: proxy.size.width * 0.72, y: proxy.size.height * 0.42)
                        .scaleEffect(1 + movement * 0.025)

                    CloudShape()
                        .fill(.white.opacity(0.045))
                        .frame(width: 250, height: 72)
                        .position(x: proxy.size.width * 0.22 + movement * 34, y: proxy.size.height * 0.20)

                    CloudShape()
                        .fill(.white.opacity(0.035))
                        .frame(width: 190, height: 58)
                        .position(x: proxy.size.width * 0.78 - movement * 28, y: proxy.size.height * 0.28)

                    HorizonShape(heightFactor: 0.77, curve: 0.08)
                        .fill(Color(red: 0.04, green: 0.17, blue: 0.20).opacity(0.72))
                    HorizonShape(heightFactor: 0.84, curve: 0.04)
                        .fill(Color(red: 0.025, green: 0.11, blue: 0.15).opacity(0.94))
                }
            }
        }
        .ignoresSafeArea()
    }
}

private struct HorizonShape: Shape {
    let heightFactor: CGFloat
    let curve: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height * heightFactor))
        path.addCurve(
            to: CGPoint(x: rect.width, y: rect.height * heightFactor),
            control1: CGPoint(x: rect.width * 0.32, y: rect.height * (heightFactor - curve)),
            control2: CGPoint(x: rect.width * 0.67, y: rect.height * (heightFactor + curve))
        )
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

private struct CloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRoundedRect(in: CGRect(x: 0, y: rect.height * 0.48, width: rect.width, height: rect.height * 0.40), cornerSize: CGSize(width: rect.height, height: rect.height))
        path.addEllipse(in: CGRect(x: rect.width * 0.18, y: rect.height * 0.18, width: rect.width * 0.30, height: rect.height * 0.62))
        path.addEllipse(in: CGRect(x: rect.width * 0.42, y: 0, width: rect.width * 0.36, height: rect.height * 0.84))
        return path
    }
}

private struct BreathingTimer: View {
    let seconds: Int
    let animationEnabled: Bool

    var body: some View {
        TimelineView(.animation) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let phase = animationEnabled ? (sin(time / 2.7) + 1) / 2 : 0.5

            ZStack {
                Circle()
                    .fill(.mint.opacity(0.055))
                    .frame(width: 208, height: 208)
                    .scaleEffect(0.92 + phase * 0.12)
                Circle()
                    .stroke(.mint.opacity(0.22), lineWidth: 1)
                    .frame(width: 182, height: 182)
                    .scaleEffect(0.96 + phase * 0.07)
                VStack(spacing: 4) {
                    Text("\(seconds)")
                        .font(.system(size: 72, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(seconds == 1 ? "SECOND" : "SECONDS")
                        .font(.caption.weight(.semibold))
                        .tracking(2)
                        .foregroundStyle(.white.opacity(0.48))
                }
            }
            .frame(width: 220, height: 220)
        }
    }
}

private struct HoldToSkipButton: View {
    let action: () -> Void
    @State private var progress = 0.0
    @State private var holdTask: Task<Void, Never>?
    @State private var completed = false

    var body: some View {
        Label("Hold to skip", systemImage: "hand.tap.fill")
            .font(.callout.weight(.semibold))
            .padding(.horizontal, 18)
            .frame(height: 40)
            .background(.white.opacity(0.08), in: Capsule())
            .overlay {
                Capsule()
                    .trim(from: 0, to: progress)
                    .stroke(.orange, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in beginHold() }
                    .onEnded { _ in endHold() }
            )
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Press and hold for two seconds")
    }

    private func beginHold() {
        guard holdTask == nil else { return }
        completed = false
        withAnimation(.linear(duration: 2)) { progress = 1 }
        holdTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            completed = true
            action()
            holdTask = nil
        }
    }

    private func endHold() {
        if !completed {
            holdTask?.cancel()
        }
        holdTask = nil
        completed = false
        withAnimation(.easeOut(duration: 0.2)) { progress = 0 }
    }
}

private struct SkipReasonPanel: View {
    @ObservedObject var model: AppModel

    private let reasons = [
        "Urgent work situation",
        "I already took a break",
        "This is an inconvenient moment",
        "Other"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Why are you skipping?")
                    .font(.title2.weight(.semibold))
                Text("The next reminder will arrive in 5 minutes.")
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 8) {
                ForEach(reasons, id: \.self) { reason in
                    Button {
                        model.skipBreak(reason: reason)
                    } label: {
                        HStack {
                            Text(reason)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }

            Button("Keep taking the break") { model.cancelSkip() }
                .buttonStyle(.borderless)
                .frame(maxWidth: .infinity)
        }
        .padding(24)
        .frame(width: 410)
        .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 28, y: 12)
    }
}
