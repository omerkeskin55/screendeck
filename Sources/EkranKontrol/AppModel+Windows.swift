import AppKit
import ApplicationServices
import Carbon.HIToolbox
import DisplayKit

/// Pencere düzeni: ⌃⌥ kısayolları ve ⌘ + sürükle bölgeleri.
extension AppModel {
    func startWindows() {
        windowKeysOn = store.windowKeys
        dragZonesOn = store.dragZones
        zoneLayout = store.zoneLayout
        applyWindowKeys()
        applyDragZones()
    }

    func setWindowKeys(_ on: Bool) {
        windowKeysOn = on
        store.windowKeys = on
        applyWindowKeys()
    }

    func setDragZones(_ on: Bool) {
        dragZonesOn = on
        store.dragZones = on
        applyDragZones()
    }

    func setZoneLayout(_ layout: ZoneLayout) {
        zoneLayout = layout
        store.zoneLayout = layout
        dragZones.layout = layout
    }

    private func applyDragZones() {
        dragZones.layout = zoneLayout
        if dragZonesOn { dragZones.start() } else { dragZones.stop() }
    }

    private func applyWindowKeys() {
        hotKeys.unregister(windowKeyIDs)
        windowKeyIDs = []
        guard windowKeysOn else { return }
        let ctrlOpt = controlKey | optionKey
        let table: [(Int, Snap)] = [
            (kVK_LeftArrow, .leftHalf), (kVK_RightArrow, .rightHalf), (kVK_UpArrow, .topHalf), (kVK_DownArrow, .bottomHalf),
            (kVK_ANSI_U, .topLeft), (kVK_ANSI_I, .topRight), (kVK_ANSI_J, .bottomLeft), (kVK_ANSI_K, .bottomRight),
            (kVK_ANSI_D, .leftThird), (kVK_ANSI_F, .centerThird), (kVK_ANSI_G, .rightThird),
            (kVK_ANSI_E, .leftTwoThirds), (kVK_ANSI_T, .rightTwoThirds),
            (kVK_Return, .maximize), (kVK_ANSI_C, .center),
        ]
        for (code, snap) in table {
            if let id = hotKeys.register(keyCode: code, modifiers: ctrlOpt, action: { [weak self] in self?.snap(snap) }) {
                windowKeyIDs.append(id)
            }
        }
        for (code, forward) in [(kVK_RightArrow, true), (kVK_LeftArrow, false)] {
            if let id = hotKeys.register(keyCode: code, modifiers: ctrlOpt | cmdKey,
                                         action: { [weak self] in self?.moveToDisplay(forward: forward) }) {
                windowKeyIDs.append(id)
            }
        }
    }

    private func snap(_ s: Snap) {
        guard AXIsProcessTrusted(), let window = WindowMover.focusedWindow(),
              let frame = WindowMover.frame(of: window), let screen = WindowMover.screen(for: frame) else { return }
        WindowMover.setFrame(window, windowFrame(for: s, in: screen.area))
    }

    private func moveToDisplay(forward: Bool) {
        guard AXIsProcessTrusted(), let window = WindowMover.focusedWindow(),
              let frame = WindowMover.frame(of: window), let current = WindowMover.screen(for: frame) else { return }
        let screens = WindowMover.screens()
        let keys = forward ? screens.map(\.key) : screens.map(\.key).reversed()
        guard let nextKey = nextDisplayKey(after: current.key, keys: Array(keys)),
              let next = screens.first(where: { $0.key == nextKey }) else { return }
        WindowMover.setFrame(window, relocated(frame, from: current.area, to: next.area))
    }
}
