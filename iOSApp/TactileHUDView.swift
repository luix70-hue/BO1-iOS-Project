import SwiftUI
import UIKit

public struct TactileHUDState {
    public var round: Int
    public var points: Int
    public var magazineAmmo: Int
    public var reserveAmmo: Int
    public var activePerks: [PerkID]
    public var contextualPrompt: String?
    public var knifeAvailable: Bool
    public var weaponName: String

    public init(round: Int = 1, points: Int = 500, magazineAmmo: Int = 8,
                reserveAmmo: Int = 32, activePerks: [PerkID] = [],
                contextualPrompt: String? = nil, knifeAvailable: Bool = true,
                weaponName: String = "M1911") {
        self.round = round
        self.points = points
        self.magazineAmmo = magazineAmmo
        self.reserveAmmo = reserveAmmo
        self.activePerks = activePerks
        self.contextualPrompt = contextualPrompt
        self.knifeAvailable = knifeAvailable
        self.weaponName = weaponName
    }

    public var romanRound: String {
        guard round > 0 else { return "0" }
        let values: [(Int, String)] = [(1000,"M"),(900,"CM"),(500,"D"),(400,"CD"),
                                      (100,"C"),(90,"XC"),(50,"L"),(40,"XL"),
                                      (10,"X"),(9,"IX"),(5,"V"),(4,"IV"),(1,"I")]
        var number = round
        var result = ""
        for (value, symbol) in values {
            while number >= value {
                result += symbol
                number -= value
            }
        }
        return result
    }
}

public struct TactileHUDView: View {
    public let state: TactileHUDState
    public let inputController: FPSInputController

    public init(state: TactileHUDState, inputController: FPSInputController) {
        self.state = state
        self.inputController = inputController
    }

    public var body: some View {
        GeometryReader { geometry in
            let safe = geometry.safeAreaInsets
            let width = geometry.size.width
            let height = geometry.size.height
            let safeMinX = safe.leading
            let safeMaxX = width - safe.trailing
            let safeMinY = safe.top
            let safeMaxY = height - safe.bottom
            let safeWidth = max(1, safeMaxX - safeMinX)
            let safeHeight = max(1, safeMaxY - safeMinY)
            ZStack {
                HUDReadouts(state: state)
                    .allowsHitTesting(false)

                if let prompt = state.contextualPrompt {
                    Text(prompt)
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 11)
                        .background(.black.opacity(0.78))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.65), lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .frame(maxWidth: 290)
                        .position(x: safeMinX + safeWidth * 0.5, y: safeMinY + safeHeight * 0.88)
                        .allowsHitTesting(false)
                }

                FPSButtonGlyph(symbol: "arrow.clockwise", title: "RECARGAR", size: 62)
                    .position(x: safeMinX + safeWidth * 0.91, y: safeMinY + safeHeight * 0.81)
                    .allowsHitTesting(false)
                FPSButtonGlyph(symbol: "scope", title: "ADS", size: 62)
                    .position(x: safeMinX + safeWidth * 0.78, y: safeMinY + safeHeight * 0.64)
                    .allowsHitTesting(false)
                FPSButtonGlyph(symbol: "arrow.up", title: "SALTAR", size: 58)
                    .position(x: safeMinX + safeWidth * 0.68, y: safeMinY + safeHeight * 0.27)
                    .allowsHitTesting(false)
                FPSButtonGlyph(symbol: "arrow.down", title: "AGACHAR", size: 58)
                    .position(x: safeMinX + safeWidth * 0.78, y: safeMinY + safeHeight * 0.44)
                    .allowsHitTesting(false)
                FPSButtonGlyph(symbol: "hand.raised.fill", title: "CUCHILLO", size: 58)
                    .position(x: safeMinX + safeWidth * 0.91, y: safeMinY + safeHeight * 0.09)
                    .opacity(state.knifeAvailable ? 1 : 0.35)
                    .allowsHitTesting(false)
                FPSButtonGlyph(symbol: "scope", title: "FUEGO", size: 98, prominent: true)
                    .position(x: safeMinX + safeWidth * 0.91, y: safeMinY + safeHeight * 0.44)
                    .allowsHitTesting(false)
                FPSButtonGlyph(symbol: "flame.fill", title: "FUEGO", size: 72)
                    .position(x: safeMinX + safeWidth * 0.10, y: safeMinY + safeHeight * 0.57)
                    .allowsHitTesting(false)

                FPSInputSurface(controller: inputController)
                    .ignoresSafeArea()
            }
            .frame(width: width, height: height)
        }
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
        .onAppear {
            inputController.contextInteractionEnabled = state.contextualPrompt != nil
            inputController.knifeEnabled = state.knifeAvailable
        }
        .onChange(of: state.contextualPrompt) { prompt in
            inputController.contextInteractionEnabled = prompt != nil
        }
        .onChange(of: state.knifeAvailable) { available in
            inputController.knifeEnabled = available
        }
    }
}

