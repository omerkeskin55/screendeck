import AppKit
import Carbon.HIToolbox
import DisplayKit

/// Dahili ekrana senkron, göz sağlığı ve "beni kurtar".
extension AppModel {
    func startCare() {
        syncEnabled = store.syncEnabled
        syncOffset = store.syncOffset
        eyeReminderOn = store.eyeReminder
        idleDimOn = store.idleDim
        eyeCare = EyeCare(start: Date(), remind: eyeReminderOn, dimWhenIdle: idleDimOn)
        hotKeys.register(keyCode: kVK_ANSI_0, modifiers: controlKey | optionKey | cmdKey) { [weak self] in self?.rescue() }
        updateCareTimer()
    }

    /// Tek seferlik zamanlayıcı zinciri: bir sonraki uyanma, işin gerektirdiği kadar seyrek planlanır
    /// (boşta 3-10 sn, kısık ekranda 1 sn); hiçbir özellik açık değilse zamanlayıcı hiç kurulmaz.
    /// Toleranslı olduğu için sistem uyanmayı başka işlerle birleştirebilir.
    func updateCareTimer() {
        careTimer?.invalidate()
        careTimer = nil
        let recent = lastSyncChange.map { Date().timeIntervalSince($0) < 30 } ?? false
        guard let interval = careInterval(sync: syncEnabled, syncRecentlyChanged: recent,
                                          eye: eyeReminderOn || idleDimOn, dimmed: !idleSaved.isEmpty) else { return }
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in self?.careTick() }
        timer.tolerance = interval * 0.3
        RunLoop.main.add(timer, forMode: .common)
        careTimer = timer
    }

    private func careTick() {
        if syncEnabled, idleSaved.isEmpty { syncOnce() }
        if eyeReminderOn || idleDimOn || !idleSaved.isEmpty {
            let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
            switch eyeCare.tick(now: Date(), idle: idle) {
            case .remind: showBreakReminder()
            case .dim: dimForIdle()
            case .undim: undimFromIdle()
            case nil: break
            }
        }
        updateCareTimer()
    }

    // MARK: senkron

    func builtInBrightnessPercent() -> Int? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &count)
        guard let id = ids.prefix(Int(count)).first(where: { CGDisplayIsBuiltin($0) != 0 }) else { return nil }
        return (try? BuiltInBackend(displayID: id).read(.brightness))?.current
    }

    private func syncOnce() {
        guard let source = builtInBrightnessPercent(), shouldApplySync(lastSource: lastSyncSource, source: source) else { return }
        lastSyncSource = source
        lastSyncChange = Date()
        for d in displays where !d.isBuiltIn && d.status == .ok && d.supported.contains(.brightness) {
            guard let v = d.values[.brightness] else { continue }
            let target = syncedBrightness(source: source, offset: syncOffset, max: v.max)
            if target != v.current { d.set(.brightness, target) }   // aynı değeri yazmak monitör göstergesini açabilir
        }
    }

    func setSync(_ on: Bool) {
        syncEnabled = on
        store.syncEnabled = on
        lastSyncSource = nil
        if on, let source = builtInBrightnessPercent(),
           let d = displays.first(where: { !$0.isBuiltIn && $0.supported.contains(.brightness) }),
           let v = d.values[.brightness] {
            // Açılırken Dell sıçramasın: mevcut farkı başlangıç kabul et.
            setOffset(learnedOffset(displayValue: v.current, displayMax: v.max, source: source))
        }
        updateCareTimer()
    }

    private func setOffset(_ offset: Int) {
        syncOffset = offset
        store.syncOffset = offset
    }

    /// Senkron açıkken kullanıcı Dell'i elle ayarlarsa fark öğrenilir (otomatik yazmalar bu yoldan geçmez).
    func noteManualBrightness(_ d: DisplayController) {
        guard syncEnabled, !d.isBuiltIn, let v = d.values[.brightness], let source = builtInBrightnessPercent() else { return }
        setOffset(learnedOffset(displayValue: v.current, displayMax: v.max, source: source))
    }

    // MARK: göz sağlığı

    func setEyeReminder(_ on: Bool) {
        eyeReminderOn = on
        store.eyeReminder = on
        eyeCare.remind = on
        updateCareTimer()
    }

    func setIdleDim(_ on: Bool) {
        idleDimOn = on
        store.idleDim = on
        eyeCare.dimWhenIdle = on
        updateCareTimer()   // kısıkken kapatılırsa sonraki tick geri yükler
    }

    private func showBreakReminder() {
        guard let screen = NSScreen.main else { return }
        osd.showText(symbol: "eye", text: "20 saniye uzağa bak", on: screen, seconds: 20)
    }

    /// Boştayken yalnızca harici ekranlar kısılır; dahili ekranı sistem kendisi kısar.
    private func dimForIdle() {
        for d in displays where !d.isBuiltIn && d.status == .ok && d.supported.contains(.brightness) {
            guard let v = d.values[.brightness], idleSaved[d.identity.key] == nil else { continue }
            idleSaved[d.identity.key] = v.current
            d.set(.brightness, Int((Double(v.current) * 0.3).rounded()))
        }
    }

    private func undimFromIdle() {
        for (key, value) in idleSaved {
            displays.first { $0.identity.key == key }?.set(.brightness, value)
        }
        idleSaved = [:]
    }

    // MARK: beni kurtar

    /// Her ekranı okunur bir duruma döndürür, senkronu kapatır ve kayıtlı değerleri de düzeltir
    /// (yoksa uyanınca eski karanlık değer geri yazılır).
    func rescue() {
        if syncEnabled { setSync(false) }
        idleSaved = [:]
        work.async { [weak self] in
            guard let self else { return }
            for d in self.displays where d.status == .unresponsive { d.retry() }
            DispatchQueue.main.async {
                for d in self.displays {
                    let maxes = d.values.mapValues(\.max)
                    for (control, value) in rescueTargets(supported: d.supported, maxes: maxes) {
                        self.userSet(control, value, on: d, showOSD: false)
                    }
                }
                SoftwareDimBackend.restoreAll()
                if let screen = NSScreen.main { self.osd.show(symbol: "lifepreserver", value: 0.7, on: screen) }
            }
        }
    }
}
