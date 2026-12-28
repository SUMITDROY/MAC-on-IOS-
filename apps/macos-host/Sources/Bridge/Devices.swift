import AVFoundation
import CoreAudio
import SwiftUI

@MainActor enum MediaDevices {
  static func choose(_ kind: Input.Kind) -> String {
    let phone = kind == .phoneMic || kind == .phoneCamera
    if kind == .phoneCamera || kind == .macCamera {
      let devices = AVCaptureDevice.DiscoverySession(
        deviceTypes: [.builtInWideAngleCamera, .continuityCamera], mediaType: .video,
        position: .unspecified
      ).devices
      guard
        let camera = devices.first(where: {
          phone ? $0.isContinuityCamera : $0.deviceType == .builtInWideAngleCamera
        })
      else {
        return "Camera unavailable. Check Continuity Camera."
      }
      AVCaptureDevice.userPreferredCamera = camera
      guard AVCaptureDevice.userPreferredCamera?.uniqueID == camera.uniqueID else {
        return "Camera preference failed. Select " + camera.localizedName + " in your Mac app."
      }
      let hint = phone ? " Lock and mount the iPhone for Continuity Camera." : ""
      return "Select " + camera.localizedName + " in your Mac app." + hint
    }
    let system = AudioObjectID(kAudioObjectSystemObject)
    var list = AudioObjectPropertyAddress(
      mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal,
      mElement: kAudioObjectPropertyElementMain)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(system, &list, 0, nil, &size) == 0, size > 0 else {
      return "No audio devices"
    }
    var ids = [AudioDeviceID](repeating: 0, count: Int(size) / 4)
    guard AudioObjectGetPropertyData(system, &list, 0, nil, &size, &ids) == 0 else {
      return "Audio devices unavailable"
    }
    for id in ids {
      var input = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyStreams, mScope: kAudioObjectPropertyScopeInput,
        mElement: kAudioObjectPropertyElementMain)
      guard AudioObjectGetPropertyDataSize(id, &input, 0, nil, &size) == 0, size > 0 else {
        continue
      }
      var name: CFString = "" as CFString
      var addr = AudioObjectPropertyAddress(
        mSelector: kAudioObjectPropertyName, mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)
      size = UInt32(MemoryLayout<CFString>.size)
      let result = withUnsafeMutablePointer(to: &name) {
        AudioObjectGetPropertyData(id, &addr, 0, nil, &size, $0)
      }
      guard result == 0 else { continue }
      var transport: UInt32 = 0
      addr.mSelector = kAudioDevicePropertyTransportType
      size = 4
      guard AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &transport) == 0 else { continue }
      guard
        phone
          ? (transport == kAudioDeviceTransportTypeContinuityCaptureWired
            || transport == kAudioDeviceTransportTypeContinuityCaptureWireless
            || (name as String).localizedCaseInsensitiveContains("iPhone"))
          : transport == kAudioDeviceTransportTypeBuiltIn
      else { continue }
      var selected = id
      addr.mSelector = kAudioHardwarePropertyDefaultInputDevice
      if AudioObjectSetPropertyData(system, &addr, 0, nil, 4, &selected) == 0 {
        var actual = AudioDeviceID(0)
        size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &addr, 0, nil, &size, &actual) == 0,
          actual == id
        else { return "Mac did not confirm the input. Check Sound settings." }
        return "Default input: " + (name as String) + ". Use System Default in your Mac app."
          + (phone ? " Lock the phone for Continuity." : "")
      }
    }
    return "Microphone unavailable. Check Mac Sound settings."
  }
}
