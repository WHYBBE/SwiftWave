import SwiftUI

struct SliceRow: View {
    let slice: AudioSlice
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 8) {
            MiniWaveformThumbnail(samples: slice.samples)
                .frame(width: 60, height: 32)

            VStack(alignment: .leading, spacing: 1) {
                Text(slice.label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(isSelected ? .accentColor : .primary)
                Text(slice.timeRange)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(.secondary)
                Text("\(slice.sampleCount) samples")
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundColor(.secondary.opacity(0.7))
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(.secondary.opacity(0.4))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected ? Color.accentColor.opacity(0.1) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isSelected ? Color.accentColor.opacity(0.4) : Color.clear, lineWidth: 1)
        )
    }
}

struct MiniWaveformThumbnail: View {
    let samples: [Float]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let midY = h / 2
            let scale = (h / 2) * 0.85

            let dp = downsample(samples, targetCount: Int(w))

            var strokePath = Path()
            strokePath.move(to: CGPoint(x: 0, y: midY - CGFloat(dp[0]) * scale))
            for i in 1..<dp.count {
                let x = CGFloat(i) * (w / CGFloat(max(dp.count - 1, 1)))
                let y = midY - CGFloat(dp[i]) * scale
                strokePath.addLine(to: CGPoint(x: x, y: y))
            }
            ctx.stroke(strokePath, with: .color(.accentColor.opacity(0.6)), lineWidth: 0.8)

            var fillPath = Path()
            fillPath.move(to: CGPoint(x: 0, y: midY - CGFloat(dp[0]) * scale))
            for i in 1..<dp.count {
                let x = CGFloat(i) * (w / CGFloat(max(dp.count - 1, 1)))
                let y = midY - CGFloat(dp[i]) * scale
                fillPath.addLine(to: CGPoint(x: x, y: y))
            }
            fillPath.addLine(to: CGPoint(x: w, y: midY))
            fillPath.addLine(to: CGPoint(x: 0, y: midY))
            fillPath.closeSubpath()
            ctx.fill(fillPath, with: .color(.accentColor.opacity(0.1)))
        }
        .background(RoundedRectangle(cornerRadius: 3).fill(Color.black.opacity(0.04)))
        .clipShape(RoundedRectangle(cornerRadius: 3))
    }

    private func downsample(_ samples: [Float], targetCount: Int) -> [Float] {
        guard samples.count > targetCount, targetCount > 0 else {
            return samples.isEmpty ? [0, 0] : samples
        }
        let step = max(samples.count / targetCount, 1)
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
            if end - i > 1 { result.append(mx) }
        }
        return result.isEmpty ? [0, 0] : result
    }
}
