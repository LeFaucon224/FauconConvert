import SwiftUI

/// Dessine la forme d'onde et laisse choisir la partie à garder avec deux
/// poignées. La zone sélectionnée est tracée en bleu, le reste en clair.
struct WaveformTrimView: View {
    let peaks: [Float]
    let duration: Double
    @Binding var trimStart: Double
    @Binding var trimEnd: Double

    private let handleWidth: CGFloat = 14
    private let handleOvershoot: CGFloat = 6

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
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

                // Assombrit les parties qui seront coupées, pour bien distinguer
                // la section gardée même quand la forme d'onde est plate.
                if startX > 0 {
                    Rectangle()
                        .fill(Color.black.opacity(0.35))
                        .frame(width: startX, height: height)
                }
                if endX < width {
                    Rectangle()
                        .fill(Color.black.opacity(0.35))
                        .frame(width: width - endX, height: height)
                        .offset(x: endX)
                }

                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(FCColor.blue, lineWidth: 2)
                    .frame(width: max(endX - startX, handleWidth), height: height)
                    .offset(x: startX)

                handle(x: startX, trackHeight: height, width: width, label: "Début de la partie gardée", time: trimStart) { newTime in
                    trimStart = max(0, min(newTime, trimEnd - 0.5))
                }
                handle(x: endX, trackHeight: height, width: width, label: "Fin de la partie gardée", time: trimEnd) { newTime in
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

    /// Poignée bien visible (blanche, bordée de bleu, dépassant du bandeau)
    /// pour qu'on puisse la repérer et la saisir n'importe où sur la piste.
    /// Réglable aussi au clavier avec VoiceOver (flèches haut/bas).
    private func handle(
        x: CGFloat,
        trackHeight: CGFloat,
        width: CGFloat,
        label: String,
        time: Double,
        onDrag: @escaping (Double) -> Void
    ) -> some View {
        let step = max(duration / 100, 0.1)
        return RoundedRectangle(cornerRadius: 4)
            .fill(Color.white)
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(FCColor.blue, lineWidth: 2))
            .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
            .frame(width: handleWidth, height: trackHeight + handleOvershoot * 2)
            .offset(x: x - handleWidth / 2, y: -handleOvershoot)
            .contentShape(Rectangle().inset(by: -12))
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("waveformTrack"))
                    .onChanged { value in
                        let clampedX = min(max(0, value.location.x), width)
                        onDrag(duration * Double(clampedX / width))
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue(TimecodeFormatter.string(from: time))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: onDrag(time + step)
                case .decrement: onDrag(time - step)
                @unknown default: break
                }
            }
    }
}
