import Foundation
import SwiftUI
import UniformTypeIdentifiers
import UIKit

/// Inventories filenames in a user-selected folder. It deliberately does not
/// decode or interpret proprietary game archive contents.
@MainActor
final class Xbox360FolderManager: ObservableObject {
    static let shared = Xbox360FolderManager()

    @Published private(set) var folderURL: URL?
    @Published private(set) var detectedFastFiles: [String] = []

    private let bookmarkKey = "Xbox360FolderManager.securityScopedBookmark"
    private var isAccessingFolder = false

    private let knownFastFiles: [String: String] = [
        "zombie_theater.ff": "Theater",
        "zombie_pentagon.ff": "Pentagon",
        "zombie_cosmodrome.ff": "Cosmodrome",
        "zombie_coast.ff": "Coast",
        "zombie_temple.ff": "Temple",
        "zombie_moon.ff": "Moon",
        "common_zombie.ff": "Common Zombies"
    ]

    private init() {
        restoreBookmark()
    }

    var hasLinkedFolder: Bool { folderURL != nil }

    func selectFolder(_ url: URL) {
        stopAccessingFolder()
        guard url.startAccessingSecurityScopedResource() else {
            folderURL = nil
            detectedFastFiles = []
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
            scanFastFileNames()
        } catch {
            url.stopAccessingSecurityScopedResource()
            folderURL = nil
            detectedFastFiles = []
            print("Could not save Xbox 360 folder bookmark: \(error)")
        }
    }

    func scanFastFileNames() {
        guard let folderURL else {
            detectedFastFiles = []
            return
        }

        let files = (try? FileManager.default.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        let names = Set(files
            .filter { $0.pathExtension.lowercased() == "ff" }
            .map { $0.lastPathComponent.lowercased() })

        detectedFastFiles = knownFastFiles.keys
            .filter { names.contains($0) }
            .sorted()
    }

    func containsFastFile(_ filename: String) -> Bool {
        detectedFastFiles.contains(filename.lowercased())
    }

    func displayName(for filename: String) -> String {
        knownFastFiles[filename.lowercased()] ?? filename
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
            scanFastFileNames()
        } catch {
            UserDefaults.standard.removeObject(forKey: bookmarkKey)
            print("Could not restore Xbox 360 folder bookmark: \(error)")
        }
    }

    private func stopAccessingFolder() {
        if isAccessingFolder {
            folderURL?.stopAccessingSecurityScopedResource()
            isAccessingFolder = false
        }
    }
}

struct Xbox360FolderPicker: UIViewControllerRepresentable {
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
