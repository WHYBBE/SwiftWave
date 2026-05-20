import SwiftUI

enum WaveformDisplayMode: String, CaseIterable {
    case full = "完整波形"
    case slice = "切片视图"
}

struct WaveformView: View {
    let samples: [Float]
    let sampleRate: Int
    let numChannels: Int
    let bitsPerSample: Int
    let dataSize: Int
    let numSamples: Int
    let totalDuration: Double

    @State private var displayMode: WaveformDisplayMode = .full
    @State private var sliceDuration: Double = 5.0
    @State private var selectedSliceIndex: Int? = nil

    @State private var zoomScale: CGFloat = 1.0
    @State private var cursorX: CGFloat? = nil

    private var sliceCount: Int {
        guard sliceDuration > 0, totalDuration > 0 else { return 0 }
        return Int(ceil(totalDuration / sliceDuration))
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            if displayMode == .slice {
                sliceModeContent
            } else {
                fullModeContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Picker("模式", selection: $displayMode) {
                ForEach(WaveformDisplayMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(width: 180)

            Spacer()

            InfoBadge(label: "采样率", value: "\(sampleRate) Hz", color: .blue)
            InfoBadge(label: "声道", value: numChannels == 1 ? "Mono" : "Stereo", color: .green)
            InfoBadge(label: "位深", value: "\(bitsPerSample) bit", color: .orange)
            InfoBadge(label: "时长", value: formatTime(totalDuration), color: .purple)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var fullModeContent: some View {
        VStack(spacing: 0) {
            SimpleWaveformCanvas(samples: samples)
                .frame(maxWidth: .infinity)
                .frame(height: 200)
            TimelineBar(duration: totalDuration)
            zoomControls
            Spacer()
        }
    }

    private var sliceModeContent: some View {
        VStack(spacing: 0) {
            sliceConfigBar
            HStack(spacing: 0) {
                sliceListPanel
                    .frame(width: 220)

                Divider()

                selectedSliceView
            }
        }
    }

    private var sliceConfigBar: some View {
        HStack(spacing: 8) {
            Text("切片时长:")
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            let presets: [(String, Double)] = [
                ("1s", 1.0), ("2s", 2.0), ("5s", 5.0),
                ("10s", 10.0), ("30s", 30.0), ("60s", 60.0)
            ]
            ForEach(presets, id: \.1) { label, val in
                Button(label) { sliceDuration = val; selectedSliceIndex = nil }
                    .font(.system(size: 10, weight: sliceDuration == val ? .bold : .regular, design: .monospaced))
                    .buttonStyle(.borderless)
                    .foregroundColor(sliceDuration == val ? .accentColor : .secondary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 3)
                        .fill(sliceDuration == val ? Color.accentColor.opacity(0.12) : Color.clear))
            }

            TextField("秒", value: $sliceDuration, format: .number)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 10, design: .monospaced))
                .frame(width: 50)
                .onChange(of: sliceDuration) { _ in selectedSliceIndex = nil }

            Text("共 \(sliceCount) 个切片")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(.secondary)

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.5))
    }

