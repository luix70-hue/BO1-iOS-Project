import SwiftUI
import MetalKit

@main
struct BO1NativeApp: App {
    @StateObject private var folderManager = ExternalGameFolderManager.shared
    @State private var enteredWithoutFolder = false

    var body: some Scene {
        WindowGroup {
            Group {
                if folderManager.hasLinkedFolder || enteredWithoutFolder {
                    MapMenuView()
                } else {
                    FolderSetupView {
                        enteredWithoutFolder = true
                    }
                }
            }
        }
    }
}

struct MetalMeshTestView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero)
        view.device = MTLCreateSystemDefaultDevice()
        view.clearColor = MTLClearColor(red: 0.025, green: 0.035, blue: 0.05, alpha: 1)
        view.colorPixelFormat = .bgra8Unorm
        view.preferredFramesPerSecond = 30
        view.isPaused = false
        view.enableSetNeedsDisplay = false

        if let renderer = RemasterUltraRenderer(view: view) {
            context.coordinator.renderer = renderer
            view.delegate = renderer
            let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
            pan.maximumNumberOfTouches = 1
            view.addGestureRecognizer(pan)
        } else {
            print("Metal is unavailable or the 3D mesh pipeline could not be created.")
        }

        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {}

    final class Coordinator: NSObject {
        // Keep the renderer alive for as long as the MTKView uses it.
        var renderer: RemasterUltraRenderer?

        @objc func handlePan(_ recognizer: UIPanGestureRecognizer) {
            guard let view = recognizer.view else { return }
            let translation = recognizer.translation(in: view)
            let touch = recognizer.location(in: view)
            if touch.x < view.bounds.midX {
                renderer?.movePlayer(deltaX: Float(translation.x), deltaY: Float(translation.y))
            } else {
                renderer?.rotateCamera(deltaX: Float(translation.x), deltaY: Float(translation.y))
            }
            recognizer.setTranslation(.zero, in: view)
        }
    }
}
