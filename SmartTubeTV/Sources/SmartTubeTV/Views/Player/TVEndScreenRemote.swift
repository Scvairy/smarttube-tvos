import SwiftUI

/// AVKit's content overlay cannot receive focus. Give the visible cards (the creator's, or Up Next) a focus
/// target above the player so tvOS translates both trackpad swipes and clicks
/// into moves, including when AVKit pauses at the end.
struct TVEndScreenRemote: View {
    let vm: PlaybackViewModel
    let openPage: (PlayerPage) -> Void
    @FocusState private var focused: Bool

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .focusable()
            .focused($focused)
            .accessibilityElement()
            .accessibilityLabel(vm.upNext?.video.title ?? String(localized: "From the creator"))
            .accessibilityIdentifier(AccessibilityID.playerEndScreenRemote)
            .onAppear { focused = true }
            .onChange(of: vm.playbackHasEnded) { _, ended in
                if ended { focused = true }
            }
            .onMoveCommand { direction in
                guard vm.upNext == nil else { return }
                switch direction {
                case .left: vm.moveEndScreenPick(by: -1)
                case .right: vm.moveEndScreenPick(by: 1)
                case .up, .down: vm.enterOrLeaveEndScreenCards()
                default: break
                }
            }
            .onTapGesture {
                if vm.endScreenPick != nil {
                    vm.chooseEndScreenPick(openPage: openPage)
                } else if vm.upNext != nil {
                    vm.playUpNextNow()
                } else if vm.videoEnded {
                    vm.enterOrLeaveEndScreenCards()
                } else {
                    vm.togglePlayPause()
                }
            }
            .onPlayPauseCommand {
                if vm.playbackHasEnded { vm.dismissEndScreen() }
                vm.togglePlayPause()
            }
            .onExitCommand {
                if vm.statsForNerdsVisible {
                    vm.toggleStatsForNerds()
                } else {
                    vm.dismissEndScreen()
                }
            }
    }
}
