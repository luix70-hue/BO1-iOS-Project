import Foundation
import UIKit
import SwiftUI
import simd

public enum FPSControlAction: Sendable {
    case reload, jump, crouch, dolphinDive, knife, interact
}

public struct FPSMovementInput: Sendable {
    public let forward: Float
    public let strafe: Float
    public let sprinting: Bool
}

public struct FPSLookInput: Sendable {
    public let yaw: Float
    public let pitch: Float
}

public final class FPSInputController: UIView {
    public var onMovement: ((FPSMovementInput) -> Void)?
    public var onLook: ((FPSLookInput) -> Void)?
    public var onAction: ((FPSControlAction, Bool) -> Void)?
    public var onADSChanged: ((Bool) -> Void)?
    public var onFireChanged: ((Bool, Bool) -> Void)?

    public weak var weaponController: WeaponController?
    public var cameraProvider: (() -> (origin: SIMD3<Float>, forward: SIMD3<Float>))?

    public var sensitivity: CGFloat = 1.0
    public var acceleration: CGFloat = 0.65
    public var maximumLookDegreesPerPoint: CGFloat = 0.12
    public var joystickMaximumRadius: CGFloat = 58
    public var sprintLockEnabled = true
    public var knifeEnabled = true
    public var contextInteractionEnabled = false

    private enum TouchRole {
        case joystick
        case look
        case rightFire
        case leftFire
        case ads
        case reload
        case jump
        case crouch
        case knife
        case context
    }

    private var roles: [ObjectIdentifier: TouchRole] = [:]
    private var activeJoystick: ObjectIdentifier?
    private var joystickOrigin: CGPoint = .zero
    private var joystickVector: CGVector = .zero
    private var rightFireTouch: ObjectIdentifier?
    private var leftFireTouch: ObjectIdentifier?
    private var adsTouch: ObjectIdentifier?
    private var sprintLocked = false
    private var sprintStartZone = false
    private var activeCrouchAction: FPSControlAction = .crouch
    private var contextTouch: ObjectIdentifier?
    private var lastTouchPoints: [ObjectIdentifier: CGPoint] = [:]

