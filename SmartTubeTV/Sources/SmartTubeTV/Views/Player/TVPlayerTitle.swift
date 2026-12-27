import SmartTubeCore
import SwiftUI

/// The title over Apple's player, there while its controls are. AVKit's content overlay cannot
/// receive focus, so this sits above the player: Up from the transport bar's buttons reaches the
/// channel's name.
struct TVPlayerTitle: View {
    let vm: PlaybackViewModel
    let model: TVNativeOverlayModel
    let video: Video
    let openChannel: () -> Void
    @FocusState private var channelFocused: Bool

    var body: some View {
        PlayerTitlePanel(
            title: title, channel: channel, age: age, size: vm.settings.playerTitleSize,
            openChannel: isButton ? openChannel : nil, channelFocused: $channelFocused
        )
        .padding(.trailing, vm.statsForNerdsVisible ? StatsForNerdsOverlay.panelWidth + 40 : 0)
        .padding(TVNativeControlsOverlay.titleSafeInsets)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
        .opacity(isShown ? 1 : 0)
        .animation(.easeInOut(duration: 0.35), value: isShown)
        .accessibilityHidden(!isShown)
        .onChange(of: model.channelFocused) { _, wanted in
            channelFocused = wanted
        }
        .onChange(of: channelFocused) { _, focused in
            model.channelFocused = focused
        }
        .onChange(of: canTakeFocus) { _, can in
            if !can { model.channelFocused = false }
        }
        .onMoveCommand { direction in
            if direction == .down { model.channelFocused = false }
        }
        .onExitCommand(perform: channelFocused ? { model.channelFocused = false } : nil)
    }

    /// With Apple's controls (the transport bar and its tabs): they fade out as the video plays
    /// on, and the title goes with them. It stays once the video has ended.
    private var isShown: Bool {
        (model.transportBarVisible || vm.playbackHasEnded) && model.hadItem && vm.error == nil
    }

    /// A button only while the channel is asked for: focus never lands here by itself, and leaves
    /// at once when the button goes (it would stay on a disabled one until the next press).
    private var isButton: Bool { canTakeFocus && model.channelFocused && channelId != nil }

    private var canTakeFocus: Bool {
        isShown && model.transportBarVisible && !model.panelOverPlayer && vm.upNext == nil
            && !model.showsEndScreen(for: vm)
    }

    /// The video playing now: autoplay or the queue moves on from the one the player opened with.
    private var current: Video { vm.currentVideo ?? video }

    private var title: String {
        vm.displayTitle.isEmpty ? current.title : vm.displayTitle
    }

    private var channel: String { vm.playerInfo?.video.channelTitle ?? current.channelTitle }

    private var channelId: String? { vm.channelId(orOf: video) }

    /// None for a live or upcoming stream.
    private var age: String? {
        let isLive = vm.playerInfo?.video.isLive ?? current.isLive
        guard !isLive, !current.isUpcoming else { return nil }
        return (current.publishedAt ?? vm.publishedAt).flatMap { VideoAge.label(publishedAt: $0) }
    }
}

/// Shared by the transport overlay and the live size preview in Settings.
struct PlayerTitlePanel: View {
    let title: String
    let channel: String
    var age: String?
    let size: AppSettings.PlayerTitleSize
    /// Makes the channel's name a button.
    var openChannel: (() -> Void)?
    var channelFocused: FocusState<Bool>.Binding?

    /// Less room above and below the title than beside it, so the glass stays a slim bar.
    private var titleGlassInsets: EdgeInsets {
        let vertical: CGFloat =
            switch size {
            case .small: 8
            case .medium: 12
            case .large: 16
            }
        return EdgeInsets(top: vertical, leading: 28, bottom: vertical, trailing: 28)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(size.titleFont.weight(.bold))
                .lineLimit(2)
            HStack(spacing: 0) {
                if let openChannel, let channelFocused, !channel.isEmpty {
                    Button(channel, action: openChannel)
                        .buttonStyle(PlayerChannelButtonStyle())
                        .focused(channelFocused)
                        .accessibilityIdentifier(AccessibilityID.playerChannel)
                } else {
                    Text(channel)
                }
                if let age {
                    Text(channel.isEmpty ? age : " · \(age)")
                }
            }
            .font(size.channelFont.weight(.medium))
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        .padding(titleGlassInsets)
        // Behind the text, not around it: a button inside glass has the wrong frame and no focus
        // for VoiceOver and UI tests.
        .background { Color.clear.glassPanel(insets: EdgeInsets()) }
    }
}

private extension AppSettings.PlayerTitleSize {
    var titleFont: Font {
        switch self {
        case .small: .callout
        case .medium: .headline
        case .large: .title2
        }
    }

    var channelFont: Font {
        switch self {
        case .small: .caption2
        case .medium: .caption
        case .large: .callout
        }
    }
}

/// Text among text until it has focus.
private struct PlayerChannelButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PlayerChannelLabel(configuration: configuration)
    }

    private struct PlayerChannelLabel: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .foregroundStyle(isFocused ? AnyShapeStyle(.black) : AnyShapeStyle(.secondary))
                .background {
                    // Outside the label's bounds, so focus moves nothing.
                    Capsule()
                        .fill(.white)
                        .padding(.horizontal, -14)
                        .padding(.vertical, -4)
                        .opacity(isFocused ? 1 : 0)
                }
                .opacity(configuration.isPressed ? 0.7 : 1)
                .animation(.easeOut(duration: 0.15), value: isFocused)
        }
    }
}
