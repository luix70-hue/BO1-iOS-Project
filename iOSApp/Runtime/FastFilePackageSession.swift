import Foundation

/// Opens a user-provided FastFile as an opaque, read-only package.
///
/// This provides bounded file access for diagnostics and future integrations
/// with a documented/authorized parser. It does not execute package bytes,
/// decompress assets, or interpret proprietary Call of Duty data.
final class FastFilePackageSession {
    static let maximumReadLength = 64 * 1024
    private static let t6Magics: Set<Data> = [
        Data("TAffu100".utf8),
        Data("TAff0100".utf8)
    ]

    let url: URL
    let fileSize: UInt64
    let header: Data
    let hasRecognizedT6Magic: Bool

    private let handle: FileHandle
    private let ownsSecurityScope: Bool
    private let lock = NSLock()
    private var closed = false

    private init(url: URL, handle: FileHandle, fileSize: UInt64,
                 header: Data, ownsSecurityScope: Bool) {
        self.url = url
        self.handle = handle
        self.fileSize = fileSize
        self.header = header
        self.hasRecognizedT6Magic = Self.t6Magics.contains(Data(header.prefix(8)))
        self.ownsSecurityScope = ownsSecurityScope
    }

    /// Opens only regular .ff files and reads at most 16 header bytes.
    static func open(url: URL) throws -> FastFilePackageSession {
        guard url.pathExtension.lowercased() == "ff" else {
            throw FastFileSessionError.notFastFile
        }

        let scoped = url.startAccessingSecurityScopedResource()
        do {
            let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values.isRegularFile == true, let size = values.fileSize, size >= 8 else {
                throw FastFileSessionError.invalidFile
            }

            let handle = try FileHandle(forReadingFrom: url)
            do {
                let header = try handle.read(upToCount: 16) ?? Data()
                guard header.count >= 8 else { throw FastFileSessionError.invalidFile }
                try handle.seek(toOffset: 0)
                return FastFilePackageSession(
                    url: url,
                    handle: handle,
                    fileSize: UInt64(size),
                    header: header,
                    ownsSecurityScope: scoped
                )
            } catch {
                try? handle.close()
                throw error
            }
        } catch {
            if scoped { url.stopAccessingSecurityScopedResource() }
            throw error
        }
    }

    /// Reads a bounded byte range without loading the complete package into RAM.
    /// Returned bytes remain opaque and must not be treated as executable code.
    func readChunk(at offset: UInt64, maximumLength: Int = Self.maximumReadLength) throws -> Data {
        guard maximumLength > 0, maximumLength <= Self.maximumReadLength,
              offset <= fileSize else {
            throw FastFileSessionError.invalidRange
        }
        lock.lock()
        defer { lock.unlock() }
        guard !closed else { throw FastFileSessionError.closed }

        try handle.seek(toOffset: offset)
        let remaining = fileSize - offset
        let count = Int(min(UInt64(maximumLength), remaining))
        return try handle.read(upToCount: count) ?? Data()
    }

    func close() {
        lock.lock()
        defer { lock.unlock() }
        guard !closed else { return }
        closed = true
        try? handle.close()
        if ownsSecurityScope { url.stopAccessingSecurityScopedResource() }
    }

    deinit { close() }
}

enum FastFileSessionError: LocalizedError {
    case notFastFile
    case invalidFile
    case invalidRange
    case closed

    var errorDescription: String? {
        switch self {
        case .notFastFile: return "El archivo seleccionado no tiene extensión .ff."
        case .invalidFile: return "El FastFile está vacío, truncado o no es un archivo normal."
        case .invalidRange: return "El rango solicitado supera el límite de lectura."
        case .closed: return "La sesión del FastFile ya está cerrada."
        }
    }
}
