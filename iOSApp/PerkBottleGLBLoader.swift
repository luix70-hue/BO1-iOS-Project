import Foundation
import SceneKit
import UIKit

/// Minimal GLB 2.0 geometry loader for the common embedded-buffer format.
/// Supports triangle primitives with float POSITION/NORMAL/TEXCOORD_0 and
/// unsigned integer indices. Unsupported accessor layouts are skipped safely.
enum PerkBottleGLBLoader {
    private static var cachedBottleScene: SCNScene?

    enum LoaderError: LocalizedError {
        case invalidContainer
        case missingJSON
        case invalidJSON
        case missingBinary
        case unsupportedBuffer(String)
        case invalidReference(String)
        case unsupportedGeometry(String)

        var errorDescription: String? {
            switch self {
            case .invalidContainer: return "El contenedor GLB no es válido."
            case .missingJSON: return "El GLB no contiene su bloque JSON."
            case .invalidJSON: return "No se pudo leer el documento glTF."
            case .missingBinary: return "El GLB no contiene los datos BIN requeridos."
            case .unsupportedBuffer(let value): return "Buffer no compatible: \(value)"
            case .invalidReference(let value): return "Referencia glTF inválida: \(value)"
            case .unsupportedGeometry(let value): return "Geometría no compatible: \(value)"
            }
        }
    }

    private struct BufferView {
        let buffer: Int
        let offset: Int
        let length: Int
        let stride: Int
    }

    private struct Accessor {
        let view: Int
        let offset: Int
        let count: Int
        let componentType: Int
        let type: String
    }

    static func loadScene(url: URL) throws -> SCNScene {
        let fileData = try Data(contentsOf: url, options: [.mappedIfSafe])
        guard fileData.count >= 20,
              fileData.readUInt32(0) == 0x46546C67,
              fileData.readUInt32(4) == 2,
              Int(fileData.readUInt32(8)) == fileData.count else {
            throw LoaderError.invalidContainer
        }

        var cursor = 12
        var jsonData: Data?
        var binaryData: Data?
        while cursor + 8 <= fileData.count {
            let length = Int(fileData.readUInt32(cursor))
            let type = fileData.readUInt32(cursor + 4)
            cursor += 8
            guard length >= 0, cursor <= fileData.count, length <= fileData.count - cursor else {
                throw LoaderError.invalidContainer
            }
            let chunk = fileData.subdata(in: cursor..<(cursor + length))
            if type == 0x4E4F534A { jsonData = chunk }
            if type == 0x004E4942 { binaryData = chunk }
            cursor += length
        }

        guard let jsonData else { throw LoaderError.missingJSON }
        guard let document = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
            throw LoaderError.invalidJSON
        }

        let buffers = try loadBuffers(document["buffers"] as? [[String: Any]] ?? [],
                                       binaryData: binaryData, baseURL: url.deletingLastPathComponent())
        let views = try makeBufferViews(document["bufferViews"] as? [[String: Any]] ?? [], buffers: buffers)
        let accessors = try makeAccessors(document["accessors"] as? [[String: Any]] ?? [])
        let materials = makeMaterials(document: document, buffers: buffers, views: views)
        let meshes = try makeMeshes(document["meshes"] as? [[String: Any]] ?? [],
                                    accessors: accessors, views: views, buffers: buffers,
                                    materials: materials)
        let scene = SCNScene()
        let root = scene.rootNode

        let nodes = document["nodes"] as? [[String: Any]] ?? []
        let scenes = document["scenes"] as? [[String: Any]] ?? []
        let sceneIndex = (document["scene"] as? NSNumber)?.intValue ?? 0
        if scenes.indices.contains(sceneIndex),
           let roots = scenes[sceneIndex]["nodes"] as? [NSNumber] {
            var visited = Set<Int>()
            for number in roots {
                try addNodeTree(index: number.intValue, nodes: nodes, meshes: meshes,
                                parent: root, visited: &visited)
            }
        } else {
            for index in meshes.indices {
                let node = SCNNode()
                node.name = "mesh_\(index)"
                node.addChildNode(meshes[index].clone())
                root.addChildNode(node)
            }
        }

