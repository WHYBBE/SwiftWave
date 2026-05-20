import Foundation

struct WaveHeaderField: Identifiable {
    let id = UUID()
    let offset: Int
    let name: String
    let size: Int
    let rawBytes: [UInt8]
    let value: String
    let description: String
    let byteDescriptions: [String]
}

struct WaveSubChunk: Identifiable {
    let id = UUID()
    let idString: String
    let size: Int
    let offset: Int
    let fields: [WaveHeaderField]
}

struct WaveFileInfo {
    let headerFields: [WaveHeaderField]
    let fmtChunk: WaveSubChunk
    let dataChunkInfo: WaveSubChunk
    let samples: [Float]
    let sampleRate: Int
    let numChannels: Int
    let bitsPerSample: Int
    let audioFormat: Int
    let byteRate: Int
    let blockAlign: Int
    let dataSize: Int
    let numSamples: Int
    let extraChunks: [WaveSubChunk]
}

enum WaveParseError: LocalizedError {
    case fileTooSmall
    case notRIFF
    case notWAVE
    case noFmtChunk
    case noDataChunk
    case unsupportedFormat

    var errorDescription: String? {
        switch self {
        case .fileTooSmall: return "File is too small to be a WAV file"
        case .notRIFF: return "Not a RIFF file"
        case .notWAVE: return "Not a WAVE file"
        case .noFmtChunk: return "No fmt chunk found"
        case .noDataChunk: return "No data chunk found"
        case .unsupportedFormat: return "Unsupported audio format"
        }
    }
}

class WaveFileParser {
    private var data: Data
    private var pos: Int = 0

    init(data: Data) {
        self.data = data
    }

    private func readBytes(_ count: Int) -> [UInt8] {
        let end = min(pos + count, data.count)
        let bytes = [UInt8](data[pos..<end])
        pos = end
        return bytes
    }

    private func readUInt16() -> UInt16 {
        let b = readBytes(2)
        return UInt16(b[0]) | (UInt16(b[1]) << 8)
    }

    private func readUInt32() -> UInt32 {
        let b = readBytes(4)
        return UInt32(b[0]) | (UInt32(b[1]) << 8) | (UInt32(b[2]) << 16) | (UInt32(b[3]) << 24)
    }

    private func readString(_ count: Int) -> String {
        let b = readBytes(count)
        return String(bytes: b, encoding: .ascii) ?? ""
    }

    private func byteHexDescriptions(_ bytes: [UInt8], endian: String = "Little-Endian") -> [String] {
        bytes.enumerated().map { i, byte in
            "\(endian) byte \(i): 0x\(String(format: "%02X", byte)) (\(byte))"
        }
    }

