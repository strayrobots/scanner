//
//  SettingsView.swift
//  StrayScanner
//

import SwiftUI

struct SettingsView: View {
    private let onDismiss: () -> Void
    @AppStorage(RecordingSettings.fpsKey) private var preferredFps: Int = RecordingSettings.defaultFps
    @AppStorage(RecordingSettings.use4KKey) private var use4K: Bool = false
    @Environment(\.presentationMode) private var presentationMode

    private let supports4K = RecordingSettings.fourKVideoFormat != nil

    init(onDismiss: @escaping () -> Void = {}) {
        self.onDismiss = onDismiss
    }

    private var selectedFps: Binding<Int> {
        Binding(
            get: { RecordingSettings.effectiveFps(preferredFps: preferredFps, use4K: use4K) },
            set: { preferredFps = $0 }
        )
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Resolution"), footer: Text(resolutionDescription)) {
                    Picker("Resolution", selection: $use4K) {
                        Text("HD").tag(false)
                        Text("4K").tag(true)
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .disabled(!supports4K)
                }
                Section(header: Text("Frame rate")) {
                    Picker("Frame rate", selection: selectedFps) {
                        ForEach(RecordingSettings.availableFps(use4K: use4K), id: \.self) { fps in
                            Text("\(fps) fps").tag(fps)
                        }
                    }
                    .pickerStyle(InlinePickerStyle())
                    .labelsHidden()
                }
            }
            .navigationBarTitle("Settings", displayMode: .inline)
            .navigationBarItems(trailing: Button("Done") {
                presentationMode.wrappedValue.dismiss()
            })
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .onDisappear(perform: onDismiss)
    }

    private var resolutionDescription: String {
        if !supports4K {
            return "4K recording is not supported on this device."
        }
        let format = RecordingSettings.videoFormat(use4K: use4K)
        let size = "\(Int(format.imageResolution.width)) x \(Int(format.imageResolution.height))"
        let aspectRatio = use4K ? "16:9" : "4:3"
        return "\(size) (\(aspectRatio)), up to \(format.framesPerSecond) fps." + (use4K ? " Creates larger files." : "")
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView()
    }
}
