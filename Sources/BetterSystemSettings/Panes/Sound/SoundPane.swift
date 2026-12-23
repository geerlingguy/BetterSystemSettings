import AppKit
import CoreAudio
import SwiftUI

extension Pane {
    static let sound = Pane(
        id: "sound", title: "Sound", symbol: "speaker.wave.2.fill", color: .pink, category: .hardware,
        searchTerms: [
            "Volume", "Output", "Input", "Microphone", "Speakers", "Mute", "Balance", "Alert sound", "Sound effects",
        ],
        content: { AnyView(SoundPane()) }
    )
}

struct SoundPane: View {
    // Bumped every second and after each write so the form re-reads the devices.
    @ViewState private var refresh = 0
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private static let soundsFolder = "/System/Library/Sounds"
    private static let alertSounds = ((try? FileManager.default.contentsOfDirectory(atPath: soundsFolder)) ?? [])
        .filter { $0.hasSuffix(".aiff") }
        .map { String($0.dropLast(5)) }
        .sorted()

    var body: some View {
        let _ = refresh
        let output = Audio.defaultDevice(input: false)
        Form {
            Section("Output") {
                devicePicker(tr("Output device"), input: false)
                level(tr("Output volume"), Audio.volume, input: false, onRelease: Self.playVolumeFeedback)
                Toggle("Mute", isOn: Binding(
                    get: { Audio.get(output, kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput, default: UInt32(0)) != 0 },
                    set: {
                        Audio.set(output, kAudioDevicePropertyMute, kAudioObjectPropertyScopeOutput, UInt32($0 ? 1 : 0))
                        refresh += 1
                    }
                ))
                balance
            }
            Section("Input") {
                devicePicker(tr("Input device"), input: true)
                level(tr("Input volume"), Audio.volume, input: true)
            }
            Section("Sound Effects") {
                Picker("Alert sound", selection: alertSound) {
                    ForEach(Self.alertSounds, id: \.self) { Text($0).tag($0) }
                }
                Slider(value: pref("com.apple.sound.beep.volume", 1.0), in: 0...1) {
                    Text("Alert volume")
                } onEditingChanged: { editing in
                    if !editing { playAlertSound() }
                }
                Toggle("Play user interface sound effects", isOn: flag("com.apple.sound.uiaudio.enabled", 1))
                Toggle("Play feedback when volume is changed", isOn: flag("com.apple.sound.beep.feedback", 0))
            }
        }
        .formStyle(.grouped)
        .onReceive(timer) { _ in refresh += 1 }
    }

    @ViewBuilder
    private func devicePicker(_ title: String, input: Bool) -> some View {
        let devices = Audio.devices(input: input)
        if devices.isEmpty {
            LabeledContent(title, value: tr("None"))
        } else {
            devicePicker(title, devices, input: input)
        }
    }

    private func devicePicker(_ title: String, _ devices: [AudioDevice], input: Bool) -> some View {
        Picker(title, selection: Binding(
            get: { Audio.defaultDevice(input: input) },
            set: {
                Audio.setDefaultDevice($0, input: input)
                refresh += 1
            }
        )) {
            ForEach(devices) { Text($0.name).tag($0.id) }
        }
    }

    // Slider for a 0-1 device property; disabled when the device doesn't offer it.
    private func level(
        _ title: String, _ selector: AudioObjectPropertySelector, input: Bool, low: String = "", high: String = "",
        onRelease: @escaping () -> Void = {}
    ) -> some View {
        let device = Audio.defaultDevice(input: input)
        let scope = Audio.scope(input: input)
        return Slider(value: Binding<Double>(
            get: { Double(Audio.get(device, selector, scope, default: Float32(0))) },
            set: {
                Audio.set(device, selector, scope, Float32($0))
                refresh += 1
            }
        ), in: 0...1) {
            Text(title)
        } minimumValueLabel: {
            Text(low)
        } maximumValueLabel: {
            Text(high)
        } onEditingChanged: { editing in
            if !editing { onRelease() }
        }
        .disabled(!Audio.has(device, selector, scope))
    }

    // Mono outputs have no balance, so the slider rests at the center and is disabled.
    private var balance: some View {
        let device = Audio.defaultDevice(input: false)
        let scope = Audio.scope(input: false)
        let available = Audio.has(device, Audio.balance, scope)
        return LabeledContent("Balance") {
            HStack {
                Text("Left")
                Slider(value: Binding<Double>(
                    get: { available ? Double(Audio.get(device, Audio.balance, scope, default: Float32(0.5))) : 0.5 },
                    set: {
                        // Snaps to the center when close to it.
                        Audio.set(device, Audio.balance, scope, Float32(abs($0 - 0.5) < 0.03 ? 0.5 : $0))
                        refresh += 1
                    }
                ), in: 0...1)
                .labelsHidden()
                // Balance has no "amount", so the track stays plain on both sides of the thumb.
                .tint(.clear)
                // Center mark, drawn behind the track.
                .background { Rectangle().fill(.secondary).frame(width: 2, height: 14) }
                Text("Right")
            }
            .foregroundStyle(.secondary)
            .font(.callout)
        }
        .disabled(!available)
        .opacity(available ? 1 : 0.4)
    }

    // The sound macOS plays when the volume keys are pressed.
    private static func playVolumeFeedback() {
        let path = "/System/Library/LoginPlugins/BezelServices.loginPlugin/Contents/Resources/volume.aiff"
        if NSSound(contentsOfFile: path, byReference: true)?.play() != true { NSSound.beep() }
    }

    // Plays the chosen alert sound at the alert volume.
    private func playAlertSound() {
        let path = Defaults.value("com.apple.sound.beep.sound", Defaults.global, default: "\(Self.soundsFolder)/Tink.aiff")
        let sound = NSSound(contentsOfFile: path, byReference: true)
        sound?.volume = Float(Defaults.value("com.apple.sound.beep.volume", Defaults.global, default: 1.0))
        sound?.play()
    }

    private var alertSound: Binding<String> {
        let path = pref("com.apple.sound.beep.sound", "\(Self.soundsFolder)/Tink.aiff")
        return Binding(
            get: { URL(fileURLWithPath: path.wrappedValue).deletingPathExtension().lastPathComponent },
            set: {
                path.wrappedValue = "\(Self.soundsFolder)/\($0).aiff"
                NSSound(contentsOfFile: path.wrappedValue, byReference: true)?.play()
            }
        )
    }

    private func pref<T>(_ key: String, _ fallback: T) -> Binding<T> {
        Defaults.binding(key, Defaults.global, default: fallback) { refresh += 1 }
    }

    // These keys store 0 or 1 instead of a boolean.
    private func flag(_ key: String, _ fallback: Int) -> Binding<Bool> {
        let stored = pref(key, fallback)
        return Binding(get: { stored.wrappedValue != 0 }, set: { stored.wrappedValue = $0 ? 1 : 0 })
    }
}
