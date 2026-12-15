import AppKit
import ApplicationServices
import Carbon.HIToolbox
import DisplayKit

/// Pencere düzeni: ⌃⌥ kısayolları ve ⌘ + sürükle bölgeleri.
extension AppModel {
    func startWindows() {
        windowKeysOn = store.windowKeys
        dragZonesOn = store.dragZones
        edgeSnapOn = store.edgeSnap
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

    func setEdgeSnap(_ on: Bool) {
        edgeSnapOn = on
        store.edgeSnap = on
        applyDragZones()
    }

    func setZoneLayout(_ layout: ZoneLayout) {
        zoneLayout = layout
        store.zoneLayout = layout
        dragZones.layout = layout
    }

    private func applyDragZones() {
        dragZones.layout = zoneLayout
        dragZones.commandZonesOn = dragZonesOn
        dragZones.edgeSnapOn = edgeSnapOn
        dragZones.apply()
    }

    private func applyWindowKeys() {
        hotKeys.unregister(windowKeyIDs)
        windowKeyIDs = []
        shortcutConflicts = []
        guard windowKeysOn else { return }
        for shortcut in WindowShortcut.all {
            let run: () -> Void = { [weak self] in
                switch shortcut.action {
                case .snap(let s): self?.snap(s)
                case .display(let forward): self?.moveToDisplay(forward: forward)
                }
            }
            if let id = hotKeys.register(keyCode: shortcut.keyCode, modifiers: shortcut.modifiers, action: run) {
                windowKeyIDs.append(id)
            } else {
                // Başka bir uygulama (ya da macOS) bu kısayolu önceden almış.
                shortcutConflicts.append(shortcut.label)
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
