import SwiftUI
import UIKit
import BO1Core

struct MapMenuView: View {
    @State private var selectedMap: ZombiesMapDefinition?
    @State private var showRemasterRenderer = false
    @State private var showFolderSetup = false
    @ObservedObject private var xbox360Manager = Xbox360FolderManager.shared

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ZStack {
            Color(red: 0.025, green: 0.035, blue: 0.05).ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("ZOMBIES")
                            .font(.system(size: 34, weight: .black, design: .rounded))
                            .tracking(3)
                            .foregroundStyle(.white)
                        Text("BLACK OPS · SELECTOR DE MAPAS")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .tracking(1.5)
                            .foregroundStyle(Color.orange)
                    }
                    .padding(.top, 28)

                    Button {
                        showFolderSetup = true
                    } label: {
                        HStack {
                            Image(systemName: "folder")
                            Text("CARPETA DE RECURSOS")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                        }
                        .font(.system(size: 10, weight: .heavy, design: .monospaced))
                        .foregroundStyle(.white)
                        .padding(14)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                    }

                    Button {
                        showRemasterRenderer = true
                    } label: {
                        HStack {
                            Image(systemName: "cpu")
                            Text("PROBAR RENDERER METAL · REMASTER ULTRA")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                        }
                        .font(.system(size: 10, weight: .heavy, design: .monospaced))
                        .foregroundStyle(.black)
                        .padding(14)
                        .background(Color.orange)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                    }

                    if let iso = xbox360Manager.isoInspection {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("IMAGEN XBOX 360 VINCULADA")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color.orange)
                            HStack {
                                Image(systemName: "opticaldisc")
                                    .foregroundStyle(Color.orange)
                                Text(iso.fileName)
                                    .foregroundStyle(.white)
                                Spacer()
                                Text(String(format: "%.2f GB", Double(iso.byteCount) / 1_000_000_000))
                                    .font(.system(size: 9, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.55))
                            }
                            Text("ISO vinculado sin copiarlo. Esta versión solo inspecciona sus metadatos; no detecta ni carga mapas desde su interior.")
                                .font(.system(size: 10))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                        .padding(12)
                        .background(Color.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }

                    if xbox360Manager.hasLinkedFolder {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("PAQUETES DEL MAPA DETECTADOS")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color.orange)
                            packageSection(title: ".FF · FASTFILES", files: xbox360Manager.detectedFastFiles)
                            packageSection(title: ".IPAK · PAQUETES DE IMÁGENES", files: xbox360Manager.detectedIPAKFiles)
                            Text("\(xbox360Manager.detectedAssetCount) archivos .ff/.ipak encontrados, incluyendo subcarpetas.")
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                        .padding(12)
                        .background(Color.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }

                    Text("SELECCIONA UN MAPA")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundStyle(.white.opacity(0.65))

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(ZombiesMapCatalog.all) { map in
                            Button {
                                selectedMap = map
                            } label: {
                                VStack(alignment: .leading, spacing: 12) {
                                    MapArtwork(map: map)
                                        .frame(height: 112)
                                        .clipShape(RoundedRectangle(cornerRadius: 9))

                                    Text(map.displayName.uppercased())
                                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                                        .foregroundStyle(.white)
                                        .lineLimit(2)
                                        .minimumScaleFactor(0.8)

                                    Text(packName(map.pack))
                                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.5))
                                        .lineLimit(1)
                                }
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.white.opacity(0.055))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.white.opacity(0.10), lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text("Los 10 mapas ya pueden abrir la partida de prueba. Cada uno conserva su selección y nombre; los escenarios 3D propios siguen en desarrollo.")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.45))
                        .padding(.top, 4)
                        .padding(.bottom, 28)
                }
                .padding(.horizontal, 18)
            }
        }
        .preferredColorScheme(.dark)
        .fullScreenCover(item: $selectedMap) { map in
            Playable3DMapView(map: map)
        }
        .fullScreenCover(isPresented: $showRemasterRenderer) {
            MetalMeshTestView()
                .ignoresSafeArea()
        }
        .sheet(isPresented: $showFolderSetup) {
            FolderSetupView {
                showFolderSetup = false
            }
        }
    }

    @ViewBuilder
    private func packageSection(title: String, files: [String]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.65))
            if files.isEmpty {
                Text("No se encontraron archivos")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.45))
            } else {
                ForEach(files, id: \.self) { file in
                    HStack(spacing: 6) {
                        Image(systemName: "doc.zipper").foregroundStyle(Color.orange)
                        Text(file).font(.system(size: 9, design: .monospaced)).foregroundStyle(.white)
                    }
                }
            }
        }
    }

    private func packName(_ pack: ZombiesMapPack) -> String {
        switch pack {
        case .baseGame: return "JUEGO BASE"
        case .firstStrike: return "FIRST STRIKE"
        case .escalation: return "ESCALATION"
        case .annihilation: return "ANNIHILATION"
        case .rezurrection: return "REZURRECTION"
        }
    }
}

