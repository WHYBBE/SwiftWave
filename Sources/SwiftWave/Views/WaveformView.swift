import SwiftUI

struct WaveformView: View {
    let samples: [Float]
    let sampleRate: Int
    let numChannels: Int
    let bitsPerSample: Int
    let dataSize: Int
    let numSamples: Int

    @State private var zoomScale: CGFloat = 1.0
    @State private var panOffset: CGFloat = 0.0
    @State private var dragOffset: CGFloat = 0.0
    @State private var cursorX: CGFloat? = nil

    private let minHeight: CGFloat = 120
    private let maxHeight: CGFloat = 200

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            infoBar
            waveformCanvas
            timelineBar
            controlsBar
        }
    }

    private var infoBar: some View {
        HStack(spacing: 12) {
            InfoBadge(label: "采样率", value: "\(sampleRate) Hz", color: .blue)
            InfoBadge(label: "声道", value: numChannels == 1 ? "Mono" : "Stereo", color: .green)
            InfoBadge(label: "位深", value: "\(bitsPerSample) bit", color: .orange)
            InfoBadge(label: "数据大小", value: ByteCountFormatter.string(fromByteCount: Int64(dataSize), countStyle: .file), color: .purple)
            InfoBadge(label: "采样数", value: "\(numSamples)", color: .red)
            Spacer()
            if let cx = cursorX, cursorX != nil {
                let sampleIdx = cursorToSampleIndex(cx)
                let time = Double(sampleIdx) / Double(sampleRate)
                Text("⏱ \(String(format: "%.4f", time))s | Sample #\(sampleIdx)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var waveformCanvas: some View {
        GeometryReader { geo in
            let canvasWidth = geo.size.width
            let canvasHeight = geo.size.height

            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.black.opacity(0.02))

                gridLines(canvasWidth: canvasWidth, canvasHeight: canvasHeight)

                if !samples.isEmpty {
                    let displaySamples = getDisplaySamples(canvasWidth: canvasWidth)
                    Path { path in
                        let midY = canvasHeight / 2
                        let stepX = canvasWidth / CGFloat(max(displaySamples.count - 1, 1))
                        let scale = (canvasHeight / 2) * 0.9

                        path.move(to: CGPoint(x: 0, y: midY - CGFloat(displaySamples[0]) * scale))
                        for i in 1..<displaySamples.count {
                            let x = CGFloat(i) * stepX
                            let y = midY - CGFloat(displaySamples[i]) * scale
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                    .stroke(Color.accentColor.opacity(0.8), lineWidth: 1)

                    Path { path in
                        let midY = canvasHeight / 2
                        let stepX = canvasWidth / CGFloat(max(displaySamples.count - 1, 1))
                        let scale = (canvasHeight / 2) * 0.9

                        path.move(to: CGPoint(x: 0, y: midY - CGFloat(displaySamples[0]) * scale))
                        for i in 1..<displaySamples.count {
                            let x = CGFloat(i) * stepX
                            let y = midY - CGFloat(displaySamples[i]) * scale
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                        path.addLine(to: CGPoint(x: canvasWidth, y: midY))
                        path.addLine(to: CGPoint(x: 0, y: midY))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            colors: [Color.accentColor.opacity(0.15), Color.accentColor.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )

                    Path { path in
                        let midY = canvasHeight / 2
                        let stepX = canvasWidth / CGFloat(max(displaySamples.count - 1, 1))
                        let scale = (canvasHeight / 2) * 0.9

                        path.move(to: CGPoint(x: 0, y: midY - CGFloat(displaySamples[0]) * scale))
                        for i in 1..<displaySamples.count {
                            let x = CGFloat(i) * stepX
                            let y = midY - CGFloat(displaySamples[i]) * scale
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                        path.addLine(to: CGPoint(x: canvasWidth, y: midY))
                        path.addLine(to: CGPoint(x: 0, y: midY))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            colors: [Color.accentColor.opacity(0.15), Color.accentColor.opacity(0.02)],
                            startPoint: .bottom,
                            endPoint: .center
                        )
                    )
                }

                if let cx = cursorX {
                    Path { path in
                        path.move(to: CGPoint(x: cx, y: 0))
                        path.addLine(to: CGPoint(x: cx, y: canvasHeight))
                    }
                    .stroke(Color.red.opacity(0.6), lineWidth: 1)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        cursorX = value.location.x
                        if value.translation.width != 0 {
                            dragOffset = value.translation.width / zoomScale
                        }
                    }
            )
            .gesture(
                MagnificationGesture()
                    .onChanged { value in
                        let newScale = zoomScale * value
                        zoomScale = min(max(newScale, 1.0), 50.0)
                    }
            )
        }
        .frame(minHeight: minHeight, maxHeight: maxHeight)
    }

    private var timelineBar: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let totalDuration = Double(numSamples) / Double(sampleRate)
            let tickCount = Int(width / 80)
            HStack(spacing: 0) {
                ForEach(0..<max(tickCount, 1), id: \.self) { i in
                    let t = totalDuration * Double(i) / Double(tickCount)
                    VStack(alignment: .leading, spacing: 1) {
                        Rectangle()
                            .fill(Color.secondary)
                            .frame(width: 1, height: 4)
                        Text(formatTime(t))
                            .font(.system(size: 8, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
                VStack(alignment: .trailing, spacing: 1) {
                    Rectangle()
                        .fill(Color.secondary)
                        .frame(width: 1, height: 4)
                    Text(formatTime(totalDuration))
                        .font(.system(size: 8, design: .monospaced))
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 8)
        }
        .frame(height: 20)
    }

    private var controlsBar: some View {
        HStack(spacing: 12) {
            Text("缩放: \(String(format: "%.1f", zoomScale))x")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(.secondary)

            Slider(value: $zoomScale, in: 1.0...50.0)
                .frame(maxWidth: 200)

            Button("重置") {
                withAnimation {
                    zoomScale = 1.0
                    panOffset = 0.0
                    dragOffset = 0.0
                    cursorX = nil
                }
            }
            .font(.system(size: 10))
            .buttonStyle(.borderless)

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    private func gridLines(canvasWidth: CGFloat, canvasHeight: CGFloat) -> some View {
        ZStack {
            Path { path in
                let midY = canvasHeight / 2
                path.move(to: CGPoint(x: 0, y: midY))
                path.addLine(to: CGPoint(x: canvasWidth, y: midY))
            }
            .stroke(Color.gray.opacity(0.3), lineWidth: 0.5)

            Path { path in
                let midY = canvasHeight / 2
                path.move(to: CGPoint(x: 0, y: midY - canvasHeight * 0.45))
                path.addLine(to: CGPoint(x: canvasWidth, y: midY - canvasHeight * 0.45))
                path.move(to: CGPoint(x: 0, y: midY + canvasHeight * 0.45))
                path.addLine(to: CGPoint(x: canvasWidth, y: midY + canvasHeight * 0.45))
            }
            .stroke(Color.gray.opacity(0.15), lineWidth: 0.5)

            VStack(alignment: .leading, spacing: 0) {
                Spacer()
                Text("+1.0")
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundColor(.secondary.opacity(0.5))
                Spacer()
                Text(" 0.0")
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundColor(.secondary.opacity(0.5))
                Spacer()
                Text("-1.0")
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundColor(.secondary.opacity(0.5))
                Spacer()
            }
            .padding(.leading, 2)
        }
    }

    private func getDisplaySamples(canvasWidth: CGFloat) -> [Float] {
        let total = samples.count
        let visibleCount = max(Int(CGFloat(total) / zoomScale), 200)
        let offset = max(0, min(Int(dragOffset) % total, total - visibleCount))
        let adjustedOffset = ((offset % total) + total) % total
        let end = min(adjustedOffset + visibleCount, total)

        let range = samples[adjustedOffset..<end]

        let pixelCount = Int(canvasWidth)
        let samplesPerPixel = max(range.count / pixelCount, 1)

        var result: [Float] = []
        for i in stride(from: 0, to: range.count, by: samplesPerPixel) {
            let chunkEnd = min(i + samplesPerPixel, range.count)
            var mn: Float = 1.0
            var mx: Float = -1.0
            for j in i..<chunkEnd {
                mn = min(mn, range[j])
                mx = max(mx, range[j])
            }
            result.append(mn)
            result.append(mx)
        }
        return result
    }

    private func cursorToSampleIndex(_ cx: CGFloat) -> Int {
        let fraction = cx / 300.0
        let visibleCount = max(Int(Double(samples.count) / Double(zoomScale)), 200)
        let offset = max(0, min(Int(dragOffset) % samples.count, samples.count - visibleCount))
        return offset + Int(Double(visibleCount) * fraction)
    }

    private func formatTime(_ t: Double) -> String {
        if t < 1.0 {
            return String(format: "%.3fs", t)
        } else if t < 60.0 {
            return String(format: "%.2fs", t)
        } else {
            let m = Int(t) / 60
            let s = t - Double(m * 60)
            return String(format: "%d:%05.2f", m, s)
        }
    }
}

struct InfoBadge: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 9))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(.primary)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(color.opacity(0.08))
        .cornerRadius(4)
    }
}
