# SwiftXatlas

Swift bindings for [xatlas](https://github.com/jpcy/xatlas), the mesh parameterisation / texture-atlas library.

Built on Swift's C++ interop (`.interoperabilityMode(.Cxx)`) — no `xcframework`, no prebuilt binaries. The upstream `xatlas` source is pulled in as a git submodule and compiled directly by SwiftPM.

## Requirements

- Swift 5.9+
- macOS 13+ / iOS 16+
- C++14

## Layout

```
external/xatlas/                 # upstream git submodule
Sources/Cxatlas/                 # C++ target — symlinks to xatlas.{h,cpp}
  include/module.modulemap       # exposes xatlas.h as the `Cxatlas` Clang module
Sources/Xatlas/                  # Swift wrapper API
Tests/XatlasTests/
```

## Quick start

```swift
import Xatlas

let atlas = Atlas()
try atlas.addMesh(MeshInput(positions: positions, indices: indices))
atlas.generate()

let mesh = atlas.meshes[0]
for v in mesh.vertices {
    // v.uv is in atlas-pixel space (0...atlas.width, 0...atlas.height)
}
```

## Cloning

```sh
git clone --recursive <this repo>
# or, after a plain clone:
git submodule update --init --recursive
```