private struct MapArtwork: View {
    let map: ZombiesMapDefinition

    var body: some View {
        Group {
            if let image = loadMapImage(map.id) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Color(white: 0.12)
                    Image(systemName: "map")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(Color.orange)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .clipped()
    }
}

private struct MapLoadingScreen: View {
    let map: ZombiesMapDefinition
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color(red: 0.025, green: 0.035, blue: 0.05).ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("ZOMBIES")
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(Color.orange)
                    Spacer()
                    Text("CARGA DE MAPA")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.5))
                }

                Spacer()

                MapArtwork(map: map)
                    .frame(maxWidth: .infinity)
                    .frame(height: 245)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding(.bottom, 24)

                Text(map.displayName.uppercased())
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.7)
                    .lineLimit(2)

                Text("PREPARANDO ESCENARIO")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundStyle(Color.orange)
                    .padding(.top, 10)

                Rectangle()
                    .fill(Color.orange.opacity(0.8))
                    .frame(height: 2)
                    .padding(.top, 18)

                Text("Pantalla de carga ilustrativa integrada. La imagen no carga ni contiene la geometría, lógica o recursos necesarios para jugar el mapa.")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.55))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 18)

                Spacer()

                Button("VOLVER A MAPAS") {
                    dismiss()
                }
                .font(.system(size: 12, weight: .heavy, design: .monospaced))
                .tracking(1)
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(Color.orange)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .padding(.bottom, 20)
            }
            .padding(22)
        }
        .preferredColorScheme(.dark)
    }
}

private func loadMapImage(_ mapID: String) -> UIImage? {
    guard let fileName = mapLoadingImageFiles[mapID],
          let url = Bundle.main.url(
            forResource: fileName,
            withExtension: "jpeg",
            subdirectory: "LoadingScreens"
          ) else {
        return nil
    }
    return UIImage(contentsOfFile: url.path)
}

private let mapLoadingImageFiles: [String: String] = [
    "shangri-la": "13F666AA-CD61-4059-BF5C-929E2F8AC2F5",
    "ascension": "1B67420C-8F25-4F5A-AA84-1DDE2228646E",
    "shi-no-numa": "356EBBEB-6EE1-4DFC-BCFA-587932D47724",
    "moon": "76CE8DF5-F46F-4DBD-BE10-9570A06B0126",
    "call-of-the-dead": "7FA2DFC2-68F3-4104-9F3A-A258FD4F3B45",
    "verruckt": "944EFB54-AD50-4E15-AFF1-E9C81398DAFD",
    "five": "A0B286D0-A9CC-471E-8206-076227B8D787",
    "nacht-der-untoten": "ADF69CD6-5030-41E5-A00F-6AF346D252AA",
    "kino-der-toten": "CA009053-0606-423E-90AA-5C9BFE3F8006",
    "der-riese": "D1AA5CDC-C63E-4EF9-8B0C-8DB64615A065"
]
