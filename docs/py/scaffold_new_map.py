#!/usr/bin/env python3
"""从通用五层框架导出一个纯净的新魔兽地图工程（剥离烈阳守望防守玩法与专属资源）。"""
import argparse
from pathlib import Path
import re
import shutil
import sys

ROOT = Path(__file__).resolve().parents[2]
VALID_NAME = re.compile(r"^[a-z][a-z0-9_]*$")
GENRES = ("roguelike", "survival", "pvp", "custom")


def copy_lua_tree(src_dir: Path, dst_dir: Path):
    if not src_dir.is_dir():
        raise FileNotFoundError(f"缺少框架目录：{src_dir}")
    for path in sorted(src_dir.rglob("*.lua")):
        rel = path.relative_to(src_dir)
        target = dst_dir / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(path, target)


def render_mode_lua(mode_id: str, genre: str) -> str:
    if genre == "roguelike":
        return f'''---肉鸽爬塔模式入口：{mode_id}
local Bridge = require "bridge.engine_bridge"
local Entity = require "core.entity"
local Team = require "core.team"
local Procedure = require "core.procedure"
local Match = require "core.match_state"
local HeroRegistry = require "systems.hero_registry"
local Arena = require "systems.arena_spawner"
local Draft = require "systems.draft_system"
local Relics = require "systems.relic_system"
local Meta = require "systems.meta_progression"
local ElementPlugin = require "systems.element_plugin"

local Mode = {{}}

function Mode.start()
    local users = Bridge.Player.activeUsers()
    Bridge.DEBUG_MODE = #users <= 1
    Entity.init()
    ElementPlugin.enable()

    local humanPids = {{}}
    for i = 1, #users do
        humanPids[i] = Bridge.Player.idOf(users[i])
    end
    Team.presetPvE(humanPids, {{ 12 }}, {{ allySpawns = {{ {{ x = 0, y = 0 }} }} }})
    Meta.init(require("config.meta_cfg"))

    Relics.define({{
        id = "starter_crest",
        name = "征途徽记",
        attrs = {{ dmg = 15, hp = 100 }},
    }})
    Draft.registerPool("floor_rewards", {{
        {{
            id = "pick_crest",
            title = "征途徽记",
            desc = "攻击 +15，生命 +100",
            rarity = 3,
            apply = function(pid)
                Relics.grant(pid, "starter_crest", 1)
            end,
        }},
    }})

    HeroRegistry.register({{
        id = "H001",
        unitType = "H001",
        name = "爬塔勇者",
        primary = "str",
    }})
    for i = 1, #users do
        HeroRegistry.spawnHero(users[i], {{ id = "H001" }})
    end

    local proc = Procedure.create("{mode_id}")
    Mode.procedure = proc

    proc:add("floor_1", {{
        onEnter = function()
            Arena.startRoom({{
                scope = "floor_1",
                waves = {{ {{ unitType = "u_mob", count = 2, x = 350, y = 0, hp = 200 }} }},
                onClear = function()
                    proc:dispatch("cleared")
                end,
            }})
        end,
        onEvent = function(_, evt)
            if evt == "cleared" then
                Arena.cleanupRoom("floor_1")
                for i = 1, #humanPids do
                    Draft.roll(humanPids[i], {{ poolId = "floor_rewards", count = 1 }})
                end
                Match.finish("victory")
            end
        end,
    }})

    proc:start("floor_1")
end

return Mode
'''
    if genre == "survival":
        return f'''---生存刷怪模式入口：{mode_id}
local Bridge = require "bridge.engine_bridge"
local Entity = require "core.entity"
local Team = require "core.team"
local Match = require "core.match_state"
local HeroRegistry = require "systems.hero_registry"
local Arena = require "systems.arena_spawner"
local Meta = require "systems.meta_progression"
local ElementPlugin = require "systems.element_plugin"

local Mode = {{}}

function Mode.start()
    local users = Bridge.Player.activeUsers()
    Bridge.DEBUG_MODE = #users <= 1
    Entity.init()
    ElementPlugin.disable()

    local pids = {{}}
    for i = 1, #users do
        pids[i] = Bridge.Player.idOf(users[i])
    end
    Team.presetFFA(pids)
    Meta.init(require("config.meta_cfg"))

    HeroRegistry.register({{
        id = "H001",
        unitType = "H001",
        name = "生存者",
        primary = "agi",
    }})
    for i = 1, #users do
        HeroRegistry.spawnHero(users[i], {{ id = "H001" }})
    end

    Arena.startRoom({{
        scope = "surv_w1",
        waves = {{ {{ unitType = "n_zomb", count = 3, x = 400, y = 0, hp = 150 }} }},
        onClear = function()
            Match.finish("victory")
        end,
    }})
end

return Mode
'''
    if genre == "pvp":
        return f'''---双阵营对抗模式入口：{mode_id}
local Bridge = require "bridge.engine_bridge"
local Entity = require "core.entity"
local Team = require "core.team"
local HeroRegistry = require "systems.hero_registry"
local Meta = require "systems.meta_progression"

local Mode = {{}}

function Mode.start()
    local users = Bridge.Player.activeUsers()
    Bridge.DEBUG_MODE = #users <= 1
    Entity.init()

    local teamA, teamB = {{}}, {{}}
    for i = 1, #users do
        local pid = Bridge.Player.idOf(users[i])
        if i % 2 == 1 then
            teamA[#teamA + 1] = pid
        else
            teamB[#teamB + 1] = pid
        end
    end
    Team.presetTwoTeams(teamA, teamB, {{
        spawnsA = {{ {{ x = -1200, y = 0 }} }},
        spawnsB = {{ {{ x = 1200, y = 0 }} }},
    }})
    Meta.init(require("config.meta_cfg"))

    HeroRegistry.register({{ id = "H001", unitType = "H001", name = "对抗英雄", primary = "str" }})
    for i = 1, #users do
        HeroRegistry.spawnHero(users[i], {{ id = "H001" }})
    end
end

return Mode
'''
    return f'''---自定义玩法模式入口：{mode_id}
local Bridge = require "bridge.engine_bridge"
local Entity = require "core.entity"
local HeroRegistry = require "systems.hero_registry"
local Meta = require "systems.meta_progression"

local Mode = {{}}

function Mode.start()
    local users = Bridge.Player.activeUsers()
    Bridge.DEBUG_MODE = #users <= 1
    Entity.init()
    Meta.init(require("config.meta_cfg"))
    HeroRegistry.register({{ id = "H001", unitType = "H001", name = "英雄", primary = "str" }})
    for i = 1, #users do
        HeroRegistry.spawnHero(users[i], {{ id = "H001" }})
    end
end

return Mode
'''


