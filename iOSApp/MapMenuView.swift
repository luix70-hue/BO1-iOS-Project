import SwiftUI
import UIKit
import BO1Core

struct MapMenuView: View {
    @ObservedObject private var gameFolder = Xbox360FolderManager.shared
    @State private var showingFolderPicker = false
    @State private var showingSettings = false
    @State private var showingMatch = false
    @State private var showingPackageInspector = false

    private var kinoMap: ZombiesMapDefinition {
        ZombiesMapCatalog.map(withID: "kino-der-toten")!
    }

    var body: some View {
        ZStack {
            Color(red: 0.025, green: 0.035, blue: 0.05).ignoresSafeArea()
            VStack(spacing: 18) {
                HStack {
                    Spacer()
                    Button { showingSettings = true } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 44, height: 44)
                            .background(Color.white.opacity(0.08))
                            .clipShape(Circle())
                    }
                    .accessibilityLabel("Ajustes de gráficos y FPS")
                }

                Spacer(minLength: 18)

                VStack(spacing: 8) {
                    Text("BLACK OPS ZOMBIES")
                        .font(.system(size: 27, weight: .black, design: .rounded))
                        .tracking(1.5)
                        .foregroundStyle(.white)
                    Text("KINO DER TOTEN · iOS")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(1.5)
                        .foregroundStyle(Color.orange)
                }

                Button { showingFolderPicker = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "folder.fill")
                        Text(gameFolder.hasLinkedFolder ? "CAMBIAR CARPETA DEL JUEGO" : "SELECCIONAR CARPETA DEL JUEGO")
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                    }
                    .font(.system(size: 12, weight: .heavy, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(18)
                    .frame(maxWidth: .infinity)
                    .background(Color.white.opacity(0.09))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                if gameFolder.hasLinkedFolder {
                    Button { showingPackageInspector = true } label: {
                        Label("INSPECCIONAR ARCHIVOS FF / IPAK", systemImage: "doc.text.magnifyingglass")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(.orange)
                            .frame(maxWidth: .infinity)
                            .padding(14)
                            .background(Color.orange.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }

                Button { showingMatch = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "play.fill")
                        Text("JUGAR · KINO DER TOTEN")
                        Spacer()
                        if !gameFolder.hasLinkedFolder { Image(systemName: "lock.fill") }
                    }
                    .font(.system(size: 13, weight: .black, design: .monospaced))
                    .foregroundStyle(gameFolder.hasLinkedFolder ? .black : .white.opacity(0.38))
                    .padding(18)
                    .frame(maxWidth: .infinity)
                    .background(gameFolder.hasLinkedFolder ? Color.orange : Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(!gameFolder.hasLinkedFolder)

                if gameFolder.hasLinkedFolder {
                    VStack(spacing: 5) {
                        Text("CARPETA VINCULADA")
                            .foregroundStyle(.green)
                        Text("\(gameFolder.detectedFastFiles.count) .FF · \(gameFolder.detectedIPAKFiles.count) .IPAK")
                            .foregroundStyle(.white.opacity(0.58))
                    }
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .multilineTextAlignment(.center)
                } else {
                    Text("Selecciona la carpeta del juego para habilitar la partida.")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.48))
                        .multilineTextAlignment(.center)
                }

                Spacer()
                Text("Partida jugable experimental. Los paquetes .FF/.IPAK se inventarían; todavía no se interpretan como recursos originales.")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.32))
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 16)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showingFolderPicker) {
            Xbox360FolderPicker { url in
                gameFolder.selectFolder(url)
                showingFolderPicker = false
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showingSettings) {
            GraphicsFPSSettingsView()
        }
        .fullScreenCover(isPresented: $showingMatch) {
            Playable3DMapView(map: kinoMap)
                .ignoresSafeArea()
        }
    }
}

private struct GraphicsFPSSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("targetFPS") private var targetFPS = 60
    @AppStorage("controlMode") private var controlMode = "touch"
    @State private var showingMetalRenderer = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.025, green: 0.035, blue: 0.05).ignoresSafeArea()
                VStack(alignment: .leading, spacing: 22) {
                    Text("GRÁFICOS")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.orange)
                    Button { showingMetalRenderer = true } label: {
                        Label("PROBAR RENDERER METAL", systemImage: "cpu")
                            .font(.system(size: 12, weight: .heavy, design: .monospaced))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(16)
                            .background(Color.orange)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    Text("FPS OBJETIVO")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.orange)
                    Picker("FPS objetivo", selection: $targetFPS) {
                        Text("30 FPS").tag(30)
                        Text("60 FPS").tag(60)
                        Text("120 FPS").tag(120)
                    }
                    .pickerStyle(.segmented)
                    Text("CONTROLES")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.orange)
                    Picker("Tipo de control", selection: $controlMode) {
                        Text("Táctiles").tag("touch")
                        Text("Xbox Controller").tag("xbox")
                    }
                    .pickerStyle(.segmented)
                    Text(controlMode == "touch"
                         ? "Joystick izquierdo, cámara táctil, disparo, apuntar, saltar y recargar."
                         : "Conecta un mando Xbox Bluetooth. Stick izquierdo: movimiento · gatillo: disparar · X: recargar.")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.58))
                    Text("El límite real depende de la pantalla, el dispositivo y la carga gráfica.")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.55))
                    Spacer()
                }
                .padding(22)
            }
            .navigationTitle("Gráficos y FPS")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Listo") { dismiss() }
                }
            }
            .preferredColorScheme(.dark)
        }
        .fullScreenCover(isPresented: $showingMetalRenderer) {
            MetalMeshTestView().ignoresSafeArea()
        }
    }
}
