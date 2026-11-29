import SwiftUI
import SceneKit
import UIKit
import Combine
import BO1Core

/// Shared first-person 3D survival prototype for all ten map selections.
/// Every map uses an ultra-detail original 3D environment; Kino gets the dedicated cinematic tier.
struct Playable3DMapView: View {
    let map: ZombiesMapDefinition
    @Environment(\.dismiss) private var dismiss
    @State private var scene: SCNScene
    @State private var zombies: [SCNNode] = []
    @State private var health = 100
    @State private var points = 500
    @State private var round = 1
    @State private var kills = 0
    @State private var spawnClock: TimeInterval = 0
    @State private var damageClock: TimeInterval = 0
    @State private var gameOver = false
    @State private var status = "SOBREVIVE"
    @State private var currentFPS = 0
    @State private var movementInput = CGVector.zero
    @State private var cameraYaw: Float = 0

    init(map: ZombiesMapDefinition) {
        self.map = map
        let builtScene = map.id == "kino-der-toten"
            ? KinoRemasteredScene.make()
            : LowPolyMapScene.make(mapID: map.id)
        _scene = State(initialValue: builtScene)
    }

    private var cameraName: String {
        map.id == "kino-der-toten" ? "playerCamera" : "mapCamera"
    }

    var body: some View {
        ZStack {
            GameSceneView(
                scene: scene,
                pointOfView: scene.rootNode.childNode(withName: cameraName, recursively: true),
                fps: $currentFPS
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Button { dismiss() } label: {
                        Label("MAPAS", systemImage: "chevron.left")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(map.displayName.uppercased())
                            .font(.system(size: 13, weight: .black, design: .rounded))
                            .lineLimit(1)
                        Text(map.id == "kino-der-toten" ? "CINEMATIC 3D · NIVEL VISUAL BO2" : "ULTRA 3D · CALIDAD MÁXIMA")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundStyle(.orange)
                    }
                    .foregroundStyle(.white)
                }
                .padding(.horizontal, 17)
                .padding(.vertical, 13)
                .background(.black.opacity(0.78))

                HStack(spacing: 14) {
                    Label("\(health) HP", systemImage: "heart.fill").foregroundStyle(.red)
                    Label("\(points) PTS", systemImage: "circle.fill").foregroundStyle(.yellow)
                    Label("RONDA \(round)", systemImage: "flag.fill").foregroundStyle(.orange)
                }
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(.black.opacity(0.68))
                .clipShape(Capsule())
                .padding(.top, 10)

                HStack(spacing: 5) {
                    Circle().fill(currentFPS >= 50 ? .green : currentFPS >= 30 ? .yellow : .red)
                        .frame(width: 6, height: 6)
                    Text(currentFPS > 0 ? "\(currentFPS) FPS" : "-- FPS")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.black.opacity(0.72))
                .clipShape(Capsule())
                .padding(.top, 7)

                Spacer()

                Text(status)
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(.black.opacity(0.65))
                    .clipShape(Capsule())
                    .padding(.bottom, 10)

                HStack(alignment: .bottom, spacing: 18) {
                    joystick
                        .frame(width: 142, height: 142)

                    Spacer(minLength: 8)

                    VStack(alignment: .trailing, spacing: 12) {
                        // Drag this open area to turn the camera; no directional arrows.
                        Color.clear
                            .contentShape(Rectangle())
                            .frame(width: 190, height: 100)
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        guard !gameOver else { return }
                                        cameraYaw -= Float(value.translation.width) * 0.003
                                        if let camera = playerCamera() {
                                            camera.eulerAngles.y = cameraYaw
                                        }
                                    }
                            )

                        HStack(spacing: 9) {
                            actionButton("scope", title: "APUNTAR", width: 66) { status = "APUNTANDO" }
                            actionButton("arrow.down", title: "AGACHAR", width: 66) { status = "AGACHADO" }
                            actionButton("arrow.up", title: "SALTAR", width: 66) { status = "SALTO" }
                            actionButton("arrow.clockwise", title: "RECARGAR", width: 66) { status = "RECARGANDO" }
                        }

                        Button(action: shoot) {
                            VStack(spacing: 4) {
                                Image(systemName: "scope")
                                    .font(.system(size: 25, weight: .black))
                                Text("DISPARAR")
                                    .font(.system(size: 9, weight: .black, design: .monospaced))
                            }
                            .foregroundStyle(.black)
                            .frame(width: 92, height: 68)
                            .background(.orange)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                        .disabled(gameOver)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            }

            if gameOver {
                Color.black.opacity(0.78).ignoresSafeArea()
                VStack(spacing: 14) {
                    Text("FIN DE LA PARTIDA")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                    Text("RONDA \(round)  ·  \(points) PUNTOS")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(.orange)
                    Button("VOLVER A JUGAR", action: restart)
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 13)
                        .background(.orange)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                    Button("VOLVER A MAPAS") { dismiss() }
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                }
                .padding(24)
                .background(Color(white: 0.10))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(24)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { startIfNeeded() }
        .onReceive(Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()) { _ in
            updateGame(delta: 0.25)
        }
    }

    private var joystick: some View {
        GeometryReader { geometry in
            let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
            ZStack {
                Circle().fill(.black.opacity(0.42))
                    .overlay(Circle().stroke(.white.opacity(0.35), lineWidth: 2))
                Circle().fill(.white.opacity(0.12))
                    .frame(width: 46, height: 46)
                    .overlay(Circle().stroke(.white.opacity(0.55), lineWidth: 1.5))
                    .position(
                        x: center.x + movementInput.dx * 38,
                        y: center.y + movementInput.dy * 38
                    )
            }
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let dx = (value.location.x - center.x) / 48
                        let dy = (value.location.y - center.y) / 48
                        let magnitude = max(1, sqrt(dx * dx + dy * dy))
                        movementInput = CGVector(dx: dx / magnitude, dy: dy / magnitude)
                    }
                    .onEnded { _ in movementInput = .zero }
            )
        }
    }

    private func actionButton(_ symbol: String, title: String, width: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 15, weight: .bold))
                Text(title).font(.system(size: 7, weight: .black, design: .monospaced))
            }
            .foregroundStyle(.white)
            .frame(width: width, height: 48)
            .background(.black.opacity(0.76))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.25), lineWidth: 1))
        }
        .disabled(gameOver)
    }

    private func playerCamera() -> SCNNode? {
        scene.rootNode.childNode(withName: cameraName, recursively: true)
    }

    private func movePlayer(dx: Float, dz: Float) {
        guard !gameOver, let camera = playerCamera() else { return }
        let isKino = map.id == "kino-der-toten"
        let nextX = camera.position.x + dx * 1.35
        let nextZ = camera.position.z + dz * 1.35
        let x = min(max(nextX, isKino ? -9.7 : -30.5), isKino ? 9.7 : 30.5)
        let z = min(max(nextZ, isKino ? -14.0 : -38.0), isKino ? 13.8 : 22.0)
        guard isKino || canOccupy(x: x, z: z) else { return }
        camera.position = SCNVector3(x, camera.position.y, z)
    }

    /// Prevents walking through room walls, door jambs, pillars or the outer shell.
    private func canOccupy(x: Float, z: Float) -> Bool {
        var blocked = false
        scene.rootNode.enumerateChildNodes { node, stop in
            guard let name = node.name,
                  name.hasPrefix("roomWall") || name.hasPrefix("outerBoundary")
                    || name.hasPrefix("doorJamb") || name.hasPrefix("zonePillar"),
                  let geometry = node.geometry else { return }
            let bounds = geometry.boundingBox
            let minX = node.position.x + bounds.min.x - 0.42
            let maxX = node.position.x + bounds.max.x + 0.42
            let minZ = node.position.z + bounds.min.z - 0.42
            let maxZ = node.position.z + bounds.max.z + 0.42
            if x >= minX && x <= maxX && z >= minZ && z <= maxZ {
                blocked = true
                stop.pointee = true
            }
        }
        return !blocked
    }

    private func startIfNeeded() {
        guard zombies.isEmpty else { return }
        for _ in 0..<4 { spawnZombie() }
    }

    private func spawnZombie() {
        guard zombies.count < 10 else { return }
        let zombie = SCNNode()
        zombie.name = "prototypeZombie"
        let body = SCNCapsule(capRadius: 0.38, height: 1.35)
        body.firstMaterial = zombieMaterial(UIColor(red: 0.25, green: 0.39, blue: 0.23, alpha: 1))
        let bodyNode = SCNNode(geometry: body)
        bodyNode.position = SCNVector3(0, 0.8, 0)
        zombie.addChildNode(bodyNode)

        let head = SCNNode(geometry: SCNSphere(radius: 0.34))
        head.position = SCNVector3(0, 1.62, 0)
        head.geometry?.firstMaterial = zombieMaterial(UIColor(red: 0.52, green: 0.57, blue: 0.40, alpha: 1))
        zombie.addChildNode(head)

        let eyeMaterial = zombieMaterial(.red)
        for x: Float in [-0.12, 0.12] {
            let eye = SCNNode(geometry: SCNSphere(radius: 0.045))
            eye.position = SCNVector3(x, 1.67, -0.29)
            eye.geometry?.firstMaterial = eyeMaterial
            zombie.addChildNode(eye)
        }

        let isKino = map.id == "kino-der-toten"
        let x = Float.random(in: isKino ? -8...8 : -28...28)
        let z = Float.random(in: isKino ? -13 ... -7 : -36 ... 19)
        zombie.position = SCNVector3(x, 0, z)
        scene.rootNode.addChildNode(zombie)
        zombies.append(zombie)
    }

    private func zombieMaterial(_ color: UIColor) -> SCNMaterial {
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.lightingModel = .lambert
        return material
    }

    private func shoot() {
        guard !gameOver, let camera = playerCamera() else { return }
        guard let target = zombies.min(by: { distance($0.position, camera.position) < distance($1.position, camera.position) }),
              distance(target.position, camera.position) < 25 else {
            status = "NO HAY OBJETIVO CERCA"
            return
        }
        target.removeFromParentNode()
        zombies.removeAll { $0 === target }
        points += 100
        kills += 1
        status = "+100 PUNTOS"
        if kills >= 6 {
            kills = 0
            round += 1
            status = "RONDA \(round)"
        }
    }

    private func distance(_ a: SCNVector3, _ b: SCNVector3) -> Float {
        let dx = a.x - b.x
        let dz = a.z - b.z
        return sqrt(dx * dx + dz * dz)
    }

    private func updateGame(delta: TimeInterval) {
        guard !gameOver, let camera = playerCamera() else { return }
        if abs(movementInput.dx) > 0.04 || abs(movementInput.dy) > 0.04 {
            let speed: Float = 3.2 * Float(delta)
            let forwardX = -sin(cameraYaw)
            let forwardZ = -cos(cameraYaw)
            let rightX = cos(cameraYaw)
            let rightZ = -sin(cameraYaw)
            let nextX = camera.position.x + (rightX * Float(movementInput.dx) + forwardX * -Float(movementInput.dy)) * speed
            let nextZ = camera.position.z + (rightZ * Float(movementInput.dx) + forwardZ * -Float(movementInput.dy)) * speed
            camera.position.x = nextX
            camera.position.z = nextZ
        }
        spawnClock += delta
        damageClock += delta
        if spawnClock >= max(1.5, 4.5 - Double(round) * 0.12) {
            spawnClock = 0
            spawnZombie()
        }

        for zombie in zombies {
            let dx = camera.position.x - zombie.position.x
            let dz = camera.position.z - zombie.position.z
            let length = max(0.001, sqrt(dx * dx + dz * dz))
            zombie.position.x += dx / length * 0.12
            zombie.position.z += dz / length * 0.12
        }

        if zombies.contains(where: { distance($0.position, camera.position) < 2.2 }), damageClock >= 1.0 {
            health = max(0, health - 10)
            damageClock = 0
            status = "¡TE ESTÁN ALCANZANDO!"
            if health == 0 { gameOver = true }
        }
    }

    private func restart() {
        for zombie in zombies { zombie.removeFromParentNode() }
        zombies.removeAll()
        health = 100
        points = 500
        round = 1
        kills = 0
        spawnClock = 0
        damageClock = 0
        gameOver = false
        status = "SOBREVIVE"
        if let camera = playerCamera() {
            camera.position = map.id == "kino-der-toten"
                ? SCNVector3(0, 2.2, 12.5)
                : SCNVector3(0, 2.4, 14)
        }
        for _ in 0..<4 { spawnZombie() }
    }
}