def render_starter_spec(mode_id: str, genre: str) -> str:
    return f'''-- {mode_id} ({genre}) 脚手架冒烟测试
package.path = "scripts/?.lua;scripts/?/init.lua;" .. package.path

local function noop() end
local function eq(a, b, label)
    assert(a == b, (label or "value") .. ": expected " .. tostring(b) .. ", got " .. tostring(a))
end

local w = {{ modules = {{}}, deaths = {{}}, errors = {{}}, sync = {{}} }}
local env = setmetatable({{}}, {{ __index = _G }})
function w.load(name)
    if name == "modes.defense" or name == "modules.defense" then
        error("forbidden defense require: " .. name, 2)
    end
    if w.modules[name] == nil then
        local path = assert(package.searchpath(name, package.path), "missing module: " .. name)
        w.modules[name] = assert(loadfile(path, "t", env))(name) or true
    end
    return w.modules[name]
end
env.require = w.load

w.modules["bridge.engine_bridge"] = {{
    DEBUG_MODE = true,
    Log = {{ info = noop, warn = noop, error = function(m) w.errors[#w.errors + 1] = m end }},
    Util = {{ safePairs = pairs, s2id = function(s) return s end, colorText = function(_, s) return s end }},
    Player = {{
        get = function(i) return i end,
        idOf = function(p) return p end,
        owner = function(u) return u.owner end,
        activeUsers = function() return {{ 0 }} end,
        localPlayer = function() return 0 end,
        setAlliance = noop,
        msg = noop,
        broadcast = noop,
    }},
    Unit = {{
        create = function(p, id, x, y)
            return {{ owner = p, id = id, hp = 300, maxHp = 300, dmg = 20, spd = 300,
                x = x or 0, y = y or 0, str = 10, agi = 10, int = 10, abilities = {{}} }}
        end,
        remove = function(u) u.hp = 0 end,
        handleId = function() return 101 end,
        isHero = function(u) return u.id:match("^%u") ~= nil end,
        isAlive = function(u) return u ~= nil and u.hp > 0 end,
        getXY = function(u) return u.x, u.y end,
        getHp = function(u) return u.hp end,
        getMaxHp = function(u) return u.maxHp end,
        setHp = function(u, hp) u.hp = hp end,
        setMaxHp = function(u, mh) u.maxHp = mh end,
        getState = function(u) return u.dmg end,
        baseDamageState = function() return 0 end,
        setBaseDamage = function(u, d) u.dmg = d end,
        getMoveSpeed = function(u) return u.spd end,
        setMoveSpeed = function(u, s) u.spd = s end,
        addAbility = noop,
        removeAbility = noop,
    }},
    Hero = {{
        getAttr = function(u, k) return u[k] or 10 end,
        setAttr = function(u, k, v) u[k] = v end,
        getStr = function(u) return u.str end,
        getAgi = function(u) return u.agi end,
        getInt = function(u) return u.int end,
        setStr = function(u, v) u.str = v end,
        setAgi = function(u, v) u.agi = v end,
        setInt = function(u, v) u.int = v end,
    }},
    Event = {{
        onUnitDeath = function(fn) w.deaths[#w.deaths + 1] = fn end,
        onChat = noop,
        onEsc = noop,
        emit = noop,
    }},
    Sync = {{ on = function(k, fn) w.sync[k] = fn end, send = noop }},
    UI = {{ isAvailable = function() return false end }},
    Effect = {{ destroy = noop }},
    Timer = {{ every = function() return {{ cancel = noop }} end, after = function() return {{ cancel = noop }} end }},
}}

eq(w.load("config.mode_cfg").active, "{mode_id}")
w.load("modules.main").start()
local entity = w.load("core.entity")
assert(entity.getHero(0) ~= nil, "hero spawned for player 0")
eq(#w.errors, 0, w.errors[1])
print("PASS  {mode_id} starter smoke test")
'''


