import SwiftUI

struct FolderSetupView: View {
    @ObservedObject private var folderManager = ExternalGameFolderManager.shared
    @State private var showingFolderPicker = false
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
    }
}
