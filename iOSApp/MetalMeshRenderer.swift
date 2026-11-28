import Foundation
import Metal
import MetalKit
import simd
import QuartzCore
import BO1Core

/// First indexed-mesh renderer. Draws an original test cube using the core camera.
final class MetalMeshRenderer: NSObject, MTKViewDelegate {
    private struct GPUVertex {
        var position: SIMD4<Float>
        var color: SIMD4<Float>
        var normal: SIMD4<Float>
    }

    private let commandQueue: MTLCommandQueue
    private let pipelineState: MTLRenderPipelineState
    private let vertexBuffers: [MTLBuffer]
    private let indexBuffers: [MTLBuffer]
    private let indexCounts: [Int]
    private let collisionWorld: CollisionWorld
    private var camera = Camera3D(position: Vector3(x: 0, y: 1.6, z: 4.5))

    init?(view: MTKView) {
        guard let device = view.device,
              let queue = device.makeCommandQueue() else { return nil }

        let level = PrototypeLevel()
        self.collisionWorld = level.collisionWorld
        var vertexBuffers: [MTLBuffer] = []
        var indexBuffers: [MTLBuffer] = []
        var indexCounts: [Int] = []

        for mesh in level.geometries {
            var normalSums = Array(repeating: SIMD3<Float>(repeating: 0), count: mesh.vertices.count)
            for triangleStart in stride(from: 0, through: mesh.indices.count - 3, by: 3) {
                let ia = Int(mesh.indices[triangleStart])
                let ib = Int(mesh.indices[triangleStart + 1])
                let ic = Int(mesh.indices[triangleStart + 2])
                let a = mesh.vertices[ia].position
                let b = mesh.vertices[ib].position
                let d = mesh.vertices[ic].position
                let edgeA = SIMD3<Float>(b.x - a.x, b.y - a.y, b.z - a.z)
                let edgeB = SIMD3<Float>(d.x - a.x, d.y - a.y, d.z - a.z)
                let faceNormal = simd_cross(edgeA, edgeB)
                if simd_length_squared(faceNormal) > 0.000001 {
                    let unitNormal = simd_normalize(faceNormal)
                    normalSums[ia] += unitNormal
                    normalSums[ib] += unitNormal
                    normalSums[ic] += unitNormal
                }
            }

            let vertices = mesh.vertices.enumerated().map { index, vertex in
                let sum = normalSums[index]
                let normal = simd_length_squared(sum) > 0.000001
                    ? simd_normalize(sum)
                    : SIMD3<Float>(0, 1, 0)
                return GPUVertex(
                    position: SIMD4(vertex.position.x, vertex.position.y, vertex.position.z, 1),
                    color: SIMD4(vertex.color.x, vertex.color.y, vertex.color.z, 1),
                    normal: SIMD4(normal.x, normal.y, normal.z, 0)
                )
            }
            guard !vertices.isEmpty, !mesh.indices.isEmpty,
                  let vertexBuffer = device.makeBuffer(
                    bytes: vertices,
                    length: MemoryLayout<GPUVertex>.stride * vertices.count
                  ),
                  let indexBuffer = device.makeBuffer(
                    bytes: mesh.indices,
                    length: MemoryLayout<UInt16>.stride * mesh.indices.count
                  ) else { return nil }
            vertexBuffers.append(vertexBuffer)
            indexBuffers.append(indexBuffer)
            indexCounts.append(mesh.indices.count)
        }
        guard !vertexBuffers.isEmpty else { return nil }

        let shader = """
        #include <metal_stdlib>
        using namespace metal;

        struct VertexIn {
            float4 position [[attribute(0)]];
            float4 color [[attribute(1)]];
            float4 normal [[attribute(2)]];
        };

        struct VertexOut {
            float4 position [[position]];
            float4 color;
            float3 normal;
        };

        struct Uniforms {
            float4x4 mvp;
        };

        vertex VertexOut meshVertex(
            VertexIn in [[stage_in]],
            constant Uniforms& uniforms [[buffer(1)]]
        ) {
            VertexOut out;
            out.position = uniforms.mvp * in.position;
            out.color = in.color;
            out.normal = in.normal.xyz;
            return out;
        }

        fragment float4 meshFragment(VertexOut in [[stage_in]]) {
            float3 lightDirection = normalize(float3(-0.35, 0.82, 0.44));
            float diffuse = max(dot(normalize(in.normal), lightDirection), 0.0);
            float illumination = 0.24 + 0.76 * diffuse;
            return float4(in.color.rgb * illumination, in.color.a);
        }
        """

        do {
            let library = try device.makeLibrary(source: shader, options: nil)
            guard let vertexFunction = library.makeFunction(name: "meshVertex"),
                  let fragmentFunction = library.makeFunction(name: "meshFragment") else {
                return nil
            }

            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = vertexFunction
            descriptor.fragmentFunction = fragmentFunction
            descriptor.colorAttachments[0].pixelFormat = view.colorPixelFormat
            let vertexDescriptor = MTLVertexDescriptor()
            vertexDescriptor.attributes[0].format = .float4
            vertexDescriptor.attributes[0].offset = 0
            vertexDescriptor.attributes[0].bufferIndex = 0
            vertexDescriptor.attributes[1].format = .float4
            vertexDescriptor.attributes[1].offset = MemoryLayout<SIMD4<Float>>.stride
            vertexDescriptor.attributes[1].bufferIndex = 0
            vertexDescriptor.attributes[2].format = .float4
            vertexDescriptor.attributes[2].offset = MemoryLayout<SIMD4<Float>>.stride * 2
            vertexDescriptor.attributes[2].bufferIndex = 0
            vertexDescriptor.layouts[0].stride = MemoryLayout<GPUVertex>.stride
            descriptor.vertexDescriptor = vertexDescriptor

            self.pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            print("Metal mesh pipeline error: \\(error)")
            return nil
        }

        self.commandQueue = queue
        self.vertexBuffers = vertexBuffers
        self.indexBuffers = indexBuffers
        self.indexCounts = indexCounts
        super.init()
    }