/// Place the Metal view and transparent touch HUD in the same SwiftUI coordinate space.
/// Example: FPSMetalHUDContainer(metalContent: MetalMeshTestView(), state: hudState,
///                              inputController: inputController)
public struct FPSMetalHUDContainer<MetalContent: View>: View {
    private let metalContent: MetalContent
    private let state: TactileHUDState
    private let inputController: FPSInputController

    public init(metalContent: MetalContent, state: TactileHUDState,
                inputController: FPSInputController) {
        self.metalContent = metalContent
        self.state = state
        self.inputController = inputController
    }

    public var body: some View {
        ZStack {
            metalContent
            TactileHUDView(state: state, inputController: inputController)
        }
        .ignoresSafeArea()
    }
}

private struct HUDReadouts: View {
    let state: TactileHUDState

    var body: some View {
        GeometryReader { geometry in
            let safe = geometry.safeAreaInsets
            VStack {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(state.romanRound)
                            .font(.system(size: 30, weight: .black, design: .rounded))
                            .foregroundStyle(Color(red: 0.82, green: 0.12, blue: 0.10))
                        Text("RONDA \(state.round)")
                            .font(.system(size: 9, weight: .heavy, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                    Spacer()
                    Text(state.weaponName.uppercased())
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(state.points.formatted())
                            .font(.system(size: 23, weight: .black, design: .rounded))
                            .foregroundStyle(Color(red: 1, green: 0.83, blue: 0.25))
                        Text("PUNTOS")
                            .font(.system(size: 9, weight: .heavy, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
                .padding(.leading, safe.leading + 18)
                .padding(.trailing, safe.trailing + 18)
                .padding(.top, safe.top + 12)
                Spacer()
                HStack(alignment: .bottom) {
                    HStack(spacing: 7) {
                        ForEach(state.activePerks, id: \.self) { perk in
                            PerkGlyph(perk: perk)
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("\(state.magazineAmmo)")
                            .font(.system(size: 31, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                        Text("/ \(state.reserveAmmo)")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.75))
                        Text("MUNICIÓN")
                            .font(.system(size: 8, weight: .heavy, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }
                .padding(.horizontal, safe.leading + 18)
                .padding(.bottom, safe.bottom + 12)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct PerkGlyph: View {
    let perk: PerkID
    private var symbol: String {
        switch perk {
        case .juggernog: return "shield.fill"
        case .quickRevive: return "cross.case.fill"
        case .speedCola: return "bolt.fill"
        case .doubleTapRootBeer: return "repeat"
        case .phdFlopper: return "burst.fill"
        case .staminUp: return "figure.run"
        case .deadshotDaiquiri: return "scope"
        case .muleKick: return "figure.walk"
        }
    }
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .black))
            .foregroundStyle(.white)
            .frame(width: 31, height: 31)
            .background(Color(red: 0.35, green: 0.12, blue: 0.10).opacity(0.9))
            .clipShape(Circle())
            .overlay(Circle().stroke(.white.opacity(0.7), lineWidth: 1))
    }
}

private struct FPSButtonGlyph: View {
    let symbol: String
    let title: String
    let size: CGFloat
    var prominent = false

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.system(size: prominent ? 27 : 19, weight: .black))
            Text(title)
                .font(.system(size: 8, weight: .black, design: .monospaced))
        }
        .foregroundStyle(.white)
        .frame(width: size, height: size)
        .background(prominent ? Color.white.opacity(0.25) : Color.black.opacity(0.42))
        .clipShape(Circle())
        .overlay(Circle().stroke(.white.opacity(prominent ? 0.85 : 0.4), lineWidth: prominent ? 2 : 1))
    }
}
