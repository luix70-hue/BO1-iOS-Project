import Foundation
import Metal
import MetalKit
import MetalPerformanceShaders
import simd
import BO1Core

/// Three-pass Metal renderer. Scene geometry currently comes from PrototypeLevel;
/// view-model buffers can be supplied by the weapon/model loader.
final class RemasterUltraRenderer: NSObject, MTKViewDelegate {
    struct GPUVertex {
        var position: SIMD4<Float>
        var color: SIMD4<Float>
        var normal: SIMD4<Float>
        var uv: SIMD2<Float>
        var tangent: SIMD4<Float>
    }

    private struct SceneUniforms {
        var model: simd_float4x4
        var viewProjection: simd_float4x4
        var lightViewProjection: simd_float4x4
        var cameraFogDensity: SIMD4<Float>
        var lightDirectionAmbient: SIMD4<Float>
        var lightColor: SIMD4<Float>
        var fogColor: SIMD4<Float>
    }

    private struct MaterialUniforms {
        var baseColor: SIMD4<Float16> = SIMD4<Float16>(1, 1, 1, 1)
        var metallic: Float16 = 0.05
        var roughness: Float16 = 0.72
        var normalScale: Float16 = 1
        var specularScale: Float16 = 1
    }

    private struct MeshGPU {
        let vertices: MTLBuffer
        let indices: MTLBuffer
        let indexCount: Int
    }

    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let shadowPipeline: MTLRenderPipelineState
    private let scenePipeline: MTLRenderPipelineState
    private let viewModelPipeline: MTLRenderPipelineState
    private let postPipeline: MTLRenderPipelineState
    private let depthState: MTLDepthStencilState
    private let blur: MPSImageGaussianBlur
    private let meshes: [MeshGPU]
    private let collisionWorld: CollisionWorld
    private var camera = Camera3D(position: Vector3(x: 0, y: 1.6, z: 4.5))

    private var shadowTexture: MTLTexture?
    private var msaaColor: MTLTexture?
    private var msaaDepth: MTLTexture?
    private var hdrTexture: MTLTexture?
    private var bloomTexture: MTLTexture?
    private var viewModelDepth: MTLTexture?

    private var albedoTexture: MTLTexture!
    private var normalTexture: MTLTexture!
    private var specularTexture: MTLTexture!
    private var environmentTexture: MTLTexture!
    private var materialSampler: MTLSamplerState!
    private var shadowSampler: MTLSamplerState!

    private var viewModelVertexBuffer: MTLBuffer?
    private var viewModelIndexBuffer: MTLBuffer?
    private var viewModelIndexCount = 0
    private var viewModelModel = matrix_identity_float4x4
    private var viewModelProjection: simd_float4x4?

    private let shadowSize = 2048
    private let renderScale: Float = 0.75

