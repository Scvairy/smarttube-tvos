import SmartTubeCore
import SwiftUI

/// The video autoplay is about to play. Select plays it at once, Back cancels (`TVEndScreenRemote`).
struct TVUpNextCard: View {
    let vm: PlaybackViewModel
    let upNext: UpNextCountdown

    var body: some View {
        let thumbnails = ThumbnailOptions(vm.settings)
        HStack(spacing: 24) {
            ThumbnailImage(
                urls: ([upNext.video.thumbnailURL].compactMap { $0 } + upNext.video.thumbnailFallbackURLs).uniqued(),
                maxPointSize: 256, deArrowVideoId: thumbnails.deArrowVideoId(for: upNext.video)
            ) { _ in
                ArtworkPlaceholder()
            }
            .frame(width: 256, height: 144)
            .clipShape(.rect(cornerRadius: TVCornerRadius.thumbnail))
            VStack(alignment: .leading, spacing: 6) {
                Text("Up Next in \(upNext.secondsLeft)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                VideoTitle(video: upNext.video, deArrow: thumbnails.deArrow)
                    .font(.callout.weight(.semibold))
                    .lineLimit(2)
            }
        }
        .frame(width: 732, alignment: .leading)
        .glassPanel()
        .overlay { TVUpNextCountdownLine(vm: vm, cornerRadius: TVCornerRadius.panel) }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(AccessibilityID.playerUpNext)
    }
}

/// Interpolate between the countdown's one-second steps.
private struct TVUpNextCountdownLine: View {
    let vm: PlaybackViewModel
    let cornerRadius: CGFloat

    private static let lineWidth: CGFloat = 4
    @State private var lastUpNextStep = Date()

    var body: some View {
        TimelineView(.animation) { context in
            RoundedRectangle(cornerRadius: cornerRadius - Self.lineWidth / 2)
                .trim(from: 0, to: vm.endScreenRemaining(upNextLeft: upNextLeft(at: context.date)))
                .stroke(.primary.opacity(0.85), style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
                .padding(Self.lineWidth / 2)
        }
        .onChange(of: vm.upNext?.secondsLeft) { lastUpNextStep = Date() }
        .accessibilityHidden(true)
    }

    private func upNextLeft(at date: Date) -> TimeInterval? {
        guard let secondsLeft = vm.upNext?.secondsLeft else { return nil }
        let sinceStep = min(max(date.timeIntervalSince(lastUpNextStep), 0), 1)
        return max(TimeInterval(secondsLeft) - sinceStep, 0)
    }
}
