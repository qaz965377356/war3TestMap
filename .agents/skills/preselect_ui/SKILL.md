---
name: "preselect_ui"
description: "提供 War3 单位/物品预选择血条 UI（头顶血条）的使用指导。当用户需要替换原生血条、自定义单位或物品头顶状态 UI 时调用。"
---

# preselect_ui - 预选择血条 UI

本 Skill 基于 `scripts/quick/ui/preselect_ui.lua`，用于替换 War3 原生单位/物品头顶血条，支持自定义 UI 模板、血条、护盾、扩展条及特效刷新。

## 触发时机

- 用户需要替换单位原生头顶血条时。
- 用户需要为物品显示自定义头顶 UI 时。
- 用户需要显示额外的魔法条、护盾条、进度条等扩展状态时。
- 用户需要实现高刷新率的血条动画效果时。
- 用户需要自定义血条在选中/悬停/隐藏时的行为时。

## 核心概念

- **预选择 UI**：War3 原生机制，当选中/悬停单位或物品时，引擎会触发血条 UI 刷新回调。
- **模板复用**：同一名称的模板会缓存 UI 实例，避免重复创建。
- **updateFn**：用户自定义回调，接收 `(unit, ui, state)`，负责创建或更新 UI。
- **高刷模式**：通过 `TimerAsyn` 定时调用 `updateFn`，用于实现血条平滑动画或持续更新的 UI。
- **C++ 刷新**：基础血条/护盾/扩展条由 C++ 根据传入参数自动刷新，Lua 层只需提供 UI 和索引。

## 前置初始化

使用预选择血条 UI 前，必须先进行以下初始化，否则自定义血条可能无法显示或层级异常：

```lua
local xmapi = require "engine.xmapi"

-- 修正预选择血条层级，确保自定义血条能正确显示在原血条位置
xmapi.XMAdjustPreselectUILevel()
-- 修正漂浮字层级
xmapi.XMAdjustTexttagLevel()
-- 显示原生 HP 界面（作为自定义血条的显示基础）
xmapi.XMShowHPInterface(true)
```

> 注意：`XMAdjustPreselectUILevel` 和 `XMAdjustTexttagLevel` 只需在地图初始化时调用一次；`XMShowHPInterface(true)` 用于启用原生血条显示接口，关闭可传 `false`。

### 设置血条高刷频率

如需更平滑的血条动画，可设置血条 UI 高刷新间隔（单位：秒）：

```lua
-- Lua 方式：直接调用 PreselectUI.SetMode
PreselectUI.SetMode(0.05)
```

```jass
// JASS 方式：调用框架扩展函数
call XMFWSetHPUIHighInterval(0.0500)
```

> 建议取值范围 `0.01 ~ 0.2`，默认 `0.016`；传入 `0` 可关闭高刷模式。

## UI 数据参数

自定义 `updateFn` 返回的 `PreselectUIData` 结构如下：

```lua
{
    force_callback = false,  -- 是否每帧都调用 updateFn（仅高刷模式生效）
    hp = hpFrame,            -- 血条 framehandle
    hpWidth = 0.1,           -- 血条原始宽度
    effect = effectFrame,    -- 血条变化特效 framehandle（或 0）
    effectSpeed = 0.05,      -- 特效变化速度
    shield = shieldFrame,    -- 护盾条 framehandle（或 0）
    shieldIndex = 1,         -- 护盾值索引（DATA_EXTEND10~DATA_EXTEND20）
    extends = {              -- 扩展条数组（如蓝条、能量条）
        {
            ui = mpFrame,        -- 扩展条 framehandle
            uiWidth = 0.1,       -- 扩展条原始宽度
            valueIndex = 1,      -- 1=魔法值，其他=SetUnitAttrReal(DATA_EXTEND10~20)，值域 0-1
            effectName = nil,    -- 特效名
            effectSpeed = nil,   -- 特效速度
        }
    }
}
```

### 血条字段详解

