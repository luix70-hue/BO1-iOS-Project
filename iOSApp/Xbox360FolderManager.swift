import Foundation
import SwiftUI
import UniformTypeIdentifiers
import UIKit

/// Inventories filenames in a user-selected folder and remembers an ISO URL.
/// It does not decode or extract proprietary archive contents.
@MainActor
final class Xbox360FolderManager: ObservableObject {
    static let shared = Xbox360FolderManager()
    @Published private(set) var folderURL: URL?
    @Published private(set) var detectedFastFiles: [String] = []
    @Published private(set) var detectedIPAKFiles: [String] = []
    @Published private(set) var detectedAssetCount: Int = 0
    @Published private(set) var isoURL: URL?
    @Published private(set) var isoInspection: Xbox360ISOInspection?

    private let bookmarkKey = "Xbox360FolderManager.securityScopedBookmark"
    private let isoBookmarkKey = "Xbox360FolderManager.isoSecurityScopedBookmark"
    private var isAccessingFolder = false
    private var isAccessingISO = false
    private let knownFastFiles: [String: String] = [
        "zombie_theater.ff": "Theater", "zombie_pentagon.ff": "Pentagon",
        "zombie_cosmodrome.ff": "Cosmodrome", "zombie_coast.ff": "Coast",
        "zombie_temple.ff": "Temple", "zombie_moon.ff": "Moon",
        "common_zombie.ff": "Common Zombies"
    ]

    private init() {
        restoreFolderBookmark()
        restoreISOBookmark()
    }

    var hasLinkedFolder: Bool { folderURL != nil }
    var hasLinkedISO: Bool { isoURL != nil }

    /// Uses the app-owned import folder; no security-scoped bookmark is needed.
    func useAppImportFolder(_ url: URL) {
        stopAccessingFolder()
        folderURL = url
        scanFastFileNames()
    }

    func selectFolder(_ url: URL) {
        stopAccessingFolder()
        guard url.startAccessingSecurityScopedResource() else {
            folderURL = nil
            detectedFastFiles = []
            detectedIPAKFiles = []
            detectedAssetCount = 0
            return
        }
        do {
            let bookmark = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
            isAccessingFolder = true
            folderURL = url
            scanFastFileNames()
        } catch {
            url.stopAccessingSecurityScopedResource()
            folderURL = nil
            detectedFastFiles = []
            detectedIPAKFiles = []
            detectedAssetCount = 0
            print("Could not save Xbox 360 folder bookmark: \\(error)")
        }
    }

    func selectISO(_ url: URL) {
        stopAccessingISO()
        guard url.pathExtension.lowercased() == "iso",
              url.startAccessingSecurityScopedResource() else {
            isoURL = nil
            isoInspection = nil
            return
        }
        do {
            let bookmark = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            let inspection = try Xbox360ISOReader(url: url).inspect()
            UserDefaults.standard.set(bookmark, forKey: isoBookmarkKey)
            isAccessingISO = true
            isoURL = url
            isoInspection = inspection
        } catch {
            url.stopAccessingSecurityScopedResource()
            isoURL = nil
            isoInspection = nil
            print("Could not inspect selected ISO: \\(error)")
        }
    }

    func scanFastFileNames() {
        guard let folderURL else { detectedFastFiles = []; return }
        do {
            let inventory = try FFEntityBinder().scan(folderURL: folderURL)
            detectedFastFiles = Array(Set(inventory.records
                .filter { $0.kind == .fastFile }
                .map { $0.fileName.lowercased() })).sorted()
            detectedIPAKFiles = Array(Set(inventory.records
                .filter { $0.kind == .imagePackage }
                .map { $0.fileName.lowercased() })).sorted()
            detectedAssetCount = inventory.records.filter { $0.kind == .fastFile || $0.kind == .imagePackage }.count
        } catch {
            detectedFastFiles = []
            detectedIPAKFiles = []
            detectedAssetCount = 0
            print("Could not scan linked fastfile folder: \\(error)")
        }
    }

    func containsFastFile(_ filename: String) -> Bool { detectedFastFiles.contains(filename.lowercased()) }
    func displayName(for filename: String) -> String { knownFastFiles[filename.lowercased()] ?? filename }

    private func restoreFolderBookmark() {
        guard let bookmark = UserDefaults.standard.data(forKey: bookmarkKey) else { return }
        do {
            var stale = false
            let url = try URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
            guard url.startAccessingSecurityScopedResource() else { return }
            if stale {
                let refreshed = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
                UserDefaults.standard.set(refreshed, forKey: bookmarkKey)
            }
            isAccessingFolder = true
            folderURL = url
            scanFastFileNames()
        } catch {
            UserDefaults.standard.removeObject(forKey: bookmarkKey)
            print("Could not restore Xbox 360 folder bookmark: \\(error)")
        }
    }

    private func restoreISOBookmark() {
        guard let bookmark = UserDefaults.standard.data(forKey: isoBookmarkKey) else { return }
        do {
            var stale = false
            let url = try URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
            guard url.startAccessingSecurityScopedResource() else { return }
            if stale {
                let refreshed = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
                UserDefaults.standard.set(refreshed, forKey: isoBookmarkKey)
            }
            let inspection = try Xbox360ISOReader(url: url).inspect()
            isAccessingISO = true
            isoURL = url
            isoInspection = inspection
        } catch {
            UserDefaults.standard.removeObject(forKey: isoBookmarkKey)
            print("Could not restore ISO bookmark: \\(error)")
        }
    }

    private func stopAccessingFolder() {
        if isAccessingFolder { folderURL?.stopAccessingSecurityScopedResource(); isAccessingFolder = false }
    }
    private func stopAccessingISO() {
        if isAccessingISO { isoURL?.stopAccessingSecurityScopedResource(); isAccessingISO = false }
    }
}

struct Xbox360FolderPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder], asCopy: false)
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }
    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: (URL) -> Void
        init(onPick: @escaping (URL) -> Void) { self.onPick = onPick }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if let url = urls.first { onPick(url) }
        }
    }
}

struct Xbox360ISOPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let isoType = UTType(filenameExtension: "iso") ?? .data
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [isoType], asCopy: false)
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }
    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        private let onPick: (URL) -> Void
        init(onPick: @escaping (URL) -> Void) { self.onPick = onPick }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if let url = urls.first { onPick(url) }
        }
    }
}
