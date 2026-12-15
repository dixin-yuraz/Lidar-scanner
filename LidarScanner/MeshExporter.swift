import ARKit
import ModelIO

enum ExportFormat: String, CaseIterable, Identifiable {
    case obj, ply, stl, usdz
    var id: String { rawValue }
    var label: String { rawValue.uppercased() }

    /// Alleen formaten die Model I/O op dit toestel echt kan schrijven.
    static var available: [ExportFormat] {
        allCases.filter { MDLAsset.canExportFileExtension($0.rawValue) }
    }
}

enum MeshExporter {
    enum ExportError: LocalizedError {
        case unsupported(String)
        var errorDescription: String? {
            switch self {
            case .unsupported(let ext): return "Formaat \(ext) wordt niet ondersteund."
            }
        }
    }

    /// Zet de LiDAR-mesh-stukken om naar één MDLAsset (in wereldcoördinaten) en schrijft die weg.
    static func export(anchors: [ARMeshAnchor], format: ExportFormat) throws -> URL {
        guard MDLAsset.canExportFileExtension(format.rawValue) else {
            throw ExportError.unsupported(format.rawValue)
        }
        let allocator = MDLMeshBufferDataAllocator()
        let asset = MDLAsset(bufferAllocator: allocator)

        for anchor in anchors {
            if let mesh = makeMesh(from: anchor, allocator: allocator) {
                asset.add(mesh)
            }
        }

        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let url = documents.appendingPathComponent("scan_\(formatter.string(from: Date())).\(format.rawValue)")
        try asset.export(to: url)
        return url
    }

    private static func makeMesh(from anchor: ARMeshAnchor, allocator: MDLMeshBufferAllocator) -> MDLMesh? {
        let geometry = anchor.geometry
        let vertices = geometry.vertices
        let faces = geometry.faces
        guard vertices.count > 0, faces.count > 0, faces.indexCountPerPrimitive == 3 else { return nil }

        // Hoekpunten naar wereldcoördinaten, dicht opeengepakt als 3 × Float.
        var packed = [Float]()
        packed.reserveCapacity(vertices.count * 3)
        let vertexBase = vertices.buffer.contents().advanced(by: vertices.offset)
        let transform = anchor.transform
        for i in 0..<vertices.count {
            let p = vertexBase.advanced(by: vertices.stride * i).assumingMemoryBound(to: Float.self)
            let world = transform * SIMD4<Float>(p[0], p[1], p[2], 1)
            packed.append(world.x)
            packed.append(world.y)
            packed.append(world.z)
        }
        let vertexData = packed.withUnsafeBufferPointer { Data(buffer: $0) }
        let vertexBuffer = allocator.newBuffer(with: vertexData, type: .vertex)

        // Indices kopiëren (ARKit gebruikt UInt32).
        let indexCount = faces.count * faces.indexCountPerPrimitive
        var indices = [UInt32](repeating: 0, count: indexCount)
        let indexBase = faces.buffer.contents()
        if faces.bytesPerIndex == 4 {
            let src = indexBase.assumingMemoryBound(to: UInt32.self)
            for i in 0..<indexCount { indices[i] = src[i] }
        } else {
            let src = indexBase.assumingMemoryBound(to: UInt16.self)
            for i in 0..<indexCount { indices[i] = UInt32(src[i]) }
        }
        let indexData = indices.withUnsafeBufferPointer { Data(buffer: $0) }
        let indexBuffer = allocator.newBuffer(with: indexData, type: .index)

        let submesh = MDLSubmesh(indexBuffer: indexBuffer,
                                 indexCount: indexCount,
                                 indexType: .uInt32,
                                 geometryType: .triangles,
                                 material: nil)

        let descriptor = MDLVertexDescriptor()
        descriptor.attributes[0] = MDLVertexAttribute(name: MDLVertexAttributePosition,
                                                      format: .float3,
                                                      offset: 0,
                                                      bufferIndex: 0)
        descriptor.layouts[0] = MDLVertexBufferLayout(stride: MemoryLayout<Float>.size * 3)

        let mesh = MDLMesh(vertexBuffer: vertexBuffer,
                           vertexCount: vertices.count,
                           descriptor: descriptor,
                           submeshes: [submesh])
        mesh.addNormals(withAttributeNamed: MDLVertexAttributeNormal, creaseThreshold: 0.5)
        return mesh
    }
}