- **hp**（`framehandle`）：当前血量条 UI。它是血量变化时真正被缩放/填充的 frame，C++ 会根据单位实际 HP 与最大 HP 的比例自动刷新其宽度，Lua 层只需在创建时返回一次即可。
- **hpWidth**（`number`）：`hp` 条在满血时的原始宽度（界面坐标）。C++ 会按 `当前血量 / 最大血量` 对该宽度进行等比例缩放。
- **effect**（`framehandle | 0`）：掉血/加血特效条。当血量发生变化时，该条会以 `effectSpeed` 的速度向当前血量条宽度逼近，产生延迟掉血或回血渐变效果。如果不需要该效果，传 `0`。
- **shield**（`framehandle | 0`）：护盾条 UI。护盾值通常写入单位的某个扩展属性（`DATA_EXTEND10~DATA_EXTEND20`），并通过 `shieldIndex` 指定索引，C++ 会按护盾值自动刷新宽度。不需要护盾时传 `0`。
- **extends**（`table`）：扩展条数组，用于在血条下方追加额外的状态条，例如魔法条、能量条、怒气条等。每个扩展条需要指定对应的 frame、原始宽度、数值索引等，详见上方示例。

> 提示：`effect`、`shield` 不是必须的，若不需要对应效果，直接传 `0` 即可；`extends` 为空数组时只显示血条。

## 常用 API

### 附加单位预选择 UI

```lua
local PreselectUI = require "quick.ui.preselect_ui"

---自定义 UI 创建/更新函数
---@param unit unit 单位
---@param ui framehandle|nil 已存在的 UI，首次创建为 nil
---@param state integer 状态 0=更新 1=创建 2=高刷强制更新
---@return framehandle, PreselectUIData?
local function updateFn(unit, ui, state)
    if ui == nil then
        -- 首次创建 UI
        ui = xmapi.DzCreateFrameByTagName("BACKDROP", "my_hp", ...)
    end

    -- 状态处理
    if state == 0 then
        -- 普通更新（血量变化时触发）
    elseif state == 1 then
        -- 创建
    elseif state == 2 then
        -- 高刷强制更新
    end

    return ui, {
        hp = hpFrame,
        hpWidth = 0.08,
        effect = 0,
        shield = 0,
        extends = {}
    }
end

-- 为单位附加 UI
PreselectUI.AttachUI(unit, "my_template", updateFn)
```

### 分离 UI

```lua
-- 分离单位或物品的预选择 UI
PreselectUI.DetachUI(unit)
PreselectUI.DetachUI(item)
```

### 获取单位当前 UI

```lua
local ui = PreselectUI.GetUI(unit)  -- 返回 framehandle 或 0
```

### 设置物品预选择 UI

```lua
PreselectUI.SetItemUI(function(item, ui, state)
    if ui == nil then
        ui = xmapi.DzCreateFrameByTagName("BACKDROP", "my_item_hp", ...)
    end
    return ui, {
        hp = hpFrame,
        hpWidth = 0.06,
        effect = 0,
        shield = 0,
        extends = {}
    }
end)
```

### 设置高刷新模式

```lua
-- 开启高刷，interval 建议 0.01~0.2，默认 0.016
PreselectUI.SetMode(0.016)

-- 关闭高刷
PreselectUI.SetMode(0)
```

## 状态常量

```lua
PreselectUI.State = {
    PRESELECT_UI_DESTROY = 0,    -- 销毁
    PRESELECT_UI_CREATE = 1,     -- 创建/显示
    PRESELECT_UI_UPDATE_POS = 2, -- 更新位置
    PRESELECT_UI_HIDE = 3,       -- 隐藏
    PRESELECT_UI_UPDATE = 4,     -- 更新血量
}
```

## 注意事项

1. `AttachUI` 会自动调用 `UnitEventCallback.AddUnitDestroyCallback`，单位销毁时自动分离 UI。
2. `SetItemUI` 会自动调用 `ItemEventCallback.AddItemDestroyCallback`，物品销毁时自动分离 UI。
3. 首次调用 `AttachUI` / `SetItemUI` 时会自动初始化 HP 更新回调。
4. 同一名称的模板会复用 UI 实例，创建函数只在首次使用时调用。
5. `force_callback` 为 `true` 时，高刷模式下每次刷新都会调用 `updateFn(state=2)`，适合需要持续动画的场景，但会增加开销。
6. 血条、护盾、扩展条的尺寸刷新已由 C++ 接管，Lua 层不需要手动设置大小，只需正确返回 `hp`、`shield`、`extends` 参数。
7. 护盾值和自定义扩展值使用 `SetUnitAttrReal(DATA_EXTEND10~DATA_EXTEND20)` 写入，注意自定义值需要归一化到 `0-1`。
8. 高刷模式使用异步定时器，不要在高刷回调中修改游戏状态（如单位位置、属性），仅用于 UI 刷新。
