import SwiftUI
import BO1Core
import AVFoundation

/// Original top-down survival prototype for the first playable match.
/// This is not a recreation of Call of Duty assets or gameplay code.
struct ZombiesPlayableMatchView: View {
    let map: ZombiesMapDefinition
    var isCooperativeMatch: Bool = false
    @Environment(\.dismiss) private var dismiss
    @State private var player = CGPoint(x: 0.5, y: 0.58)
    @State private var moveInput = CGVector.zero
    @State private var enemies: [CGPoint] = []
    @State private var bullets: [CGPoint] = []
    @State private var health = 100
    @State private var points = 0
    @State private var round = 1
    @State private var killsThisRound = 0
    @State private var isFiring = false
    @State private var sounds = GameSoundPlayer()
    @State private var gameOver = false
    @State private var lastTick = Date()
    @State private var spawnClock: TimeInterval = 0
    @State private var fireClock: TimeInterval = 0
    @State private var damageClock: TimeInterval = 0
    @State private var weaponName = "PISTOLA"
    @State private var boxResult: String?
    @State private var boxMessage: String?
    @State private var unlockedDoors: Set<String> = []
    @State private var purchasedPerks: Set<String> = []
    @State private var quickRevivesRemaining = 5

    private let roundLength = 6
    private let mysteryBoxCost = 950
    private let doors: [(id: String, name: String, cost: Int, x: CGFloat)] = [
        ("west", "PUERTA OESTE", 750, 0.36),
        ("east", "PUERTA ESTE", 1000, 0.64)
    ]
    private var quickReviveCost: Int { isCooperativeMatch ? 1500 : 500 }
    private var perks: [(id: String, name: String, cost: Int, symbol: String)] {
        [
            ("jugger", "JUGGERNOG", 2500, "heart.fill"),
            ("speed", "SPEED COLA", 2000, "bolt.fill"),
            ("doubletap", "DOUBLE TAP", 2000, "bolt.circle.fill"),
            ("revive", "QUICK REVIVE", quickReviveCost, "cross.case.fill")
        ]
    }

    private var maxHealth: Int { purchasedPerks.contains("jugger") ? 200 : 100 }

    private var boxPosition: CGPoint {
        switch map.id {
        case "five": return CGPoint(x: 0.72, y: 0.31)
        case "ascension": return CGPoint(x: 0.28, y: 0.31)
        case "call-of-the-dead": return CGPoint(x: 0.72, y: 0.58)
        case "shangri-la": return CGPoint(x: 0.28, y: 0.58)
        case "moon": return CGPoint(x: 0.50, y: 0.29)
        case "nacht-der-untoten": return CGPoint(x: 0.72, y: 0.31)
        case "verruckt": return CGPoint(x: 0.28, y: 0.31)
        case "shi-no-numa": return CGPoint(x: 0.72, y: 0.58)
        case "der-riese": return CGPoint(x: 0.28, y: 0.58)
        default: return CGPoint(x: 0.50, y: 0.30)
        }
    }

    private var accentColor: Color {
        switch map.id {
        case "kino-der-toten": return .orange
        case "five": return .red
        case "ascension": return .cyan
        case "call-of-the-dead": return .teal
        case "shangri-la": return .yellow
        case "moon": return .indigo
        case "verruckt": return .purple
        case "shi-no-numa": return .green
        case "der-riese": return .pink
        default: return .orange
        }
    }

