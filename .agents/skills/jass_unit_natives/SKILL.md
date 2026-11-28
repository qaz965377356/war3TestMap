---
name: "jass_unit_natives"
description: "提供 War3 JASS 单位、控件、单位池相关原生函数与常量参考。当用户需要直接使用 JASS 原生单位 API（而非 QUnit 封装）或查询单位/控件句柄操作时调用。"
---

# JASS 单位原生 API

本 Skill 基于 `thirdparty/jass/common.lua`，整理 JASS 原生 API 中与本模块相关的类型、常量与函数。

> **注意**：框架 API 优先级为 `xmapi` > `lapi` > `jass`。仅在高级封装不满足需求时，才直接调用 JASS 原生函数。

## 相关类型

- `agent` - 代理类型
- `widget` : handle - 控件基础类型
- `unit` : widget - 单位类型
- `unitpool` - 单位池类型
- `unitstate` - 单位状态类型
- `unittype` - 单位类型枚举
- `unitintegerfield` - 单位整数字段类型
- `unitrealfield` - 单位实数字段类型
- `unitbooleanfield` - 单位布尔字段类型
- `unitstringfield` - 单位字符串字段类型
- `unitweaponintegerfield` - 单位武器整数字段类型
- `unitweaponrealfield` - 单位武器实数字段类型
- `unitweaponbooleanfield` - 单位武器布尔字段类型
- `unitweaponstringfield` - 单位武器字符串字段类型
- `unitcategory` - 单位类别类型

## 常用 API

