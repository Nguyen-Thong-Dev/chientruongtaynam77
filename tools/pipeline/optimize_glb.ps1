param(
    [Parameter(Mandatory=$true)][string]$InputGlb,
    [string]$OutputGlb = "",
    [int]$MaxTexSize = 1024,
    [ValidateSet("godot_safe","webp","ktx2","meshopt","draco")][string]$Mode = "godot_safe",
    [double]$SimplifyRatio = 1.0
)

# Lightweight AAA GLB Compression Pipeline for Chien Truong Tay Nam 77-79 (Godot 4.7.2 + iOS SideStore < 150 MB)
# Uses @gltf-transform/cli + Khronos KTX-Software (C:\Tools\KTX-Software\bin) + Pillow ICC-free baseline JPEG sanitizer.
# Note: "godot_safe" (default) uses gltf-transform weld/dedup/prune/resize + baseline JPEG/PNG (100% native Godot 4.7.2 zero-error import;
# Godot's own iOS export compresses embedded images directly to native Apple Metal ASTC VRAM inside the .pck).

$ErrorActionPreference = "Stop"
$ktxBin = "C:\Tools\KTX-Software\bin"
if (Test-Path $ktxBin) { $env:Path = "$ktxBin;$env:Path" }

if (-not (Test-Path $InputGlb)) {
    Write-Error "Input GLB not found: $InputGlb"
    exit 1
}

if ([string]::IsNullOrWhiteSpace($OutputGlb)) {
    $OutputGlb = $InputGlb
}

$origBytes = (Get-Item $InputGlb).Length
$tmpWork = [System.IO.Path]::Combine($env:TEMP, "glb_opt_" + [guid]::NewGuid().ToString("N") + ".glb")
$tmpStage = [System.IO.Path]::Combine($env:TEMP, "glb_stage_" + [guid]::NewGuid().ToString("N") + ".glb")

