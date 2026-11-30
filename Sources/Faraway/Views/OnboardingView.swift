import SwiftUI

struct OnboardingView: View {
    @ObservedObject var model: AppModel
    @State private var page = 0
    @State private var intervalMinutes = 20
    @State private var durationSeconds = 30
    @State private var cameraBehavior = CameraBehavior.recheckFiveMinutes
    @State private var launchAtStartup = true

    var body: some View {
        ZStack {
            CalmBackground()

            VStack(spacing: 0) {
                HStack {
                    Label("Faraway", systemImage: "eye.fill")
                        .font(.headline)
                    Spacer()
                    Text("\(page + 1) of 4")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.58))
                }
                .padding(.horizontal, 34)
                .padding(.top, 28)

                Spacer(minLength: 20)

                Group {
                    switch page {
                    case 0: welcomePage
                    case 1: timerPage
                    case 2: privacyPage
                    default: setupPage
                    }
                }
                .frame(maxWidth: 720)

                Spacer(minLength: 20)

                HStack(spacing: 8) {
                    ForEach(0..<4, id: \.self) { index in
                        Capsule()
                            .fill(index == page ? Color.mint : .white.opacity(0.18))
                            .frame(width: index == page ? 30 : 8, height: 8)
                            .animation(.spring(response: 0.3), value: page)
                    }
                }

                HStack {
                    Button("Back") {
                        withAnimation { page -= 1 }
                    }
                    .buttonStyle(.borderless)
                    .disabled(page == 0)

                    Spacer()

                    if page < 3 {
                        Button("Continue") {
                            withAnimation { page += 1 }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                    } else {
                        Button("Start my first focus cycle") {
                            model.finishOnboarding(
                                intervalMinutes: intervalMinutes,
                                durationSeconds: durationSeconds,
                                cameraBehavior: cameraBehavior,
                                launchAtStartup: launchAtStartup
                            )
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                    }
                }
                .padding(34)
            }
        }
        .foregroundStyle(.white)
    }

    private var welcomePage: some View {
        VStack(spacing: 26) {
            HorizonMark(systemImage: "sun.horizon.fill")
            VStack(spacing: 12) {
                Text("Give your eyes a farther view")
                    .font(.system(size: 42, weight: .semibold, design: .rounded))
                    .multilineTextAlignment(.center)
                Text("Short, regular pauses help you look beyond the screen, soften your focus, breathe, and release tension in your shoulders and neck.")
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.68))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .frame(maxWidth: 620)
            }
        }
    }

    private var timerPage: some View {
        VStack(spacing: 28) {
            HorizonMark(systemImage: "timer")
            VStack(spacing: 12) {
                Text("A timer that respects real life")
                    .font(.system(size: 38, weight: .semibold, design: .rounded))
                    .multilineTextAlignment(.center)
                Text("Faraway counts only active computer use. Sleep, screen lock, scheduled pauses, and time away from your Mac do not consume your focus interval.")
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.68))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .frame(maxWidth: 640)
            }

            HStack(spacing: 14) {
                OnboardingFeature(icon: "moon.zzz.fill", title: "Sleep-aware", detail: "Resumes where you left off")
                OnboardingFeature(icon: "figure.walk", title: "Idle-aware", detail: "Two minutes away counts as rest")
                OnboardingFeature(icon: "display.2", title: "All displays", detail: "A calm overlay on every screen")
            }
        }
    }

    private var privacyPage: some View {
        VStack(spacing: 28) {
            HorizonMark(systemImage: "hand.raised.fill")
            VStack(spacing: 12) {
                Text("Camera-aware, never camera-accessing")
                    .font(.system(size: 38, weight: .semibold, design: .rounded))
                    .multilineTextAlignment(.center)
                Text("Faraway checks a local yes-or-no device signal so a break does not cover your video call. It never opens the camera, receives an image, records audio, or reads meeting details.")
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.68))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .frame(maxWidth: 660)
            }

            SurfaceCard {
                HStack(spacing: 18) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(.mint)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Everything stays on this Mac")
                            .font(.headline)
                        Text("No account, no server, no third-party analytics, no screenshots, and no key logging.")
                            .foregroundStyle(.white.opacity(0.64))
                    }
                }
            }
            .frame(maxWidth: 610)
        }
    }

    private var setupPage: some View {
        VStack(spacing: 22) {
            VStack(spacing: 8) {
                Text("Make the rhythm yours")
                    .font(.system(size: 36, weight: .semibold, design: .rounded))
                Text("You can change these choices at any time in Settings.")
                    .foregroundStyle(.white.opacity(0.62))
            }

            SurfaceCard {
                VStack(spacing: 16) {
                    LabeledContent("Work interval") {
                        Picker("Work interval", selection: $intervalMinutes) {
                            ForEach([15, 20, 25, 30, 45, 60], id: \.self) { value in
                                Text("\(value) minutes").tag(value)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 190)
                    }

                    Divider()

                    LabeledContent("Break duration") {
                        Picker("Break duration", selection: $durationSeconds) {
                            ForEach([20, 30, 45, 60], id: \.self) { value in
                                Text("\(value) seconds").tag(value)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 190)
                    }

                    Divider()

                    LabeledContent("During a video call") {
                        Picker("Camera behavior", selection: $cameraBehavior) {
                            ForEach(CameraBehavior.allCases) { behavior in
                                Text(behavior.title).tag(behavior)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 310)
                    }

                    Divider()

                    Toggle("Open Faraway when I log in", isOn: $launchAtStartup)
                }
            }
            .frame(maxWidth: 620)

            Label("Faraway will ask for notification and sound permission so every break has a system fallback. Camera recording permission is not requested or needed.", systemImage: "bell.badge.fill")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.58))
                .multilineTextAlignment(.center)
        }
    }
}

private struct HorizonMark: View {
    let systemImage: String

    var body: some View {
        ZStack {
            Circle()
                .fill(.white.opacity(0.08))
                .frame(width: 118, height: 118)
            Circle()
                .stroke(.mint.opacity(0.25), lineWidth: 1)
                .frame(width: 94, height: 94)
            Image(systemName: systemImage)
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(.mint)
        }
    }
}

private struct OnboardingFeature: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.mint)
            Text(title)
                .font(.headline)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.58))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