/// SceneKit host with a renderer-measured FPS counter and mobile quality settings.
private struct GameSceneView: UIViewRepresentable {
    let scene: SCNScene
    let pointOfView: SCNNode?
    @Binding var fps: Int

    func makeCoordinator() -> Coordinator {
        Coordinator { value in fps = value }
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.scene = scene
        view.pointOfView = pointOfView
        view.backgroundColor = .black
        // Use the iPhone's native pixel density (12 mini landscape is 2340x1080).
        let nativeScale = view.window?.screen.nativeScale ?? UIScreen.main.nativeScale
        view.contentScaleFactor = nativeScale
        view.layer.contentsScale = nativeScale
        view.autoenablesDefaultLighting = true
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.rendersContinuously = true
        view.isPlaying = true
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        if view.scene !== scene { view.scene = scene }
        if view.pointOfView !== pointOfView { view.pointOfView = pointOfView }
    }

    final class Coordinator: NSObject, SCNSceneRendererDelegate {
        private let onFPS: (Int) -> Void
        private var sampleStart: TimeInterval = 0
        private var frameCount = 0

        init(onFPS: @escaping (Int) -> Void) {
            self.onFPS = onFPS
        }

        func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
            frameCount += 1
            if sampleStart == 0 { sampleStart = time }
            let elapsed = time - sampleStart
            guard elapsed >= 0.5 else { return }
            let measured = Int((Double(frameCount) / elapsed).rounded())
            frameCount = 0
            sampleStart = time
            DispatchQueue.main.async { [weak self] in self?.onFPS(measured) }
        }
    }
}