    private func decodeRIFFField(offset: Int, name: String, size: Int, rawBytes: [UInt8], description: String) -> WaveHeaderField {
        let value: String
        var byteDescs: [String] = []

        switch name {
        case "ChunkID":
            value = String(bytes: rawBytes, encoding: .ascii) ?? ""
            byteDescs = rawBytes.enumerated().map { i, b in
                "Byte \(i): '\(UnicodeScalar(b))' (0x\(String(format: "%02X", b))) — ASCII字符，组成\"RIFF\"标识"
            }
        case "Format":
            value = String(bytes: rawBytes, encoding: .ascii) ?? ""
            byteDescs = rawBytes.enumerated().map { i, b in
                "Byte \(i): '\(UnicodeScalar(b))' (0x\(String(format: "%02X", b))) — ASCII字符，组成\"WAVE\"标识"
            }
        case "ChunkSize":
            let v = UInt32(rawBytes[0]) | (UInt32(rawBytes[1]) << 8) | (UInt32(rawBytes[2]) << 16) | (UInt32(rawBytes[3]) << 24)
            value = "\(v) (0x\(String(format: "%08X", v)))"
            byteDescs = rawBytes.enumerated().map { i, b in
                "Byte \(i): 0x\(String(format: "%02X", b)) (\(b)) — \(i == 0 ? "最低有效字节(LSB)" : i == 3 ? "最高有效字节(MSB)" : "第\(i)字节")"
            }
        case "Subchunk1ID", "Subchunk2ID":
            value = String(bytes: rawBytes, encoding: .ascii) ?? ""
            let label = name == "Subchunk1ID" ? "fmt " : "data"
            byteDescs = rawBytes.enumerated().map { i, b in
                "Byte \(i): '\(UnicodeScalar(b))' (0x\(String(format: "%02X", b))) — 组成\"\(label)\"子块标识"
            }
        case "Subchunk1Size", "Subchunk2Size":
            let v = UInt32(rawBytes[0]) | (UInt32(rawBytes[1]) << 8) | (UInt32(rawBytes[2]) << 16) | (UInt32(rawBytes[3]) << 24)
            value = "\(v) bytes (0x\(String(format: "%08X", v)))"
            byteDescs = rawBytes.enumerated().map { i, b in
                "Byte \(i): 0x\(String(format: "%02X", b)) (\(b)) — \(i == 0 ? "LSB" : i == 3 ? "MSB" : "第\(i)字节")"
            }
        case "AudioFormat":
            let v = UInt16(rawBytes[0]) | (UInt16(rawBytes[1]) << 8)
            let formatName: String
            switch v {
            case 1: formatName = "PCM (脉冲编码调制)"
            case 3: formatName = "IEEE Float"
            case 6: formatName = "A-law"
            case 7: formatName = "μ-law"
            case 0xFFFE: formatName = "Extensible"
            default: formatName = "未知格式"
            }
            value = "\(v) — \(formatName)"
            byteDescs = rawBytes.enumerated().map { i, b in
                "Byte \(i): 0x\(String(format: "%02X", b)) (\(b)) — \(i == 0 ? "LSB" : "MSB")"
            }
        case "NumChannels":
            let v = UInt16(rawBytes[0]) | (UInt16(rawBytes[1]) << 8)
            let chDesc = v == 1 ? "单声道(Mono)" : v == 2 ? "立体声(Stereo)" : "\(v)声道"
            value = "\(v) — \(chDesc)"
            byteDescs = rawBytes.enumerated().map { i, b in
                "Byte \(i): 0x\(String(format: "%02X", b)) (\(b)) — \(i == 0 ? "LSB" : "MSB")"
            }
        case "SampleRate":
            let v = UInt32(rawBytes[0]) | (UInt32(rawBytes[1]) << 8) | (UInt32(rawBytes[2]) << 16) | (UInt32(rawBytes[3]) << 24)
            value = "\(v) Hz"
            byteDescs = rawBytes.enumerated().map { i, b in
                "Byte \(i): 0x\(String(format: "%02X", b)) (\(b)) — \(i == 0 ? "LSB" : i == 3 ? "MSB" : "第\(i)字节")"
            }
        case "ByteRate":
            let v = UInt32(rawBytes[0]) | (UInt32(rawBytes[1]) << 8) | (UInt32(rawBytes[2]) << 16) | (UInt32(rawBytes[3]) << 24)
            value = "\(v) bytes/sec = \(v/1024) KB/s"
            byteDescs = rawBytes.enumerated().map { i, b in
                "Byte \(i): 0x\(String(format: "%02X", b)) (\(b)) — \(i == 0 ? "LSB" : i == 3 ? "MSB" : "第\(i)字节")"
            }
        case "BlockAlign":
            let v = UInt16(rawBytes[0]) | (UInt16(rawBytes[1]) << 8)
            value = "\(v) bytes — 每个采样块大小 = NumChannels × BitsPerSample/8"
            byteDescs = rawBytes.enumerated().map { i, b in
                "Byte \(i): 0x\(String(format: "%02X", b)) (\(b))"
            }
        case "BitsPerSample":
            let v = UInt16(rawBytes[0]) | (UInt16(rawBytes[1]) << 8)
            value = "\(v) bits — 每个采样的位深度"
            byteDescs = rawBytes.enumerated().map { i, b in
                "Byte \(i): 0x\(String(format: "%02X", b)) (\(b)) — \(i == 0 ? "LSB" : "MSB")"
            }
        default:
            value = rawBytes.map { "0x\(String(format: "%02X", $0))" }.joined(separator: " ")
            byteDescs = byteHexDescriptions(rawBytes)
        }

        return WaveHeaderField(
            offset: offset,
            name: name,
            size: size,
            rawBytes: rawBytes,
            value: value,
            description: description,
            byteDescriptions: byteDescs
        )
    }

