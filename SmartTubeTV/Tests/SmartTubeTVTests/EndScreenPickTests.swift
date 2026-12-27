import AVKit
import Testing
import UIKit

@testable import SmartTubeCore
@testable import SmartTubeTV

@Suite("Choosing an end card with the remote")
@MainActor
struct EndScreenPickTests {
    private func playerAtEndScreen() -> PlaybackViewModel {
        let vm = PlaybackViewModel()
        vm.endCards = ["a", "b"].map {
            EndCard(
                id: $0, style: .video, videoId: $0, title: "Next", thumbnailURL: nil,
                left: 0, top: 0, width: 10, aspectRatio: 16.0 / 9.0, startMs: 90_000, endMs: 100_000)
        }
        vm.updateEndScreen(at: 95)
        return vm
    }

    @Test("Up or Down highlights the first card, then lets go of it")
    func verticalPressEntersThenLeaves() {
        let vm = playerAtEndScreen()

        vm.enterOrLeaveEndScreenCards()
        #expect(vm.endScreenPick == 0)
        #expect(!vm.leftEndScreenCards)

        vm.enterOrLeaveEndScreenCards()
        #expect(vm.endScreenPick == nil)
        #expect(vm.leftEndScreenCards)
    }

    @Test("The next end screen can be entered again")
    func newEndScreenForgetsLeaving() {
        let vm = playerAtEndScreen()
        vm.enterOrLeaveEndScreenCards()
        vm.enterOrLeaveEndScreenCards()

        vm.updateEndScreen(at: 10)
        vm.updateEndScreen(at: 95)

        #expect(!vm.leftEndScreenCards)
    }

    @Test("Returning to the cards after playback stops cancels autoplay and keeps the cards available")
    func returnToCardsDuringCountdown() {
        let vm = playerAtEndScreen()
        vm.enterOrLeaveEndScreenCards()
        vm.enterOrLeaveEndScreenCards()
        vm.upNext = UpNextCountdown(video: PlaybackFixtures.video("next"), secondsLeft: 8)

        vm.enterOrLeaveEndScreenCards()

        #expect(vm.upNext == nil)
        #expect(vm.videoEnded)
        #expect(vm.endScreenPick == 0)
        #expect(vm.showsEndScreenBubble)
    }

    @Test("Back and Up reach the suggestions when playback ends on an unlabeled control")
    func remoteAfterPlaybackEnds() throws {
        let vm = playerAtEndScreen()
        vm.videoEnded = true
        vm.leftEndScreenCards = true
        let controller = AVPlayerViewController()
        let coordinator = TVNativePlayerView.Coordinator(services: AppServices())
        coordinator.attach(controller: controller, player: vm.player)
        defer { coordinator.detach() }
        let video = PlaybackFixtures.video("current")
        let actions = TVNativePlayerActions(
            toggleAudioOnly: {}, toggleQueueShuffle: {}, openChannel: {}, openPage: { _ in },
            saveChannelPlaybackSpeeds: { _, _ in })
        coordinator.apply(
            TVNativePlayerState(vm: vm, video: video, settings: vm.settings), vm: vm, actions: actions, video: video)
        coordinator.overlayModel.transportBarVisible = true
        let button = UIButton()
        controller.view.addSubview(button)
        coordinator.focusMoved(to: button)

        let taps = try #require(controller.view.gestureRecognizers).compactMap { $0 as? UITapGestureRecognizer }
        for press in [UIPress.PressType.menu, .upArrow] {
            let handled = taps.contains { tap in
                guard tap.isEnabled, tap.allowedPressTypes.contains(NSNumber(value: press.rawValue)),
                    let shortcut = tap.delegate as? TVNativePressShortcut
                else { return false }
                return shortcut.receivesPress?() == true
            }
            #expect(handled, "Expected the end screen to handle \(press)")
        }

        vm.enterOrLeaveEndScreenCards()
        coordinator.focusMoved(to: button)
        #expect(vm.endScreenPick == 0)
    }

    @Test("The Up Next card takes the place of the creator's cards; Back cancels it and brings none back")
    func upNextReplacesTheCards() {
        let vm = playerAtEndScreen()
        #expect(vm.showsEndScreenBubble)
        vm.upNext = UpNextCountdown(video: PlaybackFixtures.video("next"), secondsLeft: 8)

        #expect(!vm.showsEndScreenBubble)
        let state = TVNativePlayerState(vm: vm, video: PlaybackFixtures.video("v"), settings: AppSettings())
        #expect(state.endScreenOwnsTransport)

        vm.dismissEndScreen()
        #expect(vm.upNext == nil)
        #expect(vm.videoEnded)
        #expect(!vm.showsEndScreenBubble)
    }

    @Test("Only a running autoplay countdown has a ring, even before the video ends")
    func ringTracksOnlyAutoplay() {
        let vm = playerAtEndScreen()
        vm.duration = 100
        vm.currentTime = 95
        vm.upNextCountdownSeconds = 8
        #expect(vm.endScreenRemaining(upNextLeft: nil) == 0)

        vm.upNext = UpNextCountdown(video: PlaybackFixtures.video("next"), secondsLeft: 4)
        #expect(vm.endScreenRemaining(upNextLeft: 4) == 0.5)
        vm.moveEndScreenPick(by: 1)
        #expect(vm.endScreenRemaining(upNextLeft: nil) == 0)
    }

    @Test("A click doesn't wait for a swipe of the app's own, only AVKit waits")
    func shortcutsDontBlockEachOther() throws {
        let view = UIView()
        let click = TVNativePressShortcut(.select, on: view) {}
        let swipe = TVNativePressShortcut(swipe: .right, on: view) {}
        let recognizers = try #require(view.gestureRecognizers)
        let (clickRecognizer, swipeRecognizer) = (recognizers[0], recognizers[1])

        #expect(!swipe.gestureRecognizer(swipeRecognizer, shouldBeRequiredToFailBy: clickRecognizer))
        #expect(click.gestureRecognizer(clickRecognizer, shouldBeRequiredToFailBy: UITapGestureRecognizer()))
    }
}
