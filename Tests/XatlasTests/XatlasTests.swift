import XCTest
@testable import Xatlas

final class XatlasTests: XCTestCase {
    private static let quadPositions: [SIMD3<Float>] = [
        SIMD3(0, 0, 0), SIMD3(1, 0, 0), SIMD3(1, 1, 0), SIMD3(0, 1, 0),
    ]
    private static let quadIndices32: [UInt32] = [0, 1, 2, 0, 2, 3]

    func testGenerateUnitQuad() throws {
        let atlas = Atlas()
        try atlas.addMesh(MeshInput(positions: Self.quadPositions, indices: Self.quadIndices32))
        atlas.generate()

        XCTAssertEqual(atlas.meshCount, 1)
        XCTAssertGreaterThan(atlas.width, 0)
        XCTAssertGreaterThan(atlas.height, 0)
        XCTAssertGreaterThanOrEqual(atlas.chartCount, 1)

        let mesh = atlas.meshes[0]
        XCTAssertEqual(mesh.indexCount, 6)
        XCTAssertGreaterThanOrEqual(mesh.vertexCount, 4)

        let verts = mesh.vertices
        XCTAssertFalse(verts.isEmpty)
        for v in verts {
            XCTAssertGreaterThanOrEqual(v.uv.x, 0)
            XCTAssertGreaterThanOrEqual(v.uv.y, 0)
            XCTAssertLessThanOrEqual(v.uv.x, Float(atlas.width))
            XCTAssertLessThanOrEqual(v.uv.y, Float(atlas.height))
        }
    }

    func testProgressCallbackInvoked() throws {
        let atlas = Atlas()
        var calls = 0
        atlas.setProgressCallback { _, _ in
            calls += 1
            return true
        }
        try atlas.addMesh(MeshInput(positions: Self.quadPositions, indices: Self.quadIndices32))
        atlas.generate()
        XCTAssertGreaterThan(calls, 0)
    }

    func testInvalidIndexCountThrows() {
        let positions: [SIMD3<Float>] = [SIMD3(0, 0, 0), SIMD3(1, 0, 0)]
        let indices: [UInt32] = [0, 1]
        let atlas = Atlas()
        XCTAssertThrowsError(try atlas.addMesh(MeshInput(positions: positions, indices: indices))) { err in
            XCTAssertEqual(err as? AtlasError, .invalidIndexCount)
        }
    }

    // MARK: - Zero-copy output views

    func testZeroCopyOutputViews() throws {
        let atlas = Atlas()
        try atlas.addMesh(MeshInput(positions: Self.quadPositions, indices: Self.quadIndices32))
        atlas.generate()

        let mesh = atlas.meshes[0]
        let idxSum = mesh.withIndices { buf -> UInt32 in
            buf.reduce(0, +)
        }
        XCTAssertGreaterThan(idxSum, 0)

        mesh.withVertices { verts in
            XCTAssertEqual(verts.count, mesh.vertexCount)
        }
        mesh.withCharts { charts in
            XCTAssertEqual(charts.count, mesh.chartCount)
        }
    }

    // MARK: - Raw / interleaved input

    func testRawMeshInputInterleaved() throws {
        // Interleaved layout: position (12) + normal (12) per vertex.
        struct V { var p: SIMD3<Float>; var n: SIMD3<Float> }
        let verts: [V] = Self.quadPositions.map { V(p: $0, n: SIMD3(0, 0, 1)) }
        let indices = Self.quadIndices32

        try verts.withUnsafeBufferPointer { vbuf in
            try indices.withUnsafeBytes { ibuf in
                let posPtr = UnsafeRawPointer(vbuf.baseAddress!)
                let nrmPtr = posPtr.advanced(by: MemoryLayout<V>.offset(of: \V.n) ?? 16)
                let raw = RawMeshInput(
                    positions: VertexAttribute(data: posPtr, stride: MemoryLayout<V>.stride),
                    vertexCount: verts.count,
                    indices: ibuf,
                    indexFormat: .uint32,
                    normals: VertexAttribute(data: nrmPtr, stride: MemoryLayout<V>.stride)
                )
                let atlas = Atlas()
                try atlas.addMesh(raw)
                atlas.generate()
                XCTAssertEqual(atlas.meshCount, 1)
                XCTAssertGreaterThanOrEqual(atlas.chartCount, 1)
            }
        }
    }

    // MARK: - UV mesh

    func testAddUvMesh() throws {
        let uvs: [SIMD2<Float>] = [
            SIMD2(0, 0), SIMD2(1, 0), SIMD2(1, 1), SIMD2(0, 1),
        ]
        let indices: [UInt32] = [0, 1, 2, 0, 2, 3]

        let atlas = Atlas()
        try atlas.addUvMesh(UvMeshInput(uvs: uvs, indices: indices))
        atlas.generate()
        XCTAssertEqual(atlas.meshCount, 1)
        XCTAssertGreaterThan(atlas.width, 0)
    }

    // MARK: - Chart image

    func testChartImage() throws {
        let atlas = Atlas()
        try atlas.addMesh(MeshInput(positions: Self.quadPositions, indices: Self.quadIndices32))
        var pack = PackOptions()
        pack.createImage = true
        atlas.generate(packOptions: pack)

        XCTAssertTrue(atlas.hasChartImage)
        let filledPixels = atlas.withChartImage { buf, w, h -> Int in
            XCTAssertEqual(buf.count, w * h)
            return buf.lazy.filter { ($0 & ChartImageBits.hasChartIndexBit) != 0 }.count
        }
        XCTAssertNotNil(filledPixels)
        XCTAssertGreaterThan(filledPixels ?? 0, 0)

        #if canImport(CoreGraphics)
        let cg = atlas.chartImageCGImage()
        XCTAssertNotNil(cg)
        XCTAssertEqual(cg?.width, Int(atlas.width))
        XCTAssertEqual(cg?.height, Int(atlas.height))
        #endif
    }

    // MARK: - Async

    func testAsyncGenerate() async throws {
        let atlas = Atlas()
        try atlas.addMesh(MeshInput(positions: Self.quadPositions, indices: Self.quadIndices32))
        try await atlas.generate()
        XCTAssertEqual(atlas.meshCount, 1)
        XCTAssertGreaterThan(atlas.width, 0)
    }
}
