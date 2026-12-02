#!/usr/bin/env python3

from vela_asset_manifest import ART, MODEL_MDXS, OUT, TEXTURE_BLPS


def validate():
    blobs = []
    for name in MODEL_MDXS:
        path = OUT / "models" / name
        raw = path.read_bytes()
        assert raw[:4] == b"MDLX", name
        assert raw[4:8] == b"VERS", name
        assert int.from_bytes(raw[12:16], "little") == 800, name
        assert len(raw) < 512_000, (name, len(raw))
        for sequence in (b"Birth\0", b"Stand\0", b"Death\0"):
            assert raw.count(sequence) == 1, (name, sequence)
        mdl = (ART / "mdl" / f"{name[:-4]}.mdl").read_text()
        assert "FormatVersion 800" in mdl, name
        assert mdl.count("Sequences 3 {") == 1, name
        for sequence in ("Birth", "Stand", "Death"):
            assert mdl.count(f'Anim "{sequence}"') == 1, (name, sequence)
        blobs.append(raw)
    combined = b"\n".join(blobs)
    for texture in TEXTURE_BLPS:
        assert f"vela\\textures\\{texture}".encode() in combined, texture
    assert b"/Users/" not in combined
    assert b"C:\\" not in combined
    print(f"{len(MODEL_MDXS)} MDX 800 models, 3 unique sequences each, and {len(TEXTURE_BLPS)} relative texture references OK")


if __name__ == "__main__":
    validate()
