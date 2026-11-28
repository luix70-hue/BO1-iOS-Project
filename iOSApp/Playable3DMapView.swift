import SwiftUI
import SceneKit
import UIKit
import Combine
import GameController
import BO1Core

private struct CollisionRect {
    let minX: Float
    let maxX: Float
    let minZ: Float
    let maxZ: Float
}

/// Shared first-person 3D survival prototype for all ten map selections.
/// Every map uses an ultra-detail original 3D environment; Kino gets the dedicated cinematic tier.
struct Playable3DMapView: View {
    let map: ZombiesMapDefinition
    @Environment(\.dismiss) private var dismiss
    @State private var scene: SCNScene
    @State private var worldController = InteractiveWorldController()
    @State private var worldWeapons = WeaponController()
    @State private var playerPerks = PlayerPerkState(points: 500, matchMode: .solo)
    @State private var zombies: [SCNNode] = []
    @State private var zombieHealth: [ObjectIdentifier: Int] = [:]
    @State private var health = 100
    @State private var points = 500
    @State private var round = 1
    @State private var spawnClock: TimeInterval = 0
    @State private var damageClock: TimeInterval = 0
    @State private var gameOver = false
    @State private var status = "SOBREVIVE"
    @State private var currentFPS = 0
    @State private var magazineAmmo = 30
    @State private var reserveAmmo = 120
    @State private var isReloading = false
    @State private var reloadClock: TimeInterval = 0
    @State private var zombiesToSpawn = 0
    @State private var isWaveIntermission = false
    @State private var waveIntermissionClock: TimeInterval = 0
    @State private var hasStarted = false
    @State private var simulationClock = FixedStepClock()
    @AppStorage("controlMode") private var controlMode = "touch"
    @State private var previousControllerFire = false
    @State private var previousControllerReload = false
    @State private var previousControllerGrenade = false
    @State private var previousControllerMonkey = false
    @State private var previousControllerClaymore = false
    @State private var grenadeCount = 2
    @State private var monkeyBombCount = 1
    @State private var claymoreCount = 2
    @State private var monkeyBombPosition: SCNVector3?
    @State private var monkeyBombClock: TimeInterval = 0
    @State private var claymoreNodes: [SCNNode] = []
    private let collisionBounds: [CollisionRect]