    init?(view: MTKView) {
        guard let device = view.device,
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let shadowVertex = library.makeFunction(name: "shadowVertex"),
              let sceneVertex = library.makeFunction(name: "remasterVertex"),
              let sceneFragment = library.makeFunction(name: "remasterFragment"),
              let postVertex = library.makeFunction(name: "fullscreenVertex"),
              let postFragment = library.makeFunction(name: "acesFragment") else {
            return nil
        }

        self.device = device
        self.queue = queue
        self.blur = MPSImageGaussianBlur(device: device, sigma: 2.5)

        let level = PrototypeLevel()
        self.collisionWorld = level.collisionWorld

        var builtMeshes: [MeshGPU] = []
        for mesh in level.geometries where !mesh.vertices.isEmpty && mesh.indices.count >= 3 {
            var normalSums = Array(repeating: SIMD3<Float>(repeating: 0), count: mesh.vertices.count)
            for t in stride(from: 0, to: mesh.indices.count - 2, by: 3) {
                let ia = Int(mesh.indices[t]), ib = Int(mesh.indices[t + 1]), ic = Int(mesh.indices[t + 2])
                let a = mesh.vertices[ia].position, b = mesh.vertices[ib].position, c = mesh.vertices[ic].position
                let e1 = SIMD3<Float>(b.x-a.x, b.y-a.y, b.z-a.z)
                let e2 = SIMD3<Float>(c.x-a.x, c.y-a.y, c.z-a.z)
                let n = simd_cross(e1, e2)
                if simd_length_squared(n) > 1e-7 {
                    let unit = simd_normalize(n)
                    normalSums[ia] += unit; normalSums[ib] += unit; normalSums[ic] += unit
                }
            }
            let vertices: [GPUVertex] = mesh.vertices.enumerated().map { index, v in
                let sum = normalSums[index]
                let n = simd_length_squared(sum) > 1e-7 ? simd_normalize(sum) : SIMD3<Float>(0, 1, 0)
                let p = SIMD3<Float>(v.position.x, v.position.y, v.position.z)
                let tangentSeed = abs(n.x) < 0.85 ? SIMD3<Float>(1, 0, 0) : SIMD3<Float>(0, 0, 1)
                let tangent = simd_normalize(tangentSeed - n * simd_dot(tangentSeed, n))
                return GPUVertex(
                    position: SIMD4(p.x, p.y, p.z, 1),
                    color: SIMD4(v.color.x, v.color.y, v.color.z, 1),
                    normal: SIMD4(n.x, n.y, n.z, 0),
                    uv: SIMD2(p.x * 0.25, p.z * 0.25),
                    tangent: SIMD4(tangent.x, tangent.y, tangent.z, 1)
                )
            }
            guard let vb = device.makeBuffer(bytes: vertices,
                    length: MemoryLayout<GPUVertex>.stride * vertices.count),
                  let ib = device.makeBuffer(bytes: mesh.indices,
                    length: MemoryLayout<UInt16>.stride * mesh.indices.count) else { return nil }
            builtMeshes.append(MeshGPU(vertices: vb, indices: ib, indexCount: mesh.indices.count))
        }
        guard !builtMeshes.isEmpty else { return nil }
        self.meshes = builtMeshes

        let vertexDescriptor = MTLVertexDescriptor()
        let stride = MemoryLayout<GPUVertex>.stride
        let offsets = [0, 16, 32, 48, 56]
        let formats: [MTLVertexFormat] = [.float4, .float4, .float4, .float2, .float4]
        for i in 0..<5 {
            vertexDescriptor.attributes[i].format = formats[i]
            vertexDescriptor.attributes[i].offset = offsets[i]
            vertexDescriptor.attributes[i].bufferIndex = 0
        }
        vertexDescriptor.layouts[0].stride = stride

        let shadowDesc = MTLRenderPipelineDescriptor()
        shadowDesc.vertexFunction = shadowVertex
        shadowDesc.vertexDescriptor = vertexDescriptor
        shadowDesc.depthAttachmentPixelFormat = .depth32Float
        do {
            self.shadowPipeline = try device.makeRenderPipelineState(descriptor: shadowDesc)

            let sceneDesc = MTLRenderPipelineDescriptor()
            sceneDesc.vertexFunction = sceneVertex
            sceneDesc.fragmentFunction = sceneFragment
            sceneDesc.vertexDescriptor = vertexDescriptor
            sceneDesc.colorAttachments[0].pixelFormat = .rgba16Float
            sceneDesc.depthAttachmentPixelFormat = .depth32Float
            sceneDesc.sampleCount = 4
            self.scenePipeline = try device.makeRenderPipelineState(descriptor: sceneDesc)

            let weaponDesc = MTLRenderPipelineDescriptor()
            weaponDesc.vertexFunction = sceneVertex
            weaponDesc.fragmentFunction = sceneFragment
            weaponDesc.vertexDescriptor = vertexDescriptor
            weaponDesc.colorAttachments[0].pixelFormat = .rgba16Float
            weaponDesc.depthAttachmentPixelFormat = .depth32Float
            weaponDesc.sampleCount = 1
            self.viewModelPipeline = try device.makeRenderPipelineState(descriptor: weaponDesc)

            let postDesc = MTLRenderPipelineDescriptor()
            postDesc.vertexFunction = postVertex
            postDesc.fragmentFunction = postFragment
            postDesc.colorAttachments[0].pixelFormat = view.colorPixelFormat
            self.postPipeline = try device.makeRenderPipelineState(descriptor: postDesc)
        } catch {
            print("Remaster Ultra pipeline creation failed: \(error)")
            return nil
        }

        let depthDesc = MTLDepthStencilDescriptor()
        depthDesc.depthCompareFunction = .lessEqual
        depthDesc.isDepthWriteEnabled = true
        guard let depthState = device.makeDepthStencilState(descriptor: depthDesc) else { return nil }
        self.depthState = depthState

        guard let albedo = Self.makeSolidTexture(device: device, color: SIMD4<UInt8>(190, 190, 190, 255)),
              let normal = Self.makeSolidTexture(device: device, color: SIMD4<UInt8>(128, 128, 255, 255)),
              let specular = Self.makeSolidTexture(device: device, color: SIMD4<UInt8>(80, 80, 80, 255)),
              let environment = Self.makeEnvironmentCube(device: device) else { return nil }
        self.albedoTexture = albedo
        self.normalTexture = normal
        self.specularTexture = specular
        self.environmentTexture = environment

        let samplerDesc = MTLSamplerDescriptor()
        samplerDesc.minFilter = .linear
        samplerDesc.magFilter = .linear
        samplerDesc.mipFilter = .linear
        samplerDesc.sAddressMode = .repeat
        samplerDesc.tAddressMode = .repeat
        guard let materialSampler = device.makeSamplerState(descriptor: samplerDesc) else { return nil }
        self.materialSampler = materialSampler

        let shadowDescSampler = MTLSamplerDescriptor()
        shadowDescSampler.minFilter = .linear
        shadowDescSampler.magFilter = .linear
        shadowDescSampler.compareFunction = .lessEqual
        shadowDescSampler.sAddressMode = .clampToEdge
        shadowDescSampler.tAddressMode = .clampToEdge
        guard let shadowSampler = device.makeSamplerState(descriptor: shadowDescSampler) else { return nil }
        self.shadowSampler = shadowSampler

        super.init()
        view.colorPixelFormat = .bgra8Unorm
        view.depthStencilPixelFormat = .depth32Float
        view.sampleCount = 1
        view.framebufferOnly = false
        view.preferredFramesPerSecond = 60
        view.enableSetNeedsDisplay = false
        view.isPaused = false
        resizeTargets(for: view.drawableSize)
    }

