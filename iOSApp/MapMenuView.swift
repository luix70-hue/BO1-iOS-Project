import SwiftUI
import BO1Core

struct MapMenuView: View {
    @State private var selectedMap: ZombiesMapDefinition?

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
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 9)
                                            .fill(
                                                LinearGradient(
                                                    colors: [
                                                        Color(red: 0.18, green: 0.20, blue: 0.22),
                                                        Color(red: 0.07, green: 0.08, blue: 0.10)
                                                    ],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                )
                                            )
                                        Image(systemName: "map")
                                            .font(.system(size: 28, weight: .light))
                                            .foregroundStyle(Color.orange.opacity(0.9))
                                    }
                                    .frame(height: 78)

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

                    Text("Selector y pantallas de carga en desarrollo. Los escenarios y recursos originales todavía no están integrados.")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.45))
                        .padding(.top, 4)
                        .padding(.bottom, 28)
                }
                .padding(.horizontal, 18)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(item: $selectedMap) { map in
            MapLoadingScreen(map: map)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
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

                HStack(spacing: 12) {
                    ProgressView()
                        .tint(.orange)
                    Text("Pantalla de carga de demostración")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                }
                .padding(.top, 22)

                Text("Los archivos, geometría y recursos originales de este mapa todavía no están integrados. Esta pantalla es la interfaz; no significa que el mapa ya se pueda jugar.")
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
