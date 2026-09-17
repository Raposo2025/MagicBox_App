import SwiftUI

struct GameCardView: View {
    let game: Game
    let onPlay: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.quaternary)
                .aspectRatio(16 / 9, contentMode: .fit)
                .overlay {
                    Image(systemName: "gamecontroller.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(.secondary)
                }

            Text(game.title)
                .font(.title2.weight(.semibold))

            Button(action: onPlay) {
                Text("PLAY")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding()
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.background)
                .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
        }
    }
}

#Preview {
    NavigationStack {
        GameCardView(game: .placeholder, onPlay: {})
            .padding()
    }
}