    private var arenaColor: Color {
        switch map.id {
        case "kino-der-toten": return Color(red: 0.16, green: 0.12, blue: 0.10)
        case "five": return Color(red: 0.12, green: 0.13, blue: 0.16)
        case "ascension": return Color(red: 0.10, green: 0.15, blue: 0.17)
        case "call-of-the-dead": return Color(red: 0.10, green: 0.16, blue: 0.17)
        case "shangri-la": return Color(red: 0.17, green: 0.15, blue: 0.09)
        case "moon": return Color(red: 0.10, green: 0.11, blue: 0.19)
        case "verruckt": return Color(red: 0.15, green: 0.10, blue: 0.15)
        case "shi-no-numa": return Color(red: 0.10, green: 0.16, blue: 0.12)
        case "der-riese": return Color(red: 0.17, green: 0.10, blue: 0.10)
        default: return Color(red: 0.13, green: 0.14, blue: 0.14)
        }
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color(red: 0.025, green: 0.035, blue: 0.05).ignoresSafeArea()

                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: gameOver)) { timeline in
                    Canvas { context, size in
                        drawArena(in: context, size: size)
                    }
                    .onChange(of: timeline.date) { newDate in
                        tick(at: newDate, size: geometry.size)
                    }
                }

                VStack(spacing: 0) {
                    HStack {
                        Button("‹ MAPAS") { dismiss() }
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(.orange)
                        Spacer()
                        Text("\(map.displayName.uppercased()) · PROTOTIPO")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                        Spacer()
                        Text("RONDA \(round)")
                            .font(.system(size: 13, weight: .black, design: .monospaced))
                            .foregroundStyle(accentColor)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)

                    HStack(spacing: 14) {
                        Label("\(points)", systemImage: "star.fill")
                        Label("\(health) HP", systemImage: "heart.fill")
                        if purchasedPerks.contains("revive") && !isCooperativeMatch {
                            Label("REVIVIR \(quickRevivesRemaining)", systemImage: "cross.case.fill")
                        }
                        Label("\(enemies.count) Z", systemImage: "figure.walk")
                    }
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.top, 12)

                    HStack(spacing: 8) {
                        Image(systemName: "shippingbox.fill")
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("CAJA MISTERIOSA")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                            Text("ARMA: \(weaponName) · 950 PTS")
                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.65))
                        }
                        Spacer()
                        Button("USAR") { useMysteryBox() }
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(Color.orange)
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                            .disabled(points < mysteryBoxCost)
                            .opacity(points >= mysteryBoxCost ? 1 : 0.45)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Color.black.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    .padding(.horizontal, 18)
                    .padding(.top, 18)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(doors, id: \.id) { door in
                                Button {
                                    buyDoor(door.id, cost: door.cost)
                                } label: {
                                    VStack(spacing: 3) {
                                        Image(systemName: unlockedDoors.contains(door.id) ? "door.left.hand.open" : "door.left.hand.closed")
                                        Text(unlockedDoors.contains(door.id) ? "ABIERTA" : "\(door.cost) PTS")
                                            .font(.system(size: 8, weight: .black, design: .monospaced))
                                        Text(door.name).font(.system(size: 7, weight: .bold, design: .monospaced))
                                    }
                                    .foregroundStyle(unlockedDoors.contains(door.id) ? .green : .white)
                                    .padding(9).background(Color.black.opacity(0.72))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                .disabled(unlockedDoors.contains(door.id))
                            }
                            ForEach(perks, id: \.id) { perk in
                                Button {
                                    buyPerk(perk.id, cost: perk.cost)
                                } label: {
                                    VStack(spacing: 3) {
                                        Image(systemName: perk.symbol)
                                        Text(purchasedPerks.contains(perk.id) ? "COMPRADO" : "\(perk.cost) PTS")
                                            .font(.system(size: 8, weight: .black, design: .monospaced))
                                        Text(perk.name).font(.system(size: 7, weight: .bold, design: .monospaced))
                                    }
                                    .foregroundStyle(purchasedPerks.contains(perk.id) ? .green : accentColor)
                                    .padding(9).background(Color.black.opacity(0.72))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                .disabled(purchasedPerks.contains(perk.id))
                            }
                        }
                        .padding(.horizontal, 18)
                    }
                    .padding(.top, 10)

                    Spacer()

                    HStack(alignment: .bottom) {
                        VStack(spacing: 5) {
                            Text("MOVER")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.65))
                            ZStack {
                                Circle().fill(.white.opacity(0.10))
                                Circle().stroke(.white.opacity(0.35), lineWidth: 2)
                                Circle().fill(accentColor.opacity(0.85))
                                    .frame(width: 34, height: 34)
                                    .offset(x: moveInput.dx * 28, y: moveInput.dy * 28)
                            }
                            .frame(width: 112, height: 112)
                            .contentShape(Circle())
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        let dx = value.translation.width / 42
                                        let dy = value.translation.height / 42
                                        let length = max(1, sqrt(dx * dx + dy * dy))
                                        moveInput = CGVector(dx: dx / length, dy: dy / length)
                                    }
                                    .onEnded { _ in moveInput = .zero }
                            )
                        }

                        Spacer()

                        VStack(spacing: 5) {
                            Text("DISPARAR")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.65))
                            Circle()
                                .fill(isFiring ? accentColor : accentColor.opacity(0.72))
                                .overlay(Circle().stroke(.white.opacity(0.7), lineWidth: 2))
                                .overlay(Image(systemName: "scope").font(.system(size: 30, weight: .bold)).foregroundStyle(.black))
                                .frame(width: 82, height: 82)
                                .scaleEffect(isFiring ? 0.94 : 1)
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { _ in isFiring = true }
                                        .onEnded { _ in isFiring = false }
                                )
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }

                if let result = boxResult ?? boxMessage {
                    Color.black.opacity(0.68).ignoresSafeArea()
                    VStack(spacing: 12) {
                        Image(systemName: boxResult == nil ? "info.circle.fill" : "shippingbox.fill")
                            .font(.system(size: 34))
                            .foregroundStyle(.orange)
                        Text(boxResult == nil ? "CAJA MISTERIOSA" : "¡ARMA CONSEGUIDA!")
                            .font(.system(size: 19, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                        Text(result)
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .foregroundStyle(.orange)
                        Button("CONTINUAR") {
                            boxResult = nil
                            boxMessage = nil
                        }
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                        .background(.orange)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .padding(24)
                    .background(Color(red: 0.08, green: 0.09, blue: 0.11))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .padding(28)
                }

                if gameOver {
                    Color.black.opacity(0.78).ignoresSafeArea()
                    VStack(spacing: 14) {
                        Text("FIN DE LA PARTIDA")
                            .font(.system(size: 25, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                        Text("PUNTOS  \(points)   ·   RONDA  \(round)")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundStyle(.orange)
                        Button("VOLVER A INTENTAR") { restart() }
                            .font(.system(size: 12, weight: .black, design: .monospaced))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 14)
                            .background(.orange)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        Button("VOLVER A MAPAS") { dismiss() }
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }
            }
            .preferredColorScheme(.dark)
            .onAppear { lastTick = Date() }
        }
    }

    private func drawArena(in context: GraphicsContext, size: CGSize) {
        let arena = CGRect(x: size.width * 0.06, y: size.height * 0.15,
                           width: size.width * 0.88, height: size.height * 0.58)

        // Piso modular con variación sutil para dar profundidad sin usar recursos externos.
        context.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .color(Color(red: 0.018, green: 0.024, blue: 0.032)))
        context.fill(Path(arena), with: .color(arenaColor))

        let tileW = arena.width / 8
        let tileH = arena.height / 5
        for row in 0..<5 {
            for column in 0..<8 {
                let tile = CGRect(x: arena.minX + CGFloat(column) * tileW + 1,
                                  y: arena.minY + CGFloat(row) * tileH + 1,
                                  width: tileW - 2, height: tileH - 2)
                let shade = (row + column).isMultiple(of: 2) ? 0.035 : 0.012
                context.fill(Path(tile), with: .color(.white.opacity(shade)))
            }
        }

        // Líneas de juntas del suelo.
        for index in 1..<8 {
            let x = arena.minX + arena.width * CGFloat(index) / 8
            var line = Path()
            line.move(to: CGPoint(x: x, y: arena.minY))
            line.addLine(to: CGPoint(x: x, y: arena.maxY))
            context.stroke(line, with: .color(.black.opacity(0.20)), lineWidth: 1)
        }
        for index in 1..<5 {
            let y = arena.minY + arena.height * CGFloat(index) / 5
            var line = Path()
            line.move(to: CGPoint(x: arena.minX, y: y))
            line.addLine(to: CGPoint(x: arena.maxX, y: y))
            context.stroke(line, with: .color(.black.opacity(0.20)), lineWidth: 1)
        }

        // Bordes gruesos y luminarias decorativas.
        context.stroke(Path(arena), with: .color(.black.opacity(0.75)), lineWidth: 12)
        context.stroke(Path(arena.insetBy(dx: 5, dy: 5)),
                       with: .color(accentColor.opacity(0.8)), lineWidth: 2)
        for index in 0..<4 {
            let x = arena.minX + arena.width * (CGFloat(index) + 0.5) / 4
            let lamp = CGRect(x: x - 5, y: arena.minY + 8, width: 10, height: 5)
            context.fill(Path(roundedRect: lamp, cornerRadius: 2),
                         with: .color(accentColor.opacity(0.85)))
            let glow = CGRect(x: x - 20, y: arena.minY + 12, width: 40, height: 25)
            context.fill(Path(ellipseIn: glow), with: .color(accentColor.opacity(0.07)))
        }

        // Coberturas y columnas originales del escenario de prueba.
        let props: [CGRect] = [
            CGRect(x: arena.minX + arena.width * 0.18, y: arena.minY + arena.height * 0.25, width: 34, height: 25),
            CGRect(x: arena.minX + arena.width * 0.68, y: arena.minY + arena.height * 0.22, width: 42, height: 28),
            CGRect(x: arena.minX + arena.width * 0.43, y: arena.minY + arena.height * 0.68, width: 38, height: 24),
            CGRect(x: arena.minX + arena.width * 0.82, y: arena.minY + arena.height * 0.72, width: 25, height: 34)
        ]
        for (index, rect) in props.enumerated() {
            let shadow = rect.offsetBy(dx: 3, dy: 5)
            context.fill(Path(roundedRect: shadow, cornerRadius: 5),
                         with: .color(.black.opacity(0.42)))
            context.fill(Path(roundedRect: rect, cornerRadius: 5),
                         with: .color(Color(red: 0.20, green: 0.22, blue: 0.23)))
            context.stroke(Path(roundedRect: rect, cornerRadius: 5),
                           with: .color(.white.opacity(0.18)), lineWidth: 1.5)
            let stripe = CGRect(x: rect.minX + 5, y: rect.minY + 5,
                                width: max(3, rect.width - 10), height: 3)
            context.fill(Path(roundedRect: stripe, cornerRadius: 1),
                         with: .color(index.isMultiple(of: 2) ? accentColor.opacity(0.7) : .white.opacity(0.25)))
        }

        // Puertas comprables del escenario.
        for door in doors {
            let centerX = door.x * size.width
            let rect = CGRect(x: centerX - 7, y: size.height * 0.385,
                              width: 14, height: size.height * 0.09)
            let isOpen = unlockedDoors.contains(door.id)
            context.fill(Path(roundedRect: rect, cornerRadius: 3),
                         with: .color(isOpen ? .green.opacity(0.20) : .brown.opacity(0.95)))
            context.stroke(Path(roundedRect: rect, cornerRadius: 3),
                           with: .color(isOpen ? .green : .orange), lineWidth: 2)
            if !isOpen {
                var bars = Path()
                for offset in [-4.0, 0.0, 4.0] {
                    bars.move(to: CGPoint(x: centerX + offset, y: rect.minY + 3))
                    bars.addLine(to: CGPoint(x: centerX + offset, y: rect.maxY - 3))
                }
                context.stroke(bars, with: .color(.black.opacity(0.8)), lineWidth: 2)
            }
        }

        // Caja misteriosa original: su posición cambia según el mapa seleccionado.
        let boxCenter = CGPoint(x: boxPosition.x * size.width, y: boxPosition.y * size.height)
        let boxRect = CGRect(x: boxCenter.x - 20, y: boxCenter.y - 13, width: 40, height: 26)
        context.fill(Path(roundedRect: boxRect.offsetBy(dx: 3, dy: 4), cornerRadius: 4),
                     with: .color(.black.opacity(0.5)))
        context.fill(Path(roundedRect: boxRect, cornerRadius: 4),
                     with: .color(Color(red: 0.30, green: 0.19, blue: 0.10)))
        context.stroke(Path(roundedRect: boxRect, cornerRadius: 4),
                       with: .color(.orange), lineWidth: 2)
        let lid = CGRect(x: boxRect.minX - 2, y: boxRect.minY - 6, width: 44, height: 8)
        context.fill(Path(roundedRect: lid, cornerRadius: 3), with: .color(.orange))
        context.fill(Path(roundedRect: CGRect(x: boxCenter.x - 3, y: boxCenter.y - 5, width: 6, height: 12), cornerRadius: 2),
                     with: .color(.yellow))

        // Enemigos con sombra, cuerpo, cabeza, extremidades y ojos.
        for enemy in enemies {
            let p = CGPoint(x: enemy.x * size.width, y: enemy.y * size.height)
            let shadow = CGRect(x: p.x - 13, y: p.y + 5, width: 26, height: 10)
            context.fill(Path(ellipseIn: shadow), with: .color(.black.opacity(0.42)))

            var limbs = Path()
            limbs.move(to: CGPoint(x: p.x - 5, y: p.y + 3))
            limbs.addLine(to: CGPoint(x: p.x - 12, y: p.y + 11))
            limbs.move(to: CGPoint(x: p.x + 5, y: p.y + 3))
            limbs.addLine(to: CGPoint(x: p.x + 12, y: p.y + 11))
            context.stroke(limbs, with: .color(Color(red: 0.30, green: 0.39, blue: 0.27)), lineWidth: 4)

            let torso = CGRect(x: p.x - 9, y: p.y - 5, width: 18, height: 19)
            context.fill(Path(ellipseIn: torso),
                         with: .color(Color(red: 0.28, green: 0.43, blue: 0.25)))
            context.stroke(Path(ellipseIn: torso), with: .color(.black.opacity(0.65)), lineWidth: 1.5)
            let head = CGRect(x: p.x - 7, y: p.y - 13, width: 14, height: 14)
            context.fill(Path(ellipseIn: head),
                         with: .color(Color(red: 0.53, green: 0.57, blue: 0.39)))
            context.fill(Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 7, width: 3, height: 2)),
                         with: .color(.red))
            context.fill(Path(ellipseIn: CGRect(x: p.x + 1, y: p.y - 7, width: 3, height: 2)),
                         with: .color(.red))
        }

        // Jugador con sombra, uniforme, contorno y dirección hacia el enemigo más cercano.
        let playerPoint = CGPoint(x: player.x * size.width, y: player.y * size.height)
        let shadow = CGRect(x: playerPoint.x - 16, y: playerPoint.y + 8, width: 32, height: 12)
        context.fill(Path(ellipseIn: shadow), with: .color(.black.opacity(0.5)))

        if let nearest = enemies.min(by: {
            hypot($0.x - player.x, $0.y - player.y) < hypot($1.x - player.x, $1.y - player.y)
        }) {
            let target = CGPoint(x: nearest.x * size.width, y: nearest.y * size.height)
            var aim = Path()
            aim.move(to: playerPoint)
            aim.addLine(to: target)
            context.stroke(aim, with: .color(accentColor.opacity(0.22)), style: StrokeStyle(lineWidth: 2, dash: [5, 5]))
        }

        let body = CGRect(x: playerPoint.x - 11, y: playerPoint.y - 9, width: 22, height: 23)
        context.fill(Path(ellipseIn: body), with: .color(accentColor))
        context.stroke(Path(ellipseIn: body), with: .color(.white.opacity(0.9)), lineWidth: 2)
        let head = CGRect(x: playerPoint.x - 7, y: playerPoint.y - 17, width: 14, height: 14)
        context.fill(Path(ellipseIn: head), with: .color(Color(red: 0.88, green: 0.72, blue: 0.56)))
        context.fill(Path(roundedRect: CGRect(x: playerPoint.x - 10, y: playerPoint.y - 18,
                                              width: 20, height: 6), cornerRadius: 2),
                     with: .color(Color(red: 0.12, green: 0.16, blue: 0.18)))
        let weapon = CGRect(x: playerPoint.x + 7, y: playerPoint.y - 3, width: 15, height: 5)
        context.fill(Path(roundedRect: weapon, cornerRadius: 2), with: .color(.gray))
        context.fill(Path(ellipseIn: CGRect(x: playerPoint.x - 2, y: playerPoint.y - 2,
                                            width: 4, height: 4)), with: .color(.white))

        // Destellos de disparo visibles cuando se mantiene pulsado el botón.
        if isFiring {
            let flash = CGRect(x: playerPoint.x + 20, y: playerPoint.y - 7, width: 13, height: 13)
            context.fill(Path(ellipseIn: flash), with: .color(.yellow.opacity(0.9)))
        }
    }

    private func tick(at date: Date, size: CGSize) {
        guard !gameOver else { return }
        let delta = min(max(date.timeIntervalSince(lastTick), 0), 0.05)
        lastTick = date
        guard delta > 0 else { return }

        let arena = CGRect(x: 0.08, y: 0.17, width: 0.84, height: 0.54)
        let dt = CGFloat(delta)
        let previousPlayer = player
        var nextPlayer = CGPoint(
            x: min(max(player.x + moveInput.dx * dt * 0.42, arena.minX + 0.025), arena.maxX - 0.025),
            y: min(max(player.y + moveInput.dy * dt * 0.42, arena.minY + 0.025), arena.maxY - 0.025)
        )
        for door in doors where !unlockedDoors.contains(door.id) {
            let crossed = (previousPlayer.x < door.x && nextPlayer.x >= door.x) ||
                          (previousPlayer.x > door.x && nextPlayer.x <= door.x)
            if crossed && abs(nextPlayer.y - 0.43) < 0.075 {
                nextPlayer.x = previousPlayer.x
            }
        }
        player = nextPlayer

        spawnClock += delta
        if spawnClock >= max(0.8, 2.8 - Double(round) * 0.12), enemies.count < 12 {
            spawnClock = 0
            let side = Int.random(in: 0..<4)
            let point: CGPoint
            switch side {
            case 0: point = CGPoint(x: CGFloat.random(in: 0.12...0.88), y: 0.19)
            case 1: point = CGPoint(x: CGFloat.random(in: 0.12...0.88), y: 0.69)
            case 2: point = CGPoint(x: 0.09, y: CGFloat.random(in: 0.20...0.68))
            default: point = CGPoint(x: 0.91, y: CGFloat.random(in: 0.20...0.68))
            }
            enemies.append(point)
            sounds.play(.enemySpawn)
        }

        for index in enemies.indices {
            let dx = player.x - enemies[index].x
            let dy = player.y - enemies[index].y
            let distance = max(0.001, sqrt(dx * dx + dy * dy))
            let speed = CGFloat(0.075 + Double(round) * 0.003)
            enemies[index].x += dx / distance * dt * speed
            enemies[index].y += dy / distance * dt * speed
        }

        damageClock += delta
        if enemies.contains(where: { hypot($0.x - player.x, $0.y - player.y) < 0.045 }), damageClock >= (purchasedPerks.contains("revive") ? 0.8 : 0.55) {
            health = max(0, health - 10)
            damageClock = 0
            sounds.play(.hit)
            if health == 0 {
                if purchasedPerks.contains("revive") && !isCooperativeMatch && quickRevivesRemaining > 0 {
                    quickRevivesRemaining -= 1
                    health = maxHealth
                    enemies.removeAll { hypot($0.x - player.x, $0.y - player.y) < 0.14 }
                    damageClock = 0
                    boxMessage = "QUICK REVIVE · TE QUEDAN \(quickRevivesRemaining)"
                    sounds.play(.roundUp)
                } else {
                    gameOver = true
                    sounds.play(.gameOver)
                }
            }
        }

        if isFiring {
            fireClock += delta
            let baseFireInterval = purchasedPerks.contains("speed") ? 0.16 : 0.24
            let fireInterval = purchasedPerks.contains("doubletap") ? baseFireInterval / 2 : baseFireInterval
            if fireClock >= fireInterval {
                fireClock = 0
                sounds.play(.shot)
                if let nearest = enemies.indices.min(by: {
                    hypot(enemies[$0].x - player.x, enemies[$0].y - player.y) <
                    hypot(enemies[$1].x - player.x, enemies[$1].y - player.y)
                }), hypot(enemies[nearest].x - player.x, enemies[nearest].y - player.y) < 0.42 {
                    enemies.remove(at: nearest)
                    points += 100
                    killsThisRound += 1
                    if killsThisRound >= roundLength + (round - 1) * 2 {
                        round += 1
                        killsThisRound = 0
                        health = min(100, health + 10)
                        sounds.play(.roundUp)
                    }
                }
            }
        } else {
            fireClock = 0
        }
    }

    private func buyDoor(_ id: String, cost: Int) {
        guard !unlockedDoors.contains(id) else { return }
        guard points >= cost else {
            boxMessage = "TE FALTAN PUNTOS PARA LA PUERTA"
            return
        }
        points -= cost
        unlockedDoors.insert(id)
        sounds.play(.roundUp)
    }

    private func buyPerk(_ id: String, cost: Int) {
        guard !purchasedPerks.contains(id) else { return }
        guard points >= cost else {
            boxMessage = "NO TIENES PUNTOS SUFICIENTES"
            return
        }
        points -= cost
        purchasedPerks.insert(id)
        if id == "jugger" { health = min(maxHealth, health + 100) }
        if id == "revive" {
            quickRevivesRemaining = 5
            health = min(maxHealth, health + 50)
        }
        sounds.play(.roundUp)
    }

    private func useMysteryBox() {
        guard points >= mysteryBoxCost else {
            boxMessage = "NECESITAS 950 PUNTOS"
            return
        }
        points -= mysteryBoxCost
        let weapons = [
            "RIFLE DE ASALTO",
            "SUBFUSIL",
            "ESCOPETA",
            "RIFLE DE PRECISIÓN",
            "AMETRALLADORA",
            "PISTOLA PESADA"
        ]
        weaponName = weapons.randomElement() ?? "RIFLE DE ASALTO"
        boxResult = weaponName
        sounds.play(.roundUp)
    }

    private func restart() {
        player = CGPoint(x: 0.5, y: 0.58)
        moveInput = .zero
        enemies = []
        bullets = []
        health = 100
        unlockedDoors = []
        purchasedPerks = []
        quickRevivesRemaining = 5
        points = 0
        round = 1
        killsThisRound = 0
        weaponName = "PISTOLA"
        boxResult = nil
        boxMessage = nil
        spawnClock = 0
        fireClock = 0
        damageClock = 0
        gameOver = false
        lastTick = Date()
    }
}
