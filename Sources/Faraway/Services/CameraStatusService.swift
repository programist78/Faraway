import CoreMediaIO
import Foundation

final class CameraStatusService {
    func currentStatus() async -> CameraStatus {
        await Task.detached(priority: .utility) {
            Self.readCameraStatus()
        }.value
    }

    private static func readCameraStatus() -> CameraStatus {
        var deviceAddress = CMIOObjectPropertyAddress(
            mSelector: CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices),
            mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain)
        )
        var dataSize: UInt32 = 0
        let systemObject = CMIOObjectID(kCMIOObjectSystemObject)

        guard CMIOObjectGetPropertyDataSize(
            systemObject,
            &deviceAddress,
            0,
            nil,
            &dataSize
        ) == noErr else {
            return .unknown
        }

        let count = Int(dataSize) / MemoryLayout<CMIOObjectID>.size
        guard count > 0 else { return .inactive }

        var devices = Array(repeating: CMIOObjectID(), count: count)
        let readDevicesResult = devices.withUnsafeMutableBytes { buffer in
            CMIOObjectGetPropertyData(
                systemObject,
                &deviceAddress,
                0,
                nil,
                dataSize,
                &dataSize,
                buffer.baseAddress!
            )
        }
        guard readDevicesResult == noErr else { return .unknown }

        var readableDeviceFound = false
        for device in devices {
            var runningAddress = CMIOObjectPropertyAddress(
                mSelector: CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere),
                mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
                mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain)
            )
            var running: UInt32 = 0
            var runningSize = UInt32(MemoryLayout<UInt32>.size)
            let result = withUnsafeMutablePointer(to: &running) { pointer in
                CMIOObjectGetPropertyData(
                    device,
                    &runningAddress,
                    0,
                    nil,
                    runningSize,
                    &runningSize,
                    pointer
                )
            }

            if result == noErr {
                readableDeviceFound = true
                if running != 0 { return .active }
            }
        }

        return readableDeviceFound ? .inactive : .unknown
    }
}
