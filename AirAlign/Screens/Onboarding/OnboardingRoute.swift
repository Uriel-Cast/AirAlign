// Where the sound goes, and the system's own way to bring the AirPods to this iPhone.

import AVKit
import SwiftUI

enum BluetoothOutput {
    /// Whether sound leaves through Bluetooth right now.
    static var isActive: Bool {
        let bluetooth: [AVAudioSession.Port] = [.bluetoothA2DP, .bluetoothHFP, .bluetoothLE]
        return AVAudioSession.sharedInstance().currentRoute.outputs.contains { bluetooth.contains($0.portType) }
    }
}

/// Opens the system's list of outputs. AirPods playing elsewhere move here.
struct RoutePickerButton: View {
    var body: some View {
        Label("Bring my AirPods here", systemImage: "airpods.gen3")
            .appFont(.button)
            .frame(maxWidth: .infinity, minHeight: 56)
            .glassEffect(.regular.interactive(), in: .capsule)
            .overlay { SystemRoutePicker() }
    }
}

/// The system picker, stretched and invisible over the label.
private struct SystemRoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.tintColor = .clear
        picker.activeTintColor = .clear
        picker.prioritizesVideoDevices = false
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
