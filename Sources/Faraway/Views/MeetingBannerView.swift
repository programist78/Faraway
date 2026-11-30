import SwiftUI

struct MeetingBannerView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(.mint.opacity(0.14))
                    .frame(width: 54, height: 54)
                Image(systemName: "eye.fill")
                    .font(.title2)
                    .foregroundStyle(.mint)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Give your eyes a moment")
                    .font(.headline)
                Text("Look into the distance for 20–30 seconds and gently release your shoulders and neck.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 6)

            Button("Break now") { model.takeBreakNow() }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
        .padding(16)
        .frame(width: 480, height: 116)
        .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(.white.opacity(0.12))
        }
    }
}
