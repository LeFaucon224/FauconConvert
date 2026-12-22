import SwiftUI

/// Dessine la forme d'onde et laisse choisir la partie à garder avec deux
/// poignées. La zone sélectionnée est tracée en bleu, le reste en clair.
struct WaveformTrimView: View {
    let peaks: [Float]
    let duration: Double
    @Binding var trimStart: Double
    @Binding var trimEnd: Double

    private let handleWidth: CGFloat = 6

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let startX = xPosition(for: trimStart, width: width)
            let endX = xPosition(for: trimEnd, width: width)

            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    guard !peaks.isEmpty else { return }
                    let barWidth = size.width / CGFloat(peaks.count)
                    for (index, peak) in peaks.enumerated() {
                        let barTime = duration * Double(index) / Double(max(peaks.count - 1, 1))
                        let isSelected = barTime >= trimStart && barTime <= trimEnd
                        let barHeight = max(3, CGFloat(peak) * size.height)
                        let rect = CGRect(
                            x: CGFloat(index) * barWidth,
                            y: (size.height - barHeight) / 2,
                            width: max(barWidth - 1.5, 1),
                            height: barHeight
                        )
                        context.fill(
                            Path(roundedRect: rect, cornerRadius: 1),
                            with: .color(isSelected ? FCColor.blue : FCColor.fieldBorder)
                        )
                    }
                }

                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(FCColor.blue, lineWidth: 2)
                    .frame(width: max(endX - startX, handleWidth), height: geometry.size.height)
                    .offset(x: startX)

                handle(x: startX, width: width) { newTime in
                    trimStart = max(0, min(newTime, trimEnd - 0.5))
                }
                handle(x: endX, width: width) { newTime in
                    trimEnd = min(duration, max(newTime, trimStart + 0.5))
                }
            }
            .coordinateSpace(name: "waveformTrack")
        }
        .frame(height: 70)
    }

    private func xPosition(for time: Double, width: CGFloat) -> CGFloat {
        guard duration > 0 else { return 0 }
        return width * CGFloat(time / duration)
    }

    private func handle(x: CGFloat, width: CGFloat, onDrag: @escaping (Double) -> Void) -> some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(FCColor.blue)
            .frame(width: handleWidth, height: 70)
            .offset(x: x - handleWidth / 2)
            .contentShape(Rectangle().inset(by: -10))
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("waveformTrack"))
                    .onChanged { value in
                        let clampedX = min(max(0, value.location.x), width)
                        onDrag(duration * Double(clampedX / width))
                    }
            )
    }
}
