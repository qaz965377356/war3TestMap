---
name: "jass_item_natives"
description: "提供 War3 JASS 物品、物品池相关原生函数与常量参考。当用户需要直接使用 JASS 原生物品 API（而非 QItem 封装）或查询物品句柄操作时调用。"
---

# JASS 物品原生 API

本 Skill 基于 `thirdparty/jass/common.lua`，整理 JASS 原生 API 中与本模块相关的类型、常量与函数。

> **注意**：框架 API 优先级为 `xmapi` > `lapi` > `jass`。仅在高级封装不满足需求时，才直接调用 JASS 原生函数。

## 相关类型

- `item` : widget - 物品类型
- `itempool` - 物品池类型
- `itemtype` - 物品类型枚举
- `itemintegerfield` - 物品整数字段类型
- `itemrealfield` - 物品实数字段类型
- `itembooleanfield` - 物品布尔字段类型
- `itemstringfield` - 物品字符串字段类型

## 常用 API

| 名称 | 签名 / 类型 | 说明 |
|------|----------|------|
| `ChooseRandomItem` | `fun(level:integer):integer` | 随机选择物品 |
| `ChooseRandomItemEx` | `fun(whichType:itemtype,level:integer):integer` | 选择随机物品(扩展) |
| `CreateItem` | `fun(itemid:integer,x:number,y:number):item` | 创建 |
| `CreateItemPool` | `fun():itempool` | 新建物品池 |
| `DestroyItemPool` | `fun(whichItemPool:itempool)` | 删除物品池 |
| `EnumItemsInRect` | `fun(r:rect,filter:boolexpr,actionFunc:code\\|nil)` | 选取物品(矩形区域) |
| `GetItemCharges` | `fun(whichItem:item):integer` | 物品的数量 |
| `GetItemLevel` | `fun(whichItem:item):integer` | 物品等级 |
| `GetItemName` | `fun(whichItem:item):string` | 物品名 |
| `GetItemPlayer` | `fun(whichItem:item):player` | 物品的所有者 |
| `GetItemType` | `fun(whichItem:item):itemtype` | 获取物品类型 |
| `GetItemTypeId` | `fun(i:item):integer` | 物品的类别 |
| `GetItemUserData` | `fun(whichItem:item):integer` | 物品自定义值 |
| `GetItemX` | `fun(i:item):number` | 物品的X轴坐标 |
| `GetItemY` | `fun(i:item):number` | 物品的Y轴坐标 |
| `ITEM_TYPE_ANY` | `itemtype` | _ConvertItemType(8) |
| `ITEM_TYPE_ARTIFACT` | `itemtype` | _ConvertItemType(3) |
| `ITEM_TYPE_CAMPAIGN` | `itemtype` | _ConvertItemType(5) |
| `ITEM_TYPE_CHARGED` | `itemtype` | _ConvertItemType(1) |
| `ITEM_TYPE_MISCELLANEOUS` | `itemtype` | _ConvertItemType(6) |
| `ITEM_TYPE_PERMANENT` | `itemtype` | _ConvertItemType(0) |
| `ITEM_TYPE_POWERUP` | `itemtype` | _ConvertItemType(2) |
| `ITEM_TYPE_PURCHASABLE` | `itemtype` | _ConvertItemType(4) |
| `ITEM_TYPE_TOME` | `itemtype` | _ConvertItemType(2) |
| `ITEM_TYPE_UNKNOWN` | `itemtype` | _ConvertItemType(7) |
| `ItemPoolAddItemType` | `fun(whichItemPool:itempool,itemId:integer,weight:number)` | 添加物品类型 |
| `ItemPoolRemoveItemType` | `fun(whichItemPool:itempool,itemId:integer)` | 删除物品类型 |
| `PlaceRandomItem` | `fun(whichItemPool:itempool,x:number,y:number):item` | 选择放置物品 |
| `RemoveItem` | `fun(whichItem:item)` | 删除物品 |
| `RemoveItemFromAllStock` | `fun(itemId:integer)` | 删除 物品-类型 (从所有商店) |
| `RemoveItemFromStock` | `fun(whichUnit:unit,itemId:integer)` | 从商店移除物品 |
| `SetItemCharges` | `fun(whichItem:item,charges:integer)` | 设置物品数量[使用次数] |
| `SetItemDropID` | `fun(whichItem:item,unitId:integer)` | 设置重生神符的产生单位类型 |
| `SetItemDropOnDeath` | `fun(whichItem:item,flag:boolean)` | 设置物品死亡掉落 |
| `SetItemDroppable` | `fun(i:item,flag:boolean)` | 设置物品可丢弃 |
| `SetItemInvulnerable` | `fun(whichItem:item,flag:boolean)` | 设置物品无敌 |
| `SetItemPawnable` | `fun(i:item,flag:boolean)` | 设置物品能否变卖 |
| `SetItemPlayer` | `fun(whichItem:item,whichPlayer:player,changeColor:boolean)` | 设置物品玩家 |
| `SetItemPosition` | `fun(i:item,x:number,y:number)` | 移动物品到坐标(立即)(指定坐标) |
| `SetItemTypeSlots` | `fun(whichUnit:unit,slots:integer)` | 限制物品的位置 (从商店) |
| `SetItemUserData` | `fun(whichItem:item,data:integer)` | 设置物品自定义数据 |
| `SetItemVisible` | `fun(whichItem:item,show:boolean)` | 显示/隐藏 |

## 使用示例

```lua
-- 直接调用 JASS 原生函数（示例）
local it = JASS.CreateItem(JASS.FourCC('stwp'), 0, 0)
JASS.SetItemVisible(it, true)
```

