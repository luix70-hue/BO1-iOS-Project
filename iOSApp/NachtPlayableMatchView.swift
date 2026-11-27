import SwiftUI
import BO1Core

/// Original top-down survival prototype for the first playable match.
/// This is not a recreation of Call of Duty assets or gameplay code.
struct ZombiesPlayableMatchView: View {
    let map: ZombiesMapDefinition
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
    @State private var gameOver = false
    @State private var lastTick = Date()
    @State private var spawnClock: TimeInterval = 0
    @State private var fireClock: TimeInterval = 0
    @State private var damageClock: TimeInterval = 0

    private let roundLength = 6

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
                        Label("\(enemies.count) Z", systemImage: "figure.walk")
                    }
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.top, 12)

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
        context.fill(Path(arena), with: .color(arenaColor))
        context.fill(Path(arena), with: .color(arenaColor))
        context.stroke(Path(arena), with: .color(accentColor.opacity(0.8)), lineWidth: 3)

        for index in 1..<8 {
            let x = arena.minX + arena.width * CGFloat(index) / 8
            var line = Path()
            line.move(to: CGPoint(x: x, y: arena.minY))
            line.addLine(to: CGPoint(x: x, y: arena.maxY))
            context.stroke(line, with: .color(.white.opacity(0.045)), lineWidth: 1)
        }
        for index in 1..<5 {
            let y = arena.minY + arena.height * CGFloat(index) / 5
            var line = Path()
            line.move(to: CGPoint(x: arena.minX, y: y))
            line.addLine(to: CGPoint(x: arena.maxX, y: y))
            context.stroke(line, with: .color(.white.opacity(0.045)), lineWidth: 1)
        }

        let playerPoint = CGPoint(x: player.x * size.width, y: player.y * size.height)
        context.fill(Path(ellipseIn: CGRect(x: playerPoint.x - 13, y: playerPoint.y - 13, width: 26, height: 26)), with: .color(accentColor))
        context.fill(Path(ellipseIn: CGRect(x: playerPoint.x - 4, y: playerPoint.y - 4, width: 8, height: 8)), with: .color(.black))

        for enemy in enemies {
            let p = CGPoint(x: enemy.x * size.width, y: enemy.y * size.height)
            context.fill(Path(ellipseIn: CGRect(x: p.x - 11, y: p.y - 11, width: 22, height: 22)), with: .color(.green))
            context.fill(Path(ellipseIn: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6)), with: .color(.black))
        }
        for bullet in bullets {
            let p = CGPoint(x: bullet.x * size.width, y: bullet.y * size.height)
            context.fill(Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)), with: .color(.yellow))
        }
    }

    private func tick(at date: Date, size: CGSize) {
        guard !gameOver else { return }
        let delta = min(max(date.timeIntervalSince(lastTick), 0), 0.05)
        lastTick = date
        guard delta > 0 else { return }

        let arena = CGRect(x: 0.08, y: 0.17, width: 0.84, height: 0.54)
        let dt = CGFloat(delta)
        player.x = min(max(player.x + moveInput.dx * dt * 0.42, arena.minX + 0.025), arena.maxX - 0.025)
        player.y = min(max(player.y + moveInput.dy * dt * 0.42, arena.minY + 0.025), arena.maxY - 0.025)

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
        if enemies.contains(where: { hypot($0.x - player.x, $0.y - player.y) < 0.045 }), damageClock >= 0.55 {
            health = max(0, health - 10)
            damageClock = 0
            if health == 0 { gameOver = true }
        }

        if isFiring {
            fireClock += delta
            if fireClock >= 0.24, let nearest = enemies.indices.min(by: {
                hypot(enemies[$0].x - player.x, enemies[$0].y - player.y) <
                hypot(enemies[$1].x - player.x, enemies[$1].y - player.y)
            }), hypot(enemies[nearest].x - player.x, enemies[nearest].y - player.y) < 0.42 {
                enemies.remove(at: nearest)
                points += 100
                killsThisRound += 1
                fireClock = 0
                if killsThisRound >= roundLength + (round - 1) * 2 {
                    round += 1
                    killsThisRound = 0
                    health = min(100, health + 10)
                }
            }
        } else {
            fireClock = 0
        }
    }

    private func restart() {
        player = CGPoint(x: 0.5, y: 0.58)
        moveInput = .zero
        enemies = []
        bullets = []
        health = 100
        points = 0
        round = 1
        killsThisRound = 0
        spawnClock = 0
        fireClock = 0
        damageClock = 0
        gameOver = false
        lastTick = Date()
    }
}
