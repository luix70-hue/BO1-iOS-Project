import SwiftUI
import MetalKit

@main
struct BO1NativeApp: App {
    var body: some Scene {
        WindowGroup {
            MetalSmokeTestView()
                .ignoresSafeArea()
        }
    }
}

struct MetalSmokeTestView: UIViewRepresentable {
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

        if let renderer = MetalSmokeRenderer(view: view) {
            context.coordinator.renderer = renderer
            view.delegate = renderer
        } else {
            print("Metal is unavailable or the smoke-test pipeline could not be created.")
        }

        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {}

    final class Coordinator {
        // Keep the renderer alive for as long as the MTKView uses it.
        var renderer: MetalSmokeRenderer?
    }
}