    private static func makeSolidTexture(device: MTLDevice, color: SIMD4<UInt8>) -> MTLTexture? {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm,
                                                          width: 1, height: 1, mipmapped: false)
        d.storageMode = .shared
        d.usage = .shaderRead
        guard let t = device.makeTexture(descriptor: d) else { return nil }
        var pixel = color
        t.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0,
                  withBytes: &pixel, bytesPerRow: 4)
        return t
    }

    private static func makeEnvironmentCube(device: MTLDevice) -> MTLTexture? {
        let d = MTLTextureDescriptor()
        d.textureType = .typeCube
        d.pixelFormat = .rgba8Unorm
        d.width = 64; d.height = 64; d.mipmapLevelCount = 7
        d.storageMode = .shared; d.usage = .shaderRead
        guard let t = device.makeTexture(descriptor: d) else { return nil }
        for level in 0..<7 {
            let side = max(1, 64 >> level)
            let pixel = [UInt8](repeating: 100, count: side * side * 4)
            var rgba = pixel
            for i in stride(from: 0, to: rgba.count, by: 4) {
                rgba[i] = 100; rgba[i+1] = 115; rgba[i+2] = 140; rgba[i+3] = 255
            }
            for face in 0..<6 {
                rgba.withUnsafeBytes { bytes in
                    if let base = bytes.baseAddress {
                        t.replace(region: MTLRegionMake2D(0, 0, side, side),
                                  mipmapLevel: level, slice: face, withBytes: base,
                                  bytesPerRow: side * 4, bytesPerImage: side * side * 4)
                    }
                }
            }
        }
        return t
    }

    private func makeTexture(width: Int, height: Int, format: MTLPixelFormat,
                             storage: MTLStorageMode, usage: MTLTextureUsage,
                             type: MTLTextureType = .type2D, samples: Int = 1) -> MTLTexture? {
        let d = MTLTextureDescriptor()
        d.textureType = type
        d.pixelFormat = format
        d.width = max(width, 1); d.height = max(height, 1)
        d.sampleCount = samples
        d.storageMode = storage
        d.usage = usage
        return device.makeTexture(descriptor: d)
    }

    private func resizeTargets(for size: CGSize) {
        let w = max(1, Int(Float(size.width) * renderScale))
        let h = max(1, Int(Float(size.height) * renderScale))
        shadowTexture = makeTexture(width: shadowSize, height: shadowSize,
            format: .depth32Float, storage: .private, usage: [.renderTarget, .shaderRead])
        msaaColor = makeTexture(width: w, height: h, format: .rgba16Float,
            storage: .memoryless, usage: .renderTarget, type: .type2DMultisample, samples: 4)
        msaaDepth = makeTexture(width: w, height: h, format: .depth32Float,
            storage: .memoryless, usage: .renderTarget, type: .type2DMultisample, samples: 4)
        hdrTexture = makeTexture(width: w, height: h, format: .rgba16Float,
            storage: .private, usage: [.renderTarget, .shaderRead])
        bloomTexture = makeTexture(width: w, height: h, format: .rgba16Float,
            storage: .private, usage: [.shaderRead, .shaderWrite])
        viewModelDepth = makeTexture(width: w, height: h, format: .depth32Float,
            storage: .private, usage: .renderTarget)
    }

    /// Builds a perspective matrix for a first-person weapon with the requested 0.01 near plane.
    func makeViewModelProjection(aspectRatio: Float) -> simd_float4x4 {
        let projection = Matrix4x4.perspective(
            verticalFieldOfView: .pi / 3,
            aspectRatio: aspectRatio,
            near: 0.01,
            far: 100
        )
        return matrixFromCore(projection)
    }

    /// Call from the weapon loader. Pass makeViewModelProjection(aspectRatio:) as projection.
    func setViewModel(vertexBuffer: MTLBuffer, indexBuffer: MTLBuffer, indexCount: Int,
                      modelMatrix: simd_float4x4, projection: simd_float4x4) {
        viewModelVertexBuffer = vertexBuffer
        viewModelIndexBuffer = indexBuffer
        viewModelIndexCount = indexCount
        viewModelModel = modelMatrix
        viewModelProjection = projection
    }

    func rotateCamera(deltaX: Float, deltaY: Float) {
        camera.yawRadians += deltaX * 0.005
        camera.pitchRadians = min(max(camera.pitchRadians - deltaY * 0.005, -1.5), 1.5)
    }

    func movePlayer(deltaX: Float, deltaY: Float) {
        let forward = -deltaY * 0.008, right = deltaX * 0.008
        let c = cos(camera.yawRadians), s = sin(camera.yawRadians)
        let proposed = Vector3(x: camera.position.x + right*c + forward*s,
                               y: camera.position.y,
                               z: camera.position.z + right*s - forward*c)
        camera.position = collisionWorld.resolve(from: camera.position, proposed: proposed, radius: 0.25)
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        resizeTargets(for: size)
    }

    private func matrixFromCore(_ core: Matrix4x4) -> simd_float4x4 {
        simd_float4x4(
            SIMD4(core[0,0], core[1,0], core[2,0], core[3,0]),
            SIMD4(core[0,1], core[1,1], core[2,1], core[3,1]),
            SIMD4(core[0,2], core[1,2], core[2,2], core[3,2]),
            SIMD4(core[0,3], core[1,3], core[2,3], core[3,3])
        )
    }

    func draw(in view: MTKView) {
        guard let shadow = shadowTexture, let msaa = msaaColor, let depthMSAA = msaaDepth,
              let hdr = hdrTexture, let bloom = bloomTexture, let weaponDepth = viewModelDepth,
              let drawable = view.currentDrawable,
              let command = queue.makeCommandBuffer() else { return }

        let aspect = Float(max(view.drawableSize.width, 1) / max(view.drawableSize.height, 1))
        let vp = matrixFromCore(camera.viewProjectionMatrix(aspectRatio: aspect))
        let lightVP = directionalLightViewProjection()
        let model = matrix_identity_float4x4
        var uniforms = SceneUniforms(
            model: model, viewProjection: vp, lightViewProjection: lightVP,
            cameraFogDensity: SIMD4(camera.position.x, camera.position.y, camera.position.z, 0.018),
            lightDirectionAmbient: SIMD4(-0.35, -0.82, -0.44, 0.8),
            lightColor: SIMD4(1.0, 0.94, 0.84, 0),
            fogColor: SIMD4(0.20, 0.22, 0.25, 0)
        )
        var material = MaterialUniforms()

        // PASS 1: directional shadow depth.
        let shadowPass = MTLRenderPassDescriptor()
        shadowPass.depthAttachment.texture = shadow
        shadowPass.depthAttachment.loadAction = .clear
        shadowPass.depthAttachment.storeAction = .store
        shadowPass.depthAttachment.clearDepth = 1
        if let enc = command.makeRenderCommandEncoder(descriptor: shadowPass) {
            enc.setRenderPipelineState(shadowPipeline)
            enc.setDepthStencilState(depthState)
            enc.setVertexBytes(&uniforms, length: MemoryLayout<SceneUniforms>.stride, index: 1)
            for mesh in meshes {
                enc.setVertexBuffer(mesh.vertices, offset: 0, index: 0)
                enc.drawIndexedPrimitives(type: .triangle, indexCount: mesh.indexCount,
                    indexType: .uint16, indexBuffer: mesh.indices, indexBufferOffset: 0)
            }
            enc.endEncoding()
        }

        // PASS 2: 4x MSAA scene, resolved into a private HDR texture.
        let scenePass = MTLRenderPassDescriptor()
        let color = scenePass.colorAttachments[0]!
        color.texture = msaa
        color.resolveTexture = hdr
        color.loadAction = .clear
        color.storeAction = .multisampleResolve
        color.clearColor = MTLClearColor(red: 0.015, green: 0.02, blue: 0.03, alpha: 1)
        scenePass.depthAttachment.texture = depthMSAA
        scenePass.depthAttachment.loadAction = .clear
        scenePass.depthAttachment.storeAction = .dontCare
        scenePass.depthAttachment.clearDepth = 1
        if let enc = command.makeRenderCommandEncoder(descriptor: scenePass) {
            enc.setRenderPipelineState(scenePipeline)
            enc.setDepthStencilState(depthState)
            enc.setVertexBytes([uniforms], length: MemoryLayout<SceneUniforms>.stride, index: 1)
            enc.setFragmentBytes(&uniforms, length: MemoryLayout<SceneUniforms>.stride, index: 1)
            enc.setFragmentBytes(&material, length: MemoryLayout<MaterialUniforms>.stride, index: 2)
            enc.setFragmentTexture(albedoTexture, index: 0)
            enc.setFragmentTexture(normalTexture, index: 1)
            enc.setFragmentTexture(specularTexture, index: 2)
            enc.setFragmentTexture(shadow, index: 3)
            enc.setFragmentTexture(environmentTexture, index: 4)
            enc.setFragmentSamplerState(materialSampler, index: 0)
            enc.setFragmentSamplerState(shadowSampler, index: 1)
            for mesh in meshes {
                enc.setVertexBuffer(mesh.vertices, offset: 0, index: 0)
                enc.drawIndexedPrimitives(type: .triangle, indexCount: mesh.indexCount,
                    indexType: .uint16, indexBuffer: mesh.indices, indexBufferOffset: 0)
            }
            enc.endEncoding()
        }

        // View-model overlay: independent depth, HDR color preserved with load.
        if let vb = viewModelVertexBuffer, let ib = viewModelIndexBuffer,
           viewModelIndexCount > 0, let weaponVP = viewModelProjection {
            var weaponUniforms = uniforms
            weaponUniforms.model = viewModelModel
            weaponUniforms.viewProjection = weaponVP
            let weaponPass = MTLRenderPassDescriptor()
            weaponPass.colorAttachments[0].texture = hdr
            weaponPass.colorAttachments[0].loadAction = .load
            weaponPass.colorAttachments[0].storeAction = .store
            weaponPass.depthAttachment.texture = weaponDepth
            weaponPass.depthAttachment.loadAction = .clear
            weaponPass.depthAttachment.storeAction = .dontCare
            weaponPass.depthAttachment.clearDepth = 1
            if let enc = command.makeRenderCommandEncoder(descriptor: weaponPass) {
                enc.setRenderPipelineState(viewModelPipeline)
                enc.setDepthStencilState(depthState)
                enc.setVertexBytes(&weaponUniforms, length: MemoryLayout<SceneUniforms>.stride, index: 1)
                enc.setFragmentBytes(&weaponUniforms, length: MemoryLayout<SceneUniforms>.stride, index: 1)
                enc.setFragmentBytes(&material, length: MemoryLayout<MaterialUniforms>.stride, index: 2)
                enc.setFragmentTexture(albedoTexture, index: 0)
                enc.setFragmentTexture(normalTexture, index: 1)
                enc.setFragmentTexture(specularTexture, index: 2)
                enc.setFragmentTexture(shadow, index: 3)
                enc.setFragmentTexture(environmentTexture, index: 4)
                enc.setFragmentSamplerState(materialSampler, index: 0)
                enc.setFragmentSamplerState(shadowSampler, index: 1)
                enc.setVertexBuffer(vb, offset: 0, index: 0)
                enc.drawIndexedPrimitives(type: .triangle, indexCount: viewModelIndexCount,
                    indexType: .uint16, indexBuffer: ib, indexBufferOffset: 0)
                enc.endEncoding()
            }
        }

        // PASS 3: separable-ready Gaussian bloom + ACES/gamma composite.
        blur.encode(commandBuffer: command, sourceTexture: hdr, destinationTexture: bloom)
        guard let outputPass = view.currentRenderPassDescriptor else { return }
        if let enc = command.makeRenderCommandEncoder(descriptor: outputPass) {
            enc.setRenderPipelineState(postPipeline)
            enc.setFragmentTexture(hdr, index: 0)
            enc.setFragmentTexture(bloom, index: 1)
            enc.setFragmentSamplerState(materialSampler, index: 0)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            enc.endEncoding()
        }
        command.present(drawable)
        command.commit()
    }

    private func directionalLightViewProjection() -> simd_float4x4 {
        let direction = Vector3(x: -0.35, y: -0.82, z: -0.44).normalized()
        let target = camera.position
        let eye = target - direction * 35
        let view = Matrix4x4.lookAt(eye: eye, target: target, up: Vector3(x: 0, y: 1, z: 0))
        let left: Float = -28, right: Float = 28, bottom: Float = -28, top: Float = 28
        let near: Float = 0.1, far: Float = 90
        let projection = Matrix4x4([
            2/(right-left), 0, 0, -(right+left)/(right-left),
            0, 2/(top-bottom), 0, -(top+bottom)/(top-bottom),
            0, 0, 1/(near-far), near/(near-far),
            0, 0, 0, 1
        ])
        return matrixFromCore(projection * view)
    }
}
