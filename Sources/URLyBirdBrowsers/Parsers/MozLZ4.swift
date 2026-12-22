import Compression
import Foundation

/// Mozilla's `.jsonlz4` format: magic `mozLz40\0`, UInt32 little-endian
/// decompressed size, then a raw LZ4 block.
public enum MozLZ4 {
    static let magic = Data("mozLz40\0".utf8)
    static let maxSize = 64 * 1024 * 1024

    public static func decode(_ data: Data) -> Data? {
        guard data.count > 12, data.prefix(8) == magic else { return nil }
        let size = data.subdata(in: 8..<12).withUnsafeBytes { Int(UInt32(littleEndian: $0.loadUnaligned(as: UInt32.self))) }
        guard size > 0, size <= maxSize else { return nil }
        let source = data.subdata(in: 12..<data.count)
        var output = Data(count: size)
        let written = output.withUnsafeMutableBytes { out in
            source.withUnsafeBytes { src in
                compression_decode_buffer(
                    out.bindMemory(to: UInt8.self).baseAddress!, size,
                    src.bindMemory(to: UInt8.self).baseAddress!, source.count,
                    nil, COMPRESSION_LZ4_RAW
                )
            }
        }
        guard written == size else { return nil }
        return output
    }

    /// Used by tests to build fixtures.
    public static func encode(_ data: Data) -> Data? {
        guard !data.isEmpty, data.count <= maxSize else { return nil }
        let capacity = data.count + data.count / 255 + 64
        var output = Data(count: capacity)
        let written = output.withUnsafeMutableBytes { out in
            data.withUnsafeBytes { src in
                compression_encode_buffer(
                    out.bindMemory(to: UInt8.self).baseAddress!, capacity,
                    src.bindMemory(to: UInt8.self).baseAddress!, data.count,
                    nil, COMPRESSION_LZ4_RAW
                )
            }
        }
        guard written > 0 else { return nil }
        var result = magic
        withUnsafeBytes(of: UInt32(data.count).littleEndian) { result.append(contentsOf: $0) }
        result.append(output.prefix(written))
        return result
    }
}
