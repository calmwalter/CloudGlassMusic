import SwiftUI

struct LyricsView: View {
    @Environment(AudioPlayerManager.self) private var player
    @State private var showTranslation = true

    var body: some View {
        VStack(spacing: 0) {
            if player.lyrics.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "quote.bubble")
                        .font(.system(size: 38))
                        .foregroundStyle(.white.opacity(0.5))
                    Text("暂无滚动歌词")
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.75))
                    Text("网易云音乐接口返回歌词后将自动同步高亮")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.45))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(alignment: .leading, spacing: 24) {
                            Spacer().frame(height: 60)

                            ForEach(Array(player.lyrics.enumerated()), id: \.element.id) { index, line in
                                let isActive = player.activeLyricIndex == index
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(line.text)
                                        .font(.system(size: isActive ? 28 : 22, weight: .bold, design: .rounded))
                                        .foregroundStyle(isActive ? .white : .white.opacity(0.36))
                                        .blur(radius: isActive ? 0 : 0.8)
                                        .scaleEffect(isActive ? 1.02 : 0.98, anchor: .leading)

                                    if showTranslation, let trans = line.translation, !trans.isEmpty {
                                        Text(trans)
                                            .font(.system(size: isActive ? 17 : 15, weight: .medium))
                                            .foregroundStyle(isActive ? .white.opacity(0.82) : .white.opacity(0.26))
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    player.seek(to: line.time)
                                }
                                .animation(.spring(response: 0.42, dampingFraction: 0.84), value: isActive)
                                .id(index)
                            }

                            Spacer().frame(height: 160)
                        }
                        .padding(.horizontal, 28)
                    }
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: .black, location: 0.12),
                                .init(color: .black, location: 0.86),
                                .init(color: .clear, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .onChange(of: player.activeLyricIndex) { _, newIndex in
                        guard let newIndex else { return }
                        withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
                            proxy.scrollTo(newIndex, anchor: .center)
                        }
                    }
                }

                if player.lyrics.contains(where: { $0.translation != nil }) {
                    HStack {
                        Spacer()
                        Button {
                            showTranslation.toggle()
                        } label: {
                            Text(showTranslation ? "译" : "原")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 34, height: 28)
                                .liquidGlassCapsule(
                                    tint: showTranslation ? AppTheme.accent : nil,
                                    interactive: true
                                )
                        }
                        .padding(.trailing, 24)
                        .padding(.bottom, 8)
                    }
                }
            }
        }
    }
}
