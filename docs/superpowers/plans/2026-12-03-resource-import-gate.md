# Resource Import Gate Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 用无第三方依赖的只读门禁发现 MDX800、模型贴图文件与 `imp.ini` 导入路径断裂。

**Architecture:** 新 Python 标准库脚本直接遍历 MDX chunk 和 TEXS 记录，统一规范化 War3 路径并审计 `map/resource` 与 `map/table/imp.ini`。现有 Python 契约测试覆盖合成 MDX 和临时目录反例，统一 `check_gameplay.py` 调用该检查；维拉深度美术校验保持独立。

**Tech Stack:** Python 3 标准库（`pathlib`、`struct`、`re`、`unittest`）、MDX800、现有 `check_gameplay.py`。

## Global Constraints

- 遵循 `docs/superpowers/specs/2026-12-03-xlik-reusable-utilities-design.md` 的 R1 契约。
- 检查只读；不安装依赖，不要求 Blender/war3mdlx，不复制 xlik 的 Go 代码。
- 不修改 `map/resource` 或 `imp.ini` 来让测试通过；不提交、不推送。

---

### Task 1: MDX 与导入路径审计器

**Files:**
- Create: `docs/py/check_resource_imports.py`
- Modify: `tests/test_gameplay_check.py`
- Modify: `docs/py/check_gameplay.py:79`
- Modify: `AGENTS.md:5,48`
- Modify: `docs/superpowers/specs/2026-12-03-xlik-reusable-utilities-design.md`

**Interfaces:**
- Consumes: 当前 `map/resource/**/*.mdx` 与 `map/table/imp.ini`。
- Produces: `parse_mdx_textures(raw: bytes) -> list[str]`、`parse_imp_entries(text: str) -> list[str]`、`audit_resources(resource_root: Path, imp_path: Path) -> list[str]`；CLI 成功返回 0、发现问题返回 1。

- [ ] **Step 1: 写合成 MDX 和临时资源树失败测试**

在 `tests/test_gameplay_check.py` 增加资源脚本加载，并添加测试类：

```python
RESOURCE_GATE = ROOT / "docs" / "py" / "check_resource_imports.py"


def make_mdx(version=800, texture=r"vela\textures\VelaOrb.blp", texs_size=None):
    def chunk(tag, payload):
        return tag + len(payload).to_bytes(4, "little") + payload
    record = b""
    if texture is not None:
        encoded = texture.encode("utf-8")
        record = (0).to_bytes(4, "little") + encoded + b"\0" * (260 - len(encoded)) + (0).to_bytes(4, "little")
    if texs_size is not None:
        return b"MDLX" + chunk(b"VERS", version.to_bytes(4, "little")) + b"TEXS" + texs_size.to_bytes(4, "little") + record
    return b"MDLX" + chunk(b"VERS", version.to_bytes(4, "little")) + chunk(b"TEXS", record)


class ResourceGateTest(unittest.TestCase):
    def setUp(self):
        spec = importlib.util.spec_from_file_location("resource_gate", RESOURCE_GATE)
        self.gate = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(self.gate)

    def test_reads_mdx800_texs_and_rejects_bad_binary(self):
        self.assertEqual(self.gate.parse_mdx_textures(make_mdx()), [r"vela\textures\VelaOrb.blp"])
        with self.assertRaisesRegex(ValueError, "800"):
            self.gate.parse_mdx_textures(make_mdx(version=900))
        with self.assertRaisesRegex(ValueError, "TEXS"):
            self.gate.parse_mdx_textures(make_mdx(texs_size=3))

    def test_accepts_complete_imports(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td) / "resource"
            model = root / "vela" / "models" / "VelaOrbFire.mdx"
            texture = root / "vela" / "textures" / "VelaOrb.blp"
            model.parent.mkdir(parents=True); texture.parent.mkdir(parents=True)
            model.write_bytes(make_mdx()); texture.write_bytes(b"blp")
            imp = Path(td) / "imp.ini"
            imp.write_text('import = {\n"vela\\\\models\\\\VelaOrbFire.mdx",\n"vela\\\\textures\\\\VelaOrb.blp",\n}', encoding="utf-8")
            self.assertEqual(self.gate.audit_resources(root, imp), [])

    def test_rejects_missing_texture_import_duplicate_and_traversal(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td) / "resource"
            model = root / "vela" / "models" / "Bad.mdx"
            model.parent.mkdir(parents=True)
            model.write_bytes(make_mdx(texture=r"..\outside.blp"))
            imp = Path(td) / "imp.ini"
            imp.write_text('import = {\n"vela\\\\models\\\\Bad.mdx",\n"VELA/models/Bad.mdx",\n}', encoding="utf-8")
            issues = self.gate.audit_resources(root, imp)
            self.assertTrue(any("重复" in issue for issue in issues))
            self.assertTrue(any("穿越" in issue for issue in issues))

    def test_rejects_missing_model_registration_and_texture_file(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td) / "resource"
            model = root / "vela" / "models" / "VelaOrbFire.mdx"
            model.parent.mkdir(parents=True); model.write_bytes(make_mdx())
            imp = Path(td) / "imp.ini"; imp.write_text("import = {\n}", encoding="utf-8")
            issues = self.gate.audit_resources(root, imp)
            self.assertTrue(any("模型未登记" in issue for issue in issues))
            self.assertTrue(any("贴图不存在" in issue for issue in issues))
            self.assertTrue(any("贴图未登记" in issue for issue in issues))
```

Expected initial result: 加载 `check_resource_imports.py` 失败。

- [ ] **Step 2: 运行测试确认红灯**

