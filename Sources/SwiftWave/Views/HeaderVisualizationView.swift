import SwiftUI

struct ByteGridView: View {
    let bytes: [UInt8]
    let byteDescriptions: [String]
    @State private var selectedByte: Int? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                ForEach(bytes.indices, id: \.self) { i in
                    VStack(spacing: 2) {
                        Text("B\(i)")
                            .font(.system(size: 8, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                        Text(String(format: "%02X", bytes[i]))
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .foregroundColor(byteColor(for: bytes[i]))
                            .frame(width: 36, height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(selectedByte == i ? Color.accentColor.opacity(0.2) : Color.gray.opacity(0.1))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .stroke(selectedByte == i ? Color.accentColor : Color.gray.opacity(0.3), lineWidth: 1)
                            )
                            .onTapGesture {
                                withAnimation(.easeInOut(duration: 0.15)) {
                                    selectedByte = selectedByte == i ? nil : i
                                }
                            }
                        Text("\(bytes[i])")
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                }
            }

            if let idx = selectedByte, idx < byteDescriptions.count {
                Text(byteDescriptions[idx])
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(.primary)
                    .padding(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.accentColor.opacity(0.08))
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeInOut(duration: 0.15), value: selectedByte)
    }

    private func byteColor(for byte: UInt8) -> Color {
        if byte == 0x00 { return .gray }
        if byte <= 0x0F { return .blue }
        if byte.isASCII && (byte >= 0x41 && byte <= 0x5A) || (byte >= 0x61 && byte <= 0x7A) {
            return .green
        }
        return .orange
    }
}

struct HeaderFieldRow: View {
    let field: WaveHeaderField
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    isExpanded.toggle()
                }
            }) {
                HStack(alignment: .center, spacing: 8) {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.accentColor)
                        .frame(width: 14)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(field.name)
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundColor(.primary)

                            Text("Offset: \(field.offset)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.secondary)

                            Text("\(field.size)B")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Color.blue.opacity(0.12))
                                .cornerRadius(3)
                        }

                        Text(field.value)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundColor(.accentColor)

                        Text(field.description)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(isExpanded ? Color.accentColor.opacity(0.04) : Color.clear)
                )
            }
            .buttonStyle(.plain)

            if isExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    Divider().padding(.leading, 22)

                    HStack(spacing: 2) {
                        Text("二进制: ")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                        ForEach(field.rawBytes.indices, id: \.self) { i in
                            Text(byteToBinary(field.rawBytes[i]))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.orange)
                            if i < field.rawBytes.count - 1 {
                                Text(" ")
                                    .font(.system(size: 8))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(.leading, 22)

                    ByteGridView(
                        bytes: field.rawBytes,
                        byteDescriptions: field.byteDescriptions
                    )
                    .padding(.leading, 22)
                }
                .padding(.bottom, 8)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isExpanded)
    }

    private func byteToBinary(_ byte: UInt8) -> String {
        String(byte, radix: 2).padded(to: 8, with: "0")
    }
}

struct HeaderSectionView: View {
    let title: String
    let icon: String
    let color: Color
    let fields: [WaveHeaderField]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(color)
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(color)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            VStack(spacing: 2) {
                ForEach(fields) { field in
                    HeaderFieldRow(field: field)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color.gray.opacity(0.03))
                        )
                }
            }
            .padding(.horizontal, 4)
        }
    }
}

extension String {
    func padded(to length: Int, with char: Character) -> String {
        let padded = String(repeating: char, count: max(0, length - count)) + self
        return String(padded.suffix(length))
    }
}

extension UInt8 {
    var isASCII: Bool { self <= 0x7F }
}
