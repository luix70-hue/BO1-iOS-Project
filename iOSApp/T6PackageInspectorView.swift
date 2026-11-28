import SwiftUI

/// Read-only inventory of FF, SABS, SABL and other files in the linked folder.
struct T6PackageInspectorView: View {
    let folderURL: URL
    @Environment(\.dismiss) private var dismiss
    @State private var records: [[String: Any]] = []
    @State private var isScanning = true
    @State private var scanError: String?
    @State private var activeFFSession: FastFilePackageSession?
    @State private var sessionStatus: String?

    private func count(_ kind: String) -> Int {
        records.filter { ($0["kind"] as? String) == kind }.count
    }
    private var recognizedFFCount: Int {
        records.filter { ($0["headerStatus"] as? String ?? "").contains("MAGIC T6 RECONOCIDO") }.count
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.025, green: 0.035, blue: 0.05).ignoresSafeArea()
                Group {
                    if isScanning {
                        ProgressView("Escaneando archivos…").tint(.orange).foregroundStyle(.white)
                    } else if let scanError {
                        Text(scanError).foregroundStyle(.red).padding()
                    } else {
                        List {
                            Section {
                                summaryRow("FF", count("FF"))
                                summaryRow("SABS", count("SABS"))
                                summaryRow("SABL", count("SABL"))
                                summaryRow("Otros archivos", count("OTHER"))
                                Label("\(recognizedFFCount) encabezados T6 reconocidos", systemImage: "checkmark.seal")
                                    .foregroundStyle(.green)
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .listRowBackground(Color.white.opacity(0.05))
                            } header: {
                                Text("INVENTARIO BO1DATA")
                            }

                            if let sessionStatus {
                                Section("SESIÓN FF") {
                                    Text(sessionStatus).font(.caption.monospaced()).foregroundStyle(.green)
                                    Text("Solo lectura: abrir no ejecuta ni descodifica el paquete.")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                            }

                            Section("ARCHIVOS DETECTADOS") {
                                ForEach(Array(records.enumerated()), id: \.offset) { _, record in
                                    VStack(alignment: .leading, spacing: 5) {
                                        HStack {
                                            Text(record["kind"] as? String ?? "FILE")
                                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                                .foregroundStyle(kindColor(record["kind"] as? String ?? "OTHER"))
                                            Spacer()
                                            Text(Self.byteCount(record["size"] as? NSNumber))
                                                .font(.system(size: 9, design: .monospaced))
                                                .foregroundStyle(.white.opacity(0.55))
                                        }
                                        Text(record["path"] as? String ?? "—")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(.white)
                                            .textSelection(.enabled)
                                        Text(record["headerStatus"] as? String ?? "SIN CLASIFICAR")
                                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                                            .foregroundStyle(.orange)
                                        Text("Header: \(record["signatureHex"] as? String ?? "no disponible")")
                                            .font(.system(size: 9, design: .monospaced))
                                            .foregroundStyle(.white.opacity(0.45))
                                            .textSelection(.enabled)
                                        if (record["kind"] as? String) == "FF" {
                                            Button { openFastFile(record) } label: {
                                                Label("Abrir FF en lectura", systemImage: "doc.text.magnifyingglass")
                                                    .font(.caption.weight(.semibold))
                                            }.tint(.orange)
                                        }
                                    }
                                    .listRowBackground(Color.white.opacity(0.05))
                                }
                            }
                        }
                        .scrollContentBackground(.hidden)
                    }
                }
            }
            .navigationTitle("Inspector de archivos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cerrar") {
                        activeFFSession?.close()
                        activeFFSession = nil
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Revisar", action: scan).disabled(isScanning)
                }
            }
            .preferredColorScheme(.dark)
        }
        .task { scan() }
    }

    private func summaryRow(_ title: String, _ value: Int) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text("\(value)").monospacedDigit().foregroundStyle(.orange)
        }
        .font(.system(size: 11, weight: .bold, design: .monospaced))
        .listRowBackground(Color.white.opacity(0.05))
    }

    private func kindColor(_ kind: String) -> Color {
        switch kind {
        case "FF": return .orange
        case "SABS", "SABL": return .cyan
        default: return .secondary
        }
    }

    private func openFastFile(_ record: [String: Any]) {
        guard let relativePath = record["path"] as? String else { return }
        let fileURL = folderURL.appendingPathComponent(relativePath).standardizedFileURL
        do {
            activeFFSession?.close()
            let session = try FastFilePackageSession.open(url: fileURL)
            activeFFSession = session
            let magic = session.hasRecognizedT6Magic ? "MAGIC T6 reconocido" : "MAGIC no reconocido"
            let size = ByteCountFormatter.string(fromByteCount: Int64(session.fileSize), countStyle: .file)
            sessionStatus = "ABIERTO: \(fileURL.lastPathComponent) · \(magic) · \(size)"
            scanError = nil
        } catch {
            sessionStatus = nil
            scanError = error.localizedDescription
        }
    }

    private func scan() {
        isScanning = true
        scanError = nil
        let path = folderURL.path
        DispatchQueue.global(qos: .utility).async {
            let result = T6FileInspector.scanFolder(atPath: path) as? [[String: Any]] ?? []
            DispatchQueue.main.async {
                if let error = result.first?["error"] as? String {
                    scanError = error
                    records = []
                } else {
                    records = result
                }
                isScanning = false
            }
        }
    }

    private static func byteCount(_ value: NSNumber?) -> String {
        guard let value else { return "—" }
        return ByteCountFormatter.string(fromByteCount: value.int64Value, countStyle: .file)
    }
}
