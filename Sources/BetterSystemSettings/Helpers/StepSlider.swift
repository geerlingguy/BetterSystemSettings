import SwiftUI

// Slider that snaps a value to fixed stops.
struct StepSlider: View {
    let title: String
    @Binding var value: Double
    let stops: [Double]
    let low: String
    let high: String

    var body: some View {
        let index = Binding<Double>(
            get: { Double(stops.indices.min { abs(stops[$0] - value) < abs(stops[$1] - value) } ?? 0) },
            set: { value = stops[Int($0.rounded())] }
        )
        Slider(value: index, in: 0...Double(stops.count - 1), step: 1) {
            Text(title)
        } minimumValueLabel: {
            Text(low)
        } maximumValueLabel: {
            Text(high)
        }
    }
}