def render_project_agents_md(mode_id: str, genre: str) -> str:
    return f"""# AGENTS.md · {mode_id} ({genre}) 协作入口（唯一规则源）

适用于在本项目改图的开发者与代码代理。**先定所在层、核对真实 API，再改代码并运行门禁。**

## 新对话 / 其他模型冷启动（3 步接手）

1. **先读手册**：核心规范、事件清单与多类型玩法示例见 [通用框架规范与新图工作流](docs/通用框架规范与新图工作流.md)。
2. **确认模式与层边界**：当前激活模式由 [mode_cfg.lua](scripts/config/mode_cfg.lua)（`active = "{mode_id}"`）决定，模式入口位于 `scripts/modes/{mode_id}.lua`。禁止反向跨层 `require`。
3. **测试与收口**：修改后补齐 `tests/*_spec.lua` 正反例，并在根目录跑通 `python3 docs/py/check_gameplay.py`。

## 五层单向架构与职责

| 层级与目录 | 责任 / 严格禁区 |
|---|---|
| `L0` `scripts/xg/` | KKWE 1.27a 原生 Lua 5.3.6 底层适配；禁止导入上层与 `config`。 |
| `L0.5` `scripts/bridge/` | KKWE 白名单门面（`engine_bridge.lua`）；只引 `xg`，禁止直接用 `jass.*` 或 XM 接口。 |
| `L1` `scripts/core/` | 玩法无关微内核（`entity / team / procedure / projectile / attr_manager / stat_applier / combat_native / archive / event_bus / match_state / damage_pipeline / element_system / buff_manager / cdr_manager / ui_sync / hot_reload / unit_marker`）；禁止导入 `systems`、`ui_core`、`modules`、`modes`、`ui`、`config`。 |
| `L2` `scripts/systems/`、`scripts/ui_core/` | 可插拔系统与纯净 UI 组件；禁止导入 `modules`、`modes`、`ui`。 |
| `L3` `scripts/modes/`、`scripts/modules/`、`scripts/ui/` | 本图具体玩法与面板；`modes/<x>` 禁止导入其他 `modes.<y>`；支持 `Mode.start()` 自主入口。 |

## 编码与防错红线

1. 模块用 `local`，对外函数用 `lowerCamelCase`，代码须兼容 **KKWE Lua 5.3.6**（禁用 `bit32`、裸 `unpack`、`<const>`/`<close>`）。
2. **玩家 1 的 `pid` 是 `0`**，严禁将 `0` 当作无效值。
3. 会影响命中顺序、掉落/抽卡与奖励的遍历必须使用有序数组或按 `Bridge.Unit.handleId` 排序，禁止直接依赖 `pairs` 顺序。
4. UI 点击经 `UiSync.request` 上行，`GetLocalPlayer` 分支仅作本地表现；局外存档降级与 `-meta_win` / `-meta_reset` 严格限单人 `DEBUG_MODE`。
5. 常用真实 API：`Bridge.Player.localPlayer()`、`Bridge.Player.msg(p, text, dur)`、`Bridge.Player.get(12)`、`Bridge.Unit.getXY(u)`、`Bridge.Unit.reviveHero(u, x, y, fx)`、`EventBus.on(eventStr, fn, numericPriority)`、`Match.onFinish(fn)`、`Team.getSpawnPoint(pid)`（返回 `x, y`）、`Entity.clearScope(scope, {{ keepTags = {{ hero = true }}, removeUnits = true }})`、`Projectile.launch` 的 `onHit(proj, target)`。

## 门禁与交接模板

```sh
python3 docs/py/check_gameplay.py
```

交接请列明：**目标设计/改动与保留项 / 实跑命令与输出 / 待 Windows KKWE 单人或双端实机验证项**。
"""


