import Foundation
import IOKit.hid

// reads the hinge sensor ("las") straight from the SPU HID device
final class LidSensor {
    private let mgr: IOHIDManager
    private let dev: IOHIDDevice

    private init(mgr: IOHIDManager, dev: IOHIDDevice) {
        self.mgr = mgr
        self.dev = dev
    }

    static func open() -> LidSensor? {
        let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let match: [String: Any] = [
            kIOHIDVendorIDKey: 0x05AC,
            kIOHIDPrimaryUsagePageKey: 0x20,   // sensors
            kIOHIDPrimaryUsageKey: 0x8A,       // lid angle
        ]
        IOHIDManagerSetDeviceMatching(mgr, match as CFDictionary)
        _ = IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))

        guard let devs = IOHIDManagerCopyDevices(mgr) as? Set<IOHIDDevice> else { return nil }
        // pick whichever one actually gives a sane reading
        for d in devs where read(d) != nil {
            return LidSensor(mgr: mgr, dev: d)
        }
        return nil
    }

    // feature report 1 = [id, lo, hi] in whole degrees
    static func read(_ d: IOHIDDevice) -> Int? {
        var buf = [UInt8](repeating: 0, count: 8)
        var len = CFIndex(buf.count)
        let r = IOHIDDeviceGetReport(d, kIOHIDReportTypeFeature, 1, &buf, &len)
        guard r == kIOReturnSuccess, len >= 3 else { return nil }
        let a = Int(buf[1]) | (Int(buf[2]) << 8)
        return a > 200 ? nil : a
    }

    func read() -> Int? { LidSensor.read(dev) }
}
