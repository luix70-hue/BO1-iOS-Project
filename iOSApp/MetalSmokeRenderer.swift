import Foundation
import Metal
import MetalKit

/// First real GPU rendering step: compiles a tiny Metal shader and draws one triangle.
/// This is a renderer smoke test, not a Call of Duty game engine.
final class MetalSmokeRenderer: NSObject, MTKViewDelegate {
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let pipelineState: MTLRenderPipelineState

    init?(view: MTKView) {
        guard let device = view.device,
              let commandQueue = device.makeCommandQueue() else {
            return nil
        }

        let shaderSource = """
        #include <metal_stdlib>
        using namespace metal;

        struct VertexOut {
            float4 position [[position]];
        };

        vertex VertexOut smokeTestVertex(uint vertexID [[vertex_id]]) {
            constexpr float2 positions[3] = {
                float2(0.0, 0.65),
                float2(-0.65, -0.55),
                float2(0.65, -0.55)
            };

            VertexOut out;
            out.position = float4(positions[vertexID], 0.0, 1.0);
            return out;
        }

        fragment float4 smokeTestFragment() {
            return float4(0.20, 0.68, 0.95, 1.0);
        }
        """

        do {
            let library = try device.makeLibrary(source: shaderSource, options: nil)
            guard let vertexFunction = library.makeFunction(name: "smokeTestVertex"),
                  let fragmentFunction = library.makeFunction(name: "smokeTestFragment") else {
                return nil
            }

            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = vertexFunction
            descriptor.fragmentFunction = fragmentFunction
            descriptor.colorAttachments[0].pixelFormat = view.colorPixelFormat

            self.pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            print("Metal smoke-test pipeline error: \(error)")
            return nil
        }

        self.device = device
        self.commandQueue = commandQueue
        super.init()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        // The smoke test uses normalized device coordinates, so no resize data is needed.
    }

    func draw(in view: MTKView) {
        guard let renderPass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPass) else {
            return
        }

        encoder.setRenderPipelineState(pipelineState)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
}
