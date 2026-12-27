import SmartTubeCore
import SwiftUI

/// The creator's end cards, together in one bubble in the corner instead of over the video. Left
/// and Right highlight a card, Select opens it. The Up Next card takes its place.
struct TVEndScreenBubble: View {
    let vm: PlaybackViewModel

    private static let cardWidth: CGFloat = 220
    private static let spacing: CGFloat = 18
    @State private var revealed = false

    var body: some View {
        let cards = vm.endScreenCards
        let pick = vm.endScreenPick.flatMap { cards.indices.contains($0) ? $0 : nil }
        let rowWidth = CGFloat(cards.count) * Self.cardWidth + CGFloat(max(cards.count - 1, 0)) * Self.spacing
        VStack(alignment: .leading, spacing: 16) {
            Label("From the creator", systemImage: AppSymbol.endScreenChoose)
                .accessibilityIdentifier(vm.videoEnded ? AccessibilityID.playerEndScreenEnded : "")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: max(rowWidth, 460), alignment: .leading)
            HStack(alignment: .top, spacing: Self.spacing) {
                ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                    TVEndScreenCard(
                        card: card, width: Self.cardWidth, highlighted: index == pick,
                        thumbnails: ThumbnailOptions(vm.settings)
                    )
                    .opacity(revealed ? 1 : 0)
                    .offset(y: revealed ? 0 : 18)
                    .animation(.spring(duration: 0.5, bounce: 0.3).delay(0.08 * Double(index)), value: revealed)
                }
            }
        }
        .glassPanel()
        .animation(.snappy(duration: 0.25), value: pick)
        .onAppear { revealed = true }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.playerEndScreen)
    }
}

/// One card: a video's or playlist's thumbnail, with its title and what it is. The highlighted
/// one's picture lifts like a focused card (the bubble itself takes no focus: Left and Right
/// move the highlight).
private struct TVEndScreenCard: View {
    let card: EndCard
    let width: CGFloat
    let highlighted: Bool
    let thumbnails: ThumbnailOptions

    /// What a video card opens, for its DeArrow title and thumbnail.
    private var video: Video? {
        card.videoId.map { Video(id: $0, title: card.title, channelTitle: "") }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            artwork
                .frame(width: width, height: width * 9 / 16)
                .clipShape(.rect(cornerRadius: TVCornerRadius.thumbnail))
                .scaleEffect(highlighted ? 1.12 : 1, anchor: .bottom)
                .shadow(color: .black.opacity(highlighted ? 0.5 : 0), radius: 16, y: 10)
            VStack(alignment: .leading, spacing: 4) {
                title
                    .font(.caption.weight(.semibold))
                    .lineLimit(2, reservesSpace: true)
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: width, alignment: .leading)
        }
        .zIndex(highlighted ? 1 : 0)
        .accessibilityElement()
        .accessibilityLabel(video.map { VideoTitle.known(for: $0, deArrow: thumbnails.deArrow) } ?? card.title)
        .accessibilityAddTraits(highlighted ? .isSelected : [])
        .accessibilityIdentifier(AccessibilityID.playerEndCard(card.id))
    }

    @ViewBuilder private var title: some View {
        if let video {
            VideoTitle(video: video, deArrow: thumbnails.deArrow)
        } else {
            Text(card.title)
        }
    }

    private var artwork: some View {
        ThumbnailImage(
            urls: [card.thumbnailURL].compactMap { $0 }, maxPointSize: width * 1.12,
            deArrowVideoId: video.flatMap { thumbnails.deArrowVideoId(for: $0) }
        ) { _ in
            ArtworkPlaceholder()
        }
    }

    /// "Video · 1.2M views", "Playlist · by …".
    private var detail: String {
        let kind =
            card.style == .playlist
            ? String(localized: "Playlist") : String(localized: "Video")
        guard let metadata = card.metadata, !metadata.isEmpty else { return kind }
        return kind + " · " + metadata
    }
}