    func parse() throws -> WaveFileInfo {
        pos = 0
        guard data.count >= 44 else { throw WaveParseError.fileTooSmall }

        var riffFields: [WaveHeaderField] = []

        let chunkIDOffset = 0
        let chunkID = readString(4)
        guard chunkID == "RIFF" else { throw WaveParseError.notRIFF }
        riffFields.append(decodeRIFFField(
            offset: chunkIDOffset, name: "ChunkID", size: 4,
            rawBytes: [UInt8](data[chunkIDOffset..<chunkIDOffset+4]),
            description: "RIFF块标识符，标识文件为资源交换文件格式"
        ))

        let chunkSizeOffset = 4
        let chunkSize = readUInt32()
        riffFields.append(decodeRIFFField(
            offset: chunkSizeOffset, name: "ChunkSize", size: 4,
            rawBytes: [UInt8](data[chunkSizeOffset..<chunkSizeOffset+4]),
            description: "整个文件大小减去8字节(ChunkID + ChunkSize)，即 \(chunkSize) + 8 = \(chunkSize + 8) 字节"
        ))

        let formatOffset = 8
        let format = readString(4)
        guard format == "WAVE" else { throw WaveParseError.notWAVE }
        riffFields.append(decodeRIFFField(
            offset: formatOffset, name: "Format", size: 4,
            rawBytes: [UInt8](data[formatOffset..<formatOffset+4]),
            description: "WAVE格式标识，表示这是一个波形音频文件"
        ))

        var fmtChunk: WaveSubChunk?
        var dataChunkInfo: WaveSubChunk?
        var extraChunks: [WaveSubChunk] = []
        var audioFormat: Int = 1
        var numChannels: Int = 1
        var sampleRate: Int = 44100
        var bitsPerSample: Int = 16
        var byteRate: Int = 0
        var blockAlign: Int = 0
        var dataSize: Int = 0

        while pos < data.count - 7 {
            let subChunkOffset = pos
            let subChunkID = readString(4)
            let subChunkSize = Int(readUInt32())

            if subChunkID == "fmt " {
                var fmtFields: [WaveHeaderField] = []

                let sc1IDOffset = subChunkOffset
                fmtFields.append(decodeRIFFField(
                    offset: sc1IDOffset, name: "Subchunk1ID", size: 4,
                    rawBytes: [UInt8](data[sc1IDOffset..<sc1IDOffset+4]),
                    description: "fmt子块标识符，表示格式信息块"
                ))

                let sc1SizeOffset = subChunkOffset + 4
                fmtFields.append(decodeRIFFField(
                    offset: sc1SizeOffset, name: "Subchunk1Size", size: 4,
                    rawBytes: [UInt8](data[sc1SizeOffset..<sc1SizeOffset+4]),
                    description: "fmt子块数据大小，PCM通常为16字节"
                ))

                let afOffset = subChunkOffset + 8
                audioFormat = Int(readUInt16())
                fmtFields.append(decodeRIFFField(
                    offset: afOffset, name: "AudioFormat", size: 2,
                    rawBytes: [UInt8](data[afOffset..<afOffset+2]),
                    description: "音频格式编码，1=PCM(无损)，3=IEEE Float，6=A-law，7=μ-law"
                ))

                let ncOffset = subChunkOffset + 10
                numChannels = Int(readUInt16())
                fmtFields.append(decodeRIFFField(
                    offset: ncOffset, name: "NumChannels", size: 2,
                    rawBytes: [UInt8](data[ncOffset..<ncOffset+2]),
                    description: "声道数量，1=单声道，2=立体声"
                ))

                let srOffset = subChunkOffset + 12
                sampleRate = Int(readUInt32())
                fmtFields.append(decodeRIFFField(
                    offset: srOffset, name: "SampleRate", size: 4,
                    rawBytes: [UInt8](data[srOffset..<srOffset+4]),
                    description: "采样率(每秒采样次数)，常见值: 8000/22050/44100/48000"
                ))

                let brOffset = subChunkOffset + 16
                byteRate = Int(readUInt32())
                fmtFields.append(decodeRIFFField(
                    offset: brOffset, name: "ByteRate", size: 4,
                    rawBytes: [UInt8](data[brOffset..<brOffset+4]),
                    description: "字节率 = SampleRate × NumChannels × BitsPerSample/8"
                ))

                let baOffset = subChunkOffset + 20
                blockAlign = Int(readUInt16())
                fmtFields.append(decodeRIFFField(
                    offset: baOffset, name: "BlockAlign", size: 2,
                    rawBytes: [UInt8](data[baOffset..<baOffset+2]),
                    description: "块对齐 = NumChannels × BitsPerSample/8，一个采样占用的字节数"
                ))

                let bpsOffset = subChunkOffset + 22
                bitsPerSample = Int(readUInt16())
                fmtFields.append(decodeRIFFField(
                    offset: bpsOffset, name: "BitsPerSample", size: 2,
                    rawBytes: [UInt8](data[bpsOffset..<bpsOffset+2]),
                    description: "位深度/量化精度，常见值: 8/16/24/32，值越大音质越好"
                ))

                pos = subChunkOffset + 8 + subChunkSize

                fmtChunk = WaveSubChunk(
                    idString: "fmt ",
                    size: subChunkSize,
                    offset: subChunkOffset,
                    fields: fmtFields
                )

            } else if subChunkID == "data" {
                var dataFields: [WaveHeaderField] = []

                let sc2IDOffset = subChunkOffset
                dataFields.append(decodeRIFFField(
                    offset: sc2IDOffset, name: "Subchunk2ID", size: 4,
                    rawBytes: [UInt8](data[sc2IDOffset..<sc2IDOffset+4]),
                    description: "data子块标识符，表示实际音频数据块"
                ))

                let sc2SizeOffset = subChunkOffset + 4
                dataSize = subChunkSize
                dataFields.append(decodeRIFFField(
                    offset: sc2SizeOffset, name: "Subchunk2Size", size: 4,
                    rawBytes: [UInt8](data[sc2SizeOffset..<sc2SizeOffset+4]),
                    description: "音频数据大小(字节数) = 采样数 × 块对齐"
                ))

                dataChunkInfo = WaveSubChunk(
                    idString: "data",
                    size: subChunkSize,
                    offset: subChunkOffset,
                    fields: dataFields
                )

                let dataStart = subChunkOffset + 8
                let bytesPerSample = bitsPerSample / 8
                let totalSamples = subChunkSize / bytesPerSample / numChannels

                var samples: [Float] = []
                let maxSamples = 50000

                if audioFormat == 1 {
                    switch bitsPerSample {
                    case 16:
                        let step = max(totalSamples / maxSamples, 1)
                        for i in stride(from: 0, to: totalSamples, by: step) {
                            let sampleOffset = dataStart + i * bytesPerSample * numChannels
                            guard sampleOffset + 2 <= data.count else { break }
                            let lo = UInt16(data[sampleOffset])
                            let hi = UInt16(data[sampleOffset + 1])
                            let val = Int16(bitPattern: lo | (hi << 8))
                            samples.append(Float(val) / Float(Int16.max))
                        }
                    case 8:
                        let step = max(totalSamples / maxSamples, 1)
                        for i in stride(from: 0, to: totalSamples, by: step) {
                            let sampleOffset = dataStart + i * numChannels
                            guard sampleOffset < data.count else { break }
                            let val = UInt8(data[sampleOffset])
                            samples.append((Float(val) - 128.0) / 128.0)
                        }
                    case 24:
                        let step = max(totalSamples / maxSamples, 1)
                        for i in stride(from: 0, to: totalSamples, by: step) {
                            let sampleOffset = dataStart + i * 3 * numChannels
                            guard sampleOffset + 3 <= data.count else { break }
                            let b0 = Int32(data[sampleOffset])
                            let b1 = Int32(data[sampleOffset + 1])
                            let b2 = Int32(data[sampleOffset + 2])
                            let val = Int32(b2) << 16 | Int32(b1) << 8 | Int32(b0)
                            let signExtended = val > 0x7FFFFF ? val - 0x1000000 : val
                            samples.append(Float(signExtended) / Float(0x7FFFFF))
                        }
                    case 32:
                        let step = max(totalSamples / maxSamples, 1)
                        for i in stride(from: 0, to: totalSamples, by: step) {
                            let sampleOffset = dataStart + i * 4 * numChannels
                            guard sampleOffset + 4 <= data.count else { break }
                            let lo = UInt32(data[sampleOffset])
                            let lo2 = UInt32(data[sampleOffset + 1])
                            let lo3 = UInt32(data[sampleOffset + 2])
                            let hi = UInt32(data[sampleOffset + 3])
                            let val = Int32(bitPattern: lo | (lo2 << 8) | (lo3 << 16) | (hi << 24))
                            samples.append(Float(val) / Float(Int32.max))
                        }
                    default:
                        break
                    }
                } else if audioFormat == 3 && bitsPerSample == 32 {
                    let step = max(totalSamples / maxSamples, 1)
                    for i in stride(from: 0, to: totalSamples, by: step) {
                        let sampleOffset = dataStart + i * 4 * numChannels
                        guard sampleOffset + 4 <= data.count else { break }
                        let val = data[sampleOffset..<sampleOffset+4].withUnsafeBytes { ptr -> Float in
                            ptr.baseAddress!.assumingMemoryBound(to: Float.self).pointee
                        }
                        samples.append(val)
                    }
                }

                pos = subChunkOffset + 8 + subChunkSize
                return WaveFileInfo(
                    headerFields: riffFields,
                    fmtChunk: fmtChunk!,
                    dataChunkInfo: dataChunkInfo!,
                    samples: samples,
                    sampleRate: sampleRate,
                    numChannels: numChannels,
                    bitsPerSample: bitsPerSample,
                    audioFormat: audioFormat,
                    byteRate: byteRate,
                    blockAlign: blockAlign,
                    dataSize: dataSize,
                    numSamples: totalSamples,
                    extraChunks: extraChunks
                )
            } else {
                _ = readBytes(min(subChunkSize, data.count - pos))
                var fields: [WaveHeaderField] = []
                fields.append(WaveHeaderField(
                    offset: subChunkOffset, name: "ChunkID", size: 4,
                    rawBytes: [UInt8](data[subChunkOffset..<subChunkOffset+4]),
                    value: subChunkID,
                    description: "未知子块: \(subChunkID)",
                    byteDescriptions: []
                ))
                fields.append(WaveHeaderField(
                    offset: subChunkOffset + 4, name: "ChunkSize", size: 4,
                    rawBytes: [UInt8](data[subChunkOffset+4..<subChunkOffset+8]),
                    value: "\(subChunkSize) bytes",
                    description: "子块数据大小",
                    byteDescriptions: []
                ))
                extraChunks.append(WaveSubChunk(
                    idString: subChunkID,
                    size: subChunkSize,
                    offset: subChunkOffset,
                    fields: fields
                ))
                pos = subChunkOffset + 8 + subChunkSize
            }
        }

        throw WaveParseError.noDataChunk
    }
}
