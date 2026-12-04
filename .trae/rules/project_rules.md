---
alwaysApply: false
---
# 工程开发规则

> **当前入口：先读仓库根目录的 [AGENTS.md](../../AGENTS.md)，五层框架与新图工作流读 [通用框架规范与新图工作流](../../docs/通用框架规范与新图工作流.md)，玩法设计读对应 spec。** 当前源目录为 `scripts/xg/`、`bridge/`、`core/`、`systems/`、`ui_core/`、`config/`、`modes/`、`modules/`、`ui/`。下文是旧版编辑器历史备忘；涉及 `scripts/game/`、旧 XM 接口、F4 测试脚本、模块权限或测试步骤时，以根目录指南中的现行目录、单条门禁与实机清单为准。不新增第二套团队规则。

## 前置流程（强制执行）

### 1. 知识库查询
- **必须**先查阅 `docs/新框架说明.md` 及 `docs/rules/04-jass.md`、`thirdparty/jass/common.lua` 确认 API
- **禁止**在业务代码中使用已归档的 `w3api`、`japi.XM*`、`cc` 或 `scripts/framework`/`scripts/quick` 模块

### 2. 代码调研
- 使用 `SearchCodebase` 查找现有实现和相似功能
- **严格遵循**现有代码风格、命名规范、目录结构
- 新建文件前**必须**确认是否已有相似功能

---

## 代码规范

### 迭代器使用
| 规则 | 原因 |
|------|------|
| **禁止**使用 `pairs` | 可能遍历时修改导致问题 |
| **必须**使用 `SafePairs` | 安全的迭代器，防止遍历时修改崩溃 |

### API 优先级
当有多个 API 可实现同一功能时，按以下优先级选择：
1. **Core (`scripts/core/*`)** - KKWE 原生框架封装（优先使用）
2. **kkapi / dzapi (`scripts/engine/*`)** - KKWE 平台扩展封装
3. **jass (`jass.common` / `jass.japi`)** - 原生 JASS / YD JAPI 接口

### Lua 语法与注释
- **必须**使用 Lua 5.3 语法
- **必须**添加中文注释，说明函数用途、参数、返回值
- 注释位置：函数声明上方或行尾
- 示例：
```lua
---获取单位属性值
---@param unit unit 单位句柄
---@param attr string 属性名
---@return number 属性值
local function getUnitAttr(unit, attr)
    -- ...
end
```

### 函数命名
- 遵循 lowerCamelCase 风格
- MCP 命令处理函数：`handleCmd` 或 `onCmd`
- 辅助函数：`fun` 或 `do`

---

## 核心概念

### Timer 定时器（同步）
- **使用场景**：游戏逻辑、所有玩家执行的操作
- **禁止**：用于 UI 更新
- **特点**：所有玩家都会执行

### TimerAsyn 定时器（异步）
- **使用场景**：界面/硬件事件、仅本地执行的操作
- **禁止**：修改游戏状态（单位位置、属性等）
- **特点**：仅本地执行，不同步给其他玩家

---

## 模块边界与权限

| 目录 | 说明 | 权限 | 备注 |
|------|------|------|------|
| `scripts/game` | 具体游戏逻辑 | **可修改** | 业务玩法代码目录 |
| `scripts/core` | KKWE 原生轻量框架 | **谨慎修改** | timer/event/unit/player/effect/board/log/util |
| `scripts/engine` | KKWE 底层平台封装 | **禁止修改** | kkapi/dzapi |
| `_legacy_xm` | 原 XM 框架归档 | **只读归档** | 仅供参考，勿直接引用 |
| `thirdparty` | JASS 声明库 | **禁止修改** | `thirdparty/jass/common.lua` |

### 违反后果
- 修改禁止目录将导致框架不稳定或崩溃
- 如需修改，请先与框架维护者确认

---

## 测试游戏

### 测试代码
- 写完代码后，必须运行游戏测试代码是否符合预期

### 测试脚本位置
- 快速测试代码：`scripts/F4测试代码.lua`
- 执行方式：按 F4 键执行

### 测试检查项
1. 代码是否有语法错误
2. 功能是否符合预期
3. 是否有异常日志
4. 是否符合代码规范

### 行为约束
- 测试游戏禁止使用 world 相关工具

---

## 日志与调试

### 日志获取
- **必须**在完成关键步骤后获取游戏日志
- 使用 `GetGameLogTool` 工具
- 检查是否有异常或错误信息

### 日志分析
- 分析异常堆栈信息
- 确认修改是否生效

---

## 行为约束

### 禁止事项
- 禁止修改 game 目录外的文件（除非明确授权）
- 禁止使用 `pairs`，必须使用 `SafePairs`
- 禁止在异步上下文中修改游戏状态
- 禁止跳过知识库查询
- 禁止不必要的截图操作
- 禁止提交未经验证的代码
- 禁止编译和启动 MCP 服务

### 必须事项
- 必须使用 `TodoWrite` 管理任务进度
- 必须使用 `SearchCodebase` 查找现有实现
- 必须保持代码格式一致
- 必须进行 lint 检查（如果有）
- 必须全程使用中文交流
- 必须每步操作后检查日志是否有异常
- 必须每步都查询知识库确认 API 用法

---

## War3 游戏开发特定规则

### War3 界面
- 界面宽度为0.8，高度为0.6
- 所有元素的坐标都必须在0-0.8和0-0.6之间
- 可使用 UI.PixelW, UI.PixelH 将像素宽高转换为界面宽高
- 可使用 UI.PixelX, UI.PixelY 将像素坐标转换为界面坐标
- 可使用 UI.FontH 将字体高度转换为界面坐标
- 示例：
```lua
---将像素宽高转换为界面坐标
---@param x integer 像素X坐标
---@param y integer 像素Y坐标
---@return {width:number, height:number} 界面坐标
function UI.PixelSizeToScreen(x, y)
    return {width=UI.PixelW(x), height=UI.PixelH(y)}
end

---将像素坐标转换为界面坐标
---@param x integer 像素X坐标
---@param y integer 像素Y坐标
---@return {x:number, y:number} 界面坐标
function UI.PixelPosToScreen(x, y)
    return {x=UI.PixelX(x), y=UI.PixelY(y)}
end

---将字体高度转换为界面坐标
---@param height number 字体高度
---@return number 界面坐标
function UI.FontHToScreen(height)
    return UI.FontH(height)
end
```

---

## Skills 使用规范

### 选择原则
- **必须**在任务开始前，先检查当前可用 Skills 的描述是否与任务意图匹配
- **必须**优先使用专用 Skill 完成其擅长领域的任务，而不是直接调用通用工具
- **禁止**将 Skill 用于与其描述明显不相关的任务

### 调用顺序
- 当确定某个 Skill 与当前任务相关时，**必须**在生成任何其他响应前立即调用该 Skill
- **禁止**仅在文本中提及或描述 Skill，而不实际调用对应工具
- **禁止**重复调用已经处于运行状态的 Skill

### 执行要求
- Skill 调用后会返回详细执行指令，**必须**遵循这些指令完成任务
- Skill 执行过程中产生的中间结果或上下文，应作为后续操作的依据
- 如 Skill 提示需要额外信息或用户确认，应通过 AskUserQuestion 等工具及时获取

### 禁止事项
- **禁止**用 Skill 替代普通文件读写、搜索、代码查看等基础操作
- **禁止**在 Skill 已经覆盖的场景下，绕过 Skill 直接执行相关逻辑
- **禁止**同时调用多个互斥或冲突的 Skill

