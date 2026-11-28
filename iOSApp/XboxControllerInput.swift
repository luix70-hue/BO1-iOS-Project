import Foundation
import GameController

struct XboxControllerSnapshot {
    let leftX: Float
    let leftY: Float
    let firePressed: Bool
    let reloadPressed: Bool
}

final class XboxControllerInput {
    static let shared = XboxControllerInput()
    private init() {}

    func start() {
        GCController.startWirelessControllerDiscovery()
    }

    var isConnected: Bool {
        GCController.controllers().contains { $0.extendedGamepad != nil }
    }

    func snapshot() -> XboxControllerSnapshot {
        guard let pad = GCController.controllers().first?.extendedGamepad else {
            return XboxControllerSnapshot(leftX: 0, leftY: 0, firePressed: false, reloadPressed: false)
        }
        return XboxControllerSnapshot(
            leftX: pad.leftThumbstick.xAxis.value,
            leftY: pad.leftThumbstick.yAxis.value,
            firePressed: pad.rightTrigger.isPressed || pad.rightShoulder.isPressed,
            reloadPressed: pad.buttonX.isPressed
        )
    }
}