    init(map: ZombiesMapDefinition) {
        self.map = map
        let builtScene = map.id == "kino-der-toten"
            ? KinoRemasteredScene.make()
            : LowPolyMapScene.make(mapID: map.id)
        let controller = InteractiveWorldController()
        if map.id == "kino-der-toten" { controller.installVisuals(in: builtScene) }
        _worldController = State(initialValue: controller)
        _scene = State(initialValue: builtScene)

        var cachedBounds: [CollisionRect] = []
        builtScene.rootNode.enumerateChildNodes { node, _ in
            guard let name = node.name,
                  name.hasPrefix("roomWall") || name.hasPrefix("outerBoundary")
                    || name.hasPrefix("doorJamb") || name.hasPrefix("zonePillar"),
                  let geometry = node.geometry else { return }
            let bounds = geometry.boundingBox
            let xs: [Float] = [bounds.min.x, bounds.max.x]
            let ys: [Float] = [bounds.min.y, bounds.max.y]
            let zs: [Float] = [bounds.min.z, bounds.max.z]
            var minX = Float.greatestFiniteMagnitude
            var maxX = -Float.greatestFiniteMagnitude
            var minZ = Float.greatestFiniteMagnitude
            var maxZ = -Float.greatestFiniteMagnitude
            for x in xs {
                for y in ys {
                    for z in zs {
                        let world = node.convertPosition(SCNVector3(x, y, z), to: builtScene.rootNode)
                        minX = min(minX, world.x)
                        maxX = max(maxX, world.x)
                        minZ = min(minZ, world.z)
                        maxZ = max(maxZ, world.z)
                    }
                }
            }
            cachedBounds.append(CollisionRect(
                minX: minX - 0.42, maxX: maxX + 0.42,
                minZ: minZ - 0.42, maxZ: maxZ + 0.42
            ))
        }
        collisionBounds = cachedBounds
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
                    Label("\(magazineAmmo)/\(reserveAmmo)", systemImage: "circle.grid.3x3.fill").foregroundStyle(.white)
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

                if map.id == "kino-der-toten" {
                    HStack(spacing: 8) {
                        Button("CAJA · 950") { performWorldInteraction(.mysteryBox) }
                        Button("PACK · 5000") { performWorldInteraction(.packAPunch) }
                        Button("TOMAR ARMA") { collectMysteryWeapon() }
                    }
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                    .padding(.bottom, 8)
                }

                if controlMode == "touch" {
                HStack(spacing: 6) {
                    Button("GRANADA · \\(grenadeCount)") { throwGrenade() }
                    Button("MONO · \\(monkeyBombCount)") { throwMonkeyBomb() }
                    Button("CLAYMORE · \\(claymoreCount)") { placeClaymore() }
                }
                .font(.system(size: 8, weight: .black, design: .monospaced))
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .padding(.bottom, 7)

                HStack(alignment: .bottom) {
                    VStack(spacing: 5) {
                        moveButton("arrow.up", dx: 0, dz: -1)
                        HStack(spacing: 5) {
                            moveButton("arrow.left", dx: -1, dz: 0)
                            moveButton("arrow.down", dx: 0, dz: 1)
                            moveButton("arrow.right", dx: 1, dz: 0)
                        }
                    }

                    Spacer()

                    VStack(spacing: 8) {
                        Button(action: reloadWeapon) {
                            Label(isReloading ? "RECARGANDO" : "RECARGAR", systemImage: "arrow.clockwise")
                                .font(.system(size: 9, weight: .black, design: .monospaced))
                                .foregroundStyle(.white)
                                .frame(width: 112, height: 34)
                                .background(.black.opacity(0.78))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .disabled(gameOver || isReloading || reserveAmmo == 0 || magazineAmmo == 30)

                        Button(action: shoot) {
                            VStack(spacing: 5) {
                                Image(systemName: "scope")
                                    .font(.system(size: 28, weight: .black))
                                Text("DISPARAR")
                                    .font(.system(size: 9, weight: .black, design: .monospaced))
                            }
                            .foregroundStyle(.black)
                            .frame(width: 94, height: 72)
                            .background(.orange)
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                        }
                        .disabled(gameOver || isReloading || magazineAmmo == 0)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
                } else {
                    HStack {
                        Text(XboxControllerInput.shared.isConnected ? "XBOX CONTROLLER CONECTADO" : "CONECTA TU XBOX CONTROLLER")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                            .padding(12)
                            .background(.black.opacity(0.75))
                            .clipShape(Capsule())
                    }
                    .padding(.bottom, 28)
                }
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
        .onAppear {
            startIfNeeded()
            XboxControllerInput.shared.start()
        }
        .onDisappear { worldController.unloadMap() }
        .onReceive(Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()) { _ in
            let steps = simulationClock.advance(realDelta: 1.0 / 30.0)
            if controlMode == "xbox" {
                let input = XboxControllerInput.shared.snapshot()
                if abs(input.leftX) > 0.12 || abs(input.leftY) > 0.12 {
                    movePlayerByController(x: input.leftX, y: input.leftY)
                }
                if input.firePressed && !previousControllerFire { shoot() }
                if input.reloadPressed && !previousControllerReload { reloadWeapon() }
                if input.grenadePressed && !previousControllerGrenade { throwGrenade() }
                if input.monkeyBombPressed && !previousControllerMonkey { throwMonkeyBomb() }
                if input.claymorePressed && !previousControllerClaymore { placeClaymore() }
                previousControllerFire = input.firePressed
                previousControllerReload = input.reloadPressed
                previousControllerGrenade = input.grenadePressed
                previousControllerMonkey = input.monkeyBombPressed
                previousControllerClaymore = input.claymorePressed
            }
            for _ in 0..<steps {
                updateGame(delta: simulationClock.stepDuration)
            }
        }
    }

    private func moveButton(_ symbol: String, dx: Float, dz: Float) -> some View {
        Button {
            movePlayer(dx: dx, dz: dz)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .black))
                .foregroundStyle(.white)
                .frame(width: 43, height: 43)
                .background(.black.opacity(0.76))
                .clipShape(RoundedRectangle(cornerRadius: 11))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(.white.opacity(0.25), lineWidth: 1))
        }
        .disabled(gameOver)
    }