def render_project_agent_redirect() -> str:
    return """# 开发入口重定向

本仓库只维护一份权威协作规则：[AGENTS.md](AGENTS.md)（不要另起规则文件）。

- 详细五层架构与开发工作流：[通用框架规范与新图工作流](docs/通用框架规范与新图工作流.md)
"""


def render_standalone_gate(mode_id: str) -> str:
    return f'''#!/usr/bin/env python3
"""新地图五层架构只读门禁。"""
from pathlib import Path
import os
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
REQUIRED_SUITES = {{'framework_core_spec.lua', 'archive_meta_spec.lua', '{mode_id}_spec.lua'}}
TOKEN = re.compile(r\'\'\'(?P<comment>--\\[(?P<ce>=*)\\[.*?\\](?P=ce)\\]|--[^\\r\\n]*)
    |(?P<space>\\s+)|(?P<quoted>"(?:\\\\.|[^"\\\\])*"|\'(?:\\\\.|[^\'\\\\])*\')
    |(?P<long>\\[(?P<se>=*)\\[.*?\\](?P=se)\\])|(?P<word>[A-Za-z_][A-Za-z_0-9]*)|(?P<symbol>.)\'\'\',
                   re.DOTALL | re.VERBOSE)
LAYER_FORBIDDEN = {{
    'xg': {{'bridge', 'core', 'systems', 'ui_core', 'modules', 'modes', 'ui', 'config'}},
    'bridge': {{'core', 'systems', 'ui_core', 'modules', 'modes', 'ui', 'config'}},
    'core': {{'systems', 'ui_core', 'modules', 'modes', 'ui', 'config'}},
    'systems': {{'modules', 'modes', 'ui'}},
    'ui_core': {{'modules', 'modes', 'ui'}},
}}


def literal_imports(text):
    tokens = []
    line = 1
    for m in TOKEN.finditer(text):
        raw = m.group()
        if m.group('comment') is None and m.group('space') is None:
            if m.group('quoted') is not None:
                token = ('string', raw[1:-1])
            elif m.group('long') is not None:
                width = len(m.group('se')) + 2
                token = ('string', raw[width:-width])
            else:
                token = ('code', raw)
            tokens.append((*token, line))
        line += raw.count('\\n')
    for i, (kind, value, lineno) in enumerate(tokens):
        if (kind, value) != ('code', 'require'):
            continue
        j = i + 1
        if j < len(tokens) and tokens[j][:2] == ('code', '('):
            j += 1
        if j < len(tokens) and tokens[j][0] == 'string':
            yield lineno, tokens[j][1].replace('/', '.')


def layer_errors(scripts):
    issues = []
    for layer, forbidden in LAYER_FORBIDDEN.items():
        layer_dir = scripts / layer
        if not layer_dir.exists():
            continue
        for path in sorted(layer_dir.rglob('*.lua')):
            for line, name in literal_imports(path.read_text(encoding='utf-8')):
                if name.split('.', 1)[0] in forbidden:
                    issues.append(f"{{path.relative_to(scripts).as_posix()}}:{{line}}: {{layer}} 不得导入 {{name}}")
    modes_dir = scripts / 'modes'
    if modes_dir.exists():
        for path in sorted(modes_dir.rglob('*.lua')):
            rel = path.relative_to(modes_dir)
            owner = path.stem if len(rel.parts) == 1 else rel.parts[0]
            for line, name in literal_imports(path.read_text(encoding='utf-8')):
                parts = name.split('.')
                if len(parts) >= 2 and parts[0] == 'modes' and parts[1] != owner:
                    issues.append(f"{{path.relative_to(scripts).as_posix()}}:{{line}}: mode({{owner}}) 不得跨模式导入 {{name}}")
    return issues


def main():
    issues = layer_errors(ROOT / 'scripts')
    if issues:
        raise ValueError('违反共享层边界：\\n' + '\\n'.join(issues))
    tests = ROOT / 'tests'
    found = sorted(tests.glob('*_spec.lua'))
    missing = REQUIRED_SUITES - {{p.name for p in found}}
    if missing:
        raise ValueError('未找到必跑套件：' + ', '.join(sorted(missing)))
    lua = shutil.which(os.environ.get('LUA', 'lua'))
    luac = shutil.which(os.environ.get('LUAC', 'luac'))
    if not lua or not luac:
        raise ValueError('需要 lua 和 luac')
    lua_files = sorted((ROOT / 'scripts').rglob('*.lua')) + sorted(tests.rglob('*.lua'))
    for path in lua_files:
        subprocess.run([luac, '-p', str(path)], cwd=ROOT, check=True)
    for path in found:
        subprocess.run([lua, str(path)], cwd=ROOT, check=True)
    print(f'[OK] {{len(lua_files)}} Lua files & {{len(found)}} suites passed.')


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        print(f'[FAIL] {{exc}}', file=sys.stderr)
        sys.exit(1)
'''


