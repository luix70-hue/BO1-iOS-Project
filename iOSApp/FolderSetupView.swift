import SwiftUI

struct FolderSetupView: View {
    @ObservedObject private var folderManager = ExternalGameFolderManager.shared
    @State private var showingFolderPicker = false
    @State private var showingXbox360Picker = false
    @State private var showingISOPicker = false
    @State private var importFolderError: String?
    @ObservedObject private var xbox360Manager = Xbox360FolderManager.shared
    var onContinue: () -> Void

    private let folders = ["maps", "weapons", "textures", "sounds"]

    var body: some View {
        ZStack {
            Color(red: 0.025, green: 0.035, blue: 0.05).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                Text("NIGHT SHIFT")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(.white)
                Text("CONFIGURACIÓN DE RECURSOS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundStyle(.orange)

                Text("Vincula una carpeta local BO1Data para que el juego pueda buscar recursos externos. También puedes continuar con los recursos integrados.")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.7))

                Button {
                    do {
                        let folder = try folderManager.createAppImportFolder()
                        xbox360Manager.useAppImportFolder(folder)
                    } catch {
                        importFolderError = error.localizedDescription
                    }
                } label: {
                    Label("Crear carpeta para importar el juego", systemImage: "folder.badge.plus")
                        .font(.system(size: 14, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(15)
                        .background(Color.orange)
                        .foregroundStyle(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                Text("En Archivos > En mi iPhone > Night Shift podrás copiar los archivos .ff y .ipak dentro de NightShiftImport.")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.55))
                if let importFolderError {
                    Text(importFolderError).font(.system(size: 10)).foregroundStyle(.red)
                }

                Button {
                    showingFolderPicker = true
                } label: {
                    Label("Vincular carpeta BO1Data", systemImage: "folder.badge.plus")
                        .font(.system(size: 14, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(15)
                        .background(Color.orange)
                        .foregroundStyle(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                Button {
                    showingXbox360Picker = true
                } label: {
                    Label("Vincular carpeta Xbox 360 (.ff)", systemImage: "externaldrive.badge.plus")
                        .font(.system(size: 13, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(13)
                        .background(Color.white.opacity(0.10))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                Button {
                    showingISOPicker = true
                } label: {
                    Label("Vincular imagen Xbox 360 (.iso)", systemImage: "opticaldisc")
                        .font(.system(size: 13, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(13)
                        .background(Color.white.opacity(0.10))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                if xbox360Manager.hasLinkedFolder {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("ARCHIVOS .FF: " + (xbox360Manager.detectedFastFiles.isEmpty ? "ninguno" : xbox360Manager.detectedFastFiles.joined(separator: ", ")))
                        Text("PAQUETES .IPAK: " + (xbox360Manager.detectedIPAKFiles.isEmpty ? "ninguno" : xbox360Manager.detectedIPAKFiles.joined(separator: ", ")))
                        Text("\(xbox360Manager.detectedAssetCount) archivos .ff/.ipak detectados en subcarpetas incluidas")
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.green)
                }
                if let iso = xbox360Manager.isoInspection {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ISO VINCULADO: " + iso.fileName)
                        Text(String(format: "%.2f GB · sectores de %d bytes", Double(iso.byteCount) / 1_000_000_000, iso.sectorSize))
                        Text("Solo se leyó una pequeña cabecera; aún no se indexan archivos internos.")
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.green)
                }

                VStack(spacing: 0) {
                    ForEach(folders, id: \.self) { folder in
                        HStack {
                            Image(systemName: "folder")
                                .foregroundStyle(.orange)
                            Text(folder)
                                .foregroundStyle(.white)
                            Spacer()
                            Text("\(folderManager.fileCount(in: folder)) archivos")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                        .padding(.vertical, 11)
                        if folder != folders.last {
                            Divider().overlay(.white.opacity(0.1))
                        }
                    }
                }
                .padding(.horizontal, 13)
                .background(.white.opacity(0.055))
                .clipShape(RoundedRectangle(cornerRadius: 10))

                if folderManager.hasLinkedFolder {
                    Text("Carpeta vinculada: \(folderManager.folderURL?.lastPathComponent ?? "BO1Data")")
                        .font(.system(size: 11))
                        .foregroundStyle(.green)
                    if !folderManager.detectedMaps.isEmpty {
                        Text("Mapas detectados: " + folderManager.detectedMaps.joined(separator: ", "))
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }

                Button("Continuar sin carpeta (Modo Integrado)", action: onContinue)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(14)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.25)))
                Spacer(minLength: 0)
            }
            .padding(22)
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showingFolderPicker) {
            GameFolderDocumentPicker { url in
                folderManager.acceptFolder(url)
                showingFolderPicker = false
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showingXbox360Picker) {
            Xbox360FolderPicker { url in
                xbox360Manager.selectFolder(url)
                showingXbox360Picker = false
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showingISOPicker) {
            Xbox360ISOPicker { url in
                xbox360Manager.selectISO(url)
                showingISOPicker = false
            }
            .ignoresSafeArea()
        }
    }
}