    private func playerCamera() -> SCNNode? {
        scene.rootNode.childNode(withName: cameraName, recursively: true)
    }

    private func movePlayerByController(x: Float, y: Float) {
        guard !gameOver, let camera = playerCamera() else { return }
        let nextX = camera.position.x + x * 0.20
        let nextZ = camera.position.z - y * 0.20
        camera.position = SCNVector3(min(max(nextX, -16.0), 16.0),
                                     camera.position.y,
                                     min(max(nextZ, -14.0), 40.0))
    }

    private func movePlayer(dx: Float, dz: Float) {
        guard !gameOver, let camera = playerCamera() else { return }
        let isKino = map.id == "kino-der-toten"
        let nextX = camera.position.x + dx * 1.35
        let nextZ = camera.position.z + dz * 1.35
        let x = min(max(nextX, isKino ? -17.2 : -30.5), isKino ? 17.2 : 30.5)
        let z = min(max(nextZ, isKino ? -28.0 : -38.0), isKino ? 60.0 : 22.0)
        guard isKino || canOccupy(x: x, z: z) else { return }
        camera.position = SCNVector3(x, camera.position.y, z)
    }

    /// Prevents walking through room walls, door jambs, pillars or the outer shell.
    /// Tests against precomputed world-space bounds; avoids traversing the scene graph per enemy tick.
    private func canOccupy(x: Float, z: Float) -> Bool {
        !collisionBounds.contains { bounds in
            x >= bounds.minX && x <= bounds.maxX
                && z >= bounds.minZ && z <= bounds.maxZ
        }
    }

    private func startIfNeeded() {
        guard !hasStarted else { return }
        hasStarted = true
        beginWave()
    }

    private func beginWave() {
        zombiesToSpawn = 6 + (round - 1) * 2
        isWaveIntermission = false
        waveIntermissionClock = 0
        spawnClock = 0
        status = "RONDA \\(round) · ELIMINA A TODOS"
    }

    private func spawnZombie() {
        guard zombies.count < 10 else { return }
        let zombie = SCNNode()
        zombie.name = "prototypeZombie"
        // Enemies become tougher as rounds progress, rather than disappearing on one hit.
        zombieHealth[ObjectIdentifier(zombie)] = min(5, 2 + (round - 1) / 4)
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
        var spawnPosition = SCNVector3(
            Float.random(in: isKino ? -15...15 : -28...28),
            0,
            Float.random(in: isKino ? -13 ... 38 : -36 ... 19)
        )
        if let camera = playerCamera() {
            var foundValidSpawn = false
            for _ in 0..<16 {
                let candidateX = Float.random(in: isKino ? -8...8 : -28...28)
                let candidateZ = Float.random(in: isKino ? -13 ... -7 : -36 ... 19)
                let farEnough = distance(
                    SCNVector3(candidateX, 0, candidateZ),
                    camera.position
                ) > 8
                if farEnough && (isKino || canOccupy(x: candidateX, z: candidateZ)) {
                    spawnPosition = SCNVector3(candidateX, 0, candidateZ)
                    foundValidSpawn = true
                    break
                }
            }
            if !foundValidSpawn {
                status = "ENEMIGO ENTRANDO AL MAPA"
            }
        }
        zombie.position = spawnPosition
        scene.rootNode.addChildNode(zombie)
        zombies.append(zombie)
    }

    private func zombieMaterial(_ color: UIColor) -> SCNMaterial {
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.lightingModel = .lambert
        return material
    }

