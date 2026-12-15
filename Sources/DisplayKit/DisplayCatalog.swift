import AppKit
import CoreGraphics

public enum DisplayCatalog {
    /// Bağlı ekranları bulur, her birine yeteneklerine uygun arka uçları bağlar ve değerlerini okur.
    /// Engelleyebilir (DDC okumaları); arka plan kuyruğunda çağrılmalı.
    public static func discover(makeScheduler: () -> Scheduler = { DispatchScheduler() }) -> [DisplayController] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        CGGetOnlineDisplayList(16, &ids, &count)
        let displays = Array(ids.prefix(Int(count)))
        let externals = displays.filter { CGDisplayIsBuiltin($0) == 0 }
        let services = IOAVServiceTransport.externalServices()
        // Birden fazla harici ekranda doğru servis eşleştirilemez; yanlış ekrana yazmaktansa DDC kapalı kalır.
        let ddcTransport: DDCTransport? = (externals.count == 1 && services.count == 1) ? services[0] : nil

        return displays.map { id in
            let builtIn = CGDisplayIsBuiltin(id) != 0
            var backends: [DisplayBackend] = []
            if builtIn {
                backends.append(BuiltInBackend(displayID: id))
            } else if let transport = ddcTransport {
                backends.append(DDCBackend(device: DDCDevice(transport: transport)))
            }
            backends.append(SoftwareDimBackend(displayID: id))
            let identity = DisplayIdentity(vendor: CGDisplayVendorNumber(id), model: CGDisplayModelNumber(id),
                                           serial: CGDisplaySerialNumber(id))
            let controller = DisplayController(identity: identity, name: name(of: id), isBuiltIn: builtIn,
                                               backends: backends, scheduler: makeScheduler())
            controller.refresh()
            return controller
        }
    }

    private static func name(of id: CGDirectDisplayID) -> String {
        let screen = NSScreen.screens.first {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == id
        }
        return screen?.localizedName ?? "Ekran \(id)"
    }
}