def scaffold(name: str, genre: str, out_dir: Path):
    if not VALID_NAME.fullmatch(name):
        raise ValueError(f"非法模式名 `{name}`，需满足 ^[a-z][a-z0-9_]*$")
    if genre not in GENRES:
        raise ValueError(f"非法 --genre `{genre}`，可选：{', '.join(GENRES)}")

    scripts_src = ROOT / "scripts"
    scripts_dst = out_dir / "scripts"
    for layer in ("xg", "bridge", "core", "systems", "ui_core"):
        copy_lua_tree(scripts_src / layer, scripts_dst / layer)

    (scripts_dst / "modules").mkdir(parents=True, exist_ok=True)
    shutil.copy2(scripts_src / "modules" / "main.lua", scripts_dst / "modules" / "main.lua")

    cfg_dst = scripts_dst / "config"
    cfg_dst.mkdir(parents=True, exist_ok=True)
    shutil.copy2(scripts_src / "config" / "ui_layout_cfg.lua", cfg_dst / "ui_layout_cfg.lua")
    (cfg_dst / "mode_cfg.lua").write_text(f'return {{\n    active = "{name}",\n}}\n', encoding="utf-8")
    (cfg_dst / "meta_cfg.lua").write_text(
        f'return {{\n    mapKey = "{name}",\n    version = 1,\n    maxClears = 50,\n    allStatsPerClear = 2,\n    attrSourceKey = "meta_progression",\n    winResult = "victory",\n    schema = {{\n        clears = {{ type = "int", default = 0, min = 0, max = 50 }},\n    }},\n}}\n',
        encoding="utf-8",
    )

    modes_dst = scripts_dst / "modes"
    modes_dst.mkdir(parents=True, exist_ok=True)
    (modes_dst / f"{name}.lua").write_text(render_mode_lua(name, genre), encoding="utf-8")

    tests_dst = out_dir / "tests"
    tests_dst.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / "tests" / "framework_core_spec.lua", tests_dst / "framework_core_spec.lua")
    shutil.copy2(ROOT / "tests" / "archive_meta_spec.lua", tests_dst / "archive_meta_spec.lua")
    (tests_dst / f"{name}_spec.lua").write_text(render_starter_spec(name, genre), encoding="utf-8")

    py_dst = out_dir / "docs" / "py"
    py_dst.mkdir(parents=True, exist_ok=True)
    (py_dst / "check_gameplay.py").write_text(render_standalone_gate(name), encoding="utf-8")

    workflow_doc = ROOT / "docs" / "通用框架规范与新图工作流.md"
    if workflow_doc.is_file():
        shutil.copy2(workflow_doc, out_dir / "docs" / "通用框架规范与新图工作流.md")

    (out_dir / "AGENTS.md").write_text(render_project_agents_md(name, genre), encoding="utf-8")
    (out_dir / "agent.md").write_text(render_project_agent_redirect(), encoding="utf-8")

    (out_dir / "README.md").write_text(
        f"# {name} ({genre})\n\n由通用五层 War3 Lua 框架导出。协作规则请先看 [AGENTS.md](AGENTS.md) 与 [通用框架规范与新图工作流](docs/通用框架规范与新图工作流.md)。\n\n## 本地门禁校验\n\n```sh\npython3 docs/py/check_gameplay.py\n```\n",
        encoding="utf-8",
    )


def main():
    parser = argparse.ArgumentParser(description="从通用五层魔兽框架导出新地图项目脚手架")
    parser.add_argument("--name", required=True, help="模式标识（小写字母/数字/下划线，如 tower_climb）")
    parser.add_argument("--genre", default="roguelike", choices=GENRES, help="起步玩法模板")
    parser.add_argument("--out", required=True, help="输出工程目录")
    args = parser.parse_args()
    out_dir = Path(args.out).resolve()
    scaffold(args.name, args.genre, out_dir)
    print(f"[OK] 已生成 `{args.name}` ({args.genre}) -> {out_dir}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as exc:
        print(f"[FAIL] {exc}", file=sys.stderr)
        sys.exit(1)