    /// Fires along the camera's forward direction instead of auto-hitting the nearest zombie.
    private func shoot() {
        guard !gameOver, !isReloading, let camera = playerCamera() else { return }
        guard magazineAmmo > 0 else {
            status = "SIN MUNICIÓN · RECARGA"
            return
        }

        magazineAmmo -= 1
        let forward = camera.presentation.worldFront
        let targetIndex = AimAssist.bestTargetIndex(
            origin: Vector3(x: camera.position.x, y: camera.position.y, z: camera.position.z),
            forward: Vector3(x: forward.x, y: forward.y, z: forward.z),
            targets: zombies.map {
                Vector3(x: $0.position.x, y: $0.position.y, z: $0.position.z)
            },
            maximumRange: 25,
            minimumAlignment: 0.90
        )
        let target = targetIndex.map { zombies[$0] }

        guard let target else {
            status = "DISPARO SIN IMPACTO"
            return
        }

        let targetID = ObjectIdentifier(target)
        let remainingHealth = max(0, (zombieHealth[targetID] ?? 1) - 1)
        zombieHealth[targetID] = remainingHealth
        points += 10

        if remainingHealth == 0 {
            target.removeFromParentNode()
            zombies.removeAll { $0 === target }
            zombieHealth.removeValue(forKey: targetID)
            points += 90
            status = "ZOMBIE ELIMINADO · +100"
        } else {
            status = "IMPACTO · (remainingHealth) VIDA"
        }
    }

    private func equipmentPosition(distance: Float = 5.0) -> SCNVector3? {
        guard let camera = playerCamera() else { return nil }
        let forward = camera.presentation.worldFront
        return SCNVector3(camera.position.x - forward.x * distance, 0.25,
                          camera.position.z - forward.z * distance)
    }

    private func applyBlast(at position: SCNVector3, radius: Float, label: String) {
        let victims = zombies.filter { distance($0.position, position) <= radius }
        for zombie in victims {
            let id = ObjectIdentifier(zombie)
            zombie.removeFromParentNode()
            zombieHealth.removeValue(forKey: id)
            points += 100
        }
        zombies.removeAll { zombie in victims.contains(where: { $0 === zombie }) }
        let flash = SCNNode(geometry: SCNSphere(radius: CGFloat(radius * 0.35)))
        flash.name = "equipmentBlastEffect"
        flash.position = position
        flash.geometry?.firstMaterial?.diffuse.contents = UIColor.orange.withAlphaComponent(0.55)
        flash.geometry?.firstMaterial?.emission.contents = UIColor.orange
        scene.rootNode.addChildNode(flash)
        status = "\\(label) · \\(victims.count) ZOMBIS ALCANZADOS"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { flash.removeFromParentNode() }
    }

    private func throwGrenade() {
        guard !gameOver, grenadeCount > 0, let position = equipmentPosition(distance: 6) else {
            status = grenadeCount == 0 ? "SIN GRANADAS" : "NO SE PUEDE LANZAR"
            return
        }
        grenadeCount -= 1
        applyBlast(at: position, radius: 5.0, label: "GRANADA")
    }

    private func throwMonkeyBomb() {
        guard !gameOver, monkeyBombCount > 0, let position = equipmentPosition(distance: 7) else {
            status = monkeyBombCount == 0 ? "SIN MONKEY BOMBS" : "NO SE PUEDE USAR"
            return
        }
        monkeyBombCount -= 1
        monkeyBombPosition = position
        monkeyBombClock = 0
        let beacon = SCNNode(geometry: SCNSphere(radius: 0.32))
        beacon.name = "monkeyBombBeacon"
        beacon.position = position
        beacon.geometry?.firstMaterial?.diffuse.contents = UIColor.orange
        beacon.geometry?.firstMaterial?.emission.contents = UIColor.yellow
        scene.rootNode.addChildNode(beacon)
        status = "MONKEY BOMB · ATRAYENDO ZOMBIS"
    }

    private func placeClaymore() {
        guard !gameOver, claymoreCount > 0, let position = equipmentPosition(distance: 2.5) else {
            status = claymoreCount == 0 ? "SIN CLAYMORES" : "NO SE PUEDE COLOCAR"
            return
        }
        claymoreCount -= 1
        let mine = SCNNode(geometry: SCNBox(width: CGFloat(0.48), height: CGFloat(0.18), length: CGFloat(0.22), chamferRadius: CGFloat(0.04)))
        mine.name = "placedClaymore"
        mine.position = position
        mine.geometry?.firstMaterial?.diffuse.contents = UIColor.darkGray
        mine.geometry?.firstMaterial?.emission.contents = UIColor.orange
        scene.rootNode.addChildNode(mine)
        claymoreNodes.append(mine)
        status = "CLAYMORE COLOCADA"
    }

