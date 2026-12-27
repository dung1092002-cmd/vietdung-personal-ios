import Foundation
import zlib

/// Fast native RFC-1952 gzip & Learning resource reader built on iOS SDK libz (zero external dependencies).
enum IOSGzipReader {
    static func appSupportDir() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("VietDung2", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func learningURL(_ relativePath: String) -> URL? {
        if let resRoot = Bundle.main.resourceURL {
            let direct = resRoot.appendingPathComponent("Learning").appendingPathComponent(relativePath)
            if FileManager.default.fileExists(atPath: direct.path) { return direct }
            let flat = resRoot.appendingPathComponent((relativePath as NSString).lastPathComponent)
            if FileManager.default.fileExists(atPath: flat.path) { return flat }
        }
        return nil
    }

    static func decompressGzip(_ compressed: Data) -> Data? {
        guard !compressed.isEmpty else { return Data() }
        var stream = z_stream()
        let initStatus: Int32 = compressed.withUnsafeBytes { rawBuf in
            guard let base = rawBuf.bindMemory(to: Bytef.self).baseAddress else { return Z_DATA_ERROR }
            stream.next_in = UnsafeMutablePointer<Bytef>(mutating: base)
            stream.avail_in = uInt(compressed.count)
            return inflateInit2_(&stream, MAX_WBITS + 32, zlibVersion(), Int32(MemoryLayout<z_stream>.size))
        }
        guard initStatus == Z_OK else { return nil }
        defer { inflateEnd(&stream) }

        let chunkSize = 65_536
        var output = Data(capacity: max(chunkSize, compressed.count * 3))
        var chunk = [UInt8](repeating: 0, count: chunkSize)

        return compressed.withUnsafeBytes { rawBuf -> Data? in
            guard let base = rawBuf.bindMemory(to: Bytef.self).baseAddress else { return nil }
            stream.next_in = UnsafeMutablePointer<Bytef>(mutating: base)
            stream.avail_in = uInt(compressed.count)
            while true {
                var status: Int32 = Z_OK
                let produced: Int = chunk.withUnsafeMutableBufferPointer { outBuf in
                    stream.next_out = outBuf.baseAddress
                    stream.avail_out = uInt(chunkSize)
                    status = inflate(&stream, Z_NO_FLUSH)
                    return chunkSize - Int(stream.avail_out)
                }
                if produced > 0 {
                    output.append(chunk, count: produced)
                }
                if status == Z_STREAM_END {
                    return output
                }
                if status != Z_OK || (produced == 0 && stream.avail_in == 0) {
                    return nil
                }
            }
        }
    }

    static func readLearningGzipData(_ fileName: String) -> Data? {
        guard let url = learningURL(fileName),
              let raw = try? Data(contentsOf: url, options: [.mappedIfSafe]) else { return nil }
        return decompressGzip(raw)
    }

    static func readLearningGzipText(_ fileName: String) -> String? {
        guard let data = readLearningGzipData(fileName) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func decodeLearningGzipJSON<T: Decodable>(_ type: T.Type, fileName: String) -> T? {
        guard let data = readLearningGzipData(fileName) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}