    public override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        isExclusiveTouch = false
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        isMultipleTouchEnabled = true
        isExclusiveTouch = false
        backgroundColor = .clear
        isOpaque = false
    }

    public override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        setNeedsDisplay()
    }

    public override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        if let id = activeJoystick, let point = lastTouchPoints[id] {
            let base = CGRect(x: joystickOrigin.x - joystickMaximumRadius,
                              y: joystickOrigin.y - joystickMaximumRadius,
                              width: joystickMaximumRadius * 2,
                              height: joystickMaximumRadius * 2)
            context.setStrokeColor(UIColor.white.withAlphaComponent(0.35).cgColor)
            context.setLineWidth(2)
            context.strokeEllipse(in: base)
            let knob = CGPoint(x: joystickOrigin.x + joystickVector.dx * joystickMaximumRadius,
                               y: joystickOrigin.y + joystickVector.dy * joystickMaximumRadius)
            context.setFillColor(UIColor.white.withAlphaComponent(0.22).cgColor)
            context.fillEllipse(in: CGRect(x: knob.x - 23, y: knob.y - 23, width: 46, height: 46))
            _ = point
        }
    }

    public override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let id = ObjectIdentifier(touch)
            let point = touch.location(in: self)
            lastTouchPoints[id] = point
            let safe = safeBounds
            guard safe.contains(point) else { continue }

            if contextInteractionEnabled && contextRect(in: safe).contains(point) {
                roles[id] = .context
                contextTouch = id
                onAction?(.interact, true)
                continue
            }
            if rightFireRect(in: safe).contains(point) {
                roles[id] = .rightFire
                rightFireTouch = id
                beginFire(right: true)
                continue
            }
            if leftFireRect(in: safe).contains(point) {
                roles[id] = .leftFire
                leftFireTouch = id
                beginFire(right: false)
                continue
            }
            if adsRect(in: safe).contains(point) {
                roles[id] = .ads
                adsTouch = id
                weaponController?.setAiming(true)
                onADSChanged?(true)
                continue
            }
            if reloadRect(in: safe).contains(point) {
                roles[id] = .reload
                onAction?(.reload, true)
                continue
            }
            if jumpRect(in: safe).contains(point) {
                roles[id] = .jump
                onAction?(.jump, true)
                continue
            }
            if crouchRect(in: safe).contains(point) {
                roles[id] = .crouch
                activeCrouchAction = sprintLocked ? .dolphinDive : .crouch
                onAction?(activeCrouchAction, true)
                continue
            }
            if knifeRect(in: safe).contains(point) {
                if knifeEnabled {
                    roles[id] = .knife
                    onAction?(.knife, true)
                    performKnife()
                } else {
                    roles[id] = .look
                }
                continue
            }

            if point.x < safe.midX, activeJoystick == nil {
                roles[id] = .joystick
                activeJoystick = id
                joystickOrigin = point
                joystickVector = .zero
                sprintStartZone = point.y < safe.minY + safe.height * 0.30
                sprintLocked = sprintLockEnabled && sprintStartZone
                updateMovement()
            } else if point.x >= safe.midX {
                roles[id] = .look
            }
        }
        setNeedsDisplay()
    }

    public override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let id = ObjectIdentifier(touch)
            let point = touch.location(in: self)
            let previous = lastTouchPoints[id] ?? point
            lastTouchPoints[id] = point

            switch roles[id] {
            case .some(.joystick):
                let dx = point.x - joystickOrigin.x
                let dy = point.y - joystickOrigin.y
                let length = max(1, hypot(dx, dy))
                let scale = min(1, joystickMaximumRadius / length)
                joystickVector = CGVector(dx: dx * scale / joystickMaximumRadius,
                                          dy: dy * scale / joystickMaximumRadius)
                updateMovement()
            case .some(.look), .some(.rightFire):
                applyLook(delta: CGPoint(x: point.x - previous.x, y: point.y - previous.y))
            default:
                break
            }
        }
        setNeedsDisplay()
    }

    public override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        finishTouches(touches, cancelled: false)
    }

    public override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        finishTouches(touches, cancelled: true)
    }

    private var safeBounds: CGRect {
        let insets = safeAreaInsets
        return bounds.inset(by: insets)
    }

    private func buttonRect(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat,
                            in safe: CGRect) -> CGRect {
        CGRect(x: safe.minX + safe.width * x - width / 2,
               y: safe.minY + safe.height * y - height / 2,
               width: width, height: height)
    }

    private func rightFireRect(in safe: CGRect) -> CGRect { buttonRect(0.91, 0.44, 104, 104, in: safe) }
    private func leftFireRect(in safe: CGRect) -> CGRect { buttonRect(0.10, 0.57, 76, 76, in: safe) }
    private func adsRect(in safe: CGRect) -> CGRect { buttonRect(0.78, 0.64, 62, 62, in: safe) }
    private func reloadRect(in safe: CGRect) -> CGRect { buttonRect(0.91, 0.81, 62, 62, in: safe) }
    private func jumpRect(in safe: CGRect) -> CGRect { buttonRect(0.68, 0.27, 62, 62, in: safe) }
    private func crouchRect(in safe: CGRect) -> CGRect { buttonRect(0.78, 0.44, 62, 62, in: safe) }
    private func knifeRect(in safe: CGRect) -> CGRect { buttonRect(0.91, 0.09, 62, 62, in: safe) }
    private func contextRect(in safe: CGRect) -> CGRect { buttonRect(0.50, 0.88, 250, 58, in: safe) }

    private func applyLook(delta: CGPoint) {
        let x = delta.x * sensitivity
        let y = delta.y * sensitivity
        func curved(_ value: CGFloat) -> CGFloat {
            let magnitude = abs(value)
            let accelerated = magnitude + pow(magnitude, 1 + acceleration) * 0.015
            return min(45, accelerated) * (value < 0 ? -1 : 1)
        }
        let yaw = Float(curved(x) * maximumLookDegreesPerPoint * .pi / 180)
        let pitch = Float(curved(y) * maximumLookDegreesPerPoint * .pi / 180)
        onLook?(FPSLookInput(yaw: yaw, pitch: pitch))
    }

    private func updateMovement() {
        sprintLocked = sprintLockEnabled && (sprintStartZone || joystickVector.dy < -0.82)
        let forward = Float(-joystickVector.dy)
        let strafe = Float(joystickVector.dx)
        onMovement?(FPSMovementInput(forward: forward, strafe: strafe, sprinting: sprintLocked))
    }

    private func beginFire(right: Bool) {
        guard let camera = cameraProvider?() else {
            onFireChanged?(true, right)
            return
        }
        weaponController?.pressFire(origin: camera.origin, direction: camera.forward)
        onFireChanged?(true, right)
    }

    private func endFire(right: Bool) {
        if right { rightFireTouch = nil } else { leftFireTouch = nil }
        if rightFireTouch == nil && leftFireTouch == nil {
            weaponController?.releaseFire()
        }
        onFireChanged?(false, right)
    }

    private func performKnife() {
        guard let camera = cameraProvider?() else { return }
        weaponController?.performKnifeAttack(origin: camera.origin, direction: camera.forward)
    }

    private func finishTouches(_ touches: Set<UITouch>, cancelled: Bool) {
        for touch in touches {
            let id = ObjectIdentifier(touch)
            switch roles.removeValue(forKey: id) {
            case .some(.joystick):
                if activeJoystick == id {
                    activeJoystick = nil
                    joystickVector = .zero
                    sprintLocked = false
                    sprintStartZone = false
                    updateMovement()
                }
            case .some(.rightFire): endFire(right: true)
            case .some(.leftFire): endFire(right: false)
            case .some(.ads):
                adsTouch = nil
                weaponController?.setAiming(false)
                onADSChanged?(false)
            case .some(.reload): if !cancelled { onAction?(.reload, false) }
            case .some(.jump): if !cancelled { onAction?(.jump, false) }
            case .some(.crouch):
                onAction?(activeCrouchAction, false)
            case .some(.knife): onAction?(.knife, false)
            case .some(.context):
                contextTouch = nil
                onAction?(.interact, false)
            case .some(.look), .none: break
            }
            lastTouchPoints.removeValue(forKey: id)
        }
        setNeedsDisplay()
    }
}

public struct FPSInputSurface: UIViewRepresentable {
    public let controller: FPSInputController

    public init(controller: FPSInputController) { self.controller = controller }

    public func makeUIView(context: Context) -> FPSInputController { controller }
    public func updateUIView(_ uiView: FPSInputController, context: Context) {}
}