    private func updateEquipment(delta: TimeInterval) {
        if let position = monkeyBombPosition {
            monkeyBombClock += delta
            if monkeyBombClock >= 3.0 {
                applyBlast(at: position, radius: 6.0, label: "MONKEY BOMB")
                scene.rootNode.childNode(withName: "monkeyBombBeacon", recursively: true)?.removeFromParentNode()
                monkeyBombPosition = nil
                monkeyBombClock = 0
            }
        }
        for mine in claymoreNodes {
            if zombies.contains(where: { distance($0.position, mine.position) <= 2.8 }) {
                applyBlast(at: mine.position, radius: 4.0, label: "CLAYMORE")
                mine.removeFromParentNode()
            }
        }
        claymoreNodes.removeAll { $0.parent == nil }
    }

    private func collectMysteryWeapon() {
        let result = worldController.collectMysteryBoxWeapon(using: worldWeapons)
        switch result {
        case .weaponCollected: status = "ARMA RECOGIDA"
        case .inventoryFull: status = "INVENTARIO LLENO"
        default: status = "NO HAY ARMA DISPONIBLE"
        }
    }

    private func performWorldInteraction(_ target: WorldInteraction) {
        if points > playerPerks.points {
            playerPerks.awardPoints(points - playerPerks.points)
        }
        let result = worldController.interact(target, player: &playerPerks, weapons: worldWeapons)
        points = playerPerks.points
        switch result {
        case .mysteryBox(.started): status = "CAJA MISTERIOSA · GIRANDO"
        case .mysteryBox(.insufficientPoints(let required, _)):
            status = "NECESITAS \\(required) PUNTOS"
        case .mysteryBox(.busy): status = "CAJA OCUPADA"
        case .packAPunch(.upgraded(_, _)): status = "ARMA MEJORADA"
        case .packAPunch(.insufficientPoints(let required, _)):
            status = "PACK-A-PUNCH · \\(required) PTS"
        case .packAPunch(.noWeaponEquipped): status = "EQUIPA UN ARMA"
        case .packAPunch(.alreadyUpgraded): status = "ARMA YA MEJORADA"
        default: status = "INTERACCIÓN NO DISPONIBLE"
        }
    }

    private func reloadWeapon() {
        guard !gameOver, !isReloading, reserveAmmo > 0, magazineAmmo < 30 else { return }
        isReloading = true
        reloadClock = 0
        status = "RECARGANDO..."
    }

    private func distance(_ a: SCNVector3, _ b: SCNVector3) -> Float {
        let dx = a.x - b.x
        let dz = a.z - b.z
        return sqrt(dx * dx + dz * dz)
    }

    private func updateGame(delta: TimeInterval) {
        if map.id == "kino-der-toten" { worldController.update(deltaTime: Float(delta)) }
        updateEquipment(delta: delta)
        guard !gameOver, let camera = playerCamera() else { return }
        spawnClock += delta
        damageClock += delta
        if isReloading {
            reloadClock += delta
            if reloadClock >= 1.6 {
                let needed = 30 - magazineAmmo
                let transferred = min(needed, reserveAmmo)
                magazineAmmo += transferred
                reserveAmmo -= transferred
                isReloading = false
                reloadClock = 0
                status = "CARGADOR LISTO"
            }
        }
        if isWaveIntermission {
            waveIntermissionClock += delta
            if waveIntermissionClock >= 3.0 {
                round += 1
                beginWave()
            }
        } else if zombiesToSpawn > 0 && zombies.count < 10 {
            if spawnClock >= max(1.5, 3.8 - Double(round) * 0.10) {
                spawnClock = 0
                spawnZombie()
                zombiesToSpawn -= 1
                if zombiesToSpawn == 0 {
                    status = "ÚLTIMOS ZOMBIES DE LA RONDA"
                }
            }
        } else if zombiesToSpawn == 0 && zombies.isEmpty {
            isWaveIntermission = true
            waveIntermissionClock = 0
            status = "RONDA COMPLETADA · SIGUIENTE EN 3"
        }

        for zombie in zombies {
            advanceZombie(zombie, toward: camera, delta: delta)
        }

        if zombies.contains(where: { distance($0.position, camera.position) < 2.2 }), damageClock >= 1.0 {
            health = max(0, health - 10)
            damageClock = 0
            status = "¡TE ESTÁN ALCANZANDO!"
            if health == 0 { gameOver = true }
        }
    }