Run: `python3 -B tests/test_gameplay_check.py`
Expected: FAIL，`RESOURCE_GATE` 文件不存在。

- [ ] **Step 3: 实现只读检查器**

创建 `docs/py/check_resource_imports.py`，实现以下完整逻辑：

```python
#!/usr/bin/env python3
"""只读检查 MDX800、模型自定义贴图与 imp.ini 的引用闭合。"""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
RESOURCE_SUFFIXES = {".blp", ".mdx", ".tga", ".wav", ".mp3", ".ttf"}


def normalise_game_path(path):
    path = path.replace("/", "\\")
    while "\\\\" in path:
        path = path.replace("\\\\", "\\")
    return path


def path_error(path):
    if not path or path.startswith(("\\", "/")) or re.match(r"^[A-Za-z]:", path):
        return "绝对或空路径"
    if any(part in ("", ".", "..") for part in normalise_game_path(path).split("\\")):
        return "路径穿越"
    return None


def parse_mdx_textures(raw):
    if len(raw) < 12 or raw[:4] != b"MDLX":
        raise ValueError("文件头不是 MDLX")
    offset, version, textures = 4, None, []
    while offset < len(raw):
        if offset + 8 > len(raw):
            raise ValueError("MDX chunk 头不完整")
        tag = raw[offset:offset + 4]
        size = int.from_bytes(raw[offset + 4:offset + 8], "little")
        start, end = offset + 8, offset + 8 + size
        if end > len(raw):
            raise ValueError("MDX chunk 越界")
        if tag == b"VERS":
            if size != 4:
                raise ValueError("VERS 长度异常")
            version = int.from_bytes(raw[start:end], "little")
        elif tag == b"TEXS":
            if size % 268 != 0:
                raise ValueError("TEXS 记录长度不是 268 的整数倍")
            for pos in range(start, end, 268):
                field = raw[pos + 4:pos + 264]
                textures.append(field.split(b"\0", 1)[0].decode("utf-8"))
        offset = end
    if version != 800:
        raise ValueError("MDX 版本不是 800")
    return textures


def parse_imp_entries(text):
    return [normalise_game_path(value.replace("\\\\", "\\")) for value in re.findall(r'"([^"\r\n]+)"', text)]


def audit_resources(resource_root, imp_path):
    issues = []
    entries = parse_imp_entries(imp_path.read_text(encoding="utf-8"))
    imports = {}
    for entry in entries:
        key = entry.casefold()
        if key in imports:
            issues.append(f"重复导入: {entry}")
        else:
            imports[key] = entry
    for entry in entries:
        if Path(entry).suffix.lower() not in RESOURCE_SUFFIXES:
            continue
        error = path_error(entry)
        if error:
            issues.append(f"导入{error}: {entry}")
        elif not resource_root.joinpath(*normalise_game_path(entry).split("\\")).is_file():
            issues.append(f"导入文件不存在: {entry}")
    models = sorted(resource_root.rglob("*.mdx")) if resource_root.is_dir() else []
    for model in models:
        relative = normalise_game_path(model.relative_to(resource_root).as_posix())
        if relative.casefold() not in imports:
            issues.append(f"模型未登记: {relative}")
        try:
            textures = parse_mdx_textures(model.read_bytes())
        except (OSError, UnicodeError, ValueError) as exc:
            issues.append(f"模型无效 {relative}: {exc}")
            continue
        for texture in textures:
            if not texture:
                continue
            texture = normalise_game_path(texture)
            error = path_error(texture)
            if error:
                issues.append(f"模型 {relative} 的贴图{error}: {texture}")
                continue
            if not resource_root.joinpath(*texture.split("\\")).is_file():
                issues.append(f"贴图不存在: {relative} -> {texture}")
            if texture.casefold() not in imports:
                issues.append(f"贴图未登记: {relative} -> {texture}")
    return issues


def main():
    root = ROOT / "map" / "resource"
    issues = audit_resources(root, ROOT / "map" / "table" / "imp.ini")
    if issues:
        print("[FAIL] 资源引用检查：\n" + "\n".join(issues), file=sys.stderr)
        return 1
    count = len(list(root.rglob("*.mdx"))) if root.is_dir() else 0
    print(f"[OK] 资源引用检查：{count} 个 MDX800、模型/贴图文件及 imp.ini 路径闭合。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
```

- [ ] **Step 4: 运行合成反例和当前资源正例**

Run: `python3 -B tests/test_gameplay_check.py && python3 -B docs/py/check_resource_imports.py`
Expected: Python 单元测试全部 PASS；当前资源输出 `[OK] 资源引用检查`，不修改资源文件。

- [ ] **Step 5: 接入统一门禁并更新契约**

在 `docs/py/check_gameplay.py` 的 Python 契约测试后执行：

```python
subprocess.run([sys.executable, '-I', '-B', 'docs/py/check_resource_imports.py'], cwd=ROOT, check=True)
```

在 `AGENTS.md` 添加新 spec 链接，并将门禁能力改为：检查共享层显式字面量依赖、逐文件解析 Lua、执行玩法套件，以及只读校验 MDX800 和模型/贴图导入路径。仍明确不验证模型实际显示、资源打包或双端同步。新 spec 的实施记录注明实际命令和结果，不写未执行的实机结论。

- [ ] **Step 6: 完整验收与清理**

Run: `python3 docs/py/check_gameplay.py && git status --short`
Expected: 所有 Lua 套件、Python 契约和资源检查通过；状态只显示本批源码、测试、spec 与计划文件，无生成的地图包、缓存或测试临时文件。不创建提交。
