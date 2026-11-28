---
name: "AttributeSystem"
description: "提供属性系统的初始化、定义、读写与事件回调指导。当用户需要配置或操作单位/玩家属性时调用。"
---

# AttributeSystem - 属性系统

## 触发时机

- 用户需要初始化、加载或配置属性系统时。
- 用户需要读取、设置或累加单位属性值时。
- 用户需要实现物品、技能、Buff 的获得/移除对单位属性的影响时。
- 用户需要编写属性表 `event` 字段的全局回调函数时。
- 用户遇到属性不生效、属性值异常、`XMGetStaticModuleHash` 报错等属性系统相关问题时。

## 示例代码

### 引入模块

```lua
local jass = require "jass.common"
local UnitManage = require "quick.unit.unit_manage"
local AttributeLoader = require "quick.attribute.attribute_loader"
local AttributePreread = require "quick.attribute.attribute_preread"
local PickupEvent = require "quick.unit_event.pickup_event"
local DropEvent = require "quick.unit_event.drop_event"
local AbilityAddEvent = require "quick.unit_event.ability_add_event"
local AbilityRemoveEvent = require "quick.unit_event.ability_remove_event"
local BuffAddEvent = require "quick.unit_event.buff_add_event"
local BuffRemoveEvent = require "quick.unit_event.buff_remove_event"
local AttributeItemConfig = require "quick.attribute.attribute_item_config"
local AttributeAbilityConfig = require "quick.attribute.attribute_ability_config"
local AttributeBuffConfig = require "quick.attribute.attribute_buff_config"
```

### 初始化

- 需要在`scripts\game\main.lua`加入初始化代码

```lua
---加载属性配置
AttributeLoader.Load("attribute_config", false)
---初始化属性预读,参数物品类, 技能类, 是否支持buff
AttributePreread.Init('attr', 'attr', true, false)
---初始化全图单位属性
AttributeLoader.InitAllUnit()
```

### 操作单位属性

```lua
---读取当前力量后设置为当前值 + 3
local qunit = UnitManage.Get(unit)
if qunit then
    local ret = qunit:GetAttributeValue('力量') or 0
    qunit:SetAttributeValue('力量', ret + 3)
end

---直接给单位添加3点力量
local qunit = UnitManage.Get(unit)
if qunit then
    qunit:AddAttributeValue('力量', 3)
end
```

### 获得/移除物品改变属性

```lua
---获得物品添加对应属性
PickupEvent.RegisterTrigger("_attribute_system", function(unit, item)
    local qunit = UnitManage.Get(unit)
    if qunit then
        local itemid = jass.GetItemTypeId(item)
        for i = 1, AttributeItemConfig.GetAttributeCount(itemid) do
            local data = AttributeItemConfig.GetAttribute(itemid, i)
            if data ~= nil then
                qunit:AddAttributeValue(data.id, data.value or 0)
            end
        end
    end
end)
---移除物品移除对应属性
DropEvent.RegisterTrigger("_attribute_system", function(unit, item)
    local qunit = UnitManage.Get(unit)
    if qunit then
        local itemid = jass.GetItemTypeId(item)
        for i = 1, AttributeItemConfig.GetAttributeCount(itemid) do
            local data = AttributeItemConfig.GetAttribute(itemid, i)
            if data ~= nil then
                qunit:AddAttributeValue(data.id, -(data.value or 0))
            end
        end
    end
end)
```

### 添加/移除技能改变属性

```lua
---添加技能添加对应属性
AbilityAddEvent.RegisterTrigger("_attribute_system", function(unit, abilityid)
    local qunit = UnitManage.Get(unit)
    if qunit then
        for i = 1, AttributeAbilityConfig.GetAttributeCount(abilityid, 1) do
            local data = AttributeAbilityConfig.GetAttribute(abilityid, 1, i)
            if data ~= nil then
                qunit:AddAttributeValue(data.id, data.value or 0)
            end
        end
    end
end)

---移除技能移除对应属性
AbilityRemoveEvent.RegisterTrigger("_attribute_system", function(unit, abilityid)
    local qunit = UnitManage.Get(unit)
    if qunit then
        for i = 1, AttributeAbilityConfig.GetAttributeCount(abilityid, 1) do
            local data = AttributeAbilityConfig.GetAttribute(abilityid, 1, i)
            if data ~= nil then
                qunit:AddAttributeValue(data.id, -(data.value or 0))
            end
        end
    end
end)
```

### 添加/移除 Buff 改变属性

```lua
---添加buff添加对应属性
BuffAddEvent.RegisterTrigger("_attribute_system", function(unit, buffid)
    local qunit = UnitManage.Get(unit)
    if qunit then
        for i = 1, AttributeBuffConfig.GetAttributeCount(buffid) do
            local data = AttributeBuffConfig.GetAttribute(buffid, i)
            if data ~= nil then
                qunit:AddAttributeValue(data.id, data.value or 0)
            end
        end
    end
end)

---移除buff移除对应属性
BuffRemoveEvent.RegisterTrigger("_attribute_system", function(unit, buffid)
    local qunit = UnitManage.Get(unit)
    if qunit then
        for i = 1, AttributeBuffConfig.GetAttributeCount(buffid) do
            local data = AttributeBuffConfig.GetAttribute(buffid, i)
            if data ~= nil then
                qunit:AddAttributeValue(data.id, -(data.value or 0))
            end
        end
    end
end)
```

### 属性表配置

- 在属性配置表的`event`字段里写 Lua 代码，直接调用框架中定义好的全局函数。
- 框架里不需要额外注册事件，只需要提前定义表格 Lua 会调用的全局函数。
- 第一个参数可能是触发玩家或者是触发单位. 在定义全局函数时，需要根据实际情况选择参数。

属性配置表示例： 

```lua
{
    _G.单位力量更新(触发单位, 新值, 旧值)
}
```

### 属性系统回调

- 创建`scripts\game\attribute_callback.lua`用来存放属性系统全局回调函数。
- 回调函数参数以属性配置表里调用全局函数时传入的参数为准。
- 常用参数为`unit, value, oldValue`，分别表示触发单位、新值、旧值。

`scripts\game\attribute_callback.lua`示例：

```lua
_G.单位力量更新 = function(unit, value, oldValue)
    ---这里做一些界面显示
end
```

## 错误警告
- `XMGetStaticModuleHash`是表格里回调写错, 需要用户修改表格的回调方法