import io
import json
import pathlib
import struct
import sys
from PIL import Image


def inspect_glb(path: pathlib.Path) -> None:
    data = path.read_bytes()
    c0_len, _ = struct.unpack_from("<I4s", data, 12)
    gltf = json.loads(data[20 : 20 + c0_len].decode("utf-8"))
    bin_off = 20 + c0_len
    c1_len, _ = struct.unpack_from("<I4s", data, bin_off)
    bin_data = data[bin_off + 8 : bin_off + 8 + c1_len]
    accessors = gltf.get("accessors", [])
    verts = 0
    tris = 0
    mins = [1e9, 1e9, 1e9]
    maxs = [-1e9, -1e9, -1e9]
    for m in gltf.get("meshes", []):
        for prim in m.get("primitives", []):
            acc = accessors[prim["attributes"]["POSITION"]]
            verts += acc["count"]
            for i in range(3):
                mins[i] = min(mins[i], acc["min"][i])
                maxs[i] = max(maxs[i], acc["max"][i])
            tris += accessors[prim["indices"]]["count"] // 3
    print(f"=== {path.name} ({path.stat().st_size / 1024:.1f} KB) ===")
    print(
        f"  Verts={verts} Tris={tris} | Min={[round(v, 4) for v in mins]} Max={[round(v, 4) for v in maxs]}"
    )
    print(f"  Size(X,Y,Z)={[round(maxs[i] - mins[i], 4) for i in range(3)]}")
    for idx, mat in enumerate(gltf.get("materials", [])):
        pbr = mat.get("pbrMetallicRoughness", {})
        print(
            f"  Mat {idx}: metallic={pbr.get('metallicFactor')} rough={pbr.get('roughnessFactor')} "
            f"base={'baseColorTexture' in pbr} MR={'metallicRoughnessTexture' in pbr} norm={'normalTexture' in mat}"
        )
    for i, img_meta in enumerate(gltf.get("images", [])):
        bv = gltf["bufferViews"][img_meta["bufferView"]]
        raw = bin_data[bv.get("byteOffset", 0) : bv.get("byteOffset", 0) + bv["byteLength"]]
        im = Image.open(io.BytesIO(raw))
        print(f"  Tex {i}: {im.size[0]}x{im.size[1]} {im.format} ({len(raw) / 1024:.1f} KB)")


if __name__ == "__main__":
    root = pathlib.Path(r"d:\alveria-tactics\assets_raw\tripo_3d")
    targets = sys.argv[1:] if len(sys.argv) > 1 else sorted(p.name for p in root.glob("*.glb"))
    for name in targets:
        inspect_glb(root / name)
