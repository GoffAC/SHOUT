//
//  WaveformView.swift
//  SHOUT
//
//  Animated bar-graph waveform driven by live RMS samples from AudioRecorder.
//

internal import SwiftUI

struct WaveformView: View {
    /// Rolling buffer of RMS values (0.0–1.0), newest at the end.
    let samples: [Float]

    var barColor: Color = .white
    var barCount: Int = 40
    var minBarHeight: CGFloat = 3

    var body: some View {
        Canvas { context, size in
            let count = min(samples.count, barCount)
            guard count > 0 else { return }

            let spacing: CGFloat = 2
            let barWidth = (size.width - spacing * CGFloat(count - 1)) / CGFloat(count)
            let maxBarHeight = size.height

            // Draw the most recent `barCount` samples
            let displaySamples = samples.suffix(count)

            for (index, sample) in displaySamples.enumerated() {
                let barHeight = max(minBarHeight, CGFloat(sample) * maxBarHeight)
                let x = CGFloat(index) * (barWidth + spacing)
                let y = (size.height - barHeight) / 2

                let rect = CGRect(x: x, y: y, width: barWidth, height: barHeight)
                let path = Path(roundedRect: rect, cornerRadius: barWidth / 2)
                context.fill(path, with: .color(barColor))
            }
        }
        .animation(.linear(duration: 0.05), value: samples.last ?? 0)
    }
}

#Preview {
    WaveformView(samples: (0..<40).map { _ in Float.random(in: 0.05...0.8) })
        .frame(width: 200, height: 40)
        .background(Color.black)
        .padding()
}
