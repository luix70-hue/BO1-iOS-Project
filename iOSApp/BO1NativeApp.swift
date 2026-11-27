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
    func makeUIView(context: Context) -> MTKView {
        let view = MTKView()
        view.device = MTLCreateSystemDefaultDevice()
        view.clearColor = MTLClearColor(red: 0.025, green: 0.035, blue: 0.05, alpha: 1)
        view.colorPixelFormat = .bgra8Unorm
        view.isPaused = true
        view.enableSetNeedsDisplay = true
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {}
}
