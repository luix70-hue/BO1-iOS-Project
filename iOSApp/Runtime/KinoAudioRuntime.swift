import Foundation
import AVFoundation

struct KinoAudioInventory {
    let playableFiles: [URL]
    let opaqueSABSFiles: [URL]
    let opaqueSABLFiles: [URL]
    let unsupportedFileCount: Int
}

/// Plays ordinary audio formats through AVFoundation and inventories proprietary
/// SABS/SABL containers without attempting to decode their undocumented payloads.
final class KinoAudioRuntime {
    private let playableExtensions: Set<String> = ["wav", "aif", "aiff", "caf", "m4a", "mp3"]
    private var player: AVAudioPlayer?

    func inventory(folder: URL, maximumFiles: Int = 2_000) throws -> KinoAudioInventory {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw KinoAudioRuntimeError.folderUnavailable
        }

        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
        guard let enumerator = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            throw KinoAudioRuntimeError.folderUnavailable
        }

        var playable: [URL] = []
        var sabs: [URL] = []
        var sabl: [URL] = []
        var unsupported = 0
        var scanned = 0

        for case let url as URL in enumerator {
            scanned += 1
            guard scanned <= maximumFiles else { break }
            let values = try? url.resourceValues(forKeys: Set(keys))
            guard values?.isRegularFile == true else { continue }
            let ext = url.pathExtension.lowercased()
            switch ext {
            case "sabs": sabs.append(url)
            case "sabl": sabl.append(url)
            case "wav", "aif", "aiff", "caf", "m4a", "mp3":
                let size = Int64(values?.fileSize ?? 0)
                if size > 0 && size <= 64 * 1024 * 1024 { playable.append(url) }
                else { unsupported += 1 }
            default: unsupported += 1
            }
        }

        let sort: (URL, URL) -> Bool = {
            $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }
        return KinoAudioInventory(
            playableFiles: playable.sorted(by: sort),
            opaqueSABSFiles: sabs.sorted(by: sort),
            opaqueSABLFiles: sabl.sorted(by: sort),
            unsupportedFileCount: unsupported
        )
    }

    func play(_ url: URL, loops: Int = 0) throws {
        guard playableExtensions.contains(url.pathExtension.lowercased()) else {
            throw KinoAudioRuntimeError.unsupportedFormat
        }
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard values.isRegularFile == true,
              let size = values.fileSize, size > 0, size <= 64 * 1024 * 1024 else {
            throw KinoAudioRuntimeError.invalidAudioFile
        }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try session.setActive(true)
        let nextPlayer = try AVAudioPlayer(contentsOf: url)
        nextPlayer.numberOfLoops = max(0, min(loops, 20))
        guard nextPlayer.prepareToPlay(), nextPlayer.play() else {
            throw KinoAudioRuntimeError.playbackFailed
        }
        player?.stop()
        player = nextPlayer
    }

    func stop() {
        player?.stop()
        player = nil
    }
}

enum KinoAudioRuntimeError: LocalizedError {
    case folderUnavailable
    case unsupportedFormat
    case invalidAudioFile
    case playbackFailed

    var errorDescription: String? {
        switch self {
        case .folderUnavailable: return "No se pudo acceder a la carpeta de audio."
        case .unsupportedFormat: return "Este formato no se puede reproducir directamente."
        case .invalidAudioFile: return "El archivo de audio está vacío, es demasiado grande o no es válido."
        case .playbackFailed: return "AVFoundation no pudo iniciar la reproducción."
        }
    }
}
