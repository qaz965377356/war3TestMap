#!/usr/bin/env python3

from vela_asset_manifest import GAME_PATHS, ROOT


def sync():
    path = ROOT / "map" / "table" / "imp.ini"
    lines = path.read_text(encoding="utf-8").splitlines()
    game_path_set = set(GAME_PATHS)

    def normalized(line):
        return line.strip().strip(",").strip('"').replace("\\\\", "\\")

    lines = [line for line in lines if normalized(line) not in game_path_set]
    close = max(i for i, line in enumerate(lines) if line.strip() == "}")
    for game_path in GAME_PATHS:
        resource = ROOT / "map" / "resource" / game_path.replace("\\", "/")
        assert resource.is_file(), f"缺少游戏资源: {resource}"
        ini_path = game_path.replace("\\", "\\\\")
        lines.insert(close, f'"{ini_path}",')
        close += 1
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    imports = [normalized(line) for line in lines]
    assert len(imports) == len(set(imports)), "imp.ini 存在重复路径"
    print(f"完成: {len(GAME_PATHS)} 个维拉资源已登记，导入表无重复项")


if __name__ == "__main__":
    sync()