try {
    # 1. Deduplicate, prune, weld, join & resize oversized textures cleanly via gltf-transform
    $argsList = @("optimize", $InputGlb, $tmpWork, "--texture-size", "$MaxTexSize", "--compress", "false", "--join", "false", "--flatten", "false")
    if ($Mode -eq "meshopt") {
        $argsList = @("optimize", $InputGlb, $tmpWork, "--texture-size", "$MaxTexSize", "--compress", "meshopt", "--join", "false", "--flatten", "false")
    } elseif ($Mode -eq "draco") {
        $argsList = @("optimize", $InputGlb, $tmpWork, "--texture-size", "$MaxTexSize", "--compress", "draco", "--join", "false", "--flatten", "false")
    } elseif ($Mode -eq "webp") {
        $argsList = @("optimize", $InputGlb, $tmpWork, "--texture-size", "$MaxTexSize", "--compress", "false", "--texture-compress", "webp", "--join", "false", "--flatten", "false")
    } elseif ($Mode -eq "ktx2") {
        $argsList = @("optimize", $InputGlb, $tmpWork, "--texture-size", "$MaxTexSize", "--compress", "false", "--texture-compress", "ktx2", "--join", "false", "--flatten", "false")
    }

    if ($SimplifyRatio -lt 0.999 -and $SimplifyRatio -gt 0.05) {
        $argsList += @("--simplify", "true", "--simplify-ratio", "$SimplifyRatio")
    } else {
        $argsList += @("--simplify", "false")
    }

    & gltf-transform @argsList
    if ($LASTEXITCODE -ne 0) {
        throw "gltf-transform optimize failed with code $LASTEXITCODE"
    }

    # 2. For godot_safe mode: sanitize embedded JPEGs (strip ICC profiles for Godot libjpeg_turbo safety),
    #    preserve alpha & linear non-color (ORM/normal/roughness) maps as lossless PNG, and encode opaque sRGB albedos as baseline JPEG (q=88, 4:4:4).
    if ($Mode -eq "godot_safe") {
        $pyScript = @'
import sys, json, struct, io
from PIL import Image

inp, outp = sys.argv[1], sys.argv[2]
data = open(inp, "rb").read()
magic, ver, _ = struct.unpack("<III", data[:12])
assert magic == 0x46546C67
json_len, _ = struct.unpack("<II", data[12:20])
j = json.loads(data[20:20+json_len].decode("utf-8"))
bin_off = 20 + json_len
bin_len, _ = struct.unpack("<II", data[bin_off:bin_off+8])
bin_data = data[bin_off+8:bin_off+8+bin_len]

bv_to_img = {}
noncolor_img_indices = set()
texs = j.get("textures", [])
def _mark_nc(tex_info):
    if isinstance(tex_info, dict) and "index" in tex_info:
        ti = tex_info["index"]
        if 0 <= ti < len(texs) and "source" in texs[ti]:
            noncolor_img_indices.add(texs[ti]["source"])
for mat in j.get("materials", []):
    _mark_nc(mat.get("normalTexture"))
    _mark_nc(mat.get("occlusionTexture"))
    pbr = mat.get("pbrMetallicRoughness", {})
    _mark_nc(pbr.get("metallicRoughnessTexture"))
    ext = mat.get("extensions", {})
    if isinstance(ext, dict):
        for ev in ext.values():
            if isinstance(ev, dict):
                for ek, ei in ev.items():
                    if "Texture" in ek and "Color" not in ek:
                        _mark_nc(ei)

for img_idx, im in enumerate(j.get("images", [])):
    if "bufferView" in im:
        bv_to_img[im["bufferView"]] = (img_idx, im)

new_bin = bytearray()
for bv_idx, bv in enumerate(j.get("bufferViews", [])):
    off = bv.get("byteOffset", 0)
    ln = bv["byteLength"]
    chunk = bin_data[off:off+ln]
    if bv_idx in bv_to_img:
        img_idx, im_meta = bv_to_img[bv_idx]
        mime = im_meta.get("mimeType", "")
        if mime in ("image/jpeg", "image/png"):
            pil = Image.open(io.BytesIO(chunk))
            # Strip ICC profiles safely by copying pixel data into a clean image
            import re as _re
            name_tokens = set(_re.split(r"[^a-z0-9]+", (im_meta.get("name", "") or "").lower()))
            is_noncolor = (img_idx in noncolor_img_indices) or bool(
                name_tokens.intersection({"normal", "rough", "roughness", "metal", "metallic", "metallicroughness", "orm", "ao", "bump", "nrm", "rgh", "occlusion"})
            )
            has_alpha = (pil.mode in ("RGBA", "LA") or (pil.mode == "P" and "transparency" in pil.info))
            if has_alpha:
                rgba = pil.convert("RGBA")
                extrema = rgba.getchannel("A").getextrema()
                has_alpha = (extrema[0] < 252)
            out = io.BytesIO()
            if has_alpha:
                pil.convert("RGBA").save(out, format="PNG", optimize=True)
                im_meta["mimeType"] = "image/png"
            elif is_noncolor:
                # Keep linear ORM / normal / roughness maps lossless PNG (avoid JPEG 4:2:0 smear!)
                mode = "L" if pil.mode == "L" else "RGB"
                pil.convert(mode).save(out, format="PNG", optimize=True)
                im_meta["mimeType"] = "image/png"
            else:
                pil.convert("RGB").save(out, format="JPEG", quality=88, subsampling=0, progressive=False, optimize=True)
                im_meta["mimeType"] = "image/jpeg"
            chunk = out.getvalue()
    while len(new_bin) % 4 != 0:
        new_bin.append(0)
    bv["byteOffset"] = len(new_bin)
    bv["byteLength"] = len(chunk)
    new_bin.extend(chunk)

while len(new_bin) % 4 != 0:
    new_bin.append(0)
j["buffers"][0]["byteLength"] = len(new_bin)
new_json = json.dumps(j, separators=(",", ":")).encode("utf-8")
while len(new_json) % 4 != 0:
    new_json += b" "

total = 12 + 8 + len(new_json) + 8 + len(new_bin)
with open(outp, "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, total))
    f.write(struct.pack("<II", len(new_json), 0x4E4F534A))
    f.write(new_json)
    f.write(struct.pack("<II", len(new_bin), 0x004E4942))
    f.write(bytes(new_bin))
'@
        $tmpPy = [System.IO.Path]::Combine($env:TEMP, "glb_san_" + [guid]::NewGuid().ToString("N") + ".py")
        Set-Content -Path $tmpPy -Value $pyScript -Encoding UTF8
        try {
            python $tmpPy $tmpWork $tmpStage
            if ($LASTEXITCODE -ne 0) { throw "GLB image sanitizer failed" }
            Copy-Item -Path $tmpStage -Destination $OutputGlb -Force
        } finally {
            Remove-Item $tmpPy -Force -ErrorAction SilentlyContinue
        }
    } else {
        Copy-Item -Path $tmpWork -Destination $OutputGlb -Force
    }

    $newBytes = (Get-Item $OutputGlb).Length
    $pct = if ($origBytes -gt 0) { (1.0 - ($newBytes / [double]$origBytes)) * 100.0 } else { 0.0 }
    Write-Host ("[OPT GLB] {0} | mode={1} maxTex={2}px | {3:N1} KB -> {4:N1} KB ({5:N1}% saved)" -f (Split-Path $OutputGlb -Leaf), $Mode, $MaxTexSize, ($origBytes/1KB), ($newBytes/1KB), $pct)
} finally {
    Remove-Item $tmpWork, $tmpStage -Force -ErrorAction SilentlyContinue
}
