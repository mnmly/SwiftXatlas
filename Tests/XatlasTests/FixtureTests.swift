import XCTest
@testable import Xatlas

final class FixtureTests: XCTestCase {

    private func loadFixture(_ name: String) throws -> OBJLoader.Mesh {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "obj"),
                                "missing fixture \(name).obj")
        return try OBJLoader.load(url)
    }

    func testCubeAtlas() throws {
        let mesh = try loadFixture("cube")
        XCTAssertEqual(mesh.positions.count, 8)
        XCTAssertEqual(mesh.indices.count, 36) // 12 tris × 3

        let atlas = Atlas()
        try atlas.addMesh(MeshInput(positions: mesh.positions, indices: mesh.indices))
        atlas.generate()
        XCTAssertEqual(atlas.meshCount, 1)
        XCTAssertGreaterThanOrEqual(atlas.chartCount, 6, "cube should produce one chart per face")
        XCTAssertGreaterThan(atlas.width, 0)
    }

    func testGazeboAtlas() throws {
        let mesh = try loadFixture("gazebo")
        XCTAssertEqual(mesh.positions.count, 480)
        XCTAssertGreaterThan(mesh.indices.count, 0)

        let atlas = Atlas()
        try atlas.addMesh(MeshInput(positions: mesh.positions, indices: mesh.indices))
        atlas.generate()
        XCTAssertEqual(atlas.meshCount, 1)
        XCTAssertGreaterThan(atlas.chartCount, 1)
        XCTAssertEqual(atlas.utilization.count, Int(atlas.atlasCount))
    }

    func testMultiMeshAtlas() throws {
        let cube = try loadFixture("cube")
        let atlas = Atlas()
        try atlas.addMesh(MeshInput(positions: cube.positions, indices: cube.indices))
        try atlas.addMesh(MeshInput(positions: cube.positions, indices: cube.indices))
        atlas.generate()
        XCTAssertEqual(atlas.meshCount, 2)
        XCTAssertGreaterThan(atlas.meshes[0].vertexCount, 0)
        XCTAssertGreaterThan(atlas.meshes[1].vertexCount, 0)
    }

    func testExactResolutionPacking() throws {
        let mesh = try loadFixture("gazebo")
        let atlas = Atlas()
        try atlas.addMesh(MeshInput(positions: mesh.positions, indices: mesh.indices))
        var pack = PackOptions()
        pack.resolution = 512
        pack.texelsPerUnit = 32       // exact-resolution mode requires both
        atlas.generate(packOptions: pack)
        XCTAssertEqual(atlas.width, 512)
        XCTAssertEqual(atlas.height, 512)
        XCTAssertGreaterThanOrEqual(atlas.atlasCount, 1)
    }

    func testProgressAsyncStream() async throws {
        let mesh = try loadFixture("cube")
        let atlas = Atlas()
        try atlas.addMesh(MeshInput(positions: mesh.positions, indices: mesh.indices))

        var events: [(ProgressCategory, Int32)] = []
        for await event in atlas.generateProgress() {
            events.append(event)
        }
        XCTAssertFalse(events.isEmpty)
        XCTAssertEqual(atlas.meshCount, 1)
    }

    func testPrintHookCapturesOutput() throws {
        let captured = LogSink()
        XatlasHooks.setPrintCallback({ msg in captured.append(msg) }, verbose: true)
        defer { XatlasHooks.setPrintCallback(nil) }

        let mesh = try loadFixture("cube")
        let atlas = Atlas()
        try atlas.addMesh(MeshInput(positions: mesh.positions, indices: mesh.indices))
        atlas.generate()

        XCTAssertFalse(captured.lines.isEmpty, "verbose mode should produce log output")
    }

    func testCustomParameterize() throws {
        // xatlas only invokes paramFunc on non-planar charts. Use gazebo
        // (curved surfaces) instead of cube (all planar).
        let mesh = try loadFixture("gazebo")
        let atlas = Atlas()
        try atlas.addMesh(MeshInput(positions: mesh.positions, indices: mesh.indices))

        let calls = LockedCounter()
        var opts = ChartOptions()
        opts.customParameterize = { _, texcoords, _ in
            calls.increment()
            // Trivial parameterisation: leave the orthogonal initial UVs in
            // place (xatlas seeds `texcoords` with an ortho projection).
            _ = texcoords
        }
        atlas.computeCharts(options: opts)
        atlas.packCharts()
        XCTAssertGreaterThan(calls.value, 0, "custom parameterize closure should be invoked")
    }
}

private final class LogSink: @unchecked Sendable {
    private let lock = NSLock()
    private var _lines: [String] = []
    var lines: [String] { lock.lock(); defer { lock.unlock() }; return _lines }
    func append(_ s: String) { lock.lock(); _lines.append(s); lock.unlock() }
}

private final class LockedCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var _value = 0
    var value: Int { lock.lock(); defer { lock.unlock() }; return _value }
    func increment() { lock.lock(); _value += 1; lock.unlock() }
}
