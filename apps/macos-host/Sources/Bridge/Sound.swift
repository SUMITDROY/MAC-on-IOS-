import CoreAudio
import Foundation
import ScreenCaptureKit
import WebRTC

@MainActor final class SpeakerRoute {
  private var saved: (AudioDeviceID, UInt32)?
  private func muteAddress() -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(
      mSelector: kAudioDevicePropertyMute, mScope: kAudioObjectPropertyScopeOutput,
      mElement: kAudioObjectPropertyElementMain)
  }
  func redirect() -> Bool {
    if saved != nil { return true }
    var device = AudioDeviceID()
    var size: UInt32 = 4
    var mute: UInt32 = 0
    var address = AudioObjectPropertyAddress(
      mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal,
      mElement: kAudioObjectPropertyElementMain)
    guard
      AudioObjectGetPropertyData(
        AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == 0
    else { return false }
    var property = muteAddress()
    guard AudioObjectGetPropertyData(device, &property, 0, nil, &size, &mute) == 0 else {
      return false
    }
    var on: UInt32 = 1
    guard AudioObjectSetPropertyData(device, &property, 0, nil, size, &on) == 0 else {
      return false
    }
    saved = (device, mute)
    return true
  }
  func restore() {
    guard let (device, original) = saved else { return }
    var previous = original
    var property = muteAddress()
    _ = AudioObjectSetPropertyData(device, &property, 0, nil, 4, &previous)
    saved = nil
  }
}

final class SoundOutput: NSObject, SCStreamOutput {
  let channel: RTCDataChannel
  init(_ channel: RTCDataChannel) { self.channel = channel }
  func stream(
    _ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType
  ) {
    guard type == .audio, channel.readyState == .open, channel.bufferedAmount < 16384,
      let format = sample.formatDescription?.audioStreamBasicDescription,
      format.mChannelsPerFrame == 1, format.mSampleRate == 48000,
      format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
      let block = sample.dataBuffer
    else { return }
    let n = CMBlockBufferGetDataLength(block)
    guard n > 0, n <= 16384 else { return }
    var data = Data(count: n)
    let result = data.withUnsafeMutableBytes { buf in
      CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: n, destination: buf.baseAddress!)
    }
    if result == 0 { channel.sendData(RTCDataBuffer(data: data, isBinary: true)) }
  }
}
