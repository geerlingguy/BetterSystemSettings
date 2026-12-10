import CoreAudio

struct AudioDevice: Identifiable, Hashable {
    let id: AudioDeviceID
    let name: String
}

// Thin wrapper over CoreAudio device properties.
enum Audio {
    static let system = AudioObjectID(kAudioObjectSystemObject)
    // 'vmvc' and 'vmbc': device-wide volume and balance across all channels.
    static let volume: AudioObjectPropertySelector = 0x766D_7663
    static let balance: AudioObjectPropertySelector = 0x766D_6263

    static func scope(input: Bool) -> AudioObjectPropertyScope {
        input ? kAudioObjectPropertyScopeInput : kAudioObjectPropertyScopeOutput
    }

    private static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    static func has(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope) -> Bool {
        var address = address(selector, scope)
        return AudioObjectHasProperty(object, &address)
    }

    static func get<T>(
        _ object: AudioObjectID, _ selector: AudioObjectPropertySelector,
        _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal, default fallback: T
    ) -> T {
        var address = address(selector, scope)
        var value = fallback
        var size = UInt32(MemoryLayout<T>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr else { return fallback }
        return value
    }

    static func set<T>(
        _ object: AudioObjectID, _ selector: AudioObjectPropertySelector,
        _ scope: AudioObjectPropertyScope, _ value: T
    ) {
        var address = address(selector, scope)
        var value = value
        AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(MemoryLayout<T>.size), &value)
    }

    static func devices(input: Bool) -> [AudioDevice] {
        var address = address(kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal)
        var size: UInt32 = 0
        AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size)
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids)
        return ids.filter { hasStreams($0, input: input) }.map { AudioDevice(id: $0, name: name($0)) }
    }

    private static func hasStreams(_ device: AudioDeviceID, input: Bool) -> Bool {
        var address = address(kAudioDevicePropertyStreams, scope(input: input))
        var size: UInt32 = 0
        AudioObjectGetPropertyDataSize(device, &address, 0, nil, &size)
        return size > 0
    }

    private static func name(_ device: AudioDeviceID) -> String {
        let name = get(device, kAudioObjectPropertyName, default: nil as Unmanaged<CFString>?)
        return name.map { $0.takeRetainedValue() as String } ?? tr("Unknown")
    }

    private static func defaultSelector(input: Bool) -> AudioObjectPropertySelector {
        input ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice
    }

    static func defaultDevice(input: Bool) -> AudioDeviceID {
        get(system, defaultSelector(input: input), default: AudioDeviceID(0))
    }

    static func setDefaultDevice(_ device: AudioDeviceID, input: Bool) {
        set(system, defaultSelector(input: input), kAudioObjectPropertyScopeGlobal, device)
    }
}
