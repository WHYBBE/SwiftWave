import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var fileInfo: WaveFileInfo?
    @State private var errorMessage: String?
    @State private var isDragging = false
    @State private var showFileImporter = false
    @State private var selectedTab = 0

    var body: some View {
        VStack(spacing: 0) {
            if let info = fileInfo {
                loadedView(info: info)
            } else {
                dropZoneView
            }

            if let error = errorMessage {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                    Text(error)
                        .font(.system(size: 11))
                        .foregroundColor(.red)
                    Spacer()
                    Button("清除") { errorMessage = nil }
                        .buttonStyle(.borderless)
                        .font(.system(size: 10))
                }
                .padding(8)
                .background(Color.red.opacity(0.08))
            }
        }
        .frame(minWidth: 700, minHeight: 500)
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [UTType(filenameExtension: "wav")!],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first { loadFile(from: url) }
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $isDragging) { providers in
            guard let provider = providers.first else { return false }
            provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { data, _ in
                guard let data = data as? Data, let urlString = String(data: data, encoding: .utf8),
                      let url = URL(string: urlString) else { return }
                let ext = url.pathExtension.lowercased()
                guard ext == "wav" else {
                    DispatchQueue.main.async { errorMessage = "请选择 .wav 文件" }
                    return
                }
                DispatchQueue.main.async { loadFile(from: url) }
            }
            return true
        }
    }

    private func loadedView(info: WaveFileInfo) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "waveform.path")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.accentColor)
                Text("WAVE 文件可视化")
                    .font(.system(size: 18, weight: .bold))
                Spacer()
                Button(action: { showFileImporter = true }) {
                    HStack(spacing: 4) {
                        Image(systemName: "folder")
                        Text("打开文件")
                    }
                    .font(.system(size: 12))
                }
                .buttonStyle(.borderless)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color(nsColor: .windowBackgroundColor))

            Picker("视图", selection: $selectedTab) {
                Text("文件头 Header").tag(0)
                Text("波形数据 Waveform").tag(1)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 4)

            ScrollView {
                switch selectedTab {
                case 0:
                    headerView(info: info)
                case 1:
                    WaveformView(
                        samples: info.samples,
                        sampleRate: info.sampleRate,
                        numChannels: info.numChannels,
                        bitsPerSample: info.bitsPerSample,
                        dataSize: info.dataSize,
                        numSamples: info.numSamples
                    )
                    .padding(12)
                default:
                    EmptyView()
                }
            }
        }
    }

    private func headerView(info: WaveFileInfo) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            structureDiagram(info: info)

            HeaderSectionView(
                title: "RIFF 文件头 (12 bytes)",
                icon: "doc.header",
                color: .blue,
                fields: info.headerFields
            )

            HeaderSectionView(
                title: "fmt 格式块 (\(info.fmtChunk.size + 8) bytes)",
                icon: "slider.horizontal.3",
                color: .green,
                fields: info.fmtChunk.fields
            )

            HeaderSectionView(
                title: "data 数据块头 (8 bytes)",
                icon: "waveform",
                color: .orange,
                fields: info.dataChunkInfo.fields
            )

            if !info.extraChunks.isEmpty {
                ForEach(info.extraChunks) { chunk in
                    HeaderSectionView(
                        title: "额外块: \(chunk.idString) (\(chunk.size + 8) bytes)",
                        icon: "questionmark.folder",
                        color: .purple,
                        fields: chunk.fields
                    )
                }
            }

            summaryCard(info: info)
        }
        .padding(16)
    }

    private func structureDiagram(info: WaveFileInfo) -> some View {
        let fmtSize = info.fmtChunk.size + 8
        let dataSize = info.dataChunkInfo.size + 8
        let totalBytes = computeChunkSize(bytes: info.headerFields[1].rawBytes) + 8
        let totalStr = ByteCountFormatter.string(fromByteCount: Int64(totalBytes), countStyle: .file)

        return VStack(alignment: .leading, spacing: 6) {
            Text("WAVE 文件结构")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.primary)

            HStack(spacing: 2) {
                StructureBlock(label: "RIFF Header", size: "12B", color: .blue)
                StructureBlock(label: "fmt Chunk", size: "\(fmtSize)B", color: .green)
                StructureBlock(label: "data Chunk", size: "\(dataSize)B", color: .orange)
            }

            Label("总大小: \(totalStr)", systemImage: "info.circle")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(.secondary)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.05)))
    }

    private func computeChunkSize(bytes: [UInt8]) -> UInt32 {
        var result: UInt32 = 0
        for (i, byte) in bytes.enumerated() {
            result |= UInt32(byte) << (i * 8)
        }
        return result
    }

    private func summaryCard(info: WaveFileInfo) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("音频摘要")
                .font(.system(size: 13, weight: .bold))

            let duration = Double(info.numSamples) / Double(info.sampleRate)
            let formatName = info.audioFormat == 1 ? "PCM" : info.audioFormat == 3 ? "IEEE Float" : "Other"

            HStack(spacing: 16) {
                SummaryItem(label: "格式", value: formatName)
                SummaryItem(label: "声道", value: "\(info.numChannels)ch")
                SummaryItem(label: "采样率", value: "\(info.sampleRate)Hz")
                SummaryItem(label: "位深", value: "\(info.bitsPerSample)bit")
                SummaryItem(label: "时长", value: String(format: "%.2fs", duration))
                SummaryItem(label: "字节率", value: "\(info.byteRate) B/s")
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.05)))
    }

    private var dropZoneView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 56))
                .foregroundColor(isDragging ? .accentColor : .gray.opacity(0.5))

            Text("SwiftWave")
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(.primary)

            Text("WAVE 文件二进制可视化工具")
                .font(.system(size: 14))
                .foregroundColor(.secondary)

            VStack(spacing: 8) {
                Text("拖放 .wav 文件到此处")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)

                Text("或")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary.opacity(0.6))

                Button(action: { showFileImporter = true }) {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.badge.plus")
                        Text("选择 WAV 文件")
                    }
                    .font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("支持格式:")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                Text("• PCM (8/16/24/32-bit) • IEEE Float 32-bit")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary.opacity(0.7))
            }
            .padding(.top, 8)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8, 4]))
                .foregroundColor(isDragging ? .accentColor : .gray.opacity(0.3))
                .padding(24)
        )
        .padding(32)
    }

    private func loadFile(from url: URL) {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }

        guard let data = try? Data(contentsOf: url) else {
            errorMessage = "无法读取文件"
            return
        }

        let parser = WaveFileParser(data: data)
        do {
            let info = try parser.parse()
            fileInfo = info
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct StructureBlock: View {
    let label: String
    let size: String
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.white)
            Text(size)
                .font(.system(size: 8, design: .monospaced))
                .foregroundColor(.white.opacity(0.8))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(color)
        .cornerRadius(4)
    }
}

struct SummaryItem: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.system(size: 9))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
        }
    }
}
