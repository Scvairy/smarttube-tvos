import AVKit

// MARK: - Remote input

extension TVNativePlayerView.Coordinator {
    func attachEndScreenShortcuts(to view: UIView) {
        for step in [-1, 1] {
            let move: () -> Void = { [weak self] in self?.vm?.moveEndScreenPick(by: step) }
            endScreenShortcuts.append(
                TVNativePressShortcut(step < 0 ? .leftArrow : .rightArrow, on: view, action: move))
            endScreenShortcuts.append(
                TVNativePressShortcut(swipe: step < 0 ? .left : .right, on: view, action: move))
        }
        for shortcut in endScreenShortcuts {
            shortcut.receivesPress = { [weak self] in self?.endScreenTakesPresses ?? false }
        }
        for isUp in [true, false] {
            let enterOrLeave: () -> Void = { [weak self] in self?.vm?.enterOrLeaveEndScreenCards() }
            let shortcuts = [
                TVNativePressShortcut(isUp ? .upArrow : .downArrow, on: view, action: enterOrLeave),
                TVNativePressShortcut(swipe: isUp ? .up : .down, on: view, action: enterOrLeave),
            ]
            for shortcut in shortcuts {
                shortcut.receivesPress = { [weak self] in self?.endScreenTakesVerticalPress(isUp: isUp) ?? false }
            }
            endScreenShortcuts += shortcuts
        }
    }

    /// Up from the transport bar's buttons, its top row, goes on to the channel's name in the title.
    func attachChannelShortcuts(to view: UIView) {
        let focusChannel: () -> Void = { [weak self] in self?.overlayModel.channelFocused = true }
        channelShortcuts = [
            TVNativePressShortcut(.upArrow, on: view, action: focusChannel),
            TVNativePressShortcut(swipe: .up, on: view, action: focusChannel),
        ]
        for shortcut in channelShortcuts {
            shortcut.isEnabled = true
            shortcut.receivesPress = { [weak self] in self?.channelTakesUp ?? false }
        }
    }

    private var channelTakesUp: Bool {
        guard let vm, let video else { return false }
        return overlayModel.transportBarVisible && !overlayModel.panelOverPlayer && overlayModel.focusedControl != nil
            && vm.channelId(orOf: video) != nil && !overlayModel.showsEndScreen(for: vm)
    }

    /// Up always returns from the transport controls, even when AVKit focuses an
    /// unlabeled button or a scrubber narrower than the player.
    private func endScreenTakesVerticalPress(isUp: Bool) -> Bool {
        guard let vm, overlayModel.showsEndScreen(for: vm) else { return false }
        if vm.endScreenPick != nil { return true }
        if overlayModel.transportBarVisible { return isUp }
        return isUp || !vm.leftEndScreenCards
    }

    /// What Select does now, first match: opens the highlighted end card, plays the Up Next
    /// video, skips the segment or goes back to it. Nil leaves the press to AVKit.
    func selectAction() -> (() -> Void)? {
        guard let vm, let state = lastState else { return nil }
        if state.endScreenPick != nil, endScreenTakesPresses {
            return { [weak self] in vm.chooseEndScreenPick { page in self?.actions?.openPage(page) } }
        }
        // AVKit shows the transport bar when the video ends, with the scrubber focused; a
        // focused button, tab or info-panel card keeps Select.
        if state.upNextVideoId != nil, state.endScreenPick == nil, videoOrScrubberFocused {
            return { vm.playUpNextNow() }
        }
        if let button = state.segmentButton, overlayModel.showsSegmentButton(for: vm) {
            return { vm.press(button) }
        }
        return nil
    }

    /// While an info panel or menu is presented, leave it in control. Recheck on
    /// focus changes in case playback ended while the panel was open.
    func updateEndScreenTransport() {
        guard let controller, let state = lastState, controller.presentedViewController == nil else { return }
        let enabled = !state.endScreenOwnsTransport
        guard controller.view.isUserInteractionEnabled != enabled else { return }
        controller.showsPlaybackControls = enabled
        // AVKit hides its controls without telling its delegate.
        if !enabled { overlayModel.transportBarVisible = false }
        controller.view.isUserInteractionEnabled = enabled
    }

    /// Fallback for presses that reach AVKit during a focus transition.
    private var endScreenTakesPresses: Bool {
        guard let vm else { return false }
        return overlayModel.showsEndScreen(for: vm)
            && (!overlayModel.transportBarVisible || videoOrScrubberFocused || vm.endScreenPick != nil)
    }

    /// AVKit labels none of the transport bar's icon buttons; the overlay shows the focused
    /// one's name above it. Wider controls (the info panel's tabs, menu rows) show their own.
    func focusMoved(to view: UIView?) {
        defer { updateReturnItem() }
        overlayModel.panelOverPlayer = controller?.presentedViewController != nil
        updateEndScreenTransport()
        guard let view, let controller, view.isDescendant(of: controller.view) else {
            videoOrScrubberFocused = false
            overlayModel.focusedControl = nil
            return
        }
        videoOrScrubberFocused = view.bounds.width >= controller.view.bounds.width
        if overlayModel.panelOverPlayer { vm?.endScreenPick = nil }
        guard let overlay = controller.contentOverlayView, view.bounds.width <= Self.iconButtonMaxWidth,
            let label = view.accessibilityLabel, !label.isEmpty
        else {
            overlayModel.focusedControl = nil
            return
        }
        overlayModel.focusedControl = TVNativeFocusedControl(
            label: label, frame: view.convert(view.bounds, to: overlay))
    }

    private static let iconButtonMaxWidth: CGFloat = 140
}
