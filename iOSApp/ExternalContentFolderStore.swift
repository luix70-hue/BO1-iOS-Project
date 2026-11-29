import Foundation
import Combine

/// Remembers a user-selected external content folder on iOS.
/// Inventories files and structurally inspects GLB 2.0 headers/JSON; it does not render assets.
@MainActor
final class ExternalContentFolderStore: ObservableObject {
    @Published private(set) var folderName: String?
    @Published private(set) var statusMessage = "No hay carpeta externa seleccionada."

    private let bookmarkKey = "BO1ExternalContentFolderBookmark"
    private var folderURL: URL?

    init() {
        restoreBookmark()
    }

    func selectFolder(_ url: URL) {
        let didStartAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            let values = try url.resourceValues(forKeys: [.isDirectoryKey])
            guard values.isDirectory == true else {
                statusMessage = "El elemento seleccionado no es una carpeta."
                return
            }

            let bookmark = try url.bookmarkData(
                options: [],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
            folderURL = url
            folderName = url.lastPathComponent
            refreshInventory()
        } catch {
            statusMessage = "No se pudo guardar el acceso: \(error.localizedDescription)"
        }
    }

    func handlePickerError(_ error: Error) {
        statusMessage = "No se pudo seleccionar la carpeta: \(error.localizedDescription)"
    }

    private func restoreBookmark() {
        guard let bookmark = UserDefaults.standard.data(forKey: bookmarkKey) else {
            return
        }

        do {
            var isStale = false
            let url = try URL(
                resolvingBookmarkData: bookmark,
                options: [],
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )

            folderURL = url
            folderName = url.lastPathComponent

            if isStale {
                let refreshedBookmark = try url.bookmarkData(
                    options: [],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
                UserDefaults.standard.set(refreshedBookmark, forKey: bookmarkKey)
            }

            refreshInventory()
        } catch {
            folderURL = nil
            folderName = nil
            statusMessage = "El acceso guardado ya no está disponible. Selecciona la carpeta otra vez."
        }
    }

    private func refreshInventory() {
        guard let folderURL else {
            statusMessage = "No hay carpeta externa seleccionada."
            return
        }

        let didStartAccessing = folderURL.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                folderURL.stopAccessingSecurityScopedResource()
            }
        }

        let keys: Set<URLResourceKey> = [.isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(
            at: folderURL,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            statusMessage = "No se pudo leer el contenido de la carpeta."
            return
        }

        var totalFiles = 0
        var zoneFiles = 0
        var ipakFiles = 0
        var imageFiles = 0
        var glbFiles = 0
        var validGLBFiles = 0
        var invalidGLBFiles = 0

        for case let fileURL as URL in enumerator {
            if totalFiles >= 5_000 {
                break
            }

            guard let values = try? fileURL.resourceValues(forKeys: keys),
                  values.isRegularFile == true else {
                continue
            }

            totalFiles += 1
            switch fileURL.pathExtension.lowercased() {
            case "ff":
                zoneFiles += 1
            case "ipak":
                ipakFiles += 1
            case "png", "jpg", "jpeg", "dds", "tga", "iwi":
                imageFiles += 1
            case "glb":
                glbFiles += 1
                do {
                    _ = try GLBContainerInspector.inspect(url: fileURL)
                    validGLBFiles += 1
                } catch {
                    invalidGLBFiles += 1
                }
            default:
                break
            }
        }

        let cappedNote = totalFiles == 5_000 ? " · muestra limitada a 5,000 archivos" : ""
        statusMessage = "Inventario: \(totalFiles) archivos · \(zoneFiles) .ff · \(ipakFiles) .ipak · \(imageFiles) imágenes · \(glbFiles) GLB (\(validGLBFiles) válidos, \(invalidGLBFiles) con error)\(cappedNote). El inspector solo valida el contenedor; todavía no dibuja modelos."
    }
}
