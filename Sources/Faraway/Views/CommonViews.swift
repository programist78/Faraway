import SwiftUI

struct CalmBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.19, blue: 0.22),
                    Color(red: 0.08, green: 0.27, blue: 0.31),
                    Color(red: 0.11, green: 0.20, blue: 0.32)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            GeometryReader { proxy in
                Circle()
                    .fill(Color.mint.opacity(0.09))
                    .frame(width: proxy.size.width * 0.56)
                    .blur(radius: 8)
                    .offset(x: proxy.size.width * 0.58, y: -proxy.size.height * 0.22)

                Circle()
                    .fill(Color.blue.opacity(0.10))
                    .frame(width: proxy.size.width * 0.42)
                    .blur(radius: 12)
                    .offset(x: -proxy.size.width * 0.12, y: proxy.size.height * 0.60)
            }
        }
        .ignoresSafeArea()
    }
}

struct SurfaceCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(20)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(.white.opacity(0.08))
            }
    }
}

struct StatusPill: View {
    let text: String
    let systemImage: String
    var tint: Color = .mint

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(tint.opacity(0.13), in: Capsule())
    }
}

struct MetricCard: View {
    let value: String
    let label: String
    let systemImage: String
    var tint: Color = .mint

    var body: some View {
        SurfaceCard {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(tint)
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 4) {
                    Text(value)
                        .font(.title2.weight(.semibold))
                        .monospacedDigit()
                    Text(label)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

extension CameraStatus {
    var systemImage: String {
        switch self {
        case .active: "video.fill"
        case .inactive: "video.slash.fill"
        case .unknown: "questionmark.video.fill"
        }
    }

    var tint: Color {
        switch self {
        case .active: .orange
        case .inactive: .mint
        case .unknown: .secondary
        }
    }
}