    /// Applies right-side touch-drag input to the first-person camera.
    func rotateCamera(deltaX: Float, deltaY: Float) {
        camera.yawRadians += deltaX * 0.005
        camera.pitchRadians = min(max(camera.pitchRadians - deltaY * 0.005, -1.5), 1.5)
    }

    /// Applies left-side touch-drag input as relative player movement.
    func movePlayer(deltaX: Float, deltaY: Float) {
        let forward = -deltaY * 0.008
        let right = deltaX * 0.008
        let cosine = cos(camera.yawRadians)
        let sine = sin(camera.yawRadians)
        let proposed = Vector3(
            x: camera.position.x + right * cosine + forward * sine,
            y: camera.position.y,
            z: camera.position.z + right * sine - forward * cosine
        )
        camera.position = collisionWorld.resolve(
            from: camera.position,
            proposed: proposed,
            radius: 0.25
        )
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let command = commandQueue.makeCommandBuffer(),
              let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { return }

        let aspect = Float(max(view.drawableSize.width, 1) / max(view.drawableSize.height, 1))
        let core = camera.viewProjectionMatrix(aspectRatio: aspect)
        // Convert the core's row-major matrix into Metal's column-major SIMD matrix.
        let viewProjection = simd_float4x4(
            SIMD4(core[0, 0], core[1, 0], core[2, 0], core[3, 0]),
            SIMD4(core[0, 1], core[1, 1], core[2, 1], core[3, 1]),
            SIMD4(core[0, 2], core[1, 2], core[2, 2], core[3, 2]),
            SIMD4(core[0, 3], core[1, 3], core[2, 3], core[3, 3])
        )
        var uniforms = viewProjection
        encoder.setRenderPipelineState(pipelineState)
        encoder.setVertexBytes(&uniforms, length: MemoryLayout<simd_float4x4>.stride, index: 1)
        for index in vertexBuffers.indices {
            encoder.setVertexBuffer(vertexBuffers[index], offset: 0, index: 0)
            encoder.drawIndexedPrimitives(
                type: .triangle,
                indexCount: indexCounts[index],
                indexType: .uint16,
                indexBuffer: indexBuffers[index],
                indexBufferOffset: 0
            )
        }
        encoder.endEncoding()
        command.present(drawable)
        command.commit()
    }
}
