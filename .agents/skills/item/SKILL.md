---
name: "item"
description: "提供 War3 物品封装 QItem、物品数据存储 ItemData 及虚拟物品 VItem 的使用指导。当用户需要创建/操作物品、管理物品自定义数据、或查询物品属性时调用。"
---

# item - 物品系统

本 Skill 基于 `scripts/quick/item/`，提供 War3 物品的封装（`QItem`）、物品自定义数据管理（`ItemData`）以及虚拟物品（`VItem`）。

## 触发时机

- 用户需要创建、销毁、克隆、拆分物品时。
- 用户需要读取/设置物品名称、图标、类别、使用次数、位置等基础信息时。
- 用户需要给物品添加自定义数据或随机属性时。
- 用户需要查询物品配置表中的属性时。
- 用户需要从 JASS 调用 Lua 物品数据/属性相关函数时。

## 核心概念

- **QItem**：物品封装类，基于真实 `item` 句柄创建。
- **ItemData**：管理物品的内存数据，包括普通键值数据、属性数据、扩展数据；物品销毁时自动清理。
- **VItem**：虚拟物品，不创建真实 `item` 句柄，仅记录 `itemid` 和数量，常用于背包/仓库中的抽象物品。
- **物品属性**：`QItem` 支持最多 8 条属性（id + value），以及强化等级、特殊属性。
- **随机属性**：通过 `ItemData` 的扩展数据存储，索引范围 1-36。

## QItem 常用 API

### 创建与销毁

```lua
local QItem = require "quick.item.item"

-- 封装已有物品
local qitem = QItem.new(item)

-- 创建新物品
local newItem = QItem.new(jass.CreateItem(itemid, x, y))

-- 克隆物品
local copy = qitem:Clone()

-- 拆分物品（返回新的 QItem，原物品减少数量）
local splitItem = qitem:Split(5)

-- 销毁物品
qitem:Destroy()
```

### 基础信息

```lua
-- 获取物品句柄和类型ID
local item = qitem:GetItem()
local itemid = qitem:GetTypeID()

-- 名称与图标
local name = qitem:GetName()
local art = qitem:GetArt()

-- 类别判断
local class = qitem:GetClass()
local isWeapon = qitem:IsClass("Permanent")

-- 是否主动使用 / 可丢弃 / 无限使用
local usable = qitem:Usable()
local droppable = qitem:Droppable()
local infinite = qitem:IsInfinite()
```

### 位置与数量

```lua
-- 获取地面坐标
local x = qitem:GetX()
local y = qitem:GetY()

-- 使用次数与数量
local uses = qitem:GetUses()
qitem:SetUses(10)
qitem:AddUses(5)
local num = qitem:GetNum()

-- 物品栏位置，-1 表示不在物品栏
local slot = qitem:GetInventoryPos()

-- 可见性与锁定
qitem:SetVisible(true)
local visible = qitem:IsVisible()
qitem:SetLock(true)
local locked = qitem:IsLock()
```

### 冷却

```lua
-- 获取指定单位身上该物品的剩余冷却
local cd = qitem:GetUnitItemCountdown(unit)

-- 获取该物品类型的总冷却
local duration = qitem:GetUnitItemDuration(unit)
```

### 属性（固定属性，最多8条）

```lua
-- 设置/读取整条属性
qitem:SetAttribute(1, attrId, value)
local attr = qitem:GetAttribute(1)  -- {id, value}

-- 单独设置 id 或 value
qitem:SetAttributeId(1, attrId)
qitem:SetAttributeValue(1, value)
local id = qitem:GetAttributeId(1)
local value = qitem:GetAttributeValue(1)
```

### 强化与特殊属性

```lua
-- 强化等级 0-90
qitem:SetUpgrade(5)
local level = qitem:GetUpgrade()

-- 特殊属性 0-170
qitem:SetSpecial(10)
local special = qitem:GetSpecial()
```

## ItemData 数据存储

`ItemData` 用于在物品上挂载额外的内存数据，不存入存档。

```lua
local ItemData = require "quick.item.item_data"

-- 普通键值数据
ItemData.Set(item, "bind", true)
local bind = ItemData.Get(item, "bind")

-- 固定属性数据（QItem 内部使用）
ItemData.SetAttributeData(item, 1, "id", 100)
ItemData.SetAttributeData(item, 1, "value", 50)
local value = ItemData.GetAttributeData(item, 1, "value")

-- 扩展数据（随机属性等）
ItemData.SetExtendedData(item, 1, "id", 200)
ItemData.SetExtendedData(item, 1, "value", 30)
local datas = ItemData.GetExtendedDatas(item)

-- 清空物品所有数据
ItemData.Clear(item)
```

## VItem 虚拟物品

```lua
local VItem = require "quick.item.vitem"

-- 创建虚拟物品
local vitem = VItem.new(itemid, num)

-- 获取类型和数量
local itemid = vitem:GetTypeID()
local uses = vitem:GetUses()

-- 虚拟物品不支持真实物品操作，但可调用 Clone/CopyProperty
```

## JASS 扩展

`scripts/quick/item/jass_ext.lua` 暴露了以下 JASS 可调用函数：

| JASS 函数 | 说明 |
|-----------|------|
| `XMFWItemSetUpgrade` / `XMFWItemGetUpgrade` | 设置/获取物品强化等级 |
| `XMFWItemSetSpecial` / `XMFWItemGetSpecial` | 设置/获取物品特殊属性 |
| `XMFWItemGetAttributeCountByItemId` | 获取物品类型属性数量 |
| `XMFWItemGetAttributeIdByItemId` | 获取物品类型属性ID |
| `XMFWItemGetAttributeValueByItemId` / `...BN` | 获取物品类型属性值（支持百分比模式、大数） |
| `XMFWItemGetAttributeNameByItemId` | 获取物品类型属性名 |
| `XMFWItemGetAttributeSuffixByItemId` | 获取物品类型属性后缀 |
| `XMFWItemSetRandomAttribute` 系列 | 设置/获取物品随机属性（扩展数据） |
| `XMFWItemGetAbilityTypeId` | 获取物品关联技能ID |
| `XMFWItemSetAttributeString` / `...Get...` | 物品自定义字符串属性 |
| `XMFWItemSetAttributeInteger` / `...Get...` | 物品自定义整数属性 |
| `XMFWItemSetAttributeReal` / `...Get...` | 物品自定义实数属性 |

## 注意事项

1. `QItem` 的固定属性索引范围是 `1-8`，超出会报错。
2. `SetUpgrade` 和 `SetSpecial` 有上限限制（90 和 170）。
3. `ItemData` 是内存数据，物品被销毁时自动清空，不会随存档保存。
4. `VItem` 没有真实 `item` 句柄，不能调用依赖 `self._item` 的方法（如 `GetItem`、`GetX`、`Destroy`）。
5. 物品属性配置表中的属性通过 `AttributeItemConfig` 查询，与 `QItem` 的自定义属性是两套体系。
6. `GetUses` 在物品为无限使用时会返回 `1`。