    /// Moves enemies toward the player while sliding along walls instead of walking through them.
    private func advanceZombie(_ zombie: SCNNode, toward camera: SCNNode, delta: TimeInterval) {
        let destination = monkeyBombPosition ?? camera.position
        let dx = destination.x - zombie.position.x
        let dz = destination.z - zombie.position.z
        let length = max(0.001, sqrt(dx * dx + dz * dz))
        let speed = min(0.22, 0.12 + Float(round) * 0.006)
        let step = speed * Float(min(max(delta, 0), 0.5))
        let proposedX = zombie.position.x + dx / length * step
        let proposedZ = zombie.position.z + dz / length * step
        let isKino = map.id == "kino-der-toten"

        let boundedX = min(max(proposedX, isKino ? -17.0 : -30.5), isKino ? 17.0 : 30.5)
        let boundedZ = min(max(proposedZ, isKino ? -28.0 : -38.0), isKino ? 60.0 : 22.0)

        if isKino || canOccupy(x: boundedX, z: zombie.position.z) {
            zombie.position.x = boundedX
        }
        if isKino || canOccupy(x: zombie.position.x, z: boundedZ) {
            zombie.position.z = boundedZ
        }
    }

    private func restart() {
        for zombie in zombies { zombie.removeFromParentNode() }
        zombies.removeAll()
        zombieHealth.removeAll()
        health = 100
        points = 500
        round = 1
        spawnClock = 0
        damageClock = 0
        gameOver = false
        status = "SOBREVIVE"
        magazineAmmo = 30
        reserveAmmo = 120
        isReloading = false
        reloadClock = 0
        zombiesToSpawn = 0
        isWaveIntermission = false
        waveIntermissionClock = 0
        grenadeCount = 2
        monkeyBombCount = 1
        claymoreCount = 2
        monkeyBombPosition = nil
        monkeyBombClock = 0
        for mine in claymoreNodes { mine.removeFromParentNode() }
        claymoreNodes.removeAll()
        scene.rootNode.childNode(withName: "monkeyBombBeacon", recursively: true)?.removeFromParentNode()
        hasStarted = true
        simulationClock.reset()
        if let camera = playerCamera() {
            camera.position = map.id == "kino-der-toten"
                ? SCNVector3(0, 2.2, 12.5)
                : SCNVector3(0, 2.4, 14)
        }
        beginWave()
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
        view.contentScaleFactor = nativeScale * 0.85
        view.layer.contentsScale = nativeScale * 0.85
        view.autoenablesDefaultLighting = true
        view.antialiasingMode = .none
        view.preferredFramesPerSecond = 60
        view.rendersContinuously = true
        view.isPlaying = true
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        if view.scene !== scene { view.scene = scene }
        if view.pointOfView !== pointOfView { view.pointOfView = pointOfView }
        context.coordinator.updateQuality(to: view, measuredFPS: fps)
    }

    final class Coordinator: NSObject, SCNSceneRendererDelegate {
        private let onFPS: (Int) -> Void
        private var sampleStart: TimeInterval = 0
        private var frameCount = 0
        private var qualityController = AdaptiveQualityController()
        private var appliedQuality: RenderQualitySettings?

        init(onFPS: @escaping (Int) -> Void) {
            self.onFPS = onFPS
        }

        func updateQuality(to view: SCNView, measuredFPS: Int) {
            guard measuredFPS > 0 else { return }
            let settings = qualityController.record(measuredFPS: measuredFPS)
            guard settings != appliedQuality else { return }
            appliedQuality = settings

            let nativeScale = view.window?.screen.nativeScale ?? UIScreen.main.nativeScale
            let targetScale = nativeScale * CGFloat(settings.renderScale)
            view.contentScaleFactor = targetScale
            view.layer.contentsScale = targetScale
            view.antialiasingMode = settings.antialiasingSampleCount >= 2 ? .multisampling2X : .none
            view.preferredFramesPerSecond = settings.preferredFramesPerSecond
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
