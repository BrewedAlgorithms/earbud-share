import CoreAudio
import Foundation

struct OutputDevice: Identifiable, Equatable {
    let id: AudioDeviceID
    let uid: String
    let name: String
    let transport: UInt32

    var isBluetooth: Bool {
        transport == kAudioDeviceTransportTypeBluetooth
            || transport == kAudioDeviceTransportTypeBluetoothLE
    }
}

enum RoutingError: LocalizedError {
    case coreAudio(String, OSStatus)
    case devicesUnavailable
    case selectedDeviceDisconnected
    case outputNotReady

    var errorDescription: String? {
        switch self {
        case let .coreAudio(operation, status):
            "Couldn’t \(operation). Core Audio error \(status)."
        case .devicesUnavailable:
            "Connect and select at least two Bluetooth audio devices."
        case .selectedDeviceDisconnected:
            "A selected device disconnected. Reconnect it, then start sharing again."
        case .outputNotReady:
            "macOS couldn’t start every selected output. Check that each device can play sound on its own, then try again."
        }
    }
}

enum AudioRouting {
    private static let system = AudioObjectID(kAudioObjectSystemObject)

    private static func address(
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: scope,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private static func check(_ status: OSStatus, _ operation: String) throws {
        guard status == noErr else { throw RoutingError.coreAudio(operation, status) }
    }

    private static func integer(
        _ id: AudioObjectID, _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) throws -> UInt32 {
        var property = address(selector, scope: scope)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        try check(AudioObjectGetPropertyData(id, &property, 0, nil, &size, &value),
                  "read the audio device")
        return value
    }

    private static func stringProperty(
        _ id: AudioObjectID, _ selector: AudioObjectPropertySelector
    ) -> String? {
        var property = address(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout.size(ofValue: value))
        guard AudioObjectGetPropertyData(id, &property, 0, nil, &size, &value) == noErr else {
            return nil
        }
        return value.map { $0.takeRetainedValue() as String }
    }

    private static func objectIDs(
        _ id: AudioObjectID, _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) throws -> [AudioObjectID] {
        var property = address(selector, scope: scope)
        var size: UInt32 = 0
        try check(AudioObjectGetPropertyDataSize(id, &property, 0, nil, &size),
                  "read the audio device list")
        let stride = UInt32(MemoryLayout<AudioObjectID>.stride)
        var ids = [AudioObjectID](repeating: 0, count: Int(size / stride))
        guard !ids.isEmpty else { return [] }

        let status = ids.withUnsafeMutableBufferPointer { buffer in
            AudioObjectGetPropertyData(id, &property, 0, nil, &size, buffer.baseAddress!)
        }
        try check(status, "read the audio device list")
        return Array(ids.prefix(Int(size / stride)))
    }

    static func outputs() throws -> [OutputDevice] {
        try objectIDs(system, kAudioHardwarePropertyDevices).compactMap { id in
            let scope = kAudioDevicePropertyScopeOutput
            guard
                (try? integer(id, kAudioDevicePropertyDeviceIsAlive)) == 1,
                let streams = try? objectIDs(id, kAudioDevicePropertyStreams, scope: scope),
                !streams.isEmpty,
                let uid = stringProperty(id, kAudioDevicePropertyDeviceUID),
                let name = stringProperty(id, kAudioObjectPropertyName)
            else { return nil }

            let transport = (try? integer(id, kAudioDevicePropertyTransportType)) ?? 0
            return OutputDevice(id: id, uid: uid, name: name, transport: transport)
        }
    }

    static func defaultOutput() throws -> AudioDeviceID {
        try integer(system, kAudioHardwarePropertyDefaultOutputDevice)
    }

    static func setDefaultOutput(_ id: AudioDeviceID) throws {
        var property = address(kAudioHardwarePropertyDefaultOutputDevice)
        var value = id
        try check(AudioObjectSetPropertyData(
            system, &property, 0, nil, UInt32(MemoryLayout.size(ofValue: value)), &value
        ), "switch the Mac’s sound output")
    }

    static func createSharedOutput(_ devices: [OutputDevice]) throws -> AudioDeviceID {
        guard devices.count >= 2, let primary = devices.first else {
            throw RoutingError.devicesUnavailable
        }
        let subdevices: [[String: Any]] = devices.map { device in
            [
                kAudioSubDeviceUIDKey: device.uid,
                kAudioSubDeviceDriftCompensationKey: device.uid == primary.uid ? 0 : 1
            ]
        }
        let configuration: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Earbud Share",
            kAudioAggregateDeviceUIDKey: "local.earbudshare." + UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: primary.uid,
            kAudioAggregateDeviceSubDeviceListKey: subdevices,
            kAudioAggregateDeviceIsStackedKey: 1
        ]

        var id = AudioDeviceID(kAudioObjectUnknown)
        try check(AudioHardwareCreateAggregateDevice(configuration as CFDictionary, &id),
                  "create the shared audio output")
        return id
    }

    static func activeSubdevices(of id: AudioDeviceID) throws -> [AudioDeviceID] {
        try objectIDs(id, kAudioAggregateDevicePropertyActiveSubDeviceList)
    }

    static func hasDefaultOutputCapability(_ id: AudioDeviceID) -> Bool {
        (try? integer(id, kAudioDevicePropertyDeviceCanBeDefaultDevice,
                      scope: kAudioDevicePropertyScopeOutput)) == 1
    }

    static func destroySharedOutput(_ id: AudioDeviceID) throws {
        let status = AudioHardwareDestroyAggregateDevice(id)
        if status != kAudioHardwareBadObjectError && status != kAudioHardwareBadDeviceError {
            try check(status, "remove the shared audio output")
        }
    }
}
