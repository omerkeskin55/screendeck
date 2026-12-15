import AppKit
import CoreGraphics

/// Ekran yapılandırması ve uyanma olaylarını dinler.
final class SystemEvents {
    private let onDisplaysChanged: () -> Void
    private let onWake: () -> Void
    private var debounce: DispatchWorkItem?

    init(onDisplaysChanged: @escaping () -> Void, onWake: @escaping () -> Void) {
        self.onDisplaysChanged = onDisplaysChanged
        self.onWake = onWake
        CGDisplayRegisterReconfigurationCallback({ _, flags, userInfo in
            guard let userInfo, !flags.contains(.beginConfigurationFlag) else { return }
            Unmanaged<SystemEvents>.fromOpaque(userInfo).takeUnretainedValue().displaysReconfigured()
        }, Unmanaged.passUnretained(self).toOpaque())
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in self?.onWake() }
    }

    private func displaysReconfigured() {
        // Takma/çıkarma sırasında art arda gelen olayları tek bir işleme indir.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.debounce?.cancel()
            let item = DispatchWorkItem { [weak self] in self?.onDisplaysChanged() }
            self.debounce = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: item)
        }
    }
}
