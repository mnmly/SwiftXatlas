import Foundation

/// Minimal OBJ loader for tests — handles `v x y z` and `f` lines with any of
/// `v`, `v/vt`, `v//vn`, `v/vt/vn` index formats. Triangle-only.
enum OBJLoader {
    struct Mesh {
        let positions: [SIMD3<Float>]
        let indices: [UInt32]
    }

    static func load(_ url: URL) throws -> Mesh {
        let text = try String(contentsOf: url, encoding: .utf8)
        var positions: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let tokens = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            guard let head = tokens.first else { continue }
            switch head {
            case "v":
                guard tokens.count >= 4,
                      let x = Float(tokens[1]),
                      let y = Float(tokens[2]),
                      let z = Float(tokens[3]) else { continue }
                positions.append(SIMD3(x, y, z))
            case "f":
                guard tokens.count >= 4 else { continue }
                // Triangulate fans: f a b c d  → (a,b,c), (a,c,d)
                let verts = tokens.dropFirst().map { token -> UInt32 in
                    let first = token.split(separator: "/").first ?? token
                    return (UInt32(first) ?? 1) - 1   // OBJ is 1-based
                }
                for i in 1..<(verts.count - 1) {
                    indices.append(verts[0])
                    indices.append(verts[i])
                    indices.append(verts[i + 1])
                }
            default:
                continue
            }
        }
        return Mesh(positions: positions, indices: indices)
    }
}
