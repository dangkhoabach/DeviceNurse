import Foundation

/// The temperature sensors of a Mac with Apple silicon. The functions are exported by IOKit but
/// not in its headers, so they are looked up while running: on a macOS without them there is no
/// reading, instead of an app that does not start.
struct ThermalSensors {
    typealias Reading = (name: String, celsius: Double)

    /// A sensor that is asleep or not fitted reports 0 or nonsense.
    static let plausible = 1.0...150.0

    private typealias CreateClient = @convention(c) (CFAllocator?) -> Unmanaged<AnyObject>?
    private typealias SetMatching = @convention(c) (AnyObject?, CFDictionary?) -> Int32
    private typealias CopyServices = @convention(c) (AnyObject?) -> Unmanaged<CFArray>?
    private typealias CopyProperty = @convention(c) (AnyObject?, CFString) -> Unmanaged<CFTypeRef>?
    private typealias CopyEvent = @convention(c) (AnyObject?, Int64, Int32, Int64) -> Unmanaged<AnyObject>?
    private typealias FloatValue = @convention(c) (AnyObject?, Int32) -> Double

    /// The services borrow this client's connection, so it has to outlive them.
    private let client: AnyObject
    private let services: [AnyObject]
    private let copyProperty: CopyProperty
    private let copyEvent: CopyEvent
    private let floatValue: FloatValue

    init?() {
        guard let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY) else { return nil }
        func symbol<T>(_ name: String, as type: T.Type) -> T? { dlsym(handle, name).map { unsafeBitCast($0, to: type) } }
        guard let create = symbol("IOHIDEventSystemClientCreate", as: CreateClient.self),
              let setMatching = symbol("IOHIDEventSystemClientSetMatching", as: SetMatching.self),
              let copyServices = symbol("IOHIDEventSystemClientCopyServices", as: CopyServices.self),
              let copyProperty = symbol("IOHIDServiceClientCopyProperty", as: CopyProperty.self),
              let copyEvent = symbol("IOHIDServiceClientCopyEvent", as: CopyEvent.self),
              let floatValue = symbol("IOHIDEventGetFloatValue", as: FloatValue.self),
              let client = create(kCFAllocatorDefault)?.takeRetainedValue()
        else { return nil }
        // Apple's own page of usages, "temperature sensor".
        _ = setMatching(client, ["PrimaryUsagePage": 0xFF00, "PrimaryUsage": 5] as CFDictionary)
        self.client = client
        self.services = copyServices(client)?.takeRetainedValue() as? [AnyObject] ?? []
        self.copyProperty = copyProperty
        self.copyEvent = copyEvent
        self.floatValue = floatValue
    }

    func sample() -> [Reading] {
        let temperature: Int64 = 15
        return services.compactMap { service in
            guard let event = copyEvent(service, temperature, 0, 0)?.takeRetainedValue() else { return nil }
            let celsius = floatValue(event, Int32(temperature << 16))
            guard Self.plausible.contains(celsius) else { return nil }
            return (copyProperty(service, "Product" as CFString)?.takeRetainedValue() as? String ?? "", celsius)
        }
    }
}