    private var sliceListPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("切片列表")
                .font(.system(size: 12, weight: .bold))
                .padding(.horizontal, 8)
                .padding(.top, 6)

            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(0..<sliceCount, id: \.self) { idx in
                        sliceRow(for: idx)
                    }
                }
                .padding(4)
            }
        }
    }

    private func sliceRow(for idx: Int) -> some View {
        let start = Double(idx) * sliceDuration
        let end = min(start + sliceDuration, totalDuration)
        let isSelected = selectedSliceIndex == idx

        return HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text("切片 \(idx + 1)")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(isSelected ? .accentColor : .primary)
                Text("\(formatTime(start)) - \(formatTime(end))")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: isSelected ? "waveform" : "chevron.right")
                .font(.system(size: 8))
                .foregroundColor(isSelected ? .accentColor : .secondary.opacity(0.4))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .frame(minHeight: 32)
        .background(RoundedRectangle(cornerRadius: 4)
            .fill(isSelected ? Color.accentColor.opacity(0.1) : Color.clear))
        .overlay(RoundedRectangle(cornerRadius: 4)
            .stroke(isSelected ? Color.accentColor.opacity(0.3) : Color.gray.opacity(0.15), lineWidth: 0.5))
        .contentShape(Rectangle())
        .onTapGesture { selectedSliceIndex = idx }
    }

    private var selectedSliceView: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let idx = selectedSliceIndex {
                let start = Double(idx) * sliceDuration
                let end = min(start + sliceDuration, totalDuration)
                let sliceSamples = samplesForSlice(index: idx)

                HStack(spacing: 8) {
                    Image(systemName: "scissors").foregroundColor(.accentColor)
                    Text("切片 \(idx + 1) / \(sliceCount)")
                        .font(.system(size: 12, weight: .semibold))
                    Text("\(formatTime(start)) - \(formatTime(end))")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(Color.accentColor.opacity(0.04))

                SimpleWaveformCanvas(samples: sliceSamples)
                    .frame(height: 180)

                TimelineBar(duration: end - start)
            } else {
                Spacer()
                Text("选择左侧切片查看波形")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                Spacer()
            }
            zoomControls
        }
    }

    private func samplesForSlice(index: Int) -> [Float] {
        guard !samples.isEmpty, numSamples > 0 else { return [] }
        let samplesPerSlice = Int(sliceDuration * Double(sampleRate))
        let sliceStartInFile = index * samplesPerSlice
        let sliceEndInFile = min(sliceStartInFile + samplesPerSlice, numSamples)
        guard sliceStartInFile < numSamples else { return [] }

        let step = max(numSamples / samples.count, 1)
        let arrStart = sliceStartInFile / step
        let arrEnd = min(sliceEndInFile / step + 1, samples.count)
        guard arrStart < samples.count else { return [] }
        return Array(samples[arrStart..<arrEnd])
    }

    private var zoomControls: some View {
        HStack(spacing: 12) {
            Text("缩放: \(String(format: "%.1f", zoomScale))x")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(.secondary)
            Slider(value: $zoomScale, in: 1.0...50.0)
                .frame(maxWidth: 200)
            Button("重置") { zoomScale = 1.0; cursorX = nil }
                .font(.system(size: 10))
                .buttonStyle(.borderless)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    private func formatTime(_ t: Double) -> String {
        if t < 1.0 { return String(format: "%.3fs", t) }
        if t < 60.0 { return String(format: "%.2fs", t) }
        let m = Int(t) / 60
        let s = t - Double(m * 60)
        return String(format: "%d:%05.2f", m, s)
    }
}

struct SimpleWaveformCanvas: View {
    let samples: [Float]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let midY = h / 2

            var gridPath = Path()
            gridPath.move(to: CGPoint(x: 0, y: midY))
            gridPath.addLine(to: CGPoint(x: w, y: midY))
            ctx.stroke(gridPath, with: .color(.gray.opacity(0.3)), lineWidth: 0.5)

            var borderPath = Path()
            borderPath.move(to: CGPoint(x: 0, y: h * 0.05))
            borderPath.addLine(to: CGPoint(x: w, y: h * 0.05))
            borderPath.move(to: CGPoint(x: 0, y: h * 0.95))
            borderPath.addLine(to: CGPoint(x: w, y: h * 0.95))
            ctx.stroke(borderPath, with: .color(.gray.opacity(0.15)), lineWidth: 0.5)

            guard !samples.isEmpty else { return }

            let dp = downsample(samples, pixelCount: Int(w))
            let stepX = w / CGFloat(max(dp.count - 1, 1))
            let scale = midY * 0.9

            var strokePath = Path()
            strokePath.move(to: CGPoint(x: 0, y: midY - CGFloat(dp[0]) * scale))
            for i in 1..<dp.count {
                strokePath.addLine(to: CGPoint(x: CGFloat(i) * stepX, y: midY - CGFloat(dp[i]) * scale))
            }
            ctx.stroke(strokePath, with: .color(.accentColor.opacity(0.8)), lineWidth: 1)

            var fillPath = Path()
            fillPath.move(to: CGPoint(x: 0, y: midY - CGFloat(dp[0]) * scale))
            for i in 1..<dp.count {
                fillPath.addLine(to: CGPoint(x: CGFloat(i) * stepX, y: midY - CGFloat(dp[i]) * scale))
            }
            fillPath.addLine(to: CGPoint(x: w, y: midY))
            fillPath.addLine(to: CGPoint(x: 0, y: midY))
            fillPath.closeSubpath()
            ctx.fill(fillPath, with: .color(.accentColor.opacity(0.08)))
        }
        .background(Color.black.opacity(0.02))
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private func downsample(_ samples: [Float], pixelCount: Int) -> [Float] {
        guard samples.count > pixelCount, pixelCount > 0 else {
            return samples.isEmpty ? [0, 0] : samples
        }
        let step = max(samples.count / pixelCount, 1)
        var result: [Float] = []
        for i in stride(from: 0, to: samples.count, by: step) {
            let end = min(i + step, samples.count)
            var mn: Float = 1.0
            var mx: Float = -1.0
            for j in i..<end {
                mn = min(mn, samples[j])
                mx = max(mx, samples[j])
            }
            result.append(mn)
            result.append(mx)
        }
        return result.isEmpty ? [0, 0] : result
    }
}

struct TimelineBar: View {
    let duration: Double

    var body: some View {
        HStack(spacing: 0) {
            let tickCount = max(Int(duration / tickInterval), 2)
            ForEach(0..<tickCount, id: \.self) { i in
                let t = duration * Double(i) / Double(tickCount)
                VStack(alignment: .leading, spacing: 1) {
                    Rectangle().fill(Color.secondary).frame(width: 1, height: 3)
                    Text(formatTime(t)).font(.system(size: 7, design: .monospaced)).foregroundColor(.secondary)
                }
                Spacer()
            }
            VStack(alignment: .trailing, spacing: 1) {
                Rectangle().fill(Color.secondary).frame(width: 1, height: 3)
                Text(formatTime(duration)).font(.system(size: 7, design: .monospaced)).foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 16)
    }

    private var tickInterval: Double {
        if duration < 1.0 { return 0.1 }
        if duration < 10.0 { return 1.0 }
        if duration < 60.0 { return 5.0 }
        if duration < 300.0 { return 30.0 }
        return 60.0
    }

    private func formatTime(_ t: Double) -> String {
        if t < 1.0 { return String(format: "%.2fs", t) }
        if t < 60.0 { return String(format: "%.1fs", t) }
        let m = Int(t) / 60
        let s = t - Double(m * 60)
        return String(format: "%d:%04.1f", m, s)
    }
}

struct InfoBadge: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text(label).font(.system(size: 8)).foregroundColor(.secondary)
            Text(value).font(.system(size: 9, weight: .medium, design: .monospaced)).foregroundColor(.primary)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 2)
        .background(color.opacity(0.08))
        .cornerRadius(3)
    }
}