        guard !root.childNodes.isEmpty else {
            throw LoaderError.unsupportedGeometry("el documento no contiene nodos de escena")
        }
        return scene
    }


    /// Loads the matching bottle from the GLB bundled inside the native app.
    /// The source model stays in the app bundle; no folder picker or .ff selection is required.
    @discardableResult
    static func installBottle(in root: SCNNode, perkName: String, at position: SCNVector3) -> Bool {
        let url = Bundle.main.url(forResource: "cod_zombies_perks",
                                  withExtension: "glb",
                                  subdirectory: "Bottles")
            ?? Bundle.main.url(forResource: "cod_zombies_perks",
                               withExtension: "glb",
                               subdirectory: "UserAssets/PerkMachines/Bottles")
        guard let url else { return false }

        do {
            let scene: SCNScene
            if let cachedBottleScene {
                scene = cachedBottleScene
            } else {
                scene = try loadScene(url: url)
                cachedBottleScene = scene
            }

            let key = perkName.lowercased().filter { $0.isLetter || $0.isNumber }
            let aliases: [String]
            switch key {
            case "juggernog": aliases = ["juggernog", "jugger"]
            case "speedcola": aliases = ["speedcola", "speed"]
            case "quickrevive": aliases = ["quickrevive", "quick"]
            case "doubletap": aliases = ["doubletap", "double"]
            default: aliases = [key]
            }

            guard let source = findBottleNode(in: scene.rootNode, aliases: aliases) else {
                return false
            }

            let model = source.clone()
            let (boundsMin, boundsMax) = model.boundingBox
            let modelHeight = boundsMax.y - boundsMin.y
            guard modelHeight.isFinite, modelHeight > 0.0001 else { return false }

            let center = SCNVector3(
                (boundsMin.x + boundsMax.x) * 0.5,
                (boundsMin.y + boundsMax.y) * 0.5,
                (boundsMin.z + boundsMax.z) * 0.5
            )
            let fitted = SCNNode()
            fitted.name = "bundledPerkBottle_\\(key)"
            fitted.pivot = SCNMatrix4MakeTranslation(center.x, center.y, center.z)
            fitted.scale = SCNVector3(0.46 / modelHeight, 0.46 / modelHeight, 0.46 / modelHeight)
            fitted.position = position
            fitted.addChildNode(model)
            root.addChildNode(fitted)
            return true
        } catch {
            return false
        }
    }

    private static func findBottleNode(in node: SCNNode, aliases: [String]) -> SCNNode? {
        let normalizedName = (node.name ?? "").lowercased().filter { $0.isLetter || $0.isNumber }
        if aliases.contains(where: { !normalizedName.isEmpty && normalizedName.contains($0) }),
           containsRenderableGeometry(node) {
            return node
        }
        for child in node.childNodes {
            if let match = findBottleNode(in: child, aliases: aliases) {
                return match
            }
        }
        return nil
    }

    private static func containsRenderableGeometry(_ node: SCNNode) -> Bool {
        if node.geometry != nil { return true }
        return node.childNodes.contains(where: containsRenderableGeometry)
    }

    private static func loadBuffers(_ definitions: [[String: Any]],
                                    binaryData: Data?, baseURL: URL) throws -> [Data] {
        var result: [Data] = []
        for (index, definition) in definitions.enumerated() {
            let data: Data
            if let uri = definition["uri"] as? String {
                if uri.hasPrefix("data:") {
                    guard let comma = uri.firstIndex(of: ",") else {
                        throw LoaderError.unsupportedBuffer("URI de datos mal formado")
                    }
                    let payload = String(uri[uri.index(after: comma)...])
                    guard let decoded = Data(base64Encoded: payload) else {
                        throw LoaderError.unsupportedBuffer("base64 inválido")
                    }
                    data = decoded
                } else {
                    data = try Data(contentsOf: baseURL.appendingPathComponent(uri), options: [.mappedIfSafe])
                }
            } else if index == 0, let binaryData {
                data = binaryData
            } else {
                throw LoaderError.missingBinary
            }

            let expected = (definition["byteLength"] as? NSNumber)?.intValue ?? 0
            guard expected >= 0, data.count >= expected else {
                throw LoaderError.unsupportedBuffer("el buffer \(index) está incompleto")
            }
            result.append(data)
        }
        return result
    }

    private static func makeBufferViews(_ definitions: [[String: Any]], buffers: [Data]) throws -> [BufferView] {
        try definitions.enumerated().map { index, item in
            let buffer = (item["buffer"] as? NSNumber)?.intValue ?? -1
            let offset = (item["byteOffset"] as? NSNumber)?.intValue ?? 0
            let length = (item["byteLength"] as? NSNumber)?.intValue ?? -1
            let stride = (item["byteStride"] as? NSNumber)?.intValue ?? 0
            guard buffers.indices.contains(buffer), offset >= 0, length >= 0,
                  offset <= buffers[buffer].count,
                  length <= buffers[buffer].count - offset,
                  stride == 0 || (stride >= 4 && stride <= 252) else {
                throw LoaderError.invalidReference("bufferView \(index)")
            }
            return BufferView(buffer: buffer, offset: offset, length: length, stride: stride)
        }
    }

    private static func makeAccessors(_ definitions: [[String: Any]]) throws -> [Accessor] {
        try definitions.enumerated().map { index, item in
            guard let viewNumber = item["bufferView"] as? NSNumber,
                  let countNumber = item["count"] as? NSNumber,
                  let componentNumber = item["componentType"] as? NSNumber,
                  let type = item["type"] as? String else {
                throw LoaderError.unsupportedGeometry("accessor \(index) sin bufferView o formato")
            }
            let view = viewNumber.intValue
            let count = countNumber.intValue
            let offset = (item["byteOffset"] as? NSNumber)?.intValue ?? 0
            guard view >= 0, count > 0, offset >= 0 else {
                throw LoaderError.invalidReference("accessor \(index)")
            }
            return Accessor(view: view, offset: offset, count: count,
                            componentType: componentNumber.intValue, type: type)
        }
    }

    private static func makeMeshes(_ definitions: [[String: Any]], accessors: [Accessor],
                                   views: [BufferView], buffers: [Data],
                                   materials: [SCNMaterial]) throws -> [SCNNode] {
        try definitions.enumerated().map { meshIndex, mesh in
            let meshNode = SCNNode()
            meshNode.name = mesh["name"] as? String ?? "mesh_\(meshIndex)"
            let primitives = mesh["primitives"] as? [[String: Any]] ?? []

            for (primitiveIndex, primitive) in primitives.enumerated() {
                let mode = (primitive["mode"] as? NSNumber)?.intValue ?? 4
                guard mode == 4 else { continue }

                let attributes = primitive["attributes"] as? [String: Any] ?? [:]
                guard let positionIndex = (attributes["POSITION"] as? NSNumber)?.intValue,
                      accessors.indices.contains(positionIndex) else {
                    continue
                }
                let positionAccessor = accessors[positionIndex]
                guard positionAccessor.type == "VEC3", positionAccessor.componentType == 5126 else {
                    continue
                }

                let vertices = try readFloatVectors(positionAccessor, components: 3, views: views, buffers: buffers)
                guard !vertices.isEmpty else { continue }
                var sources = [SCNGeometrySource(data: vertices,
                                                  semantic: .vertex,
                                                  vectorCount: positionAccessor.count,
                                                  usesFloatComponents: true,
                                                  componentsPerVector: 3,
                                                  bytesPerComponent: 4,
                                                  dataOffset: 0,
                                                  dataStride: 12)]

                if let normalIndex = (attributes["NORMAL"] as? NSNumber)?.intValue,
                   accessors.indices.contains(normalIndex) {
                    let accessor = accessors[normalIndex]
                    if accessor.type == "VEC3", accessor.componentType == 5126,
                       accessor.count == positionAccessor.count,
                       let data = try? readFloatVectors(accessor, components: 3, views: views, buffers: buffers) {
                        sources.append(SCNGeometrySource(data: data, semantic: .normal,
                                                         vectorCount: accessor.count, usesFloatComponents: true,
                                                         componentsPerVector: 3, bytesPerComponent: 4,
                                                         dataOffset: 0, dataStride: 12))
                    }
                }

                if let uvIndex = (attributes["TEXCOORD_0"] as? NSNumber)?.intValue,
                   accessors.indices.contains(uvIndex) {
                    let accessor = accessors[uvIndex]
                    if accessor.type == "VEC2", accessor.componentType == 5126,
                       accessor.count == positionAccessor.count,
                       let data = try? readFloatVectors(accessor, components: 2, views: views, buffers: buffers) {
                        sources.append(SCNGeometrySource(data: data, semantic: .texcoord,
                                                         vectorCount: accessor.count, usesFloatComponents: true,
                                                         componentsPerVector: 2, bytesPerComponent: 4,
                                                         dataOffset: 0, dataStride: 8))
                    }
                }

                let indexData: Data
                let indexCount: Int
                if let indexNumber = primitive["indices"] as? NSNumber,
                   accessors.indices.contains(indexNumber.intValue) {
                    let accessor = accessors[indexNumber.intValue]
                    guard accessor.type == "SCALAR" else { continue }
                    let values = try readIndices(accessor, views: views, buffers: buffers)
                    guard values.count >= 3 else { continue }
                    var packed = Data(capacity: values.count * 4)
                    for value in values { packed.appendUInt32(value) }
                    indexData = packed
                    indexCount = values.count
                } else {
                    indexCount = positionAccessor.count
                    var packed = Data(capacity: indexCount * 4)
                    for value in 0..<indexCount { packed.appendUInt32(UInt32(value)) }
                    indexData = packed
                }

                let element = SCNGeometryElement(data: indexData, primitiveType: .triangles,
                                                 primitiveCount: indexCount / 3, bytesPerIndex: 4)
                let geometry = SCNGeometry(sources: sources, elements: [element])
                let materialIndex = (primitive["material"] as? NSNumber)?.intValue
                if let materialIndex, materials.indices.contains(materialIndex) {
                    geometry.firstMaterial = materials[materialIndex]
                } else {
                    let fallback = SCNMaterial()
                    fallback.diffuse.contents = UIColor(white: 0.72, alpha: 1)
                    fallback.lightingModel = .physicallyBased
                    fallback.roughness.contents = 0.78
                    geometry.firstMaterial = fallback
                }
                let primitiveNode = SCNNode(geometry: geometry)
                primitiveNode.name = "primitive_\(meshIndex)_\(primitiveIndex)"
                meshNode.addChildNode(primitiveNode)
            }
            return meshNode
        }
    }

    private static func readFloatVectors(_ accessor: Accessor, components: Int,
                                         views: [BufferView], buffers: [Data]) throws -> Data {
        guard views.indices.contains(accessor.view) else {
            throw LoaderError.invalidReference("accessor bufferView")
        }
        let view = views[accessor.view]
        guard buffers.indices.contains(view.buffer) else { throw LoaderError.invalidReference("buffer") }
        let data = buffers[view.buffer]
        let packedStride = components * 4
        let stride = view.stride == 0 ? packedStride : view.stride
        let start = view.offset + accessor.offset
        guard stride >= packedStride, start >= view.offset,
              accessor.count <= 0 || start <= view.offset + view.length,
              accessor.count == 0 || (accessor.count - 1) <= (Int.max - packedStride) / stride,
              start + (accessor.count - 1) * stride + packedStride <= view.offset + view.length else {
            throw LoaderError.invalidReference("datos de accessor fuera del buffer")
        }

        var output = Data(capacity: accessor.count * packedStride)
        for item in 0..<accessor.count {
            let sourceOffset = start + item * stride
            for component in 0..<components {
                let bits = data.readUInt32(sourceOffset + component * 4)
                output.appendUInt32(bits)
            }
        }
        return output
    }

    private static func readIndices(_ accessor: Accessor, views: [BufferView], buffers: [Data]) throws -> [UInt32] {
        guard views.indices.contains(accessor.view) else { throw LoaderError.invalidReference("índices bufferView") }
        let view = views[accessor.view]
        let data = buffers[view.buffer]
        let bytesPerIndex: Int
        switch accessor.componentType {
        case 5121: bytesPerIndex = 1
        case 5123: bytesPerIndex = 2
        case 5125: bytesPerIndex = 4
        default: throw LoaderError.unsupportedGeometry("tipo de índice")
        }
        let stride = view.stride == 0 ? bytesPerIndex : view.stride
        let start = view.offset + accessor.offset
        guard stride >= bytesPerIndex, accessor.count > 0,
              start + (accessor.count - 1) * stride + bytesPerIndex <= view.offset + view.length else {
            throw LoaderError.invalidReference("rango de índices")
        }
        return (0..<accessor.count).map { index in
            let offset = start + index * stride
            switch bytesPerIndex {
            case 1: return UInt32(data[offset])
            case 2: return UInt32(data.readUInt16(offset))
            default: return data.readUInt32(offset)
            }
        }
    }

    private static func makeMaterials(document: [String: Any], buffers: [Data],
                                      views: [BufferView]) -> [SCNMaterial] {
        let images = document["images"] as? [[String: Any]] ?? []
        let textures = document["textures"] as? [[String: Any]] ?? []
        let definitions = document["materials"] as? [[String: Any]] ?? []

        return definitions.map { definition in
            let material = SCNMaterial()
            material.lightingModel = .physicallyBased
            material.isDoubleSided = (definition["doubleSided"] as? Bool) ?? false

            let pbr = definition["pbrMetallicRoughness"] as? [String: Any] ?? [:]
            if let factor = pbr["baseColorFactor"] as? [NSNumber], factor.count >= 4 {
                material.diffuse.contents = UIColor(red: CGFloat(truncating: factor[0]),
                                                    green: CGFloat(truncating: factor[1]),
                                                    blue: CGFloat(truncating: factor[2]),
                                                    alpha: CGFloat(truncating: factor[3]))
            } else {
                material.diffuse.contents = UIColor.white
            }
            material.metalness.contents = pbr["metallicFactor"] ?? 1.0
            material.roughness.contents = pbr["roughnessFactor"] ?? 1.0

            if let textureInfo = pbr["baseColorTexture"] as? [String: Any],
               let textureIndex = (textureInfo["index"] as? NSNumber)?.intValue,
               textures.indices.contains(textureIndex),
               let imageIndex = (textures[textureIndex]["source"] as? NSNumber)?.intValue,
               images.indices.contains(imageIndex),
               let imageData = imageDataFor(images[imageIndex], buffers: buffers, views: views),
               let image = UIImage(data: imageData) {
                material.diffuse.contents = image
            }
            return material
        }
    }

    private static func imageDataFor(_ image: [String: Any], buffers: [Data], views: [BufferView]) -> Data? {
        if let uri = image["uri"] as? String, uri.hasPrefix("data:"),
           let comma = uri.firstIndex(of: ",") {
            return Data(base64Encoded: String(uri[uri.index(after: comma)...]))
        }
        if let viewIndex = (image["bufferView"] as? NSNumber)?.intValue,
           views.indices.contains(viewIndex) {
            let view = views[viewIndex]
            guard buffers.indices.contains(view.buffer) else { return nil }
            let buffer = buffers[view.buffer]
            return buffer.subdata(in: view.offset..<(view.offset + view.length))
        }
        return nil
    }

    private static func addNodeTree(index: Int, nodes: [[String: Any]], meshes: [SCNNode],
                                    parent: SCNNode, visited: inout Set<Int>) throws {
        guard nodes.indices.contains(index), !visited.contains(index) else {
            throw LoaderError.invalidReference("jerarquía de nodos")
        }
        visited.insert(index)
        let definition = nodes[index]
        let node = SCNNode()
        node.name = definition["name"] as? String ?? "node_\(index)"

        if let meshIndex = (definition["mesh"] as? NSNumber)?.intValue {
            guard meshes.indices.contains(meshIndex) else {
                throw LoaderError.invalidReference("nodo mesh")
            }
            node.addChildNode(meshes[meshIndex].clone())
        }

        if let translation = definition["translation"] as? [NSNumber], translation.count == 3 {
            node.position = SCNVector3(translation[0].floatValue, translation[1].floatValue, translation[2].floatValue)
        }
        if let scale = definition["scale"] as? [NSNumber], scale.count == 3 {
            node.scale = SCNVector3(scale[0].floatValue, scale[1].floatValue, scale[2].floatValue)
        }
        if let rotation = definition["rotation"] as? [NSNumber], rotation.count == 4 {
            node.orientation = SCNQuaternion(rotation[0].floatValue, rotation[1].floatValue,
                                              rotation[2].floatValue, rotation[3].floatValue)
        }

        parent.addChildNode(node)
        if let children = definition["children"] as? [NSNumber] {
            for child in children {
                try addNodeTree(index: child.intValue, nodes: nodes, meshes: meshes,
                                parent: node, visited: &visited)
            }
        }
    }
}

private extension Data {
    func readUInt16(_ offset: Int) -> UInt16 {
        UInt16(self[offset]) | (UInt16(self[offset + 1]) << 8)
    }

    func readUInt32(_ offset: Int) -> UInt32 {
        UInt32(self[offset]) |
        (UInt32(self[offset + 1]) << 8) |
        (UInt32(self[offset + 2]) << 16) |
        (UInt32(self[offset + 3]) << 24)
    }

    mutating func appendUInt32(_ value: UInt32) {
        var littleEndian = value.littleEndian
        Swift.withUnsafeBytes(of: &littleEndian) { append(contentsOf: $0) }
    }
}
