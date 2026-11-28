import Foundation
import SwiftUI
import UniformTypeIdentifiers
import UIKit

@MainActor
final class ExternalGameFolderManager: ObservableObject {
    static let shared = ExternalGameFolderManager()

    @Published private(set) var folderURL: URL?
    @Published private(set) var detectedMaps: [String] = []

    private let bookmarkKey = "ExternalGameFolderManager.securityScopedBookmark"
    private let importDirectories: Set<String> = ["maps", "weapons", "textures", "sounds", "fastfiles"]
    private var isAccessingFolder = false

    private init() {
        restoreBookmark()
    }

    var hasLinkedFolder: Bool { folderURL != nil }

    /// Creates a writable BO1DATA import area inside this app's Documents container.
    /// FastFiles are inventoried as metadata only; no proprietary package is executed.
    func createAppImportFolder() throws -> URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let root = documents.appendingPathComponent("BO1DATA", isDirectory: true)
        for name in ["maps", "weapons", "textures", "sounds", "fastfiles"] {
            try FileManager.default.createDirectory(
                at: root.appendingPathComponent(name, isDirectory: true),
                withIntermediateDirectories: true
            )
        }
        stopAccessingFolder()
        UserDefaults.standard.removeObject(forKey: bookmarkKey)
        folderURL = root
        detectedMaps = []
        refreshDetectedMaps()
        return root
    }

    func acceptFolder(_ url: URL) {
        stopAccessingFolder()
        guard url.startAccessingSecurityScopedResource() else {
            folderURL = nil
            detectedMaps = []
            return
        }

        do {
            let bookmark = try url.bookmarkData(
                options: [],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
            isAccessingFolder = true
            folderURL = url
            refreshDetectedMaps()
        } catch {
            url.stopAccessingSecurityScopedResource()
            folderURL = nil
            detectedMaps = []
            print("Could not save game-folder bookmark: \(error)")
        }
    }

    func urlForMap(_ filename: String) -> URL? { fileURL(filename, in: "maps") }
    func urlForWeapon(_ filename: String) -> URL? { fileURL(filename, in: "weapons") }
    func urlForTexture(_ filename: String) -> URL? { fileURL(filename, in: "textures") }
    func urlForSound(_ filename: String) -> URL? { fileURL(filename, in: "sounds") }

    func fileCount(in directory: String) -> Int {
        guard importDirectories.contains(directory), let root = folderURL else { return 0 }
        let folder = root.appendingPathComponent(directory, isDirectory: true)
        return (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ).count) ?? 0
    }

    func refreshDetectedMaps() {
        guard let root = folderURL else {
            detectedMaps = []
            return
        }
        let mapsURL = root.appendingPathComponent("maps", isDirectory: true)
        let supported = Set(["obj", "dae", "usdz"])
        let files = (try? FileManager.default.contentsOfDirectory(
            at: mapsURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )) ?? []
        detectedMaps = files
            .filter { supported.contains($0.pathExtension.lowercased()) }
            .map(\.lastPathComponent)
            .sorted()
    }

    private func fileURL(_ filename: String, in directory: String) -> URL? {
        guard importDirectories.contains(directory),
              !filename.isEmpty,
              !filename.contains("/"),
              !filename.contains(".."),
              let root = folderURL else { return nil }
        let candidate = root
            .appendingPathComponent(directory, isDirectory: true)
            .appendingPathComponent(filename, isDirectory: false)
        return FileManager.default.fileExists(atPath: candidate.path) ? candidate : nil
    }

    private func restoreBookmark() {
        guard let bookmark = UserDefaults.standard.data(forKey: bookmarkKey) else { return }
        do {
            var stale = false
            let url = try URL(
                resolvingBookmarkData: bookmark,
                options: [],
                relativeTo: nil,
                bookmarkDataIsStale: &stale
            )
            guard url.startAccessingSecurityScopedResource() else { return }
            if stale {
                let refreshed = try url.bookmarkData(
                    options: [],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
                UserDefaults.standard.set(refreshed, forKey: bookmarkKey)
            }
            isAccessingFolder = true
            folderURL = url
            refreshDetectedMaps()
        } catch {
            UserDefaults.standard.removeObject(forKey: bookmarkKey)
            print("Could not restore game-folder bookmark: \(error)")
        }
    }

    private func stopAccessingFolder() {
        if isAccessingFolder {
            folderURL?.stopAccessingSecurityScopedResource()
            isAccessingFolder = false
        }
    }

}

struct GameFolderDocumentPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(
            forOpeningContentTypes: [.folder],
            asCopy: false
        )
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }

    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: (URL) -> Void
        init(onPick: @escaping (URL) -> Void) { self.onPick = onPick }

        func documentPicker(
            _ controller: UIDocumentPickerViewController,
            didPickDocumentsAt urls: [URL]
        ) {
            guard let url = urls.first else { return }
            onPick(url)
        }
    }
}