| 名称 | 签名 / 类型 | 说明 |
|------|----------|------|
| `CreateUnit` | `fun(id:player,unitid:integer,x:number,y:number,face:number):unit` | 新建单位(指定坐标) |
| `CreateUnitAtLoc` | `fun(id:player,unitid:integer,whichLocation:location,face:number):unit` | 新建单位(指定点) |
| `CreateUnitAtLocByName` | `fun(id:player,unitname:string,whichLocation:location,face:number):unit` | 新建单位(指定点，按名称) |
| `CreateUnitByName` | `fun(whichPlayer:player,unitname:string,x:number,y:number,face:number):unit` | 新建单位(指定名称) |
| `CreateUnitPool` | `fun():unitpool` | 新建单位池 |
| `DestroyUnitPool` | `fun(whichPool:unitpool)` | 删除单位池 |
| `GetUnitAbilityLevel` | `fun(whichUnit:unit,abilcode:integer):integer` | 单位技能等级 |
| `GetUnitAcquireRange` | `fun(whichUnit:unit):number` | 单位射程 (当前) |
| `GetUnitCurrentOrder` | `fun(whichUnit:unit):integer` | 单位当前的命令 |
| `GetUnitDefaultAcquireRange` | `fun(whichUnit:unit):number` | 单位射程 (默认) |
| `GetUnitDefaultFlyHeight` | `fun(whichUnit:unit):number` | 飞行高度 (默认) |
| `GetUnitDefaultMoveSpeed` | `fun(whichUnit:unit):number` | 单位移动速度 (默认) |
| `GetUnitDefaultPropWindow` | `fun(whichUnit:unit):number` | 获取单位默认转向角度 |
| `GetUnitDefaultTurnSpeed` | `fun(whichUnit:unit):number` | 转向速度 (默认) |
| `GetUnitFacing` | `fun(whichUnit:unit):number` | 单位面向角度 |
| `GetUnitFlyHeight` | `fun(whichUnit:unit):number` | 飞行高度 (当前) |
| `GetUnitFoodMade` | `fun(whichUnit:unit):integer` | 获取单位提供人口 |
| `GetUnitFoodUsed` | `fun(whichUnit:unit):integer` | 获取单位使用人口 |
| `GetUnitLevel` | `fun(whichUnit:unit):integer` | 单位等级 |
| `GetUnitLoc` | `fun(whichUnit:unit):location` | 单位的位置 |
| `GetUnitMoveSpeed` | `fun(whichUnit:unit):number` | 单位移动速度 (当前) |
| `GetUnitName` | `fun(whichUnit:unit):string` | 单位名字 |
| `GetUnitPointValue` | `fun(whichUnit:unit):integer` | 单位的 附加值 |
| `GetUnitPointValueByType` | `fun(unitType:integer):integer` | 单位-类型的 附加值 |
| `GetUnitPropWindow` | `fun(whichUnit:unit):number` | 当前转向角度(弧度制) |
| `GetUnitRace` | `fun(whichUnit:unit):race` | 单位的种族 |
| `GetUnitRallyDestructable` | `fun(whichUnit:unit):destructable` | 单位 聚集点 |
| `GetUnitRallyPoint` | `fun(whichUnit:unit):location` | 聚集点 |
| `GetUnitRallyUnit` | `fun(whichUnit:unit):unit` | 拥有源聚集点单位 |
| `GetUnitState` | `fun(whichUnit:unit,whichUnitState:unitstate):number` | 获取单位属性 |
| `GetUnitTurnSpeed` | `fun(whichUnit:unit):number` | 转向速度 (当前) |
| `GetUnitTypeId` | `fun(whichUnit:unit):integer` | 单位的类型 |
| `GetUnitUserData` | `fun(whichUnit:unit):integer` | 单位自定义值 |
| `GetUnitX` | `fun(whichUnit:unit):number` | 单位所在X轴坐标 |
| `GetUnitY` | `fun(whichUnit:unit):number` | 单位所在Y轴坐标 |
| `GetWidgetLife` | `fun(whichWidget:widget):number` | 获取物件生命值 |
| `GetWidgetX` | `fun(whichWidget:widget):number` | 获取物件X坐标 |
| `GetWidgetY` | `fun(whichWidget:widget):number` | 获取物件Y坐标 |
| `KillUnit` | `fun(whichUnit:unit)` | 杀死单位 |
| `PauseUnit` | `fun(whichUnit:unit,flag:boolean)` | 暂停/恢复 |
| `PlaceRandomUnit` | `fun(whichPool:unitpool,forWhichPlayer:player,x:number,y:number,facing:number):unit` | 选择放置单位 |
| `RemoveUnit` | `fun(whichUnit:unit)` | 删除单位 |
| `RemoveUnitFromAllStock` | `fun(unitId:integer)` | 删除 单位-类型 (从所有商店) |
| `RemoveUnitFromStock` | `fun(whichUnit:unit,unitId:integer)` | 从商店移除单位 |
| `ResetUnitLookAt` | `fun(whichUnit:unit)` | 重置单位面对方向 |
| `SelectUnit` | `fun(whichUnit:unit,flag:boolean)` | 选择单位 |
| `SetUnitAbilityLevel` | `fun(whichUnit:unit,abilcode:integer,level:integer):integer` | 设置技能等级 |
| `SetUnitAcquireRange` | `fun(whichUnit:unit,newAcquireRange:number)` | 设置单位主动攻击范围 |
| `SetUnitAnimation` | `fun(whichUnit:unit,whichAnimation:string)` | 播放单位动作 |
| `SetUnitAnimationByIndex` | `fun(whichUnit:unit,whichAnimation:integer)` | 播放单位指定序号动动作 |
| `SetUnitAnimationWithRarity` | `fun(whichUnit:unit,whichAnimation:string,rarity:raritycontrol)` | 播放单位动作 (指定概率) |
| `SetUnitBlendTime` | `fun(whichUnit:unit,blendTime:number)` | 设置单位混合时间 |
| `SetUnitColor` | `fun(whichUnit:unit,whichColor:playercolor)` | 改变单位颜色 |
| `SetUnitCreepGuard` | `fun(whichUnit:unit,creepGuard:boolean)` | 锁定指定单位的警戒点 |
| `SetUnitExploded` | `fun(whichUnit:unit,exploded:boolean)` | 设置单位爆炸 |
| `SetUnitFacing` | `fun(whichUnit:unit,facingAngle:number)` | 设置单位面向角度 |
| `SetUnitFacingTimed` | `fun(whichUnit:unit,facingAngle:number,duration:number)` | 设置单位面对角度 |
| `SetUnitFlyHeight` | `fun(whichUnit:unit,newHeight:number,rate:number)` | 设置单位飞行高度 |
| `SetUnitFog` | `fun(a:number,b:number,c:number,d:number,e:number)` | 设置单位迷雾 |
| `SetUnitInvulnerable` | `fun(whichUnit:unit,flag:boolean)` | 设置单位 无敌/可攻击 |
| `SetUnitLookAt` | `fun(whichUnit:unit,whichBone:string,lookAtTarget:unit,offsetX:number,offsetY:number,offsetZ:number)` | 锁定单位脸面对方向 |
| `SetUnitMoveSpeed` | `fun(whichUnit:unit,newSpeed:number)` | 设置单位移动速度 |
| `SetUnitOwner` | `fun(whichUnit:unit,whichPlayer:player,changeColor:boolean)` | 改变单位所有者 |
| `SetUnitPathing` | `fun(whichUnit:unit,flag:boolean)` | 设置碰撞 打开/关闭 |
| `SetUnitPosition` | `fun(whichUnit:unit,newX:number,newY:number)` | 移动单位(立即)(指定坐标) |
| `SetUnitPositionLoc` | `fun(whichUnit:unit,whichLocation:location)` | 移动单位 (立刻) |
| `SetUnitPropWindow` | `fun(whichUnit:unit,newPropWindowAngle:number)` | 改变单位转向角度(弧度制) |
| `SetUnitRescuable` | `fun(whichUnit:unit,byWhichPlayer:player,flag:boolean)` | 设置可否营救(对玩家) |
| `SetUnitRescueRange` | `fun(whichUnit:unit,range:number)` | 设置营救单位的营救距离 |
| `SetUnitScale` | `fun(whichUnit:unit,scaleX:number,scaleY:number,scaleZ:number)` | 改变单位尺寸(按倍数) |
| `SetUnitState` | `fun(whichUnit:unit,whichUnitState:unitstate,newVal:number)` | 设置单位属性 |
| `SetUnitTimeScale` | `fun(whichUnit:unit,timeScale:number)` | 改变单位动画播放速度(按倍数) |
| `SetUnitTurnSpeed` | `fun(whichUnit:unit,newTurnSpeed:number)` | 设置单位转向速度 |
| `SetUnitTypeSlots` | `fun(whichUnit:unit,slots:integer)` | 限制单位的位置 (从商店) |
| `SetUnitUseFood` | `fun(whichUnit:unit,useFood:boolean)` | 允许/禁止 人口占用 |
| `SetUnitUserData` | `fun(whichUnit:unit,data:integer)` | 设置单位自定义数据 |
| `SetUnitVertexColor` | `fun(whichUnit:unit,red:integer,green:integer,blue:integer,alpha:integer)` | 改变单位的颜色(RGB=0-255) |
| `SetUnitX` | `fun(whichUnit:unit,newX:number)` | 设置X坐标 |
| `SetUnitY` | `fun(whichUnit:unit,newY:number)` | 设置Y坐标 |
| `UNIT_STATE_LIFE` | `unitstate` | _ConvertUnitState(0) |
| `UNIT_STATE_MANA` | `unitstate` | _ConvertUnitState(2) |
| `UNIT_STATE_MAX_LIFE` | `unitstate` | _ConvertUnitState(1) |
| `UNIT_STATE_MAX_MANA` | `unitstate` | _ConvertUnitState(3) |
| `UNIT_TYPE_ANCIENT` | `unittype` | _ConvertUnitType(19) |
| `UNIT_TYPE_ATTACKS_FLYING` | `unittype` | _ConvertUnitType(5) |
| `UNIT_TYPE_ATTACKS_GROUND` | `unittype` | _ConvertUnitType(6) |
| `UNIT_TYPE_DEAD` | `unittype` | _ConvertUnitType(1) |
| `UNIT_TYPE_ETHEREAL` | `unittype` | _ConvertUnitType(25) |
| `UNIT_TYPE_FLYING` | `unittype` | _ConvertUnitType(3) |
| `UNIT_TYPE_GIANT` | `unittype` | _ConvertUnitType(9) |
| `UNIT_TYPE_GROUND` | `unittype` | _ConvertUnitType(4) |
| `UNIT_TYPE_HERO` | `unittype` | _ConvertUnitType(0) |
| `UNIT_TYPE_MAGIC_IMMUNE` | `unittype` | _ConvertUnitType(26) |
| `UNIT_TYPE_MECHANICAL` | `unittype` | _ConvertUnitType(15) |
| `UNIT_TYPE_MELEE_ATTACKER` | `unittype` | _ConvertUnitType(7) |
| `UNIT_TYPE_PEON` | `unittype` | _ConvertUnitType(16) |
| `UNIT_TYPE_PLAGUED` | `unittype` | _ConvertUnitType(12) |
| `UNIT_TYPE_POISONED` | `unittype` | _ConvertUnitType(21) |
| `UNIT_TYPE_POLYMORPHED` | `unittype` | _ConvertUnitType(22) |
| `UNIT_TYPE_RANGED_ATTACKER` | `unittype` | _ConvertUnitType(8) |
| `UNIT_TYPE_RESISTANT` | `unittype` | _ConvertUnitType(24) |
| `UNIT_TYPE_SAPPER` | `unittype` | _ConvertUnitType(17) |
| `UNIT_TYPE_SLEEPING` | `unittype` | _ConvertUnitType(23) |
| `UNIT_TYPE_SNARED` | `unittype` | _ConvertUnitType(13) |
| `UNIT_TYPE_STRUCTURE` | `unittype` | _ConvertUnitType(2) |
| `UNIT_TYPE_STUNNED` | `unittype` | _ConvertUnitType(11) |
| `UNIT_TYPE_SUMMONED` | `unittype` | _ConvertUnitType(10) |
| `UNIT_TYPE_TAUREN` | `unittype` | _ConvertUnitType(20) |
| `UNIT_TYPE_TOWNHALL` | `unittype` | _ConvertUnitType(18) |
| `UNIT_TYPE_UNDEAD` | `unittype` | _ConvertUnitType(14) |
| `UnitAddAbility` | `fun(whichUnit:unit,abilityId:integer):boolean` | 添加技能 |
| `UnitAddIndicator` | `fun(whichUnit:unit,red:integer,green:integer,blue:integer,alpha:integer)` | 闪动指示器(对单位) |
| `UnitAddItem` | `fun(whichUnit:unit,whichItem:item):boolean` | 给予物品 |
| `UnitAddItemById` | `fun(whichUnit:unit,itemId:integer):item` | 单位添加物品(按ID) |
| `UnitAddItemToSlotById` | `fun(whichUnit:unit,itemId:integer,itemSlot:integer):boolean` | 新建物品到指定物品栏 |
| `UnitAddSleep` | `fun(whichUnit:unit,add:boolean)` | 单位添加睡眠 |
| `UnitAddSleepPerm` | `fun(whichUnit:unit,add:boolean)` | 设置单位睡眠(无论何时) |
| `UnitAddType` | `fun(whichUnit:unit,whichUnitType:unittype):boolean` | 添加类别 |
| `UnitApplyTimedLife` | `fun(whichUnit:unit,buffId:integer,duration:number)` | 设置生命周期 |
| `UnitCanSleep` | `fun(whichUnit:unit):boolean` | 单位可以睡眠 |
| `UnitCanSleepPerm` | `fun(whichUnit:unit):boolean` | 单位在睡觉 |
| `UnitCountBuffsEx` | `fun(whichUnit:unit,removePositive:boolean,removeNegative:boolean,magic:boolean,physical:boolean,timedLife:boolean,aura:boolean,autoDispel:boolean):integer` | 拥有Buff数量 |
| `UnitDamagePoint` | `fun(whichUnit:unit,delay:number,radius:number,x:number,y:number,amount:number,attack:boolean,ranged:boolean,attackType:attacktype,damageType:damagetype,weaponType:weapontype):boolean` | 伤害区域 |
| `UnitDamageTarget` | `fun(whichUnit:unit,target:widget,amount:number,attack:boolean,ranged:boolean,attackType:attacktype,damageType:damagetype,weaponType:weapontype):boolean` | 伤害目标 |
| `UnitDropItemPoint` | `fun(whichUnit:unit,whichItem:item,x:number,y:number):boolean` | 发布丢弃物品命令(指定坐标) |
| `UnitDropItemSlot` | `fun(whichUnit:unit,whichItem:item,slot:integer):boolean` | 移动物品到物品栏 |
| `UnitDropItemTarget` | `fun(whichUnit:unit,whichItem:item,target:widget):boolean` | 单位丢弃物品(目标) |
| `UnitHasBuffsEx` | `fun(whichUnit:unit,removePositive:boolean,removeNegative:boolean,magic:boolean,physical:boolean,timedLife:boolean,aura:boolean,autoDispel:boolean):boolean` | 单位是否有Buff |
| `UnitHasItem` | `fun(whichUnit:unit,whichItem:item):boolean` | 英雄已有物品 |
| `UnitId` | `fun(unitIdString:string):integer` | 单位ID(字符串转整数) |
| `UnitId2String` | `fun(unitId:integer):string` | 单位ID转字符串 |
| `UnitIgnoreAlarm` | `fun(whichUnit:unit,flag:boolean):boolean` | 单位忽略警报 |
| `UnitIgnoreAlarmToggled` | `fun(whichUnit:unit):boolean` | 单位忽略警报切换 |
| `UnitInventorySize` | `fun(whichUnit:unit):integer` | 获取单位物品栏大小 |
| `UnitIsSleeping` | `fun(whichUnit:unit):boolean` | 单位是否正在睡眠 |
| `UnitItemInSlot` | `fun(whichUnit:unit,itemSlot:integer):item` | 单位持有物品 |
| `UnitMakeAbilityPermanent` | `fun(whichUnit:unit,permanent:boolean,abilityId:integer):boolean` | 设置技能永久性 |
| `UnitModifySkillPoints` | `fun(whichHero:unit,skillPointDelta:integer):boolean` | 添加剩余技能点 |
| `UnitPauseTimedLife` | `fun(whichUnit:unit,flag:boolean)` | 暂停/恢复生命周期 |
| `UnitPoolAddUnitType` | `fun(whichPool:unitpool,unitId:integer,weight:number)` | 添加单位类型 |
| `UnitPoolRemoveUnitType` | `fun(whichPool:unitpool,unitId:integer)` | 删除单位类型 |
| `UnitRemoveAbility` | `fun(whichUnit:unit,abilityId:integer):boolean` | 删除技能 |
| `UnitRemoveBuffs` | `fun(whichUnit:unit,removePositive:boolean,removeNegative:boolean)` | 删除魔法效果(指定极性) |
| `UnitRemoveBuffsEx` | `fun(whichUnit:unit,removePositive:boolean,removeNegative:boolean,magic:boolean,physical:boolean,timedLife:boolean,aura:boolean,autoDispel:boolean)` | 删除魔法效果(详细类别) |
| `UnitRemoveItem` | `fun(whichUnit:unit,whichItem:item)` | 单位移除物品 |
| `UnitRemoveItemFromSlot` | `fun(whichUnit:unit,itemSlot:integer):item` | 从物品栏移除物品 |
| `UnitRemoveType` | `fun(whichUnit:unit,whichUnitType:unittype):boolean` | 删除类别 |
| `UnitResetCooldown` | `fun(whichUnit:unit)` | 重设单位技能Cooldown |
| `UnitSetConstructionProgress` | `fun(whichUnit:unit,constructionPercentage:integer)` | 设置建筑物 建筑升级比 |
| `UnitSetUpgradeProgress` | `fun(whichUnit:unit,upgradePercentage:integer)` | 设置建筑物 科技升级比 |
| `UnitSetUsesAltIcon` | `fun(whichUnit:unit,flag:boolean)` | 设置单位使用替代图标 |
| `UnitShareVision` | `fun(whichUnit:unit,whichPlayer:player,share:boolean)` | 共享视野 |
| `UnitStripHeroLevel` | `fun(whichHero:unit,howManyLevels:integer):boolean` | 降低等级 |
| `UnitSuspendDecay` | `fun(whichUnit:unit,suspend:boolean)` | 暂停尸体腐烂 |
| `UnitUseItem` | `fun(whichUnit:unit,whichItem:item):boolean` | 使用物品 |
| `UnitUseItemPoint` | `fun(whichUnit:unit,whichItem:item,x:number,y:number):boolean` | 使用物品(指定坐标) |
| `UnitUseItemTarget` | `fun(whichUnit:unit,whichItem:item,target:widget):boolean` | 对单位使用物品 |
| `UnitWakeUp` | `fun(whichUnit:unit)` | 唤醒单位 |

## 使用示例

```lua
-- 直接调用 JASS 原生函数（示例）
local u = JASS.CreateUnit(JASS.Player(0), JASS.UnitId('Hblm'), 0, 0, 0)
JASS.SetUnitPosition(u, 100, 200)
```

