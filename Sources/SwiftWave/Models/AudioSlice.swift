import Foundation

struct AudioSlice: Identifiable {
    let id = UUID()
    let index: Int
    let startTime: Double
    let duration: Double
    let samples: [Float]
    let sampleOffset: Int
    let sampleCount: Int

    var endTime: Double { startTime + duration }

    var label: String {
        "切片 \(index + 1)"
    }

    var timeRange: String {
        "\(formatTime(startTime)) - \(formatTime(endTime))"
    }

    private func formatTime(_ t: Double) -> String {
        if t < 60 {
            return String(format: "%.2fs", t)
        }
        let m = Int(t) / 60
        let s = t - Double(m * 60)
        return String(format: "%d:%05.2f", m, s)
    }
}

struct AudioSlicer {
    let samples: [Float]
    let sampleRate: Int
    let totalDuration: Double

    init(samples: [Float], sampleRate: Int) {
        self.samples = samples
        self.sampleRate = sampleRate
        self.totalDuration = Double(samples.count) / Double(sampleRate)
    }

    func slice(duration: Double) -> [AudioSlice] {
        guard duration > 0, !samples.isEmpty else { return [] }

        let samplesPerSlice = Int(duration * Double(sampleRate))
        var slices: [AudioSlice] = []

        var offset = 0
        var index = 0

        while offset < samples.count {
            let end = min(offset + samplesPerSlice, samples.count)
            let chunk = Array(samples[offset..<end])
            let actualDuration = Double(chunk.count) / Double(sampleRate)

            slices.append(AudioSlice(
                index: index,
                startTime: Double(offset) / Double(sampleRate),
                duration: actualDuration,
                samples: chunk,
                sampleOffset: offset,
                sampleCount: chunk.count
            ))

            offset = end
            index += 1
        }

        return slices
    }
}
