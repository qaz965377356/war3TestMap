# War3扩展API

- 路径: thirdparty/jass/common.lua
- 导入: local jass = require "jass.common"
- 说明: 魔兽争霸III原生API，提供游戏底层功能接口

## Agent规则

- ignore: true 表示该API已废弃或不应使用,Agent应直接跳过
- 遇到 status: deprecated 的条目时,不要参考其源码或实现
- 遇到疑问时,以源码注释为准
- 使用 SearchCodebase 或 Read 工具查看源码获取详细信息

## 架构概述

jass是魔兽争霸III原生JASS函数的Lua封装,提供:
- 所有原生JASS函数的直接映射
- 基础类型定义(handle, unit, player等)
- 常量定义(玩家颜色、种族、攻击类型等)
- 底层游戏操作接口

jass是最底层API,优先使用xmapi或lapi

## 类型约定

| 类型 | 继承 | 说明 |
|---|---|---|
| code | function | 代码类型 |
| handle | handle | 句柄基础类型 |
| agent | agent | 代理类型 |
| event | event | 事件类型 |
| player | player | 玩家类型 |
| widget | widget:handle | 控件基础类型 |
| unit | unit:widget | 单位类型 |
| destructable | destructable:widget | 可破坏物类型 |
| item | item:widget | 物品类型 |
| ability | ability | 技能类型 |
| buff | buff | 增益效果类型 |
| force | force | 玩家组类型 |
| group | group | 单位组类型 |
| trigger | trigger:handle | 触发器类型 |
| triggercondition | triggercondition | 触发器条件类型 |
| triggeraction | triggeraction | 触发器动作类型 |
| timer | timer | 计时器类型 |
| location | location | 位置类型 |
| region | region | 区域类型 |
| rect | rect | 矩形区域类型 |
| boolexpr | boolexpr | 布尔表达式类型 |
| sound | sound:handle | 声音类型 |
| conditionfunc | conditionfunc | 条件函数类型 |
| filterfunc | filterfunc:boolexpr | 过滤函数类型 |
| unitpool | unitpool | 单位池类型 |
| itempool | itempool | 物品池类型 |
| race | race | 种族类型 |
| alliancetype | alliancetype | 联盟类型 |
| racepreference | racepreference | 种族偏好类型 |
| gamestate | gamestate | 游戏状态类型 |
| igamestate | igamestate | 整数游戏状态类型 |
| fgamestate | fgamestate:gamestate | 浮点游戏状态类型 |
| playerstate | playerstate | 玩家状态类型 |
| playerscore | playerscore | 玩家得分类型 |
| playergameresult | playergameresult | 玩家游戏结果类型 |
| unitstate | unitstate | 单位状态类型 |
| aidifficulty | aidifficulty | AI难度类型 |
| eventid | eventid | 事件ID类型 |
| gameevent | gameevent | 游戏事件类型 |
| playerevent | playerevent | 玩家事件类型 |
| playerunitevent | playerunitevent | 玩家单位事件类型 |
| unitevent | unitevent | 单位事件类型 |
| limitop | limitop | 限制操作类型 |
| widgetevent | widgetevent | 控件事件类型 |
| dialogevent | dialogevent | 对话框事件类型 |
| unittype | unittype | 单位类型枚举 |
| gamespeed | gamespeed | 游戏速度类型 |
| gamedifficulty | gamedifficulty | 游戏难度类型 |
| gametype | gametype | 游戏类型 |
| mapflag | mapflag | 地图标记类型 |
| mapvisibility | mapvisibility | 地图可见性类型 |
| mapsetting | mapsetting | 地图设置类型 |
| mapdensity | mapdensity | 地图密度类型 |
| mapcontrol | mapcontrol | 地图控制类型 |
| minimapicon | minimapicon | 小地图图标类型 |
| playerslotstate | playerslotstate | 玩家槽位状态类型 |
| volumegroup | volumegroup | 音量组类型 |
| camerafield | camerafield | 镜头字段类型 |
| camerasetup | camerasetup | 镜头设置类型 |
| playercolor | playercolor | 玩家颜色类型 |
| placement | placement | 放置类型 |
| startlocprio | startlocprio | 起始位置优先级类型 |
| raritycontrol | raritycontrol | 稀有度控制类型 |
| blendmode | blendmode | 混合模式类型 |
| texmapflags | texmapflags | 纹理映射标志类型 |
| effect | effect:widget | 特效类型 |
| effecttype | effecttype | 特效类型枚举 |
| weathereffect | weathereffect | 天气效果类型 |
| terraindeformation | terraindeformation | 地形变形类型 |
| fogstate | fogstate | 迷雾状态类型 |
| fogmodifier | fogmodifier | 迷雾修改器类型 |
| dialog | dialog | 对话框类型 |
| button | button | 按钮类型 |
| quest | quest | 任务类型 |
| questitem | questitem | 任务项目类型 |
| defeatcondition | defeatcondition | 失败条件类型 |
| timerdialog | timerdialog | 计时器对话框类型 |
| leaderboard | leaderboard | 排行榜类型 |
| multiboard | multiboard | 多面板类型 |
| multiboarditem | multiboarditem | 多面板项类型 |
| trackable | trackable | 可追踪对象类型 |
| gamecache | gamecache | 游戏缓存类型 |
| version | version | 版本类型 |
| itemtype | itemtype | 物品类型枚举 |
| texttag | texttag | 文本标签类型 |
| attacktype | attacktype:handle | 攻击类型 |
| damagetype | damagetype:handle | 伤害类型 |
| weapontype | weapontype:handle | 武器类型 |
| soundtype | soundtype:handle | 声音类型枚举 |
| lightning | lightning | 闪电效果类型 |
| pathingtype | pathingtype | 路径类型 |
| mousebuttontype | mousebuttontype | 鼠标按钮类型 |
| animtype | animtype | 动画类型 |
| subanimtype | subanimtype | 子动画类型 |
| image | image | 图像类型 |
| ubersplat | ubersplat | 贴花类型 |
| hashtable | hashtable | 哈希表类型 |
| framehandle | framehandle | 框架句柄类型 |
| originframetype | originframetype | 原始框架类型 |
| framepointtype | framepointtype | 框架点类型 |
| textaligntype | textaligntype | 文本对齐类型 |
| frameeventtype | frameeventtype | 框架事件类型 |
| oskeytype | oskeytype | 系统按键类型 |
| abilityintegerfield | abilityintegerfield | 技能整数字段类型 |
| abilityrealfield | abilityrealfield | 技能实数字段类型 |
| abilitybooleanfield | abilitybooleanfield | 技能布尔字段类型 |
| abilitystringfield | abilitystringfield | 技能字符串字段类型 |
| abilityintegerlevelfield | abilityintegerlevelfield | 技能等级整数字段类型 |
| abilityreallevelfield | abilityreallevelfield | 技能等级实数字段类型 |
| abilitybooleanlevelfield | abilitybooleanlevelfield | 技能等级布尔字段类型 |
| abilitystringlevelfield | abilitystringlevelfield | 技能等级字符串字段类型 |
| abilityintegerlevelarrayfield | abilityintegerlevelarrayfield | 技能等级数组整数字段类型 |
| abilityreallevelarrayfield | abilityreallevelarrayfield | 技能等级数组实数字段类型 |
| abilitybooleanlevelarrayfield | abilitybooleanlevelarrayfield | 技能等级数组布尔字段类型 |
| abilitystringlevelarrayfield | abilitystringlevelarrayfield | 技能等级数组字符串字段类型 |
| unitintegerfield | unitintegerfield | 单位整数字段类型 |
| unitrealfield | unitrealfield | 单位实数字段类型 |
| unitbooleanfield | unitbooleanfield | 单位布尔字段类型 |
| unitstringfield | unitstringfield | 单位字符串字段类型 |
| unitweaponintegerfield | unitweaponintegerfield | 单位武器整数字段类型 |
| unitweaponrealfield | unitweaponrealfield | 单位武器实数字段类型 |
| unitweaponbooleanfield | unitweaponbooleanfield | 单位武器布尔字段类型 |
| unitweaponstringfield | unitweaponstringfield | 单位武器字符串字段类型 |
| itemintegerfield | itemintegerfield | 物品整数字段类型 |
| itemrealfield | itemrealfield | 物品实数字段类型 |
| itembooleanfield | itembooleanfield | 物品布尔字段类型 |
| itemstringfield | itemstringfield | 物品字符串字段类型 |
| movetype | movetype | 移动类型 |
| targetflag | targetflag | 目标标志类型 |
| armortype | armortype | 护甲类型 |
| heroattribute | heroattribute | 英雄属性类型 |
| defensetype | defensetype | 防御类型 |
| regentype | regentype | 恢复类型 |
| unitcategory | unitcategory | 单位类别类型 |
| pathingflag | pathingflag | 路径标志类型 |
| commandbuttoneffect | commandbuttoneffect | 命令按钮效果类型 |
| JASS | JASS | JASS原生函数库，提供魔兽争霸III所有原生JASS函数接口 |

## 基础常量

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| JASS_MAX_ARRAY_SIZE | integer | _8192 | JASS最大数组大小 |

## 玩家常量

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| PLAYER_NEUTRAL_PASSIVE | integer | _GetPlayerNeutralPassive() | 中立被动玩家 |
| PLAYER_NEUTRAL_AGGRESSIVE | integer | _GetPlayerNeutralAggressive() | 中立敌对玩家 |
| PLAYER_COLOR_RED | playercolor | _ConvertPlayerColor(0) | 玩家颜色-红色 |
| PLAYER_COLOR_BLUE | playercolor | _ConvertPlayerColor(1) | 玩家颜色-蓝色 |
| PLAYER_COLOR_CYAN | playercolor | _ConvertPlayerColor(2) | 玩家颜色-青色 |
| PLAYER_COLOR_PURPLE | playercolor | _ConvertPlayerColor(3) | 玩家颜色-紫色 |
| PLAYER_COLOR_YELLOW | playercolor | _ConvertPlayerColor(4) | 玩家颜色-黄色 |
| PLAYER_COLOR_ORANGE | playercolor | _ConvertPlayerColor(5) | 玩家颜色-橙色 |
| PLAYER_COLOR_GREEN | playercolor | _ConvertPlayerColor(6) | 玩家颜色-绿色 |
| PLAYER_COLOR_PINK | playercolor | _ConvertPlayerColor(7) | 玩家颜色-粉色 |
| PLAYER_COLOR_LIGHT_GRAY | playercolor | _ConvertPlayerColor(8) | 玩家颜色-浅灰色 |
| PLAYER_COLOR_LIGHT_BLUE | playercolor | _ConvertPlayerColor(9) | 玩家颜色-浅蓝色 |
| PLAYER_COLOR_AQUA | playercolor | _ConvertPlayerColor(10) | 玩家颜色-水绿色 |
| PLAYER_COLOR_BROWN | playercolor | _ConvertPlayerColor(11) | 玩家颜色-棕色 |
| PLAYER_COLOR_MAROON | playercolor | _ConvertPlayerColor(12) | 玩家颜色-栗色 |
| PLAYER_COLOR_NAVY | playercolor | _ConvertPlayerColor(13) | 玩家颜色-海军蓝 |
| PLAYER_COLOR_TURQUOISE | playercolor | _ConvertPlayerColor(14) | 玩家颜色-绿松石色 |
| PLAYER_COLOR_VIOLET | playercolor | _ConvertPlayerColor(15) | 玩家颜色-紫罗兰色 |
| PLAYER_COLOR_WHEAT | playercolor | _ConvertPlayerColor(16) | 玩家颜色-小麦色 |
| PLAYER_COLOR_PEACH | playercolor | _ConvertPlayerColor(17) | 玩家颜色-桃色 |
| PLAYER_COLOR_MINT | playercolor | _ConvertPlayerColor(18) | 玩家颜色-薄荷色 |
| PLAYER_COLOR_LAVENDER | playercolor | _ConvertPlayerColor(19) | 玩家颜色-薰衣草色 |
| PLAYER_COLOR_COAL | playercolor | _ConvertPlayerColor(20) | 玩家颜色-煤黑色 |
| PLAYER_COLOR_SNOW | playercolor | _ConvertPlayerColor(21) | 玩家颜色-雪白色 |
| PLAYER_COLOR_EMERALD | playercolor | _ConvertPlayerColor(22) | 玩家颜色-翠绿色 |
| PLAYER_COLOR_PEANUT | playercolor | _ConvertPlayerColor(23) | 玩家颜色-花生色 |

## 种族与联盟

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| RACE_HUMAN | race | _ConvertRace(1) | 种族-人类 |
| RACE_ORC | race | _ConvertRace(2) | 种族-兽人 |
| RACE_UNDEAD | race | _ConvertRace(3) | 种族-亡灵 |
| RACE_NIGHTELF | race | _ConvertRace(4) | 种族-暗夜精灵 |
| RACE_DEMON | race | _ConvertRace(5) | 种族-恶魔 |
| RACE_OTHER | race | _ConvertRace(7) | 种族-其他 |
| ALLIANCE_PASSIVE | alliancetype | _ConvertAllianceType(0) | 联盟类型-被动 |
| ALLIANCE_HELP_REQUEST | alliancetype | _ConvertAllianceType(1) | 联盟类型-帮助请求 |
| ALLIANCE_HELP_RESPONSE | alliancetype | _ConvertAllianceType(2) | 联盟类型-帮助响应 |
| ALLIANCE_SHARED_XP | alliancetype | _ConvertAllianceType(3) | 联盟类型-共享经验 |
| ALLIANCE_SHARED_SPELLS | alliancetype | _ConvertAllianceType(4) | 联盟类型-共享技能 |
| ALLIANCE_SHARED_VISION | alliancetype | _ConvertAllianceType(5) | 联盟类型-共享视野 |
| ALLIANCE_SHARED_CONTROL | alliancetype | _ConvertAllianceType(6) | 联盟类型-共享控制 |
| ALLIANCE_SHARED_ADVANCED_CONTROL | alliancetype | _ConvertAllianceType(7) | 联盟类型-共享高级控制 |
| ALLIANCE_RESCUABLE | alliancetype | _ConvertAllianceType(8) | 联盟类型-可救援 |
| ALLIANCE_SHARED_VISION_FORCED | alliancetype | _ConvertAllianceType(9) | 联盟类型-强制共享视野 |
| RACE_PREF_HUMAN | racepreference | _ConvertRacePref(1) | 种族偏好-人类 |
| RACE_PREF_ORC | racepreference | _ConvertRacePref(2) | 种族偏好-兽人 |
| RACE_PREF_NIGHTELF | racepreference | _ConvertRacePref(4) | 种族偏好-暗夜精灵 |
| RACE_PREF_UNDEAD | racepreference | _ConvertRacePref(8) | 种族偏好-亡灵 |
| RACE_PREF_DEMON | racepreference | _ConvertRacePref(16) | 种族偏好-恶魔 |
| RACE_PREF_RANDOM | racepreference | _ConvertRacePref(32) | 种族偏好-随机 |
| RACE_PREF_USER_SELECTABLE | racepreference | _ConvertRacePref(64) | 种族偏好-用户可选 |

## 游戏结果与版本

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| PLAYER_GAME_RESULT_VICTORY | playergameresult | _ConvertPlayerGameResult(0) | 玩家游戏结果-胜利 |
| PLAYER_GAME_RESULT_DEFEAT | playergameresult | _ConvertPlayerGameResult(1) | 玩家游戏结果-失败 |
| PLAYER_GAME_RESULT_TIE | playergameresult | _ConvertPlayerGameResult(2) | 玩家游戏结果-平局 |
| PLAYER_GAME_RESULT_NEUTRAL | playergameresult | _ConvertPlayerGameResult(3) | 玩家游戏结果-中立 |
| VERSION_REIGN_OF_CHAOS | version | _ConvertVersion(0) | 游戏版本-混乱之治 |
| VERSION_FROZEN_THRONE | version | _ConvertVersion(1) | 游戏版本-冰封王座 |

## 战斗系统

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| ATTACK_TYPE_NORMAL | attacktype | _ConvertAttackType(0) | 攻击类型-普通 |
| ATTACK_TYPE_MELEE | attacktype | _ConvertAttackType(1) | 攻击类型-近战 |
| ATTACK_TYPE_PIERCE | attacktype | _ConvertAttackType(2) | 攻击类型-穿刺 |
| ATTACK_TYPE_SIEGE | attacktype | _ConvertAttackType(3) | 攻击类型-攻城 |
| ATTACK_TYPE_MAGIC | attacktype | _ConvertAttackType(4) | 攻击类型-魔法 |
| ATTACK_TYPE_CHAOS | attacktype | _ConvertAttackType(5) | 攻击类型-混乱 |
| ATTACK_TYPE_HERO | attacktype | _ConvertAttackType(6) | 攻击类型-英雄 |
| DAMAGE_TYPE_UNKNOWN | damagetype | _ConvertDamageType(0) | 伤害类型-未知 |
| DAMAGE_TYPE_NORMAL | damagetype | _ConvertDamageType(4) | 伤害类型-普通 |
| DAMAGE_TYPE_ENHANCED | damagetype | _ConvertDamageType(5) | 伤害类型-增强 |
| DAMAGE_TYPE_FIRE | damagetype | _ConvertDamageType(8) | 伤害类型-火焰 |
| DAMAGE_TYPE_COLD | damagetype | _ConvertDamageType(9) | 伤害类型-冰霜 |
| DAMAGE_TYPE_LIGHTNING | damagetype | _ConvertDamageType(10) | 伤害类型-闪电 |
| DAMAGE_TYPE_POISON | damagetype | _ConvertDamageType(11) | 伤害类型-毒素 |
| DAMAGE_TYPE_DISEASE | damagetype | _ConvertDamageType(12) | 伤害类型-疾病 |
| DAMAGE_TYPE_DIVINE | damagetype | _ConvertDamageType(13) | 伤害类型-神圣 |
| DAMAGE_TYPE_MAGIC | damagetype | _ConvertDamageType(14) | 伤害类型-魔法 |
| DAMAGE_TYPE_SONIC | damagetype | _ConvertDamageType(15) | 伤害类型-声波 |
| DAMAGE_TYPE_ACID | damagetype | _ConvertDamageType(16) | 伤害类型-酸性 |
| DAMAGE_TYPE_FORCE | damagetype | _ConvertDamageType(17) | 伤害类型-力量 |
| DAMAGE_TYPE_DEATH | damagetype | _ConvertDamageType(18) | 伤害类型-死亡 |
| DAMAGE_TYPE_MIND | damagetype | _ConvertDamageType(19) | 伤害类型-精神 |
| DAMAGE_TYPE_PLANT | damagetype | _ConvertDamageType(20) | 伤害类型-植物 |
| DAMAGE_TYPE_DEFENSIVE | damagetype | _ConvertDamageType(21) | 伤害类型-防御 |
| DAMAGE_TYPE_DEMOLITION | damagetype | _ConvertDamageType(22) | 伤害类型-破坏 |
| DAMAGE_TYPE_SLOW_POISON | damagetype | _ConvertDamageType(23) | 伤害类型-慢性毒素 |
| DAMAGE_TYPE_SPIRIT_LINK | damagetype | _ConvertDamageType(24) | 伤害类型-灵魂链接 |
| DAMAGE_TYPE_SHADOW_STRIKE | damagetype | _ConvertDamageType(25) | 伤害类型-暗影突袭 |
| DAMAGE_TYPE_UNIVERSAL | damagetype | _ConvertDamageType(26) | 伤害类型-通用 |
| WEAPON_TYPE_WHOKNOWS | weapontype | _ConvertWeaponType(0) | 武器类型-未知 |
| WEAPON_TYPE_METAL_LIGHT_CHOP | weapontype | _ConvertWeaponType(1) | 武器类型-金属轻砍 |
| WEAPON_TYPE_CLAW_HEAVY_SLICE | weapontype | _ConvertWeaponType(21) | 武器类型-爪子重切 |
| WEAPON_TYPE_AXE_MEDIUM_CHOP | weapontype | _ConvertWeaponType(22) | 武器类型-斧头中砍 |
| WEAPON_TYPE_ROCK_HEAVY_BASH | weapontype | _ConvertWeaponType(23) | 武器类型-岩石重击 |

## 路径与种族偏好

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| PATHING_TYPE_ANY | pathingtype | _ConvertPathingType(0) | 路径类型-任意 |
| PATHING_TYPE_WALKABILITY | pathingtype | _ConvertPathingType(1) | 路径类型-可通行 |
| PATHING_TYPE_FLYABILITY | pathingtype | _ConvertPathingType(2) | 路径类型-可飞行 |
| PATHING_TYPE_BUILDABILITY | pathingtype | _ConvertPathingType(3) | 路径类型-可建造 |
| PATHING_TYPE_PEONHARVESTPATHING | pathingtype | _ConvertPathingType(4) | 路径类型-矿工采集路径 |
| PATHING_TYPE_BLIGHTPATHING | pathingtype | _ConvertPathingType(5) | 路径类型-荒地路径 |
| PATHING_TYPE_FLOATABILITY | pathingtype | _ConvertPathingType(6) | 路径类型-漂浮能力 |
| PATHING_TYPE_AMPHIBIOUSPATHING | pathingtype | _ConvertPathingType(7) | 路径类型-两栖路径 |

## 地图设置

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| MAP_CONTROL_USER | mapcontrol | _ConvertMapControl(0) | 地图控制-玩家 |
| MAP_CONTROL_COMPUTER | mapcontrol | _ConvertMapControl(1) | 地图控制-电脑 |
| MAP_CONTROL_RESCUABLE | mapcontrol | _ConvertMapControl(2) | 地图控制-可救援 |
| MAP_CONTROL_NEUTRAL | mapcontrol | _ConvertMapControl(3) | 地图控制-中立 |
| MAP_CONTROL_CREEP | mapcontrol | _ConvertMapControl(4) | 地图控制-野怪 |
| MAP_CONTROL_NONE | mapcontrol | _ConvertMapControl(5) | 地图控制-无 |
| MAP_FOG_HIDE_TERRAIN | mapflag | _ConvertMapFlag(1) | 地图标记-隐藏地形 |
| MAP_FOG_MAP_EXPLORED | mapflag | _ConvertMapFlag(2) | 地图标记-地图已探索 |
| MAP_FOG_ALWAYS_VISIBLE | mapflag | _ConvertMapFlag(4) | 地图标记-始终可见 |
| MAP_USE_HANDICAPS | mapflag | _ConvertMapFlag(8) | 地图标记-使用让步 |
| MAP_OBSERVERS_ON_DEATH | mapflag | _ConvertMapFlag(32) | 地图标记-死亡观察者 |
| MAP_FIXED_COLORS | mapflag | _ConvertMapFlag(128) | 地图标记-固定颜色 |
| MAP_LOCK_RESOURCE_TRADING | mapflag | _ConvertMapFlag(256) | 地图标记-锁定资源交易 |
| MAP_RESOURCE_TRADING_ALLIES_ONLY | mapflag | _ConvertMapFlag(512) | 地图标记-仅盟友资源交易 |
| MAP_LOCK_ALLIANCE_CHANGES | mapflag | _ConvertMapFlag(1024) | 地图标记-锁定联盟变更 |
| MAP_ALLIANCE_CHANGES_HIDDEN | mapflag | _ConvertMapFlag(2048) | 地图标记-隐藏联盟变更 |
| MAP_CHEATS_HIDDEN | mapflag | _ConvertMapFlag(8192) | 地图标记-隐藏作弊 |
| MAP_LOCK_SPEED | mapflag | _ConvertMapFlag(8192*2) | 地图标记-锁定速度 |
| MAP_LOCK_RANDOM_SEED | mapflag | _ConvertMapFlag(8192*4) | 地图标记-锁定随机种子 |
| MAP_SHARED_ADVANCED_CONTROL | mapflag | _ConvertMapFlag(8192*8) | 地图标记-共享高级控制 |
| MAP_RANDOM_HERO | mapflag | _ConvertMapFlag(8192*16) | 地图标记-随机英雄 |
| MAP_RANDOM_RACES | mapflag | _ConvertMapFlag(8192*32) | 地图标记-随机种族 |
| MAP_PLACEMENT_RANDOM | placement | _ConvertPlacement(0) | 放置类型-随机 |
| MAP_PLACEMENT_FIXED | placement | _ConvertPlacement(1) | 放置类型-固定 |
| MAP_PLACEMENT_USE_MAP_SETTINGS | placement | _ConvertPlacement(2) | 放置类型-使用地图设置 |
| MAP_PLACEMENT_TEAMS_TOGETHER | placement | _ConvertPlacement(3) | 放置类型-队伍在一起 |
| MAP_LOC_PRIO_LOW | startlocprio | _ConvertStartLocPrio(0) | 起始位置优先级-低 |
| MAP_LOC_PRIO_HIGH | startlocprio | _ConvertStartLocPrio(1) | 起始位置优先级-高 |
| MAP_LOC_PRIO_NOT | startlocprio | _ConvertStartLocPrio(2) | 起始位置优先级-无 |
| MAP_DENSITY_NONE | mapdensity | _ConvertMapDensity(0) | 地图密度-无 |
| MAP_DENSITY_LIGHT | mapdensity | _ConvertMapDensity(1) | 地图密度-轻 |
| MAP_DENSITY_MEDIUM | mapdensity | _ConvertMapDensity(2) | 地图密度-中 |
| MAP_DENSITY_HEAVY | mapdensity | _ConvertMapDensity(3) | 地图密度-重 |
| MAP_DIFFICULTY_EASY | gamedifficulty | _ConvertGameDifficulty(0) | 地图难度-简单 |
| MAP_DIFFICULTY_NORMAL | gamedifficulty | _ConvertGameDifficulty(1) | 地图难度-普通 |
| MAP_DIFFICULTY_HARD | gamedifficulty | _ConvertGameDifficulty(2) | 地图难度-困难 |
| MAP_DIFFICULTY_INSANE | gamedifficulty | _ConvertGameDifficulty(3) | 地图难度-疯狂 |
| MAP_SPEED_SLOWEST | gamespeed | _ConvertGameSpeed(0) | 地图速度-最慢 |
| MAP_SPEED_SLOW | gamespeed | _ConvertGameSpeed(1) | 地图速度-慢 |
| MAP_SPEED_NORMAL | gamespeed | _ConvertGameSpeed(2) | 地图速度-正常 |
| MAP_SPEED_FAST | gamespeed | _ConvertGameSpeed(3) | 地图速度-快 |
| MAP_SPEED_FASTEST | gamespeed | _ConvertGameSpeed(4) | 地图速度-最快 |

## 游戏状态

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| GAME_STATE_DIVINE_INTERVENTION | igamestate | _ConvertIGameState(0) | 游戏状态-神干预 |
| GAME_STATE_DISCONNECTED | igamestate | _ConvertIGameState(1) | 游戏状态-已断开 |
| GAME_STATE_TIME_OF_DAY | fgamestate | _ConvertFGameState(2) | 游戏状态-时间 |

## 玩家状态

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| PLAYER_STATE_GAME_RESULT | playerstate | _ConvertPlayerState(0) | 玩家状态-游戏结果 |
| PLAYER_STATE_RESOURCE_GOLD | playerstate | _ConvertPlayerState(1) | 玩家状态-当前资源等级 |
| PLAYER_STATE_RESOURCE_LUMBER | playerstate | _ConvertPlayerState(2) | 玩家状态-木材资源 |
| PLAYER_STATE_RESOURCE_HERO_TOKENS | playerstate | _ConvertPlayerState(3) | 玩家状态-英雄令牌资源 |
| PLAYER_STATE_RESOURCE_FOOD_CAP | playerstate | _ConvertPlayerState(4) | 玩家状态-食物上限 |
| PLAYER_STATE_RESOURCE_FOOD_USED | playerstate | _ConvertPlayerState(5) | 玩家状态-已用食物 |
| PLAYER_STATE_FOOD_CAP_CEILING | playerstate | _ConvertPlayerState(6) | 玩家状态-食物上限上限 |
| PLAYER_STATE_GIVES_BOUNTY | playerstate | _ConvertPlayerState(7) | 玩家状态-给予赏金 |
| PLAYER_STATE_ALLIED_VICTORY | playerstate | _ConvertPlayerState(8) | 玩家状态-联盟胜利 |
| PLAYER_STATE_PLACED | playerstate | _ConvertPlayerState(9) | 玩家状态-已放置 |
| PLAYER_STATE_OBSERVER_ON_DEATH | playerstate | _ConvertPlayerState(10) | 玩家状态-死亡观察者 |
| PLAYER_STATE_OBSERVER | playerstate | _ConvertPlayerState(11) | 玩家状态-观察者 |
| PLAYER_STATE_UNFOLLOWABLE | playerstate | _ConvertPlayerState(12) | 玩家状态-不可跟随 |
| PLAYER_STATE_GOLD_UPKEEP_RATE | playerstate | _ConvertPlayerState(13) | 玩家状态-金币税率 |
| PLAYER_STATE_LUMBER_UPKEEP_RATE | playerstate | _ConvertPlayerState(14) | 玩家状态-木材税率 |
| PLAYER_STATE_GOLD_GATHERED | playerstate | _ConvertPlayerState(15) | 玩家状态-已收集金币 |
| PLAYER_STATE_LUMBER_GATHERED | playerstate | _ConvertPlayerState(16) | 玩家状态-已收集木材 |
| PLAYER_STATE_NO_CREEP_SLEEP | playerstate | _ConvertPlayerState(25) | 玩家状态-野怪不睡眠 |

## 单位状态

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| UNIT_STATE_LIFE | unitstate | _ConvertUnitState(0) | 单位状态-生命值 |
| UNIT_STATE_MAX_LIFE | unitstate | _ConvertUnitState(1) | 单位状态-最大生命值 |
| UNIT_STATE_MANA | unitstate | _ConvertUnitState(2) | 单位状态-魔法值 |
| UNIT_STATE_MAX_MANA | unitstate | _ConvertUnitState(3) | 单位状态-最大魔法值 |

## AI系统

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| AI_DIFFICULTY_NEWBIE | aidifficulty | _ConvertAIDifficulty(0) | AI难度-新手 |
| AI_DIFFICULTY_NORMAL | aidifficulty | _ConvertAIDifficulty(1) | AI难度-普通 |
| AI_DIFFICULTY_INSANE | aidifficulty | _ConvertAIDifficulty(2) | AI难度-疯狂 |

## 玩家得分

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| PLAYER_SCORE_UNITS_TRAINED | playerscore | _ConvertPlayerScore(0) | 玩家得分-训练单位数 |
| PLAYER_SCORE_UNITS_KILLED | playerscore | _ConvertPlayerScore(1) | 玩家得分-击杀单位数 |
| PLAYER_SCORE_STRUCT_BUILT | playerscore | _ConvertPlayerScore(2) | 玩家得分-建造建筑数 |
| PLAYER_SCORE_STRUCT_RAZED | playerscore | _ConvertPlayerScore(3) | 玩家得分-摧毁建筑数 |
| PLAYER_SCORE_TECH_PERCENT | playerscore | _ConvertPlayerScore(4) | 玩家得分-科技百分比 |
| PLAYER_SCORE_FOOD_MAXPROD | playerscore | _ConvertPlayerScore(5) | 玩家得分-最大食物产量 |
| PLAYER_SCORE_FOOD_MAXUSED | playerscore | _ConvertPlayerScore(6) | 玩家得分-最大食物使用 |
| PLAYER_SCORE_HEROES_KILLED | playerscore | _ConvertPlayerScore(7) | 玩家得分-击杀英雄数 |
| PLAYER_SCORE_ITEMS_GAINED | playerscore | _ConvertPlayerScore(8) | 玩家得分-获得物品数 |
| PLAYER_SCORE_MERCS_HIRED | playerscore | _ConvertPlayerScore(9) | 玩家得分-雇佣佣兵数 |
| PLAYER_SCORE_GOLD_MINED_TOTAL | playerscore | _ConvertPlayerScore(10) | 玩家得分-黄金采集总量 |
| PLAYER_SCORE_GOLD_MINED_UPKEEP | playerscore | _ConvertPlayerScore(11) | 玩家得分-维护费黄金采集 |
| PLAYER_SCORE_GOLD_LOST_UPKEEP | playerscore | _ConvertPlayerScore(12) | 玩家得分-维护费黄金损失 |
| PLAYER_SCORE_GOLD_LOST_TAX | playerscore | _ConvertPlayerScore(13) | 玩家得分-税收黄金损失 |
| PLAYER_SCORE_GOLD_GIVEN | playerscore | _ConvertPlayerScore(14) | 玩家得分-给予黄金 |
| PLAYER_SCORE_GOLD_RECEIVED | playerscore | _ConvertPlayerScore(15) | 玩家得分-接收黄金 |
| PLAYER_SCORE_LUMBER_TOTAL | playerscore | _ConvertPlayerScore(16) | 玩家得分-木材总量 |
| PLAYER_SCORE_LUMBER_LOST_UPKEEP | playerscore | _ConvertPlayerScore(17) | 玩家得分-维护费木材损失 |
| PLAYER_SCORE_LUMBER_LOST_TAX | playerscore | _ConvertPlayerScore(18) | 玩家得分-税收木材损失 |
| PLAYER_SCORE_LUMBER_GIVEN | playerscore | _ConvertPlayerScore(19) | 玩家得分-给予木材 |
| PLAYER_SCORE_LUMBER_RECEIVED | playerscore | _ConvertPlayerScore(20) | 玩家得分-接收木材 |
| PLAYER_SCORE_UNIT_TOTAL | playerscore | _ConvertPlayerScore(21) | 玩家得分-单位总数 |
| PLAYER_SCORE_HERO_TOTAL | playerscore | _ConvertPlayerScore(22) | 玩家得分-英雄总数 |
| PLAYER_SCORE_RESOURCE_TOTAL | playerscore | _ConvertPlayerScore(23) | 玩家得分-资源总量 |
| PLAYER_SCORE_TOTAL | playerscore | _ConvertPlayerScore(24) | 玩家得分-总分 |

## 事件ID

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| EVENT_GAME_VICTORY | gameevent | _ConvertGameEvent(0) | 游戏事件-胜利 |
| EVENT_GAME_END_LEVEL | gameevent | _ConvertGameEvent(1) | 游戏事件-关卡结束 |
| EVENT_GAME_VARIABLE_LIMIT | gameevent | _ConvertGameEvent(2) | 游戏事件-变量限制 |
| EVENT_GAME_STATE_LIMIT | gameevent | _ConvertGameEvent(3) | 游戏事件-状态限制 |
| EVENT_GAME_TIMER_EXPIRED | gameevent | _ConvertGameEvent(4) | 游戏事件-计时器过期 |
| EVENT_GAME_ENTER_REGION | gameevent | _ConvertGameEvent(5) | 游戏事件-进入区域 |
| EVENT_GAME_LEAVE_REGION | gameevent | _ConvertGameEvent(6) | 游戏事件-离开区域 |
| EVENT_GAME_TRACKABLE_HIT | gameevent | _ConvertGameEvent(7) | 游戏事件-可追踪对象被点击 |
| EVENT_GAME_TRACKABLE_TRACK | gameevent | _ConvertGameEvent(8) | 游戏事件-可追踪对象被追踪 |
| EVENT_GAME_SHOW_SKILL | gameevent | _ConvertGameEvent(9) | 游戏事件-显示技能 |
| EVENT_GAME_BUILD_SUBMENU | gameevent | _ConvertGameEvent(10) | 游戏事件-建造子菜单 |
| EVENT_PLAYER_STATE_LIMIT | playerevent | _ConvertPlayerEvent(11) | 玩家事件-状态限制 |
| EVENT_PLAYER_ALLIANCE_CHANGED | playerevent | _ConvertPlayerEvent(12) | 玩家事件-联盟改变 |
| EVENT_PLAYER_DEFEAT | playerevent | _ConvertPlayerEvent(13) | 玩家事件-失败 |
| EVENT_PLAYER_VICTORY | playerevent | _ConvertPlayerEvent(14) | 玩家事件-胜利 |
| EVENT_PLAYER_LEAVE | playerevent | _ConvertPlayerEvent(15) | 玩家事件-离开 |
| EVENT_PLAYER_CHAT | playerevent | _ConvertPlayerEvent(16) | 玩家事件-聊天 |
| EVENT_PLAYER_END_CINEMATIC | playerevent | _ConvertPlayerEvent(17) | 玩家事件-结束电影 |
| EVENT_PLAYER_UNIT_ATTACKED | playerunitevent | _ConvertPlayerUnitEvent(18) | 玩家单位事件-被攻击 |
| EVENT_PLAYER_UNIT_RESCUED | playerunitevent | _ConvertPlayerUnitEvent(19) | 玩家单位事件-被救援 |
| EVENT_PLAYER_UNIT_DEATH | playerunitevent | _ConvertPlayerUnitEvent(20) | 玩家单位事件-死亡 |
| EVENT_PLAYER_UNIT_DECAY | playerunitevent | _ConvertPlayerUnitEvent(21) | 玩家单位事件-开始腐烂 |
| EVENT_PLAYER_UNIT_DETECTED | playerunitevent | _ConvertPlayerUnitEvent(22) | 玩家单位事件-被发现 |
| EVENT_PLAYER_UNIT_HIDDEN | playerunitevent | _ConvertPlayerUnitEvent(23) | 玩家单位事件-隐藏 |
| EVENT_PLAYER_UNIT_SELECTED | playerunitevent | _ConvertPlayerUnitEvent(24) | 玩家单位事件-被选中 |
| EVENT_PLAYER_UNIT_DESELECTED | playerunitevent | _ConvertPlayerUnitEvent(25) | 玩家单位事件-取消选中 |
| EVENT_PLAYER_UNIT_CONSTRUCT_START | playerunitevent | _ConvertPlayerUnitEvent(26) | 玩家单位事件-开始建造 |
| EVENT_PLAYER_UNIT_CONSTRUCT_CANCEL | playerunitevent | _ConvertPlayerUnitEvent(27) | 玩家单位事件-取消建造 |
| EVENT_PLAYER_UNIT_CONSTRUCT_FINISH | playerunitevent | _ConvertPlayerUnitEvent(28) | 玩家单位事件-完成建造 |
| EVENT_PLAYER_UNIT_UPGRADE_START | playerunitevent | _ConvertPlayerUnitEvent(29) | 玩家单位事件-开始升级 |
| EVENT_PLAYER_UNIT_UPGRADE_CANCEL | playerunitevent | _ConvertPlayerUnitEvent(30) | 玩家单位事件-取消升级 |
| EVENT_PLAYER_UNIT_UPGRADE_FINISH | playerunitevent | _ConvertPlayerUnitEvent(31) | 玩家单位事件-完成升级 |
| EVENT_PLAYER_UNIT_TRAIN_START | playerunitevent | _ConvertPlayerUnitEvent(32) | 玩家单位事件-开始训练 |
| EVENT_PLAYER_UNIT_TRAIN_CANCEL | playerunitevent | _ConvertPlayerUnitEvent(33) | 玩家单位事件-取消训练 |
| EVENT_PLAYER_UNIT_TRAIN_FINISH | playerunitevent | _ConvertPlayerUnitEvent(34) | 玩家单位事件-完成训练 |
| EVENT_PLAYER_UNIT_RESEARCH_START | playerunitevent | _ConvertPlayerUnitEvent(35) | 玩家单位事件-开始研究 |
| EVENT_PLAYER_UNIT_RESEARCH_CANCEL | playerunitevent | _ConvertPlayerUnitEvent(36) | 玩家单位事件-取消研究 |
| EVENT_PLAYER_UNIT_RESEARCH_FINISH | playerunitevent | _ConvertPlayerUnitEvent(37) | 玩家单位事件-完成研究 |
| EVENT_PLAYER_UNIT_ISSUED_ORDER | playerunitevent | _ConvertPlayerUnitEvent(38) | 玩家单位事件-发布命令 |
| EVENT_PLAYER_UNIT_ISSUED_POINT_ORDER | playerunitevent | _ConvertPlayerUnitEvent(39) | 玩家单位事件-发布点命令 |
| EVENT_PLAYER_UNIT_ISSUED_TARGET_ORDER | playerunitevent | _ConvertPlayerUnitEvent(40) | 玩家单位事件-发布目标命令 |
| EVENT_PLAYER_UNIT_ISSUED_UNIT_ORDER | playerunitevent | _ConvertPlayerUnitEvent(40) | 玩家单位事件-发布单位命令 |
| EVENT_PLAYER_HERO_LEVEL | playerunitevent | _ConvertPlayerUnitEvent(41) | 玩家英雄事件-升级 |
| EVENT_PLAYER_HERO_SKILL | playerunitevent | _ConvertPlayerUnitEvent(42) | 玩家英雄事件-学习技能 |
| EVENT_PLAYER_HERO_REVIVABLE | playerunitevent | _ConvertPlayerUnitEvent(43) | 玩家英雄事件-可复活 |
| EVENT_PLAYER_HERO_REVIVE_START | playerunitevent | _ConvertPlayerUnitEvent(44) | 玩家英雄事件-开始复活 |
| EVENT_PLAYER_HERO_REVIVE_CANCEL | playerunitevent | _ConvertPlayerUnitEvent(45) | 玩家英雄事件-取消复活 |
| EVENT_PLAYER_HERO_REVIVE_FINISH | playerunitevent | _ConvertPlayerUnitEvent(46) | 玩家英雄事件-完成复活 |
| EVENT_PLAYER_UNIT_SUMMON | playerunitevent | _ConvertPlayerUnitEvent(47) | 玩家单位事件-召唤 |
| EVENT_PLAYER_UNIT_DROP_ITEM | playerunitevent | _ConvertPlayerUnitEvent(48) | 玩家单位事件-丢弃物品 |
| EVENT_PLAYER_UNIT_PICKUP_ITEM | playerunitevent | _ConvertPlayerUnitEvent(49) | 玩家单位事件-拾取物品 |
| EVENT_PLAYER_UNIT_USE_ITEM | playerunitevent | _ConvertPlayerUnitEvent(50) | 玩家单位事件-使用物品 |
| EVENT_PLAYER_UNIT_LOADED | playerunitevent | _ConvertPlayerUnitEvent(51) | 玩家单位事件-装载 |
| EVENT_PLAYER_UNIT_DAMAGED | playerunitevent | _ConvertPlayerUnitEvent(308) | 玩家单位事件-受到伤害 |
| EVENT_PLAYER_UNIT_DAMAGING | playerunitevent | _ConvertPlayerUnitEvent(315) | 玩家单位事件-正在造成伤害 |
| EVENT_UNIT_DAMAGED | unitevent | _ConvertUnitEvent(52) | 单位事件-受到伤害 |
| EVENT_UNIT_DAMAGING | unitevent | _ConvertUnitEvent(314) | 单位事件-正在造成伤害 |
| EVENT_UNIT_DEATH | unitevent | _ConvertUnitEvent(53) | 单位事件-死亡 |
| EVENT_UNIT_DECAY | unitevent | _ConvertUnitEvent(54) | 单位事件-腐烂 |
| EVENT_UNIT_DETECTED | unitevent | _ConvertUnitEvent(55) | 单位事件-被发现 |
| EVENT_UNIT_HIDDEN | unitevent | _ConvertUnitEvent(56) | 单位事件-隐藏 |
| EVENT_UNIT_SELECTED | unitevent | _ConvertUnitEvent(57) | 单位事件-被选中 |
| EVENT_UNIT_DESELECTED | unitevent | _ConvertUnitEvent(58) | 单位事件-取消选中 |
| EVENT_UNIT_STATE_LIMIT | unitevent | _ConvertUnitEvent(59) | 单位事件-状态限制 |
| EVENT_UNIT_ACQUIRED_TARGET | unitevent | _ConvertUnitEvent(60) | 单位事件-获得目标 |
| EVENT_UNIT_TARGET_IN_RANGE | unitevent | _ConvertUnitEvent(61) | 单位事件-目标进入范围 |
| EVENT_UNIT_ATTACKED | unitevent | _ConvertUnitEvent(62) | 单位事件-被攻击 |
| EVENT_UNIT_RESCUED | unitevent | _ConvertUnitEvent(63) | 单位事件-被救援 |
| EVENT_UNIT_CONSTRUCT_CANCEL | unitevent | _ConvertUnitEvent(64) | 单位事件-取消建造 |
| EVENT_UNIT_CONSTRUCT_FINISH | unitevent | _ConvertUnitEvent(65) | 单位事件-完成建造 |
| EVENT_UNIT_UPGRADE_START | unitevent | _ConvertUnitEvent(66) | 单位事件-开始升级 |
| EVENT_UNIT_UPGRADE_CANCEL | unitevent | _ConvertUnitEvent(67) | 单位事件-取消升级 |
| EVENT_UNIT_UPGRADE_FINISH | unitevent | _ConvertUnitEvent(68) | 单位事件-完成升级 |
| EVENT_UNIT_TRAIN_START | unitevent | _ConvertUnitEvent(69) | 单位事件-开始训练 |
| EVENT_UNIT_TRAIN_CANCEL | unitevent | _ConvertUnitEvent(70) | 单位事件-取消训练 |
| EVENT_UNIT_TRAIN_FINISH | unitevent | _ConvertUnitEvent(71) | 单位事件-完成训练 |
| EVENT_UNIT_RESEARCH_START | unitevent | _ConvertUnitEvent(72) | 单位事件-开始研究 |
| EVENT_UNIT_RESEARCH_CANCEL | unitevent | _ConvertUnitEvent(73) | 单位事件-取消研究 |
| EVENT_UNIT_RESEARCH_FINISH | unitevent | _ConvertUnitEvent(74) | 单位事件-完成研究 |
| EVENT_UNIT_ISSUED_ORDER | unitevent | _ConvertUnitEvent(75) | 单位事件-发布命令 |
| EVENT_UNIT_ISSUED_POINT_ORDER | unitevent | _ConvertUnitEvent(76) | 单位事件-发布点命令 |
| EVENT_UNIT_ISSUED_TARGET_ORDER | unitevent | _ConvertUnitEvent(77) | 单位事件-发布目标命令 |
| EVENT_UNIT_HERO_LEVEL | unitevent | _ConvertUnitEvent(78) | 单位英雄事件-升级 |
| EVENT_UNIT_HERO_SKILL | unitevent | _ConvertUnitEvent(79) | 单位英雄事件-学习技能 |
| EVENT_UNIT_HERO_REVIVABLE | unitevent | _ConvertUnitEvent(80) | 单位英雄事件-可复活 |
| EVENT_UNIT_HERO_REVIVE_START | unitevent | _ConvertUnitEvent(81) | 单位英雄事件-开始复活 |
| EVENT_UNIT_HERO_REVIVE_CANCEL | unitevent | _ConvertUnitEvent(82) | 单位英雄事件-取消复活 |
| EVENT_UNIT_HERO_REVIVE_FINISH | unitevent | _ConvertUnitEvent(83) | 单位英雄事件-完成复活 |
| EVENT_UNIT_SUMMON | unitevent | _ConvertUnitEvent(84) | 单位事件-召唤 |
| EVENT_UNIT_DROP_ITEM | unitevent | _ConvertUnitEvent(85) | 单位事件-丢弃物品 |
| EVENT_UNIT_PICKUP_ITEM | unitevent | _ConvertUnitEvent(86) | 单位事件-拾取物品 |
| EVENT_UNIT_USE_ITEM | unitevent | _ConvertUnitEvent(87) | 单位事件-使用物品 |
| EVENT_UNIT_LOADED | unitevent | _ConvertUnitEvent(88) | 单位事件-装载 |
| EVENT_WIDGET_DEATH | widgetevent | _ConvertWidgetEvent(89) | 控件事件-死亡 |
| EVENT_DIALOG_BUTTON_CLICK | dialogevent | _ConvertDialogEvent(90) | 对话框事件-按钮点击 |
| EVENT_DIALOG_CLICK | dialogevent | _ConvertDialogEvent(91) | 对话框事件-点击 |
| EVENT_GAME_LOADED | gameevent | _ConvertGameEvent(256) | 游戏事件-游戏加载 |
| EVENT_GAME_TOURNAMENT_FINISH_SOON | gameevent | _ConvertGameEvent(257) | 游戏事件-锦标赛即将结束 |
| EVENT_GAME_TOURNAMENT_FINISH_NOW | gameevent | _ConvertGameEvent(258) | 游戏事件-锦标赛立即结束 |
| EVENT_GAME_SAVE | gameevent | _ConvertGameEvent(259) | 游戏事件-游戏保存 |
| EVENT_GAME_CUSTOM_UI_FRAME | gameevent | _ConvertGameEvent(310) | 游戏事件-自定义UI框架 |
| EVENT_PLAYER_ARROW_LEFT_DOWN | playerevent | _ConvertPlayerEvent(261) | 玩家事件-左箭头按下 |
| EVENT_PLAYER_ARROW_LEFT_UP | playerevent | _ConvertPlayerEvent(262) | 玩家事件-左箭头释放 |
| EVENT_PLAYER_ARROW_RIGHT_DOWN | playerevent | _ConvertPlayerEvent(263) | 玩家事件-右箭头按下 |
| EVENT_PLAYER_ARROW_RIGHT_UP | playerevent | _ConvertPlayerEvent(264) | 玩家事件-右箭头释放 |
| EVENT_PLAYER_ARROW_DOWN_DOWN | playerevent | _ConvertPlayerEvent(265) | 玩家事件-下箭头按下 |
| EVENT_PLAYER_ARROW_DOWN_UP | playerevent | _ConvertPlayerEvent(266) | 玩家事件-下箭头释放 |
| EVENT_PLAYER_ARROW_UP_DOWN | playerevent | _ConvertPlayerEvent(267) | 玩家事件-上箭头按下 |
| EVENT_PLAYER_ARROW_UP_UP | playerevent | _ConvertPlayerEvent(268) | 玩家事件-上箭头释放 |
| EVENT_PLAYER_UNIT_SELL | playerunitevent | _ConvertPlayerUnitEvent(269) | 玩家单位事件-出售单位 |
| EVENT_PLAYER_UNIT_CHANGE_OWNER | playerunitevent | _ConvertPlayerUnitEvent(270) | 玩家单位事件-更改所有者 |
| EVENT_PLAYER_UNIT_SELL_ITEM | playerunitevent | _ConvertPlayerUnitEvent(271) | 玩家单位事件-出售物品 |
| EVENT_PLAYER_UNIT_SPELL_CHANNEL | playerunitevent | _ConvertPlayerUnitEvent(272) | 玩家单位事件-准备施放技能 |
| EVENT_PLAYER_UNIT_SPELL_CAST | playerunitevent | _ConvertPlayerUnitEvent(273) | 玩家单位事件-开始施放技能 |
| EVENT_PLAYER_UNIT_SPELL_EFFECT | playerunitevent | _ConvertPlayerUnitEvent(274) | 玩家单位事件-发动技能效果 |
| EVENT_PLAYER_UNIT_SPELL_FINISH | playerunitevent | _ConvertPlayerUnitEvent(275) | 玩家单位事件-技能结束 |
| EVENT_PLAYER_UNIT_SPELL_ENDCAST | playerunitevent | _ConvertPlayerUnitEvent(276) | 玩家单位事件-停止施放技能 |
| EVENT_PLAYER_UNIT_PAWN_ITEM | playerunitevent | _ConvertPlayerUnitEvent(277) | 玩家单位事件-抵押物品 |
| EVENT_UNIT_SELL | unitevent | _ConvertUnitEvent(286) | 单位事件-出售 |
| EVENT_UNIT_CHANGE_OWNER | unitevent | _ConvertUnitEvent(287) | 单位事件-更改所有者 |
| EVENT_UNIT_SELL_ITEM | unitevent | _ConvertUnitEvent(288) | 单位事件-出售物品 |
| EVENT_UNIT_SPELL_CHANNEL | unitevent | _ConvertUnitEvent(289) | 单位事件-准备施放技能 |
| EVENT_UNIT_SPELL_CAST | unitevent | _ConvertUnitEvent(290) | 单位事件-开始施放技能 |
| EVENT_UNIT_SPELL_EFFECT | unitevent | _ConvertUnitEvent(291) | 单位事件-发动技能效果 |
| EVENT_UNIT_SPELL_FINISH | unitevent | _ConvertUnitEvent(292) | 单位事件-技能结束 |
| EVENT_UNIT_SPELL_ENDCAST | unitevent | _ConvertUnitEvent(293) | 单位事件-停止施放技能 |
| EVENT_UNIT_PAWN_ITEM | unitevent | _ConvertUnitEvent(294) | 单位事件-抵押物品 |

## 单位类型

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| UNIT_TYPE_HERO | unittype | _ConvertUnitType(0) | 单位类型-英雄 |
| UNIT_TYPE_DEAD | unittype | _ConvertUnitType(1) | 单位类型-死亡 |
| UNIT_TYPE_STRUCTURE | unittype | _ConvertUnitType(2) | 单位类型-建筑 |
| UNIT_TYPE_FLYING | unittype | _ConvertUnitType(3) | 单位类型-飞行 |
| UNIT_TYPE_GROUND | unittype | _ConvertUnitType(4) | 单位类型-地面 |
| UNIT_TYPE_ATTACKS_FLYING | unittype | _ConvertUnitType(5) | 单位类型-攻击飞行单位 |
| UNIT_TYPE_ATTACKS_GROUND | unittype | _ConvertUnitType(6) | 单位类型-攻击地面单位 |
| UNIT_TYPE_MELEE_ATTACKER | unittype | _ConvertUnitType(7) | 单位类型-近战攻击者 |
| UNIT_TYPE_RANGED_ATTACKER | unittype | _ConvertUnitType(8) | 单位类型-远程攻击者 |
| UNIT_TYPE_GIANT | unittype | _ConvertUnitType(9) | 单位类型-巨人 |
| UNIT_TYPE_SUMMONED | unittype | _ConvertUnitType(10) | 单位类型-召唤物 |
| UNIT_TYPE_STUNNED | unittype | _ConvertUnitType(11) | 单位类型-眩晕 |
| UNIT_TYPE_PLAGUED | unittype | _ConvertUnitType(12) | 单位类型-感染瘟疫 |
| UNIT_TYPE_SNARED | unittype | _ConvertUnitType(13) | 单位类型-被诱捕 |
| UNIT_TYPE_UNDEAD | unittype | _ConvertUnitType(14) | 单位类型-亡灵 |
| UNIT_TYPE_MECHANICAL | unittype | _ConvertUnitType(15) | 单位类型-机械 |
| UNIT_TYPE_PEON | unittype | _ConvertUnitType(16) | 单位类型-苦工 |
| UNIT_TYPE_SAPPER | unittype | _ConvertUnitType(17) | 单位类型-自爆单位 |
| UNIT_TYPE_TOWNHALL | unittype | _ConvertUnitType(18) | 单位类型-城镇大厅 |
| UNIT_TYPE_ANCIENT | unittype | _ConvertUnitType(19) | 单位类型-古树 |
| UNIT_TYPE_TAUREN | unittype | _ConvertUnitType(20) | 单位类型-牛头人 |
| UNIT_TYPE_POISONED | unittype | _ConvertUnitType(21) | 单位类型-中毒 |
| UNIT_TYPE_POLYMORPHED | unittype | _ConvertUnitType(22) | 单位类型-被变形 |
| UNIT_TYPE_SLEEPING | unittype | _ConvertUnitType(23) | 单位类型-睡眠 |
| UNIT_TYPE_RESISTANT | unittype | _ConvertUnitType(24) | 单位类型-抗性 |
| UNIT_TYPE_ETHEREAL | unittype | _ConvertUnitType(25) | 单位类型-虚无 |
| UNIT_TYPE_MAGIC_IMMUNE | unittype | _ConvertUnitType(26) | 单位类型-魔法免疫 |

## 物品类型

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| ITEM_TYPE_PERMANENT | itemtype | _ConvertItemType(0) | 物品类型-永久 |
| ITEM_TYPE_CHARGED | itemtype | _ConvertItemType(1) | 物品类型-充能 |
| ITEM_TYPE_POWERUP | itemtype | _ConvertItemType(2) | 物品类型-能量提升 |
| ITEM_TYPE_ARTIFACT | itemtype | _ConvertItemType(3) | 物品类型-神器 |
| ITEM_TYPE_PURCHASABLE | itemtype | _ConvertItemType(4) | 物品类型-可购买 |
| ITEM_TYPE_CAMPAIGN | itemtype | _ConvertItemType(5) | 物品类型-战役 |
| ITEM_TYPE_MISCELLANEOUS | itemtype | _ConvertItemType(6) | 物品类型-杂项 |
| ITEM_TYPE_UNKNOWN | itemtype | _ConvertItemType(7) | 物品类型-未知 |
| ITEM_TYPE_ANY | itemtype | _ConvertItemType(8) | 物品类型-任意 |
| ITEM_TYPE_TOME | itemtype | _ConvertItemType(2) | 物品类型-卷轴 |

## 镜头系统

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| CAMERA_FIELD_TARGET_DISTANCE | camerafield | _ConvertCameraField(0) | 镜头字段-目标距离 |
| CAMERA_FIELD_FARZ | camerafield | _ConvertCameraField(1) | 镜头字段-远裁剪面 |
| CAMERA_FIELD_ANGLE_OF_ATTACK | camerafield | _ConvertCameraField(2) | 镜头字段-攻击角度 |
| CAMERA_FIELD_FIELD_OF_VIEW | camerafield | _ConvertCameraField(3) | 镜头字段-视野 |
| CAMERA_FIELD_ROLL | camerafield | _ConvertCameraField(4) | 镜头字段-滚动 |
| CAMERA_FIELD_ROTATION | camerafield | _ConvertCameraField(5) | 镜头字段-旋转 |
| CAMERA_FIELD_ZOFFSET | camerafield | _ConvertCameraField(6) | 镜头字段-Z轴偏移 |
| CAMERA_FIELD_NEARZ | camerafield | _ConvertCameraField(7) | 镜头字段-近裁剪面 |
| CAMERA_FIELD_LOCAL_PITCH | camerafield | _ConvertCameraField(8) | 镜头字段-本地俯仰角 |
| CAMERA_FIELD_LOCAL_YAW | camerafield | _ConvertCameraField(9) | 镜头字段-本地偏航角 |
| CAMERA_FIELD_LOCAL_ROLL | camerafield | _ConvertCameraField(10) | 镜头字段-本地滚动 |
| CAMERA_MARGIN_LEFT | integer | _0 | 镜头边距-左 |
| CAMERA_MARGIN_RIGHT | integer | _1 | 镜头边距-右 |
| CAMERA_MARGIN_TOP | integer | _2 | 镜头边距-上 |
| CAMERA_MARGIN_BOTTOM | integer | _3 | 镜头边距-下 |

## 渲染系统

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| BLEND_MODE_NONE | blendmode | _ConvertBlendMode(0) | 混合模式-无 |
| BLEND_MODE_DONT_CARE | blendmode | _ConvertBlendMode(0) | 混合模式-不关心 |
| BLEND_MODE_KEYALPHA | blendmode | _ConvertBlendMode(1) | 混合模式-关键透明度 |
| BLEND_MODE_BLEND | blendmode | _ConvertBlendMode(2) | 混合模式-混合 |
| BLEND_MODE_ADDITIVE | blendmode | _ConvertBlendMode(3) | 混合模式-叠加 |
| BLEND_MODE_MODULATE | blendmode | _ConvertBlendMode(4) | 混合模式-调制 |
| BLEND_MODE_MODULATE_2X | blendmode | _ConvertBlendMode(5) | 混合模式-调制2倍 |
| RARITY_FREQUENT | raritycontrol | _ConvertRarityControl(0) | 稀有度-频繁 |
| RARITY_RARE | raritycontrol | _ConvertRarityControl(1) | 稀有度-稀有 |
| TEXMAP_FLAG_NONE | texmapflags | _ConvertTexMapFlags(0) | 纹理映射标志-无 |
| TEXMAP_FLAG_WRAP_U | texmapflags | _ConvertTexMapFlags(1) | 纹理映射标志-U轴环绕 |
| TEXMAP_FLAG_WRAP_V | texmapflags | _ConvertTexMapFlags(2) | 纹理映射标志-V轴环绕 |
| TEXMAP_FLAG_WRAP_UV | texmapflags | _ConvertTexMapFlags(3) | 纹理映射标志-UV轴环绕 |
| FOG_OF_WAR_MASKED | fogstate | _ConvertFogState(1) | 战争迷雾-遮罩 |
| FOG_OF_WAR_FOGGED | fogstate | _ConvertFogState(2) | 战争迷雾-迷雾 |
| FOG_OF_WAR_VISIBLE | fogstate | _ConvertFogState(4) | 战争迷雾-可见 |
| EFFECT_TYPE_EFFECT | effecttype | _ConvertEffectType(0) | 效果类型-效果 |
| EFFECT_TYPE_TARGET | effecttype | _ConvertEffectType(1) | 效果类型-目标 |
| EFFECT_TYPE_CASTER | effecttype | _ConvertEffectType(2) | 效果类型-施法者 |
| EFFECT_TYPE_SPECIAL | effecttype | _ConvertEffectType(3) | 效果类型-特殊 |
| EFFECT_TYPE_AREA_EFFECT | effecttype | _ConvertEffectType(4) | 效果类型-区域效果 |
| EFFECT_TYPE_MISSILE | effecttype | _ConvertEffectType(5) | 效果类型-导弹 |
| EFFECT_TYPE_LIGHTNING | effecttype | _ConvertEffectType(6) | 效果类型-闪电 |
| SOUND_TYPE_EFFECT | soundtype | _ConvertSoundType(0) | 声音类型-效果 |
| SOUND_TYPE_EFFECT_LOOPED | soundtype | _ConvertSoundType(1) | 声音类型-循环效果 |

## 防御系统

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| DEFENSE_TYPE_LIGHT | defensetype | _ConvertDefenseType(0) | 防御类型 |
| DEFENSE_TYPE_MEDIUM | defensetype | _ConvertDefenseType(1) | 防御类型-中型 |
| DEFENSE_TYPE_LARGE | defensetype | _ConvertDefenseType(2) | 防御类型-大型 |
| DEFENSE_TYPE_FORT | defensetype | _ConvertDefenseType(3) | 防御类型-城甲 |
| DEFENSE_TYPE_NORMAL | defensetype | _ConvertDefenseType(4) | 防御类型-普通 |
| DEFENSE_TYPE_HERO | defensetype | _ConvertDefenseType(5) | 防御类型-英雄 |
| DEFENSE_TYPE_DIVINE | defensetype | _ConvertDefenseType(6) | 防御类型-神圣 |
| DEFENSE_TYPE_NONE | defensetype | _ConvertDefenseType(7) | 防御类型-无 |

## 其他常量

| 名称 | 类型 | 值 | 说明 |
|---|---|---|---|
| GAME_TYPE_MELEE | gametype | _ConvertGameType(1) | 游戏类型-混战 |
| GAME_TYPE_FFA | gametype | _ConvertGameType(2) | 游戏类型-自由对战 |
| GAME_TYPE_USE_MAP_SETTINGS | gametype | _ConvertGameType(4) | 游戏类型-使用地图设置 |
| GAME_TYPE_BLIZ | gametype | _ConvertGameType(8) | 游戏类型-暴雪 |
| GAME_TYPE_ONE_ON_ONE | gametype | _ConvertGameType(16) | 游戏类型-一对一 |
| GAME_TYPE_TWO_TEAM_PLAY | gametype | _ConvertGameType(32) | 游戏类型-两队对战 |
| GAME_TYPE_THREE_TEAM_PLAY | gametype | _ConvertGameType(64) | 游戏类型-三队对战 |
| GAME_TYPE_FOUR_TEAM_PLAY | gametype | _ConvertGameType(128) | 游戏类型-四队对战 |
| MAP_OBSERVERS | mapflag | _ConvertMapFlag(16) | 地图标记-观察者 |
| MAP_CHEATS | mapflag | _ConvertMapFlag(4096) | 地图标记-作弊 |
| MAP_RELOADED | mapflag | _ConvertMapFlag(8192*64) | 地图标记-重新加载 |
| PLAYER_SLOT_STATE_EMPTY | playerslotstate | _ConvertPlayerSlotState(0) | 玩家槽位状态-空 |
| PLAYER_SLOT_STATE_PLAYING | playerslotstate | _ConvertPlayerSlotState(1) | 玩家槽位状态-游戏中 |
| PLAYER_SLOT_STATE_LEFT | playerslotstate | _ConvertPlayerSlotState(2) | 玩家槽位状态-已离开 |
| SOUND_VOLUMEGROUP_UNITMOVEMENT | volumegroup | _ConvertVolumeGroup(0) | 音量组-单位移动 |
| SOUND_VOLUMEGROUP_UNITSOUNDS | volumegroup | _ConvertVolumeGroup(1) | 音量组-单位音效 |
| SOUND_VOLUMEGROUP_COMBAT | volumegroup | _ConvertVolumeGroup(2) | 音量组-战斗 |
| SOUND_VOLUMEGROUP_SPELLS | volumegroup | _ConvertVolumeGroup(3) | 音量组-技能 |
| SOUND_VOLUMEGROUP_UI | volumegroup | _ConvertVolumeGroup(4) | 音量组-界面 |
| SOUND_VOLUMEGROUP_MUSIC | volumegroup | _ConvertVolumeGroup(5) | 音量组-音乐 |
| SOUND_VOLUMEGROUP_AMBIENTSOUNDS | volumegroup | _ConvertVolumeGroup(6) | 音量组-环境音效 |
| SOUND_VOLUMEGROUP_FIRE | volumegroup | _ConvertVolumeGroup(7) | 音量组-火焰 |
| LESS_THAN | limitop | _ConvertLimitOp(0) | 限制操作-小于 |
| LESS_THAN_OR_EQUAL | limitop | _ConvertLimitOp(1) | 限制操作-小于等于 |
| EQUAL | limitop | _ConvertLimitOp(2) | 限制操作-等于 |
| GREATER_THAN_OR_EQUAL | limitop | _ConvertLimitOp(3) | 限制操作-大于等于 |
| GREATER_THAN | limitop | _ConvertLimitOp(4) | 限制操作-大于 |
| NOT_EQUAL | limitop | _ConvertLimitOp(5) | 限制操作-不等于 |

## 转换函数

##### ConvertRace

转换种族类型

签名: jass.ConvertRace(i:integer) -> race

参数:
- 整数: integer

返回: race

示例:
```
-- 转换种族类型
  local race = jass.ConvertRace(1)
```

源码: thirdparty/jass/common.lua

##### ConvertAllianceType

转换联盟类型

签名: jass.ConvertAllianceType(i:integer) -> alliancetype

参数:
- 整数: integer

返回: alliancetype

示例:
```
-- 转换同盟类型
  local alliance = jass.ConvertAllianceType(1)
```

源码: thirdparty/jass/common.lua

##### ConvertRacePref

转换种族偏好

签名: jass.ConvertRacePref(i:integer) -> racepreference

参数:
- 整数: integer

返回: racepreference

示例:
```
-- 转换种族偏好
  local pref = jass.ConvertRacePref(1)
```

源码: thirdparty/jass/common.lua

##### ConvertIGameState

转换整数游戏状态

签名: jass.ConvertIGameState(i:integer) -> igamestate

参数:
- 整数: integer

返回: igamestate

示例:
```
-- 转换整数游戏状态
  local state = jass.ConvertIGameState(1)
```

源码: thirdparty/jass/common.lua

##### ConvertFGameState

转换实数游戏状态

签名: jass.ConvertFGameState(i:integer) -> fgamestate

参数:
- 整数: integer

返回: fgamestate

示例:
```
-- 转换浮点游戏状态
  local state = jass.ConvertFGameState(1)
```

源码: thirdparty/jass/common.lua

##### ConvertPlayerState

转换玩家状态

签名: jass.ConvertPlayerState(i:integer) -> playerstate

参数:
- 整数: integer

返回: playerstate

示例:
```
-- 转换玩家状态
  local state = jass.ConvertPlayerState(1)
```

源码: thirdparty/jass/common.lua

##### ConvertPlayerScore

转换玩家分数

签名: jass.ConvertPlayerScore(i:integer) -> playerscore

参数:
- 整数: integer

返回: playerscore

示例:
```
-- 转换玩家分数
  local score = jass.ConvertPlayerScore(1)
```

源码: thirdparty/jass/common.lua

##### ConvertPlayerGameResult

转换玩家游戏结果

签名: jass.ConvertPlayerGameResult(i:integer) -> playergameresult

参数:
- 整数: integer

返回: playergameresult

示例:
```
-- 转换玩家游戏结果
  local result = jass.ConvertPlayerGameResult(1)
```

源码: thirdparty/jass/common.lua

##### ConvertUnitState

转换单位状态

签名: jass.ConvertUnitState(i:integer) -> unitstate

参数:
- 整数: integer

返回: unitstate

示例:
```
-- 转换单位状态枚举值
  local lifeState = jass.ConvertUnitState(0x01)
-- 获取单位生命值状态
local lifeState = jass.ConvertUnitState(jass.UNIT_STATE_LIFE)
```

源码: thirdparty/jass/common.lua

##### ConvertAIDifficulty

转换AI难度

签名: jass.ConvertAIDifficulty(i:integer) -> aidifficulty

参数:
- 整数: integer

返回: aidifficulty

示例:
```
-- 转换AI难度
  local diff = jass.ConvertAIDifficulty(1)
```

源码: thirdparty/jass/common.lua

##### ConvertGameEvent

转换游戏事件

签名: jass.ConvertGameEvent(i:integer) -> gameevent

参数:
- 整数: integer

返回: gameevent

示例:
```
-- 转换游戏事件
  local event = jass.ConvertGameEvent(1)
```

源码: thirdparty/jass/common.lua

##### ConvertPlayerEvent

转换玩家事件

签名: jass.ConvertPlayerEvent(i:integer) -> playerevent

参数:
- 整数: integer

返回: playerevent

示例:
```
-- 转换玩家事件
  local event = jass.ConvertPlayerEvent(1)
```

源码: thirdparty/jass/common.lua

##### ConvertPlayerUnitEvent

转换玩家单位事件

签名: jass.ConvertPlayerUnitEvent(i:integer) -> playerunitevent

参数:
- 整数: integer

返回: playerunitevent

示例:
```
-- 转换玩家单位事件
  local event = jass.ConvertPlayerUnitEvent(1)
```

源码: thirdparty/jass/common.lua

##### ConvertWidgetEvent

转换物件事件

签名: jass.ConvertWidgetEvent(i:integer) -> widgetevent

参数:
- 整数: integer

返回: widgetevent

示例:
```
-- 转换控件事件
  local event = jass.ConvertWidgetEvent(1)
```

源码: thirdparty/jass/common.lua

##### ConvertDialogEvent

转换对话框事件

签名: jass.ConvertDialogEvent(i:integer) -> dialogevent

参数:
- 整数: integer

返回: dialogevent

示例:
```
-- 转换对话框事件
  local event = jass.ConvertDialogEvent(1)
```

源码: thirdparty/jass/common.lua

##### ConvertUnitEvent

转换单位事件

签名: jass.ConvertUnitEvent(i:integer) -> unitevent

参数:
- 整数: integer

返回: unitevent

示例:
```
-- 转换单位事件
  local event = jass.ConvertUnitEvent(1)
```

源码: thirdparty/jass/common.lua

##### ConvertLimitOp

转换限制操作符

签名: jass.ConvertLimitOp(i:integer) -> limitop

参数:
- 整数: integer

返回: limitop

示例:
```
-- 转换限制操作
  local op = jass.ConvertLimitOp(1)
```

源码: thirdparty/jass/common.lua

##### ConvertUnitType

转换单位类型

签名: jass.ConvertUnitType(i:integer) -> unittype

参数:
- 整数: integer

返回: unittype

示例:
```
-- 转换单位类型
  local type = jass.ConvertUnitType(1)
```

源码: thirdparty/jass/common.lua

##### ConvertGameSpeed

转换游戏速度

签名: jass.ConvertGameSpeed(i:integer) -> gamespeed

参数:
- 整数: integer

返回: gamespeed

示例:
```
-- 转换游戏速度
  local speed = jass.ConvertGameSpeed(1)
```

源码: thirdparty/jass/common.lua

##### ConvertPlacement

转换放置类型

签名: jass.ConvertPlacement(i:integer) -> placement

参数:
- 整数: integer

返回: placement

示例:
```
-- 转换放置方式
  local placement = jass.ConvertPlacement(1)
```

源码: thirdparty/jass/common.lua

##### ConvertStartLocPrio

转换起始位置优先权

签名: jass.ConvertStartLocPrio(i:integer) -> startlocprio

参数:
- 整数: integer

返回: startlocprio

示例:
```
-- 转换起始位置优先级
  local prio = jass.ConvertStartLocPrio(1)
```

源码: thirdparty/jass/common.lua

##### ConvertGameDifficulty

转换游戏难度

签名: jass.ConvertGameDifficulty(i:integer) -> gamedifficulty

参数:
- 整数: integer

返回: gamedifficulty

示例:
```
-- 转换游戏难度
  local diff = jass.ConvertGameDifficulty(1)
```

源码: thirdparty/jass/common.lua

##### ConvertGameType

转换游戏类型

签名: jass.ConvertGameType(i:integer) -> gametype

参数:
- 整数: integer

返回: gametype

示例:
```
-- 转换游戏类型
  local gameType = jass.ConvertGameType(1)
```

源码: thirdparty/jass/common.lua

##### ConvertMapFlag

转换地图标志

签名: jass.ConvertMapFlag(i:integer) -> mapflag

参数:
- 整数: integer

返回: mapflag

示例:
```
-- 转换地图标志
  local flag = jass.ConvertMapFlag(1)
```

源码: thirdparty/jass/common.lua

##### ConvertMapVisibility

转换地图可见性

签名: jass.ConvertMapVisibility(i:integer) -> mapvisibility

参数:
- 整数: integer

返回: mapvisibility

示例:
```
-- 转换地图可见性
  local vis = jass.ConvertMapVisibility(1)
```

源码: thirdparty/jass/common.lua

##### ConvertMapSetting

转换地图设置

签名: jass.ConvertMapSetting(i:integer) -> mapsetting

参数:
- 整数: integer

返回: mapsetting

示例:
```
-- 转换地图设置
  local setting = jass.ConvertMapSetting(1)
```

源码: thirdparty/jass/common.lua

##### ConvertMapDensity

转换地图密度

签名: jass.ConvertMapDensity(i:integer) -> mapdensity

参数:
- 整数: integer

返回: mapdensity

示例:
```
-- 转换地图密度
  local density = jass.ConvertMapDensity(1)
```

源码: thirdparty/jass/common.lua

##### ConvertMapControl

转换地图控制

签名: jass.ConvertMapControl(i:integer) -> mapcontrol

参数:
- 整数: integer

返回: mapcontrol

示例:
```
-- 转换地图控制
  local ctrl = jass.ConvertMapControl(1)
```

源码: thirdparty/jass/common.lua

##### ConvertPlayerColor

转换玩家颜色

签名: jass.ConvertPlayerColor(i:integer) -> playercolor

参数:
- 整数: integer

返回: playercolor

示例:
```
-- 来源: engine\xmapi.lua
  ---设置模型默认颜色
  xmapi.XMEffectDefaultColor = jass.ConvertPlayerColor(15)
  ---特效
-- 来源: quick\mounts\mounts.lua
local mountsEffect = jass.AddSpecialEffect("", 0, 0)
    xmapi.XMSetEffectModelEx(mountsEffect, model, true, true, true, jass.ConvertPlayerColor(playerid))

    xmapi.XMObjectBindObject(mountsEffect, attach, unit)
-- 来源: quick\unit\unit.lua
data.fixheight = fixheight
    data.startTime = lapi.GetTime()
    data.color = jass.ConvertPlayerColor(xmapi.XMGetPlayerId(xmapi.XMGetOwningPlayer(self._unit)))

    local index = 0
```

源码: thirdparty/jass/common.lua

##### ConvertPlayerSlotState

转换玩家槽状态

签名: jass.ConvertPlayerSlotState(i:integer) -> playerslotstate

参数:
- 整数: integer

返回: playerslotstate

示例:
```
-- 转换玩家槽位状态
  local state = jass.ConvertPlayerSlotState(1)
```

源码: thirdparty/jass/common.lua

##### ConvertVolumeGroup

转换音量组

签名: jass.ConvertVolumeGroup(i:integer) -> volumegroup

参数:
- 整数: integer

返回: volumegroup

示例:
```
-- 转换音量组
  local group = jass.ConvertVolumeGroup(1)
```

源码: thirdparty/jass/common.lua

##### ConvertCameraField

转换镜头字段

签名: jass.ConvertCameraField(i:integer) -> camerafield

参数:
- 整数: integer

返回: camerafield

示例:
```
-- 转换镜头字段
  local field = jass.ConvertCameraField(1)
```

源码: thirdparty/jass/common.lua

##### ConvertBlendMode

转换混合模式

签名: jass.ConvertBlendMode(i:integer) -> blendmode

参数:
- 整数: integer

返回: blendmode

示例:
```
-- 转换混合模式
  local mode = jass.ConvertBlendMode(1)
```

源码: thirdparty/jass/common.lua

##### ConvertRarityControl

转换稀有度控制

签名: jass.ConvertRarityControl(i:integer) -> raritycontrol

参数:
- 整数: integer

返回: raritycontrol

示例:
```
-- 转换稀有度控制
  local ctrl = jass.ConvertRarityControl(1)
```

源码: thirdparty/jass/common.lua

##### ConvertTexMapFlags

转换纹理贴图标志

签名: jass.ConvertTexMapFlags(i:integer) -> texmapflags

参数:
- 整数: integer

返回: texmapflags

示例:
```
-- 转换纹理映射标志
  local flags = jass.ConvertTexMapFlags(1)
```

源码: thirdparty/jass/common.lua

##### ConvertFogState

转换迷雾状态

签名: jass.ConvertFogState(i:integer) -> fogstate

参数:
- 整数: integer

返回: fogstate

示例:
```
-- 转换迷雾状态
  local state = jass.ConvertFogState(1)
```

源码: thirdparty/jass/common.lua

##### ConvertEffectType

转换特效类型

签名: jass.ConvertEffectType(i:integer) -> effecttype

参数:
- 整数: integer

返回: effecttype

示例:
```
-- 转换效果类型
  local type = jass.ConvertEffectType(1)
```

源码: thirdparty/jass/common.lua

##### ConvertVersion

转换版本

签名: jass.ConvertVersion(i:integer) -> version

参数:
- 整数: integer

返回: version

示例:
```
-- 转换版本
  local version = jass.ConvertVersion(1)
```

源码: thirdparty/jass/common.lua

##### ConvertItemType

转换物品类型

签名: jass.ConvertItemType(i:integer) -> itemtype

参数:
- 整数: integer

返回: itemtype

示例:
```
-- 转换物品类型
  local type = jass.ConvertItemType(1)
```

源码: thirdparty/jass/common.lua

##### ConvertAttackType

转换攻击类型

签名: jass.ConvertAttackType(i:integer) -> attacktype

参数:
- 整数: integer

返回: attacktype

示例:
```
-- 转换攻击类型
  local attackType = jass.ConvertAttackType(0)
-- 获取普通攻击类型
local normalAttack = jass.ConvertAttackType(1)
```

源码: thirdparty/jass/common.lua

##### ConvertDamageType

转换伤害类型

签名: jass.ConvertDamageType(i:integer) -> damagetype

参数:
- 整数: integer

返回: damagetype

示例:
```
-- 转换伤害类型
  local damageType = jass.ConvertDamageType(0)
-- 获取普通伤害类型
local normalDamage = jass.ConvertDamageType(4)
```

源码: thirdparty/jass/common.lua

##### ConvertWeaponType

转换武器类型

签名: jass.ConvertWeaponType(i:integer) -> weapontype

参数:
- 整数: integer

返回: weapontype

示例:
```
-- 转换武器类型
  local weaponType = jass.ConvertWeaponType(0)
-- 获取金属轻切武器类型
local weapon = jass.ConvertWeaponType(1)
```

源码: thirdparty/jass/common.lua

##### ConvertSoundType

转换声音类型

签名: jass.ConvertSoundType(i:integer) -> soundtype

参数:
- 整数: integer

返回: soundtype

示例:
```
-- 转换声音类型
  local type = jass.ConvertSoundType(1)
```

源码: thirdparty/jass/common.lua

##### ConvertPathingType

转换寻路类型

签名: jass.ConvertPathingType(i:integer) -> pathingtype

参数:
- 整数: integer

返回: pathingtype

示例:
```
-- 转换寻路类型
  local type = jass.ConvertPathingType(1)
```

源码: thirdparty/jass/common.lua

##### OrderId

命令ID(字符串转整数)

签名: jass.OrderId(orderIdString:string) -> integer

参数:
- 命令ID字符串: string

返回: integer

示例:
```
-- 转换命令字符串为ID
  local orderId = jass.OrderId("attack")
```

源码: thirdparty/jass/common.lua

##### OrderId2String

命令ID转字符串

签名: jass.OrderId2String(orderId:integer) -> string

参数:
- 命令ID: integer

返回: string

示例:
```
-- 命令ID转字符串
  local str = jass.OrderId2String(jass.OrderId("attack"))
```

源码: thirdparty/jass/common.lua

##### UnitId

单位ID(字符串转整数)

签名: jass.UnitId(unitIdString:string) -> integer

参数:
- 单位ID字符串: string

返回: integer

示例:
```
-- 获取单位ID
  local id = jass.UnitId(unit)
```

源码: thirdparty/jass/common.lua

##### UnitId2String

单位ID转字符串

签名: jass.UnitId2String(unitId:integer) -> string

参数:
- 单位ID: integer

返回: string

示例:
```
-- 单位ID转字符串
  local str = jass.UnitId2String(jass.UnitId("hfoo"))
```

源码: thirdparty/jass/common.lua

##### AbilityId

技能ID(字符串转整数)

签名: jass.AbilityId(abilityIdString:string) -> integer

参数:
- 技能ID字符串: string

返回: integer

示例:
```
-- 字符串转技能ID
  local abilityId = jass.AbilityId("AHbz")
```

源码: thirdparty/jass/common.lua

##### AbilityId2String

技能ID转字符串

签名: jass.AbilityId2String(abilityId:integer) -> string

参数:
- 技能ID: integer

返回: string

示例:
```
-- 技能ID转字符串
  local str = jass.AbilityId2String(jass.AbilityId("AHbz"))
```

源码: thirdparty/jass/common.lua

##### GetObjectName

物体名称 [C]

签名: jass.GetObjectName(objectId:integer) -> string

参数:
- 对象ID: integer

返回: string

示例:
```
-- 获取对象名称
  local name = jass.GetObjectName(jass.UnitId("hfoo"))
```

源码: thirdparty/jass/common.lua

##### Deg2Rad

转换 度 到 弧度

签名: jass.Deg2Rad(degrees:number) -> number

参数:
- 角度: number

返回: number

示例:
```
-- 角度转弧度
  local rad = jass.Deg2Rad(90)
```

源码: thirdparty/jass/common.lua

##### Rad2Deg

转换 弧度 到 度

签名: jass.Rad2Deg(radians:number) -> number

参数:
- 弧度: number

返回: number

示例:
```
-- 弧度转角度
  local deg = jass.Rad2Deg(1.57)
```

源码: thirdparty/jass/common.lua

##### Sin

正弦(弧度)

签名: jass.Sin(radians:number) -> number

参数:
- 弧度: number

返回: number

示例:
```
-- 正弦
  local sin = jass.Sin(90)
```

源码: thirdparty/jass/common.lua

##### Cos

余弦(弧度)

签名: jass.Cos(radians:number) -> number

参数:
- 弧度: number

返回: number

示例:
```
-- 余弦
  local cos = jass.Cos(90)
```

源码: thirdparty/jass/common.lua

##### Tan

正切(弧度)

签名: jass.Tan(radians:number) -> number

参数:
- 弧度: number

返回: number

示例:
```
-- 正切
  local tan = jass.Tan(45)
```

源码: thirdparty/jass/common.lua

##### Asin

反正弦(弧度)

签名: jass.Asin(y:number) -> number

参数:
- Y坐标: number

返回: number

示例:
```
-- 反正弦
  local asin = jass.Asin(0.5)
```

源码: thirdparty/jass/common.lua

##### Acos

反余弦(弧度)

签名: jass.Acos(x:number) -> number

参数:
- X坐标: number

返回: number

示例:
```
-- 反余弦
  local acos = jass.Acos(0.5)
```

源码: thirdparty/jass/common.lua

##### Atan

反正切(弧度)

签名: jass.Atan(x:number) -> number

参数:
- X坐标: number

返回: number

示例:
```
-- 反正切
  local atan = jass.Atan(1)
```

源码: thirdparty/jass/common.lua

##### Atan2

反正切(Y:X)(弧度)

签名: jass.Atan2(y:number,x:number) -> number

参数:
- Y坐标: number
- X坐标: number

返回: number

示例:
```
-- 双参数反正切
  local atan2 = jass.Atan2(100, 200)
```

源码: thirdparty/jass/common.lua

##### SquareRoot

平方根

签名: jass.SquareRoot(x:number) -> number

参数:
- X坐标: number

返回: number

示例:
```
-- 计算平方根
  local result = jass.SquareRoot(100)
```

源码: thirdparty/jass/common.lua

##### Pow

求幂

签名: jass.Pow(x:number,power:number) -> number

参数:
- X坐标: number
- 幂次: number

返回: number

示例:
```
-- 幂运算
  local pow = jass.Pow(2, 3)
```

源码: thirdparty/jass/common.lua

##### I2R

转换整数变量为实数

签名: jass.I2R(i:integer) -> number

参数:
- 整数: integer

返回: number

示例:
```
-- 整数转实数
  local r = jass.I2R(100)
```

源码: thirdparty/jass/common.lua

##### R2I

转换实数为整数

签名: jass.R2I(r:number) -> integer

参数:
- 红色值: number

返回: integer

示例:
```
-- 实数转整数
  local i = jass.R2I(100.5)
```

源码: thirdparty/jass/common.lua

##### I2S

将整数转换为字符串

签名: jass.I2S(i:integer) -> string

参数:
- 整数: integer

返回: string

示例:
```
-- 整数转字符串
  local s = jass.I2S(100)
```

源码: thirdparty/jass/common.lua

##### R2S

将实数转换为字符串

签名: jass.R2S(r:number) -> string

参数:
- 红色值: number

返回: string

示例:
```
-- 实数转字符串
  local s = jass.R2S(100.5)
```

源码: thirdparty/jass/common.lua

##### R2SW

将实数转换为格式化字符串

签名: jass.R2SW(r:number,width:integer,precision:integer) -> string

参数:
- 红色值: number
- 宽度: integer
- 精度: integer

返回: string

示例:
```
-- 实数转字符串（带宽度）
  local s = jass.R2SW(100.5, 10, 2)
```

源码: thirdparty/jass/common.lua

##### S2I

转换字串符为整数

签名: jass.S2I(字符串:string) -> integer

参数:
- 字符串: string

返回: integer

示例:
```
-- 字符串转整数
  local i = jass.S2I("100")
```

源码: thirdparty/jass/common.lua

##### S2R

转换字符串为实数

签名: jass.S2R(字符串:string) -> number

参数:
- 字符串: string

返回: number

示例:
```
-- 字符串转实数
  local r = jass.S2R("100.5")
```

源码: thirdparty/jass/common.lua

##### GetHandleId

获取句柄ID

签名: jass.GetHandleId(h:handle) -> integer

参数:
- h: handle

返回: integer

示例:
```
-- 获取句柄ID
  local id = jass.GetHandleId(u)
```

源码: thirdparty/jass/common.lua

##### SubString

截取字符串

签名: jass.SubString(source:string,start:integer,end_:integer) -> string

参数:
- 源: string
- 起始位置: integer
- 结束位置: integer

返回: string

示例:
```
-- 子字符串
  local sub = jass.SubString("Hello World", 0, 5)
```

源码: thirdparty/jass/common.lua

##### StringLength

字串符长度

签名: jass.StringLength(s:string) -> integer

参数:
- 字符串: string

返回: integer

示例:
```
-- 字符串长度
  local len = jass.StringLength("Hello")
```

源码: thirdparty/jass/common.lua

##### StringCase

将字串符转换为大小写字母

签名: jass.StringCase(source:string,upper:boolean) -> string

参数:
- 源: string
- 转大写: boolean

返回: string

示例:
```
-- 字符串大小写转换
  local upper = jass.StringCase("hello", true)
```

源码: thirdparty/jass/common.lua

##### StringHash

字符串哈希值

签名: jass.StringHash(s:string) -> integer

参数:
- 字符串: string

返回: integer

示例:
```
-- 字符串哈希
  local hash = jass.StringHash("Hello")
```

源码: thirdparty/jass/common.lua

##### GetLocalizedString

本地字符串

签名: jass.GetLocalizedString(source:string) -> string

参数:
- 源: string

返回: string

示例:
```
-- 获取本地化字符串
  local str = jass.GetLocalizedString("WESTRING_QUESTS")
```

源码: thirdparty/jass/common.lua

##### GetLocalizedHotkey

本地热键

签名: jass.GetLocalizedHotkey(source:string) -> integer

参数:
- 源: string

返回: integer

示例:
```
-- 获取本地化热键
  local hotkey = jass.GetLocalizedHotkey("HOTKEY_ATTACK")
```

源码: thirdparty/jass/common.lua

##### SetMapName

设置地图名称

签名: jass.SetMapName(name:string)

参数:
- 名称: string

返回: 无

示例:
```
-- 设置地图名称
  jass.SetMapName("我的地图")
```

源码: thirdparty/jass/common.lua

##### SetMapDescription

设置地图说明

签名: jass.SetMapDescription(description:string)

参数:
- 描述: string

返回: 无

示例:
```
-- 设置地图描述
  jass.SetMapDescription("自定义地图")
```

源码: thirdparty/jass/common.lua

##### SetTeams

设置队伍数量

签名: jass.SetTeams(teamcount:integer)

参数:
- 队伍数量: integer

返回: 无

示例:
```
-- 设置队伍数量
  jass.SetTeams(2)
```

源码: thirdparty/jass/common.lua

##### SetPlayers

设置玩家数量

签名: jass.SetPlayers(playercount:integer)

参数:
- 玩家数量: integer

返回: 无

示例:
```
-- 设置玩家数量
  jass.SetPlayers(12)
```

源码: thirdparty/jass/common.lua

##### DefineStartLocation

定义起始位置(坐标)

签名: jass.DefineStartLocation(whichStartLoc:integer,x:number,y:number)

参数:
- 起始位置索引: integer
- X坐标: number
- Y坐标: number

返回: 无

示例:
```
-- 定义起始位置
  jass.DefineStartLocation(0, 0, 0)
```

源码: thirdparty/jass/common.lua

##### DefineStartLocationLoc

定义起始位置(点)

签名: jass.DefineStartLocationLoc(whichStartLoc:integer,whichLocation:location)

参数:
- 起始位置索引: integer
- 位置: location

返回: 无

示例:
```
-- 定义起始位置坐标
  jass.DefineStartLocationLoc(0, 0, 0)
```

源码: thirdparty/jass/common.lua

##### SetStartLocPrioCount

设置起始位置优先权数量

签名: jass.SetStartLocPrioCount(whichStartLoc:integer,prioSlotCount:integer)

参数:
- 起始位置索引: integer
- 优先槽数量: integer

返回: 无

示例:
```
-- 设置起始位置优先级数量
  jass.SetStartLocPrioCount(0, 2)
```

源码: thirdparty/jass/common.lua

##### SetStartLocPrio

设置起始位置优先权

签名: jass.SetStartLocPrio(whichStartLoc:integer,prioSlotIndex:integer,otherStartLocIndex:integer,priority:startlocprio)

参数:
- 起始位置索引: integer
- 优先槽索引: integer
- 其他起始位置索引: integer
- 优先级: startlocprio

返回: 无

示例:
```
-- 设置起始位置优先级
  jass.SetStartLocPrio(0, 1, jass.MAP_LOC_PRIO_HIGH)
```

源码: thirdparty/jass/common.lua

##### GetStartLocPrioSlot

获取起始位置优先权槽

签名: jass.GetStartLocPrioSlot(whichStartLoc:integer,prioSlotIndex:integer) -> integer

参数:
- 起始位置索引: integer
- 优先槽索引: integer

返回: integer

示例:
```
-- 获取起始位置优先级槽位
  local slot = jass.GetStartLocPrioSlot(0, 0)
```

源码: thirdparty/jass/common.lua

##### GetStartLocPrio

获取起始位置优先权

签名: jass.GetStartLocPrio(whichStartLoc:integer,prioSlotIndex:integer) -> startlocprio

参数:
- 起始位置索引: integer
- 优先槽索引: integer

返回: startlocprio

示例:
```
-- 获取起始位置优先级
  local prio = jass.GetStartLocPrio(0, 0)
```

源码: thirdparty/jass/common.lua

##### SetGameTypeSupported

设置支持的游戏类型

签名: jass.SetGameTypeSupported(whichGameType:gametype,value:boolean)

参数:
- 游戏类型: gametype
- 值: boolean

返回: 无

示例:
```
-- 设置支持的游戏类型
  jass.SetGameTypeSupported(jass.GAME_TYPE_MELEE, true)
```

源码: thirdparty/jass/common.lua

##### SetMapFlag

设置地图参数

签名: jass.SetMapFlag(whichMapFlag:mapflag,value:boolean)

参数:
- whichMapFlag: mapflag
- 值: boolean

返回: 无

示例:
```
-- 设置地图标志
  jass.SetMapFlag(jass.MAP_LOCK_SPEED, true)
```

源码: thirdparty/jass/common.lua

##### SetGamePlacement

设置游戏放置类型

签名: jass.SetGamePlacement(whichPlacementType:placement)

参数:
- whichPlacementType: placement

返回: 无

示例:
```
-- 设置游戏放置方式
  jass.SetGamePlacement(jass.MAP_PLACEMENT_RANDOM)
```

源码: thirdparty/jass/common.lua

##### SetGameSpeed

设定游戏速度

签名: jass.SetGameSpeed(whichspeed:gamespeed)

参数:
- whichspeed: gamespeed

返回: 无

示例:
```
-- 设置游戏速度
  jass.SetGameSpeed(jass.MAP_SPEED_FAST)
```

源码: thirdparty/jass/common.lua

##### SetGameDifficulty

设置游戏难度

签名: jass.SetGameDifficulty(whichdifficulty:gamedifficulty)

参数:
- whichdifficulty: gamedifficulty

返回: 无

示例:
```
-- 设置游戏难度
  jass.SetGameDifficulty(jass.MAP_DIFFICULTY_NORMAL)
```

源码: thirdparty/jass/common.lua

##### SetResourceDensity

设置资源密度

签名: jass.SetResourceDensity(whichdensity:mapdensity)

参数:
- whichdensity: mapdensity

返回: 无

示例:
```
-- 设置资源密度
  jass.SetResourceDensity(jass.MAP_DENSITY_HEAVY)
```

源码: thirdparty/jass/common.lua

##### SetCreatureDensity

设置生物密度

签名: jass.SetCreatureDensity(whichdensity:mapdensity)

参数:
- whichdensity: mapdensity

返回: 无

示例:
```
-- 设置生物密度
  jass.SetCreatureDensity(jass.MAP_DENSITY_HEAVY)
```

源码: thirdparty/jass/common.lua

##### GetTeams

队伍数量

签名: jass.GetTeams() -> integer

返回: integer

示例:
```
-- 获取队伍数量
  local teams = jass.GetTeams()
```

源码: thirdparty/jass/common.lua

##### GetPlayers

玩家数量

签名: jass.GetPlayers() -> integer

返回: integer

示例:
```
-- 获取玩家数量
  local count = jass.GetPlayers()
```

源码: thirdparty/jass/common.lua

##### IsGameTypeSupported

检查游戏类型是否支持

签名: jass.IsGameTypeSupported(whichGameType:gametype) -> boolean

参数:
- whichGameType: gametype

返回: boolean

示例:
```
-- 检查游戏类型是否支持
  local supported = jass.IsGameTypeSupported(jass.GAME_TYPE_MELEE)
```

源码: thirdparty/jass/common.lua

##### GetGameTypeSelected

获取选择的游戏类型

签名: jass.GetGameTypeSelected() -> gametype

返回: gametype

示例:
```
-- 获取选择的游戏类型
  local gameType = jass.GetGameTypeSelected()
```

源码: thirdparty/jass/common.lua

##### IsMapFlagSet

地图参数

签名: jass.IsMapFlagSet(whichMapFlag:mapflag) -> boolean

参数:
- whichMapFlag: mapflag

返回: boolean

示例:
```
-- 检查地图标志是否设置
  local set = jass.IsMapFlagSet(jass.MAP_LOCK_SPEED)
```

源码: thirdparty/jass/common.lua

##### GetGamePlacement

获取游戏放置类型

签名: jass.GetGamePlacement() -> placement

返回: placement

示例:
```
-- 获取游戏放置方式
  local placement = jass.GetGamePlacement()
```

源码: thirdparty/jass/common.lua

##### GetGameSpeed

当前游戏速度

签名: jass.GetGameSpeed() -> gamespeed

返回: gamespeed

示例:
```
-- 获取游戏速度
  local speed = jass.GetGameSpeed()
```

源码: thirdparty/jass/common.lua

##### GetGameDifficulty

难度等级

签名: jass.GetGameDifficulty() -> gamedifficulty

返回: gamedifficulty

示例:
```
-- 获取游戏难度
  local diff = jass.GetGameDifficulty()
```

源码: thirdparty/jass/common.lua

##### GetResourceDensity

获取资源密度

签名: jass.GetResourceDensity() -> mapdensity

返回: mapdensity

示例:
```
-- 获取资源密度
  local density = jass.GetResourceDensity()
```

源码: thirdparty/jass/common.lua

##### GetCreatureDensity

获取生物密度

签名: jass.GetCreatureDensity() -> mapdensity

返回: mapdensity

示例:
```
-- 获取生物密度
  local density = jass.GetCreatureDensity()
```

源码: thirdparty/jass/common.lua

##### GetStartLocationX

获取起始位置X坐标

签名: jass.GetStartLocationX(whichStartLocation:integer) -> number

参数:
- 起始位置索引: integer

返回: number

示例:
```
-- 获取起始位置X坐标
  local x = jass.GetStartLocationX(0)
```

源码: thirdparty/jass/common.lua

##### GetStartLocationY

获取起始位置Y坐标

签名: jass.GetStartLocationY(whichStartLocation:integer) -> number

参数:
- 起始位置索引: integer

返回: number

示例:
```
-- 获取起始位置Y坐标
  local y = jass.GetStartLocationY(0)
```

源码: thirdparty/jass/common.lua

##### GetStartLocationLoc

获取起始位置点

签名: jass.GetStartLocationLoc(whichStartLocation:integer) -> location

参数:
- 起始位置索引: integer

返回: location

示例:
```
-- 获取起始位置点
  local loc = jass.GetStartLocationLoc(0)
```

源码: thirdparty/jass/common.lua

##### SetPlayerTeam

设置玩家队伍

签名: jass.SetPlayerTeam(whichPlayer:player,whichTeam:integer)

参数:
- 玩家: player
- 队伍: integer

返回: 无

示例:
```
-- 设置玩家队伍
  jass.SetPlayerTeam(p, 1)
```

源码: thirdparty/jass/common.lua

##### SetPlayerStartLocation

设置玩家起始位置

签名: jass.SetPlayerStartLocation(whichPlayer:player,startLocIndex:integer)

参数:
- 玩家: player
- 起始位置索引: integer

返回: 无

示例:
```
-- 设置玩家起始位置
  jass.SetPlayerStartLocation(p, 0)
```

源码: thirdparty/jass/common.lua

##### ForcePlayerStartLocation

强制设置玩家起始位置

签名: jass.ForcePlayerStartLocation(whichPlayer:player,startLocIndex:integer)

参数:
- 玩家: player
- 起始位置索引: integer

返回: 无

示例:
```
-- 强制玩家起始位置
  jass.ForcePlayerStartLocation(p, 0)
```

源码: thirdparty/jass/common.lua

##### SetPlayerColor

改变玩家颜色

签名: jass.SetPlayerColor(whichPlayer:player,color:playercolor)

参数:
- 玩家: player
- 颜色: playercolor

返回: 无

示例:
```
-- 设置玩家颜色
  jass.SetPlayerColor(p, jass.PLAYER_COLOR_RED)
```

源码: thirdparty/jass/common.lua

##### SetPlayerAlliance

设置联盟状态(指定项目)

签名: jass.SetPlayerAlliance(sourcePlayer:player,otherPlayer:player,whichAllianceSetting:alliancetype,value:boolean)

参数:
- sourcePlayer: player
- otherPlayer: player
- whichAllianceSetting: alliancetype
- 值: boolean

返回: 无

示例:
```
-- 设置玩家同盟
  jass.SetPlayerAlliance(p1, p2, jass.ALLIANCE_SHARED_VISION, true)
```

源码: thirdparty/jass/common.lua

##### SetPlayerTaxRate

设置税率

签名: jass.SetPlayerTaxRate(sourcePlayer:player,otherPlayer:player,whichResource:playerstate,rate:integer)

参数:
- 源玩家: player
- 其他玩家: player
- 资源类型: playerstate
- 税率: integer

返回: 无

示例:
```
-- 设置玩家税率
  jass.SetPlayerTaxRate(p1, p2, jass.PLAYER_STATE_RESOURCE_GOLD, 50)
```

源码: thirdparty/jass/common.lua

##### SetPlayerRacePreference

设置玩家种族偏好

签名: jass.SetPlayerRacePreference(whichPlayer:player,whichRacePreference:racepreference)

参数:
- 玩家: player
- 种族偏好: racepreference

返回: 无

示例:
```
-- 设置玩家种族偏好
  jass.SetPlayerRacePreference(p, jass.RACE_PREF_HUMAN)
```

源码: thirdparty/jass/common.lua

##### SetPlayerRaceSelectable

设置玩家种族可选

签名: jass.SetPlayerRaceSelectable(whichPlayer:player,value:boolean)

参数:
- 玩家: player
- 值: boolean

返回: 无

示例:
```
-- 设置玩家种族可选
  jass.SetPlayerRaceSelectable(p, true)
```

源码: thirdparty/jass/common.lua

##### SetPlayerController

设置玩家控制者

签名: jass.SetPlayerController(whichPlayer:player,controlType:mapcontrol)

参数:
- 玩家: player
- 控制类型: mapcontrol

返回: 无

示例:
```
-- 设置玩家控制器
  jass.SetPlayerController(p, jass.MAP_CONTROL_USER)
```

源码: thirdparty/jass/common.lua

##### SetPlayerName

设置玩家名字

签名: jass.SetPlayerName(whichPlayer:player,name:string)

参数:
- 玩家: player
- 名称: string

返回: 无

示例:
```
-- 设置玩家名称
  jass.SetPlayerName(p, "自定义名称")
```

源码: thirdparty/jass/common.lua

##### SetPlayerOnScoreScreen

显示/隐藏计分屏显示

签名: jass.SetPlayerOnScoreScreen(whichPlayer:player,flag:boolean)

参数:
- 玩家: player
- 标志: boolean

返回: 无

示例:
```
-- 设置玩家显示在积分屏
  jass.SetPlayerOnScoreScreen(p, true)
```

源码: thirdparty/jass/common.lua

##### GetPlayerTeam

玩家在的队伍

签名: jass.GetPlayerTeam(whichPlayer:player) -> integer

参数:
- 玩家: player

返回: integer

示例:
```
-- 获取玩家队伍
  local team = jass.GetPlayerTeam(player)
```

源码: thirdparty/jass/common.lua

##### GetPlayerStartLocation

获取玩家起始位置

签名: jass.GetPlayerStartLocation(whichPlayer:player) -> integer

参数:
- 玩家: player

返回: integer

示例:
```
-- 获取玩家起始位置
  local loc = jass.GetPlayerStartLocation(p)
```

源码: thirdparty/jass/common.lua

##### GetPlayerColor

玩家的颜色

签名: jass.GetPlayerColor(whichPlayer:player) -> playercolor

参数:
- 玩家: player

返回: playercolor

示例:
```
-- 获取玩家颜色
  local color = jass.GetPlayerColor(p)
```

源码: thirdparty/jass/common.lua

##### GetPlayerSelectable

玩家是否可选

签名: jass.GetPlayerSelectable(whichPlayer:player) -> boolean

参数:
- 玩家: player

返回: boolean

示例:
```
-- 获取玩家是否可选
  local selectable = jass.GetPlayerSelectable(p)
```

源码: thirdparty/jass/common.lua

##### GetPlayerController

玩家控制者

签名: jass.GetPlayerController(whichPlayer:player) -> mapcontrol

参数:
- 玩家: player

返回: mapcontrol

示例:
```
-- 获取玩家控制器类型
  local controller = jass.GetPlayerController(player)
-- 检查玩家是否为用户控制
if jass.GetPlayerController(player) == jass.MAP_CONTROL_USER then
    -- 玩家是用户控制
end
```

源码: thirdparty/jass/common.lua

##### GetPlayerSlotState

玩家游戏属性

签名: jass.GetPlayerSlotState(whichPlayer:player) -> playerslotstate

参数:
- 玩家: player

返回: playerslotstate

示例:
```
-- 获取玩家槽位状态
  local state = jass.GetPlayerSlotState(player)
-- 检查玩家是否在游戏中
if jass.GetPlayerSlotState(player) == jass.PLAYER_SLOT_STATE_PLAYING then
    -- 玩家正在游戏中
end
```

源码: thirdparty/jass/common.lua

##### GetPlayerTaxRate

玩家税率

签名: jass.GetPlayerTaxRate(sourcePlayer:player,otherPlayer:player,whichResource:playerstate) -> integer

参数:
- sourcePlayer: player
- otherPlayer: player
- whichResource: playerstate

返回: integer

示例:
```
-- 获取玩家税率
  local rate = jass.GetPlayerTaxRate(p1, p2, jass.PLAYER_STATE_RESOURCE_GOLD)
```

源码: thirdparty/jass/common.lua

##### IsPlayerRacePrefSet

玩家的种族选择

签名: jass.IsPlayerRacePrefSet(whichPlayer:player,pref:racepreference) -> boolean

参数:
- 玩家: player
- pref: racepreference

返回: boolean

示例:
```
-- 检查玩家种族偏好是否设置
  local set = jass.IsPlayerRacePrefSet(p, jass.RACE_PREF_HUMAN)
```

源码: thirdparty/jass/common.lua

##### GetPlayerName

玩家名字

签名: jass.GetPlayerName(whichPlayer:player) -> string

参数:
- 玩家: player

返回: string

示例:
```
-- 获取玩家名字
  local name = jass.GetPlayerName(player)
```

源码: thirdparty/jass/common.lua

##### CreateTimer

新建计时器

签名: jass.CreateTimer() -> timer

返回: timer

示例:
```
-- 创建计时器
  local timer = jass.CreateTimer()
-- 创建并启动计时器
jass.TimerStart(jass.CreateTimer(), 1.0, false, function()
    -- 计时器回调
end)
```

源码: thirdparty/jass/common.lua

##### DestroyTimer

删除计时器

签名: jass.DestroyTimer(whichTimer:timer)

参数:
- 计时器: timer

返回: 无

示例:
```
-- 销毁计时器
  jass.DestroyTimer(timer)
```

源码: thirdparty/jass/common.lua

##### TimerStart

运行计时器 [C]

签名: jass.TimerStart(whichTimer:timer,timeout:number,periodic:boolean,handlerFunc:code?)

参数:
- 计时器: timer
- 超时时间: number
- 是否循环: boolean
- 回调函数: code?

返回: 无

示例:
```
-- 启动计时器
  jass.TimerStart(timer, 1.0, false, function()
      -- 计时器回调
      local t = jass.GetExpiredTimer()
      jass.DestroyTimer(t)
  end)
```

源码: thirdparty/jass/common.lua

##### TimerGetElapsed

计时器经过的时间

签名: jass.TimerGetElapsed(whichTimer:timer) -> number

参数:
- 计时器: timer

返回: number

示例:
```
-- 获取计时器已用时间
  local elapsed = jass.TimerGetElapsed(timer)
```

源码: thirdparty/jass/common.lua

##### TimerGetRemaining

计时器剩余时间

签名: jass.TimerGetRemaining(whichTimer:timer) -> number

参数:
- 计时器: timer

返回: number

示例:
```
-- 获取计时器剩余时间
  local remaining = jass.TimerGetRemaining(t)
```

源码: thirdparty/jass/common.lua

##### TimerGetTimeout

计时器初始的时间

签名: jass.TimerGetTimeout(whichTimer:timer) -> number

参数:
- 计时器: timer

返回: number

示例:
```
-- 获取计时器超时时间
  local timeout = jass.TimerGetTimeout(t)
```

源码: thirdparty/jass/common.lua

##### PauseTimer

暂停计时器

签名: jass.PauseTimer(whichTimer:timer)

参数:
- 计时器: timer

返回: 无

示例:
```
-- 来源: game\skills.lua
  if timerCount >= 5 then
              jass.PauseTimer(strikeTimer)
              jass.DestroyTimer(strikeTimer)
          end
```

源码: thirdparty/jass/common.lua

##### ResumeTimer

恢复计时器

签名: jass.ResumeTimer(whichTimer:timer)

参数:
- 计时器: timer

返回: 无

示例:
```
-- 恢复计时器
  jass.ResumeTimer(t)
```

源码: thirdparty/jass/common.lua

##### GetExpiredTimer

事件响应 - 计时器期满

签名: jass.GetExpiredTimer() -> timer

返回: timer

示例:
```
-- 来源: main.lua
  --延迟初始化可以调试Init函数
      jass.TimerStart(jass.CreateTimer(), 1, false, function()
          jass.DestroyTimer(jass.GetExpiredTimer())
          require "game.main"
      end)
-- 来源: framework\platform.lua
--     local str = japi.EXNetGetTime()
    --     _start_time = lapi.timestamp_UTC(str)
    --     jass.DestroyTimer(jass.GetExpiredTimer())
    -- end)
-- 来源: quick\init.lua
--local jass = require "jass.common"
-- jass.TimerStart(jass.CreateTimer(), 2, false, function()
--     jass.DestroyTimer(jass.GetExpiredTimer())

-- end)
```

源码: thirdparty/jass/common.lua

##### CreateGroup

新建的单位组

签名: jass.CreateGroup() -> group

返回: group

示例:
```
-- 创建一个新的单位组
  local group = jass.CreateGroup()
```

源码: thirdparty/jass/common.lua

##### DestroyGroup

删除单位组

签名: jass.DestroyGroup(whichGroup:group)

参数:
- 单位组: group

返回: 无

示例:
```
-- 销毁单位组
  jass.DestroyGroup(group)
```

源码: thirdparty/jass/common.lua

##### GroupAddUnit

添加单位

签名: jass.GroupAddUnit(whichGroup:group,whichUnit:unit) -> boolean

参数:
- 单位组: group
- 单位: unit

返回: boolean

示例:
```
-- 添加单位到单位组
  jass.GroupAddUnit(g, u)
```

源码: thirdparty/jass/common.lua

##### GroupRemoveUnit

移除单位

签名: jass.GroupRemoveUnit(whichGroup:group,whichUnit:unit) -> boolean

参数:
- 单位组: group
- 单位: unit

返回: boolean

示例:
```
-- 来源: engine\xmapi.lua
  while u ~= nil do
          table.insert(t, u)
          jass.GroupRemoveUnit(_group, u)
          u = jass.FirstOfGroup(_group)
      end
```

源码: thirdparty/jass/common.lua

##### GroupClear

清除

签名: jass.GroupClear(whichGroup:group)

参数:
- 单位组: group

返回: 无

示例:
```
-- 清空单位组
  jass.GroupClear(g)
```

源码: thirdparty/jass/common.lua

##### GroupEnumUnitsOfType

单位组选取单位(类型)

签名: jass.GroupEnumUnitsOfType(whichGroup:group,unitname:string,filter:boolexpr?)

参数:
- 单位组: group
- 单位名称: string
- 过滤函数: boolexpr?

返回: 无

示例:
```
-- 枚举指定类型的单位
  jass.GroupEnumUnitsOfType(g, jass.UnitId('hfoo'), nil)
```

源码: thirdparty/jass/common.lua

##### GroupEnumUnitsOfPlayer

单位组选取单位(玩家)

签名: jass.GroupEnumUnitsOfPlayer(whichGroup:group,whichPlayer:player,filter:boolexpr)

参数:
- 单位组: group
- 玩家: player
- 过滤函数: boolexpr

返回: 无

示例:
```
-- 枚举玩家的单位
  jass.GroupEnumUnitsOfPlayer(group, player, filter)
```

源码: thirdparty/jass/common.lua

##### GroupEnumUnitsOfTypeCounted

单位组选取单位(类型)(限制数量)

签名: jass.GroupEnumUnitsOfTypeCounted(whichGroup:group,unitname:string,filter:boolexpr,countLimit:integer)

参数:
- 单位组: group
- 单位名称: string
- 过滤函数: boolexpr
- 数量限制: integer

返回: 无

示例:
```
-- 枚举指定类型的单位（带数量）
  jass.GroupEnumUnitsOfTypeCounted(g, jass.UnitId('hfoo'), nil, 10)
```

源码: thirdparty/jass/common.lua

##### GroupEnumUnitsInRect

单位组选取单位(矩形区域)

签名: jass.GroupEnumUnitsInRect(whichGroup:group,r:rect,filter:boolexpr)

参数:
- 单位组: group
- 红色值: rect
- 过滤函数: boolexpr

返回: 无

示例:
```
-- 枚举矩形内的单位
  jass.GroupEnumUnitsInRect(group, r, filter)
```

源码: thirdparty/jass/common.lua

##### GroupEnumUnitsInRectCounted

单位组选取单位(矩形区域)(限制数量)

签名: jass.GroupEnumUnitsInRectCounted(whichGroup:group,r:rect,filter:boolexpr,countLimit:integer)

参数:
- 单位组: group
- 红色值: rect
- 过滤函数: boolexpr
- 数量限制: integer

返回: 无

示例:
```
-- 枚举矩形内单位（带数量）
  jass.GroupEnumUnitsInRectCounted(g, r, nil, 10)
```

源码: thirdparty/jass/common.lua

##### GroupEnumUnitsInRange

选取单位添加到单位组(坐标)

签名: jass.GroupEnumUnitsInRange(whichGroup:group,x:number,y:number,radius:number,filter:boolexpr?)

参数:
- 单位组: group
- X坐标: number
- Y坐标: number
- 半径: number
- 过滤函数: boolexpr?

返回: 无

示例:
```
-- 枚举范围内的单位
  jass.GroupEnumUnitsInRange(group, x, y, radius, filter)
```

源码: thirdparty/jass/common.lua

##### GroupEnumUnitsInRangeOfLoc

选取单位添加到单位组(点)

签名: jass.GroupEnumUnitsInRangeOfLoc(whichGroup:group,whichLocation:location,radius:number,filter:boolexpr)

参数:
- 单位组: group
- 位置: location
- 半径: number
- 过滤函数: boolexpr

返回: 无

示例:
```
-- 枚举点周围单位
  jass.GroupEnumUnitsInRangeOfLoc(g, loc, 500, nil)
```

源码: thirdparty/jass/common.lua

##### GroupEnumUnitsInRangeCounted

选取单位添加到单位组(坐标)(不建议使用)

签名: jass.GroupEnumUnitsInRangeCounted(whichGroup:group,x:number,y:number,radius:number,filter:boolexpr,countLimit:integer)

参数:
- 单位组: group
- X坐标: number
- Y坐标: number
- 半径: number
- 过滤函数: boolexpr
- 数量限制: integer

返回: 无

示例:
```
-- 枚举范围内单位（带数量）
  jass.GroupEnumUnitsInRangeCounted(g, 0, 0, 500, nil, 10)
```

源码: thirdparty/jass/common.lua

##### GroupEnumUnitsInRangeOfLocCounted

选取单位添加到单位组(点)(不建议使用)

签名: jass.GroupEnumUnitsInRangeOfLocCounted(whichGroup:group,whichLocation:location,radius:number,filter:boolexpr,countLimit:integer)

参数:
- 单位组: group
- 位置: location
- 半径: number
- 过滤函数: boolexpr
- 数量限制: integer

返回: 无

示例:
```
-- 枚举点周围单位（带数量）
  jass.GroupEnumUnitsInRangeOfLocCounted(g, loc, 500, nil, 10)
```

源码: thirdparty/jass/common.lua

##### GroupEnumUnitsSelected

单位组选取单位(已选择)

签名: jass.GroupEnumUnitsSelected(whichGroup:group,whichPlayer:player,filter:boolexpr)

参数:
- 单位组: group
- 玩家: player
- 过滤函数: boolexpr

返回: 无

示例:
```
-- 枚举选中的单位
  jass.GroupEnumUnitsSelected(g, p, nil)
```

源码: thirdparty/jass/common.lua

##### GroupImmediateOrder

发送单位组命令到 没有目标

签名: jass.GroupImmediateOrder(whichGroup:group,order:string) -> boolean

参数:
- 单位组: group
- 命令: string

返回: boolean

示例:
```
-- 单位组立即命令
  jass.GroupImmediateOrder(g, "stop")
```

源码: thirdparty/jass/common.lua

##### GroupImmediateOrderById

发布命令(无目标)(ID)

签名: jass.GroupImmediateOrderById(whichGroup:group,order:integer) -> boolean

参数:
- 单位组: group
- 命令ID: integer

返回: boolean

示例:
```
-- 单位组立即命令（通过ID）
  jass.GroupImmediateOrderById(g, jass.OrderId("stop"))
```

源码: thirdparty/jass/common.lua

##### GroupPointOrder

发布命令(指定坐标)

签名: jass.GroupPointOrder(whichGroup:group,order:string,x:number,y:number) -> boolean

参数:
- 单位组: group
- 命令: string
- X坐标: number
- Y坐标: number

返回: boolean

示例:
```
-- 单位组点命令
  jass.GroupPointOrder(g, "move", 100, 200)
```

源码: thirdparty/jass/common.lua

##### GroupPointOrderLoc

发送单位组命令到 点

签名: jass.GroupPointOrderLoc(whichGroup:group,order:string,whichLocation:location) -> boolean

参数:
- 单位组: group
- 命令: string
- 位置: location

返回: boolean

示例:
```
-- 单位组点命令（通过点）
  jass.GroupPointOrderLoc(g, "move", loc)
```

源码: thirdparty/jass/common.lua

##### GroupPointOrderById

发布命令(指定坐标)(ID)

签名: jass.GroupPointOrderById(whichGroup:group,order:integer,x:number,y:number) -> boolean

参数:
- 单位组: group
- 命令ID: integer
- X坐标: number
- Y坐标: number

返回: boolean

示例:
```
-- 单位组点命令（通过ID）
  jass.GroupPointOrderById(g, jass.OrderId("move"), 100, 200)
```

源码: thirdparty/jass/common.lua

##### GroupPointOrderByIdLoc

发布命令(指定点)(ID)

签名: jass.GroupPointOrderByIdLoc(whichGroup:group,order:integer,whichLocation:location) -> boolean

参数:
- 单位组: group
- 命令ID: integer
- 位置: location

返回: boolean

示例:
```
-- 单位组点命令（通过ID和点）
  jass.GroupPointOrderByIdLoc(g, jass.OrderId("move"), loc)
```

源码: thirdparty/jass/common.lua

##### GroupTargetOrder

发送单位组命令到 单位

签名: jass.GroupTargetOrder(whichGroup:group,order:string,targetWidget:widget) -> boolean

参数:
- 单位组: group
- 命令: string
- 目标物体: widget

返回: boolean

示例:
```
-- 单位组目标命令
  jass.GroupTargetOrder(g, "attack", targetUnit)
```

源码: thirdparty/jass/common.lua

##### GroupTargetOrderById

发布命令(指定单位)(ID)

签名: jass.GroupTargetOrderById(whichGroup:group,order:integer,targetWidget:widget) -> boolean

参数:
- 单位组: group
- 命令ID: integer
- 目标物体: widget

返回: boolean

示例:
```
-- 单位组目标命令（通过ID）
  jass.GroupTargetOrderById(g, jass.OrderId("attack"), targetUnit)
```

源码: thirdparty/jass/common.lua

##### ForGroup

选取所有单位在单位组做 多动作

签名: jass.ForGroup(whichGroup:group,callback:code)

参数:
- 单位组: group
- 回调函数: code

返回: 无

示例:
```
-- 遍历单位组
  jass.ForGroup(g, function() local u = jass.GetEnumUnit() end)
```

源码: thirdparty/jass/common.lua

##### FirstOfGroup

单位组中第一个单位

签名: jass.FirstOfGroup(whichGroup:group) -> unit

参数:
- 单位组: group

返回: unit

示例:
```
-- 获取单位组第一个单位
  local unit = jass.FirstOfGroup(group)
```

源码: thirdparty/jass/common.lua

##### CreateForce

新建玩家组

签名: jass.CreateForce() -> force

返回: force

示例:
```
-- 创建玩家组
  local f = jass.CreateForce()
  jass.ForceAddPlayer(f, jass.Player(0))
```

源码: thirdparty/jass/common.lua

##### DestroyForce

删除玩家组

签名: jass.DestroyForce(whichForce:force)

参数:
- 玩家组: force

返回: 无

示例:
```
-- 销毁玩家组
  jass.DestroyForce(f)
```

源码: thirdparty/jass/common.lua

##### ForceAddPlayer

添加玩家

签名: jass.ForceAddPlayer(whichForce:force,whichPlayer:player)

参数:
- 玩家组: force
- 玩家: player

返回: 无

示例:
```
-- 添加玩家到玩家组
  jass.ForceAddPlayer(f, p)
```

源码: thirdparty/jass/common.lua

##### ForceRemovePlayer

移除玩家

签名: jass.ForceRemovePlayer(whichForce:force,whichPlayer:player)

参数:
- 玩家组: force
- 玩家: player

返回: 无

示例:
```
-- 从玩家组移除玩家
  jass.ForceRemovePlayer(f, p)
```

源码: thirdparty/jass/common.lua

##### ForceClear

清除玩家

签名: jass.ForceClear(whichForce:force)

参数:
- 玩家组: force

返回: 无

示例:
```
-- 清空玩家组
  jass.ForceClear(f)
```

源码: thirdparty/jass/common.lua

##### ForceEnumPlayers

玩家组选取玩家

签名: jass.ForceEnumPlayers(whichForce:force,filter:boolexpr?)

参数:
- 玩家组: force
- 过滤函数: boolexpr?

返回: 无

示例:
```
-- 枚举所有玩家
  jass.ForceEnumPlayers(f, nil)
```

源码: thirdparty/jass/common.lua

##### ForceEnumPlayersCounted

玩家组选取玩家(限制数量)

签名: jass.ForceEnumPlayersCounted(whichForce:force,filter:boolexpr,countLimit:integer)

参数:
- 玩家组: force
- 过滤函数: boolexpr
- 数量限制: integer

返回: 无

示例:
```
-- 枚举玩家（带数量）
  jass.ForceEnumPlayersCounted(f, nil, 12)
```

源码: thirdparty/jass/common.lua

##### ForceEnumAllies

玩家组选取盟友

签名: jass.ForceEnumAllies(whichForce:force,whichPlayer:player,filter:boolexpr)

参数:
- 玩家组: force
- 玩家: player
- 过滤函数: boolexpr

返回: 无

示例:
```
-- 枚举盟友
  jass.ForceEnumAllies(f, p, nil)
```

源码: thirdparty/jass/common.lua

##### ForceEnumEnemies

玩家组选取敌人

签名: jass.ForceEnumEnemies(whichForce:force,whichPlayer:player,filter:boolexpr)

参数:
- 玩家组: force
- 玩家: player
- 过滤函数: boolexpr

返回: 无

示例:
```
-- 枚举敌人
  jass.ForceEnumEnemies(f, p, nil)
```

源码: thirdparty/jass/common.lua

##### ForForce

选取所有玩家在玩家组做动作(单一的)

签名: jass.ForForce(whichForce:force,callback:code)

参数:
- 玩家组: force
- 回调函数: code

返回: 无

示例:
```
-- 遍历玩家组
  jass.ForForce(f, function() local p = jass.GetEnumPlayer() end)
```

源码: thirdparty/jass/common.lua

##### Rect

将坐标转换为区域

签名: jass.Rect(minx:number,miny:number,maxx:number,maxy:number) -> rect

参数:
- 最小X: number
- 最小Y: number
- 最大X: number
- 最大Y: number

返回: rect

示例:
```
-- 创建矩形
  local r = jass.Rect(0, 0, 1000, 1000)
```

源码: thirdparty/jass/common.lua

##### RectFromLoc

将点转换为区域

签名: jass.RectFromLoc(min:location,max:location) -> rect

参数:
- 最小位置: location
- 最大位置: location

返回: rect

示例:
```
-- 从点创建矩形
  local rect = jass.RectFromLoc(loc1, loc2)
```

源码: thirdparty/jass/common.lua

##### RemoveRect

删除矩形区域

签名: jass.RemoveRect(whichRect:rect)

参数:
- 矩形区域: rect

返回: 无

示例:
```
-- 移除矩形
  jass.RemoveRect(r)
```

源码: thirdparty/jass/common.lua

##### SetRect

设置矩形区域(指定坐标)

签名: jass.SetRect(whichRect:rect,minx:number,miny:number,maxx:number,maxy:number)

参数:
- 矩形区域: rect
- 最小X: number
- 最小Y: number
- 最大X: number
- 最大Y: number

返回: 无

示例:
```
-- 来源: framework\jass_helper.lua
  ---@param radius number 半径
  function JassHelper.SetRectFromCircle(r, x, y, radius)
      return jass.SetRect(r, x - radius, y - radius, x + radius, y + radius)
  end
```

源码: thirdparty/jass/common.lua

##### SetRectFromLoc

设置矩形区域(指定点)

签名: jass.SetRectFromLoc(whichRect:rect,min:location,max:location)

参数:
- 矩形区域: rect
- 最小位置: location
- 最大位置: location

返回: 无

示例:
```
-- 从点设置矩形
  jass.SetRectFromLoc(r, loc1, loc2)
```

源码: thirdparty/jass/common.lua

##### MoveRectTo

移动矩形区域(指定坐标)

签名: jass.MoveRectTo(whichRect:rect,newCenterX:number,newCenterY:number)

参数:
- 矩形区域: rect
- 新中心X: number
- 新中心Y: number

返回: 无

示例:
```
-- 移动矩形到坐标
  jass.MoveRectTo(r, 100, 200)
```

源码: thirdparty/jass/common.lua

##### MoveRectToLoc

移动区域

签名: jass.MoveRectToLoc(whichRect:rect,newCenterLoc:location)

参数:
- 矩形区域: rect
- newCenterLoc: location

返回: 无

示例:
```
-- 移动矩形到点
  jass.MoveRectToLoc(r, loc)
```

源码: thirdparty/jass/common.lua

##### GetRectCenterX

区域中心的 X 坐标

签名: jass.GetRectCenterX(whichRect:rect) -> number

参数:
- 矩形区域: rect

返回: number

示例:
```
-- 获取矩形中心X坐标
  local x = jass.GetRectCenterX(rect)
  local y = jass.GetRectCenterY(rect)
```

源码: thirdparty/jass/common.lua

##### GetRectCenterY

区域中心的 Y 坐标

签名: jass.GetRectCenterY(whichRect:rect) -> number

参数:
- 矩形区域: rect

返回: number

示例:
```
-- 获取区域中心点坐标
  local x = jass.GetRectCenterX(rect)
  local y = jass.GetRectCenterY(rect)
```

源码: thirdparty/jass/common.lua

##### GetRectMinX

区域最小 X 坐标

签名: jass.GetRectMinX(whichRect:rect) -> number

参数:
- 矩形区域: rect

返回: number

示例:
```
-- 获取矩形最小X坐标
  local minX = jass.GetRectMinX(r)
```

源码: thirdparty/jass/common.lua

##### GetRectMinY

区域最小 Y 坐标

签名: jass.GetRectMinY(whichRect:rect) -> number

参数:
- 矩形区域: rect

返回: number

示例:
```
-- 获取矩形最小Y坐标
  local minY = jass.GetRectMinY(r)
```

源码: thirdparty/jass/common.lua

##### GetRectMaxX

区域最大 X 坐标

签名: jass.GetRectMaxX(whichRect:rect) -> number

参数:
- 矩形区域: rect

返回: number

示例:
```
-- 获取矩形最大X坐标
  local maxX = jass.GetRectMaxX(rect)
```

源码: thirdparty/jass/common.lua

##### GetRectMaxY

区域最大 Y 坐标

签名: jass.GetRectMaxY(whichRect:rect) -> number

参数:
- 矩形区域: rect

返回: number

示例:
```
-- 获取矩形最大Y坐标
  local maxY = jass.GetRectMaxY(r)
```

源码: thirdparty/jass/common.lua

##### CreateRegion

新建区域

签名: jass.CreateRegion() -> region

返回: region

示例:
```
-- 创建区域
  local region = jass.CreateRegion()
```

源码: thirdparty/jass/common.lua

##### RemoveRegion

删除不规则区域

签名: jass.RemoveRegion(whichRegion:region)

参数:
- whichRegion: region

返回: 无

示例:
```
-- 移除区域
  jass.RemoveRegion(reg)
```

源码: thirdparty/jass/common.lua

##### RegionAddRect

添加区域

签名: jass.RegionAddRect(whichRegion:region,r:rect)

参数:
- whichRegion: region
- 红色值: rect

返回: 无

示例:
```
-- 向区域添加矩形
  jass.RegionAddRect(region, rect)
```

源码: thirdparty/jass/common.lua

##### RegionClearRect

移除区域

签名: jass.RegionClearRect(whichRegion:region,r:rect)

参数:
- whichRegion: region
- 红色值: rect

返回: 无

示例:
```
-- 从区域移除矩形
  jass.RegionClearRect(reg, r)
```

源码: thirdparty/jass/common.lua

##### RegionAddCell

添加单元点(指定坐标)

签名: jass.RegionAddCell(whichRegion:region,x:number,y:number)

参数:
- whichRegion: region
- X坐标: number
- Y坐标: number

返回: 无

示例:
```
-- 区域添加单元格
  jass.RegionAddCell(reg, 0, 0)
```

源码: thirdparty/jass/common.lua

##### RegionAddCellAtLoc

添加单元点(指定点)

签名: jass.RegionAddCellAtLoc(whichRegion:region,whichLocation:location)

参数:
- whichRegion: region
- 位置: location

返回: 无

示例:
```
-- 区域添加单元格（通过点）
  jass.RegionAddCellAtLoc(reg, loc)
```

源码: thirdparty/jass/common.lua

##### RegionClearCell

移除单元点(指定坐标)

签名: jass.RegionClearCell(whichRegion:region,x:number,y:number)

参数:
- whichRegion: region
- X坐标: number
- Y坐标: number

返回: 无

示例:
```
-- 区域清除单元格
  jass.RegionClearCell(reg, 0, 0)
```

源码: thirdparty/jass/common.lua

##### RegionClearCellAtLoc

移除单元点(指定点)

签名: jass.RegionClearCellAtLoc(whichRegion:region,whichLocation:location)

参数:
- whichRegion: region
- 位置: location

返回: 无

示例:
```
-- 区域清除单元格（通过点）
  jass.RegionClearCellAtLoc(reg, loc)
```

源码: thirdparty/jass/common.lua

##### Location

转换坐标到点

签名: jass.Location(x:number,y:number) -> location

参数:
- X坐标: number
- Y坐标: number

返回: location

示例:
```
-- 创建点
  local loc = jass.Location(0, 0)
```

源码: thirdparty/jass/common.lua

##### RemoveLocation

清除点

签名: jass.RemoveLocation(whichLocation:location)

参数:
- 位置: location

返回: 无

示例:
```
-- 移除位置点
  jass.RemoveLocation(loc)
```

源码: thirdparty/jass/common.lua

##### MoveLocation

移动点

签名: jass.MoveLocation(whichLocation:location,newX:number,newY:number)

参数:
- 位置: location
- 新X: number
- 新Y: number

返回: 无

示例:
```
-- 移动位置点
  jass.MoveLocation(loc, x, y)
```

源码: thirdparty/jass/common.lua

##### GetLocationX

X 坐标

签名: jass.GetLocationX(whichLocation:location) -> number

参数:
- 位置: location

返回: number

示例:
```
-- 来源: engine\xmapi.lua
  ---@type fun(loc1:location,loc2:location,offset:number):number,number
  xmapi.XMLerpLoc = function(loc1, loc2, offset)
      return xmapi.XMLerp(jass.GetLocationX(loc1), jass.GetLocationY(loc1), jass.GetLocationX(loc2), jass.GetLocationY(loc2),
          offset)
  end
```

源码: thirdparty/jass/common.lua

##### GetLocationY

Y 坐标

签名: jass.GetLocationY(whichLocation:location) -> number

参数:
- 位置: location

返回: number

示例:
```
-- 来源: engine\xmapi.lua
  ---@type fun(loc1:location,loc2:location,offset:number):number,number
  xmapi.XMLerpLoc = function(loc1, loc2, offset)
      return xmapi.XMLerp(jass.GetLocationX(loc1), jass.GetLocationY(loc1), jass.GetLocationX(loc2), jass.GetLocationY(loc2),
          offset)
  end
```

源码: thirdparty/jass/common.lua

##### GetLocationZ

点的Z轴高度

签名: jass.GetLocationZ(whichLocation:location) -> number

参数:
- 位置: location

返回: number

示例:
```
-- 获取点Z坐标
  local z = jass.GetLocationZ(loc)
```

源码: thirdparty/jass/common.lua

##### IsUnitInRegion

在不规则区域内

签名: jass.IsUnitInRegion(whichRegion:region,whichUnit:unit) -> boolean

参数:
- whichRegion: region
- 单位: unit

返回: boolean

示例:
```
-- 检查单位是否在区域内
  local inRegion = jass.IsUnitInRegion(reg, u)
```

源码: thirdparty/jass/common.lua

##### IsPointInRegion

包含坐标

签名: jass.IsPointInRegion(whichRegion:region,x:number,y:number) -> boolean

参数:
- whichRegion: region
- X坐标: number
- Y坐标: number

返回: boolean

示例:
```
-- 检查点是否在区域内
  local inRegion = jass.IsPointInRegion(reg, 0, 0)
```

源码: thirdparty/jass/common.lua

##### IsLocationInRegion

包含点

签名: jass.IsLocationInRegion(whichRegion:region,whichLocation:location) -> boolean

参数:
- whichRegion: region
- 位置: location

返回: boolean

示例:
```
-- 检查点是否在区域内
  local inRegion = jass.IsLocationInRegion(loc, reg)
```

源码: thirdparty/jass/common.lua

##### GetWorldBounds

获取世界边界

签名: jass.GetWorldBounds() -> rect

返回: rect

示例:
```
-- 获取世界边界矩形
  local bounds = jass.GetWorldBounds()
```

源码: thirdparty/jass/common.lua

##### CreateTrigger

新建触发

签名: jass.CreateTrigger() -> trigger

返回: trigger

示例:
```
-- 创建触发器
  local trigger = jass.CreateTrigger()
```

源码: thirdparty/jass/common.lua

##### DestroyTrigger

删除触发器

签名: jass.DestroyTrigger(whichTrigger:trigger)

参数:
- 触发器: trigger

返回: 无

示例:
```
-- 销毁触发器
  jass.DestroyTrigger(trigger)
```

源码: thirdparty/jass/common.lua

##### ResetTrigger

重置触发器

签名: jass.ResetTrigger(whichTrigger:trigger)

参数:
- 触发器: trigger

返回: 无

示例:
```
-- 重置触发器
  jass.ResetTrigger(trig)
```

源码: thirdparty/jass/common.lua

##### EnableTrigger

打开触发器

签名: jass.EnableTrigger(whichTrigger:trigger)

参数:
- 触发器: trigger

返回: 无

示例:
```
-- 启用触发器
  jass.EnableTrigger(trig, true)
```

源码: thirdparty/jass/common.lua

##### DisableTrigger

关掉触发器

签名: jass.DisableTrigger(whichTrigger:trigger)

参数:
- 触发器: trigger

返回: 无

示例:
```
-- 禁用触发器
  jass.DisableTrigger(trig, true)
```

源码: thirdparty/jass/common.lua

##### IsTriggerEnabled

触发器打开

签名: jass.IsTriggerEnabled(whichTrigger:trigger) -> boolean

参数:
- 触发器: trigger

返回: boolean

示例:
```
-- 检查触发器是否启用
  local enabled = jass.IsTriggerEnabled(trig)
```

源码: thirdparty/jass/common.lua

##### TriggerWaitOnSleeps

触发器等待睡眠

签名: jass.TriggerWaitOnSleeps(whichTrigger:trigger,flag:boolean)

参数:
- 触发器: trigger
- 标志: boolean

返回: 无

示例:
```
-- 触发器等待睡眠
  jass.TriggerWaitOnSleeps(trig, true)
```

源码: thirdparty/jass/common.lua

##### IsTriggerWaitOnSleeps

触发器是否等待睡眠

签名: jass.IsTriggerWaitOnSleeps(whichTrigger:trigger) -> boolean

参数:
- 触发器: trigger

返回: boolean

示例:
```
-- 检查触发器是否等待睡眠
  local waiting = jass.IsTriggerWaitOnSleeps(trig)
```

源码: thirdparty/jass/common.lua

##### GetFilterUnit

匹配的单位

签名: jass.GetFilterUnit() -> unit

返回: unit

示例:
```
-- 来源: framework\jass_helper.lua
  self.group = jass.CreateGroup()
      self.filter = jass.Filter(function()
          self.callback(jass.GetFilterUnit())
          return false
      end)
```

源码: thirdparty/jass/common.lua

##### GetEnumUnit

选取的单位

签名: jass.GetEnumUnit() -> unit

返回: unit

示例:
```
-- 获取枚举单位
  local u = jass.GetEnumUnit()
```

源码: thirdparty/jass/common.lua

##### GetFilterDestructable

匹配的可毁坏物

签名: jass.GetFilterDestructable() -> destructable

返回: destructable

示例:
```
-- 获取过滤的可破坏物
  local d = jass.GetFilterDestructable()
```

源码: thirdparty/jass/common.lua

##### GetEnumDestructable

选取的可毁坏物

签名: jass.GetEnumDestructable() -> destructable

返回: destructable

示例:
```
-- 获取枚举的可破坏物
  local d = jass.GetEnumDestructable()
```

源码: thirdparty/jass/common.lua

##### GetFilterItem

匹配的物品

签名: jass.GetFilterItem() -> item

返回: item

示例:
```
-- 获取过滤物品
  local item = jass.GetFilterItem()
```

源码: thirdparty/jass/common.lua

##### GetEnumItem

选取的物品

签名: jass.GetEnumItem() -> item

返回: item

示例:
```
-- 获取枚举物品
  local item = jass.GetEnumItem()
```

源码: thirdparty/jass/common.lua

##### GetFilterPlayer

匹配的玩家

签名: jass.GetFilterPlayer() -> player

返回: player

示例:
```
-- 获取过滤玩家
  local p = jass.GetFilterPlayer()
```

源码: thirdparty/jass/common.lua

##### GetEnumPlayer

选取的玩家

签名: jass.GetEnumPlayer() -> player

返回: player

示例:
```
-- 获取枚举玩家
  local p = jass.GetEnumPlayer()
```

源码: thirdparty/jass/common.lua

##### GetTriggeringTrigger

当前触发器

签名: jass.GetTriggeringTrigger() -> trigger

返回: trigger

示例:
```
-- 获取触发器
  local trig = jass.GetTriggeringTrigger()
```

源码: thirdparty/jass/common.lua

##### GetTriggerEventId

获取触发事件ID

签名: jass.GetTriggerEventId() -> eventid

返回: eventid

示例:
```
-- 获取触发事件ID
  local eventId = jass.GetTriggerEventId()
```

源码: thirdparty/jass/common.lua

##### GetTriggerEvalCount

触发器赋值统计

签名: jass.GetTriggerEvalCount(whichTrigger:trigger) -> integer

参数:
- 触发器: trigger

返回: integer

示例:
```
-- 获取触发器评估次数
  local count = jass.GetTriggerEvalCount(trig)
```

源码: thirdparty/jass/common.lua

##### GetTriggerExecCount

触发器运行次数统计

签名: jass.GetTriggerExecCount(whichTrigger:trigger) -> integer

参数:
- 触发器: trigger

返回: integer

示例:
```
-- 获取触发器执行次数
  local count = jass.GetTriggerExecCount(trig)
```

源码: thirdparty/jass/common.lua

##### ExecuteFunc

运行函数

签名: jass.ExecuteFunc(funcName:string)

参数:
- 函数名: string

返回: 无

示例:
```
-- 来源: framework\jass_ext.lua
  Command.Add("xmfw", function(player, data)
          _sync_data = data
          jass.ExecuteFunc(data._trig)
          _sync_data = nil
      end)
```

源码: thirdparty/jass/common.lua

##### And

布尔与运算

签名: jass.And(operandA:boolexpr,operandB:boolexpr) -> boolexpr

参数:
- operandA: boolexpr
- operandB: boolexpr

返回: boolexpr

示例:
```
-- 逻辑与
  local andExpr = jass.And(cond1, cond2)
```

源码: thirdparty/jass/common.lua

##### Or

布尔或运算

签名: jass.Or(operandA:boolexpr,operandB:boolexpr) -> boolexpr

参数:
- operandA: boolexpr
- operandB: boolexpr

返回: boolexpr

示例:
```
-- 逻辑或
  local orExpr = jass.Or(cond1, cond2)
```

源码: thirdparty/jass/common.lua

##### Not

布尔非运算

签名: jass.Not(operand:boolexpr) -> boolexpr

参数:
- operand: boolexpr

返回: boolexpr

示例:
```
-- 逻辑非
  local notExpr = jass.Not(cond)
```

源码: thirdparty/jass/common.lua

##### Condition

限制条件为

签名: jass.Condition(func:code) -> conditionfunc

参数:
- func: code

返回: conditionfunc

示例:
```
-- 创建条件函数
  local cond = jass.Condition(function()
      return true
  end)
```

源码: thirdparty/jass/common.lua

##### DestroyCondition

销毁条件

签名: jass.DestroyCondition(c:conditionfunc)

参数:
- c: conditionfunc

返回: 无

示例:
```
-- 销毁条件函数
  jass.DestroyCondition(cond)
```

源码: thirdparty/jass/common.lua

##### Filter

过滤器

签名: jass.Filter(func:code) -> filterfunc

参数:
- func: code

返回: filterfunc

示例:
```
-- 创建过滤器
  local filter = jass.Filter(function()
      return true
  end)
```

源码: thirdparty/jass/common.lua

##### DestroyFilter

销毁过滤器

签名: jass.DestroyFilter(f:filterfunc)

参数:
- f: filterfunc

返回: 无

示例:
```
-- 销毁过滤函数
  jass.DestroyFilter(filter)
```

源码: thirdparty/jass/common.lua

##### DestroyBoolExpr

销毁布尔表达式

签名: jass.DestroyBoolExpr(e:boolexpr)

参数:
- e: boolexpr

返回: 无

示例:
```
-- 销毁布尔表达式
  jass.DestroyBoolExpr(boolexpr)
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterVariableEvent

变量的值

签名: jass.TriggerRegisterVariableEvent(whichTrigger:trigger,varName:string,opcode:limitop,limitval:number) -> event

参数:
- 触发器: trigger
- 变量名: string
- 操作码: limitop
- 限制值: number

返回: event

示例:
```
-- 注册变量事件
  jass.TriggerRegisterVariableEvent(trig, "udg_myVar", jass.EQUAL, 100)
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterTimerEvent

注册计时器事件

签名: jass.TriggerRegisterTimerEvent(whichTrigger:trigger,timeout:number,periodic:boolean) -> event

参数:
- 触发器: trigger
- 超时时间: number
- 是否循环: boolean

返回: event

示例:
```
-- 注册计时器事件
  jass.TriggerRegisterTimerEvent(trigger, 1.0, false)
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterTimerExpireEvent

注册计时器过期事件

签名: jass.TriggerRegisterTimerExpireEvent(whichTrigger:trigger,t:timer) -> event

参数:
- 触发器: trigger
- t: timer

返回: event

示例:
```
-- 注册计时器到期事件
  jass.TriggerRegisterTimerExpireEvent(trig, t)
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterGameStateEvent

注册游戏状态事件

签名: jass.TriggerRegisterGameStateEvent(whichTrigger:trigger,whichState:gamestate,opcode:limitop,limitval:number) -> event

参数:
- 触发器: trigger
- 游戏状态: gamestate
- 操作码: limitop
- 限制值: number

返回: event

示例:
```
-- 注册游戏状态事件
  jass.TriggerRegisterGameStateEvent(trig, jass.GAME_STATE_TIME_OF_DAY, jass.EQUAL, 12.0)
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterDialogEvent

注册对话框事件

签名: jass.TriggerRegisterDialogEvent(whichTrigger:trigger,whichDialog:dialog) -> event

参数:
- 触发器: trigger
- 对话框: dialog

返回: event

示例:
```
-- 注册对话框事件
  jass.TriggerRegisterDialogEvent(trig, dialog)
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterDialogButtonEvent

对话框按钮被点击

签名: jass.TriggerRegisterDialogButtonEvent(whichTrigger:trigger,whichButton:button) -> event

参数:
- 触发器: trigger
- 按钮: button

返回: event

示例:
```
-- 注册对话框按钮事件
  jass.TriggerRegisterDialogButtonEvent(trig, button)
```

源码: thirdparty/jass/common.lua

##### GetEventGameState

获取事件游戏状态

签名: jass.GetEventGameState() -> gamestate

返回: gamestate

示例:
```
-- 获取事件游戏状态
  local state = jass.GetEventGameState()
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterGameEvent

比赛游戏事件

签名: jass.TriggerRegisterGameEvent(whichTrigger:trigger,whichGameEvent:gameevent) -> event

参数:
- 触发器: trigger
- whichGameEvent: gameevent

返回: event

示例:
```
-- 注册游戏事件
  jass.TriggerRegisterGameEvent(trig, jass.EVENT_GAME_TOURNAMENT_FINISH_SOON)
```

源码: thirdparty/jass/common.lua

##### GetWinningPlayer

获取获胜玩家

签名: jass.GetWinningPlayer() -> player

返回: player

示例:
```
-- 获取获胜玩家
  local winner = jass.GetWinningPlayer()
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterEnterRegion

单位进入不规则区域(指定条件)

签名: jass.TriggerRegisterEnterRegion(whichTrigger:trigger,whichRegion:region,filter:boolexpr|nil) -> event

参数:
- 触发器: trigger
- whichRegion: region
- 过滤函数: boolexpr|nil

返回: event

示例:
```
-- 注册进入区域事件
  jass.TriggerRegisterEnterRegion(trigger, region, filter)
```

源码: thirdparty/jass/common.lua

##### GetTriggeringRegion

触发区域

签名: jass.GetTriggeringRegion() -> region

返回: region

示例:
```
-- 获取触发区域
  local reg = jass.GetTriggeringRegion()
```

源码: thirdparty/jass/common.lua

##### GetEnteringUnit

正在进入的单位

签名: jass.GetEnteringUnit() -> unit

返回: unit

示例:
```
-- 获取进入区域的单位
  local unit = jass.GetEnteringUnit()
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterLeaveRegion

单位离开不规则区域(指定条件)

签名: jass.TriggerRegisterLeaveRegion(whichTrigger:trigger,whichRegion:region,filter:boolexpr|nil) -> event

参数:
- 触发器: trigger
- whichRegion: region
- 过滤函数: boolexpr|nil

返回: event

示例:
```
-- 注册离开区域事件
  jass.TriggerRegisterLeaveRegion(trigger, region, filter)
```

源码: thirdparty/jass/common.lua

##### GetLeavingUnit

正在离开的单位

签名: jass.GetLeavingUnit() -> unit

返回: unit

示例:
```
-- 获取离开单位
  local u = jass.GetLeavingUnit()
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterTrackableHitEvent

鼠标点击可追踪物

签名: jass.TriggerRegisterTrackableHitEvent(whichTrigger:trigger,t:trackable) -> event

参数:
- 触发器: trigger
- t: trackable

返回: event

示例:
```
-- 注册可追踪点击事件
  jass.TriggerRegisterTrackableHitEvent(trig, trackable)
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterTrackableTrackEvent

鼠标移动到追踪对象

签名: jass.TriggerRegisterTrackableTrackEvent(whichTrigger:trigger,t:trackable) -> event

参数:
- 触发器: trigger
- t: trackable

返回: event

示例:
```
-- 注册可追踪追踪事件
  jass.TriggerRegisterTrackableTrackEvent(trig, trackable)
```

源码: thirdparty/jass/common.lua

##### GetTriggeringTrackable

事件响应 - 触发可追踪物

签名: jass.GetTriggeringTrackable() -> trackable

返回: trackable

示例:
```
-- 获取触发可追踪物
  local t = jass.GetTriggeringTrackable()
```

源码: thirdparty/jass/common.lua

##### GetClickedButton

获取点击的按钮

签名: jass.GetClickedButton() -> button

返回: button

示例:
```
-- 获取点击的按钮
  local button = jass.GetClickedButton()
```

源码: thirdparty/jass/common.lua

##### GetClickedDialog

获取点击的对话框

签名: jass.GetClickedDialog() -> dialog

返回: dialog

示例:
```
-- 获取点击的对话框
  local dialog = jass.GetClickedDialog()
```

源码: thirdparty/jass/common.lua

##### GetTournamentFinishSoonTimeRemaining

比赛剩余时间

签名: jass.GetTournamentFinishSoonTimeRemaining() -> number

返回: number

示例:
```
-- 获取锦标赛即将结束剩余时间
  local time = jass.GetTournamentFinishSoonTimeRemaining()
```

源码: thirdparty/jass/common.lua

##### GetTournamentFinishNowRule

比赛结束规则

签名: jass.GetTournamentFinishNowRule() -> integer

返回: integer

示例:
```
-- 获取锦标赛结束规则
  local rule = jass.GetTournamentFinishNowRule()
```

源码: thirdparty/jass/common.lua

##### GetTournamentFinishNowPlayer

获取比赛立即结束玩家

签名: jass.GetTournamentFinishNowPlayer() -> player

返回: player

示例:
```
-- 获取锦标赛结束玩家
  local p = jass.GetTournamentFinishNowPlayer()
```

源码: thirdparty/jass/common.lua

##### GetTournamentScore

对战比赛得分

签名: jass.GetTournamentScore(whichPlayer:player) -> integer

参数:
- 玩家: player

返回: integer

示例:
```
-- 获取锦标赛分数
  local score = jass.GetTournamentScore(p)
```

源码: thirdparty/jass/common.lua

##### GetSaveBasicFilename

存档文件名

签名: jass.GetSaveBasicFilename() -> string

返回: string

示例:
```
-- 获取保存文件名
  local filename = jass.GetSaveBasicFilename()
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterPlayerEvent

注册玩家事件

签名: jass.TriggerRegisterPlayerEvent(whichTrigger:trigger,whichPlayer:player,whichPlayerEvent:playerevent) -> event

参数:
- 触发器: trigger
- 玩家: player
- whichPlayerEvent: playerevent

返回: event

示例:
```
-- 注册玩家事件
  jass.TriggerRegisterPlayerEvent(trig, p, jass.EVENT_PLAYER_LEAVE)
```

源码: thirdparty/jass/common.lua

##### GetTriggerPlayer

触发玩家

签名: jass.GetTriggerPlayer() -> player

返回: player

示例:
```
-- 获取触发玩家
  local p = jass.GetTriggerPlayer()
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterPlayerUnitEvent

注册玩家单位事件

签名: jass.TriggerRegisterPlayerUnitEvent(whichTrigger:trigger,whichPlayer:player,whichPlayerUnitEvent:playerunitevent,filter:boolexpr|nil) -> event

参数:
- 触发器: trigger
- 玩家: player
- whichPlayerUnitEvent: playerunitevent
- 过滤函数: boolexpr|nil

返回: event

示例:
```
-- 来源: framework\unit_event_callback.lua
  jass.TriggerAddAction(trig, unitSelfEvent)
  PlayerHelper.AllPlayerDo(function (playerid,player)
      jass.TriggerRegisterPlayerUnitEvent(trig, player, jass.EVENT_PLAYER_UNIT_ISSUED_ORDER, nil)
  end)
-- 来源: framework\unit_event_callback.lua
jass.TriggerAddAction(trig, unitPointEvent)
PlayerHelper.AllPlayerDo(function (playerid,player)
    jass.TriggerRegisterPlayerUnitEvent(trig, player, jass.EVENT_PLAYER_UNIT_ISSUED_POINT_ORDER, nil)
end)
-- 来源: framework\unit_event_callback.lua
jass.TriggerAddAction(trig, unitTargetEvent)
PlayerHelper.AllPlayerDo(function (playerid,player)
    jass.TriggerRegisterPlayerUnitEvent(trig, player, jass.EVENT_PLAYER_UNIT_ISSUED_TARGET_ORDER, nil)
end)
```

源码: thirdparty/jass/common.lua

##### GetLevelingUnit

英雄升级

签名: jass.GetLevelingUnit() -> unit

返回: unit

示例:
```
-- 获取升级单位
  local u = jass.GetLevelingUnit()
```

源码: thirdparty/jass/common.lua

##### GetLearningUnit

学习技能的英雄

签名: jass.GetLearningUnit() -> unit

返回: unit

示例:
```
-- 获取学习单位
  local u = jass.GetLearningUnit()
```

源码: thirdparty/jass/common.lua

##### GetLearnedSkill

学习技能

签名: jass.GetLearnedSkill() -> integer

返回: integer

示例:
```
-- 获取学习技能
  local skill = jass.GetLearnedSkill()
```

源码: thirdparty/jass/common.lua

##### GetLearnedSkillLevel

学习的技能的等级

签名: jass.GetLearnedSkillLevel() -> integer

返回: integer

示例:
```
-- 获取学习技能等级
  local level = jass.GetLearnedSkillLevel()
```

源码: thirdparty/jass/common.lua

##### GetRevivableUnit

可复活的英雄

签名: jass.GetRevivableUnit() -> unit

返回: unit

示例:
```
-- 获取可复活单位
  local u = jass.GetRevivableUnit()
```

源码: thirdparty/jass/common.lua

##### GetRevivingUnit

复活英雄

签名: jass.GetRevivingUnit() -> unit

返回: unit

示例:
```
-- 获取复活单位
  local u = jass.GetRevivingUnit()
```

源码: thirdparty/jass/common.lua

##### GetAttacker

攻击的单位

签名: jass.GetAttacker() -> unit

返回: unit

示例:
```
-- 获取攻击者单位
  local attacker = jass.GetAttacker()
```

源码: thirdparty/jass/common.lua

##### GetRescuer

获取营救单位

签名: jass.GetRescuer() -> unit

返回: unit

示例:
```
-- 获取营救者
  local u = jass.GetRescuer()
```

源码: thirdparty/jass/common.lua

##### GetDyingUnit

垂死的单位

签名: jass.GetDyingUnit() -> unit

返回: unit

示例:
```
-- 在死亡事件中获取垂死的单位
  local deadUnit = jass.GetDyingUnit()
```

源码: thirdparty/jass/common.lua

##### GetKillingUnit

获取击杀单位

签名: jass.GetKillingUnit() -> unit

返回: unit

示例:
```
-- 在死亡事件中获取击杀单位
  local killer = jass.GetKillingUnit()
```

源码: thirdparty/jass/common.lua

##### GetDecayingUnit

尸体腐烂单位

签名: jass.GetDecayingUnit() -> unit

返回: unit

示例:
```
-- 获取腐化单位
  local u = jass.GetDecayingUnit()
```

源码: thirdparty/jass/common.lua

##### GetConstructingStructure

正在建造的建筑

签名: jass.GetConstructingStructure() -> unit

返回: unit

示例:
```
-- 获取建造中的建筑
  local u = jass.GetConstructingStructure()
```

源码: thirdparty/jass/common.lua

##### GetCancelledStructure

取消建造中的建筑

签名: jass.GetCancelledStructure() -> unit

返回: unit

示例:
```
-- 获取取消的建筑
  local u = jass.GetCancelledStructure()
```

源码: thirdparty/jass/common.lua

##### GetConstructedStructure

已建造的建筑

签名: jass.GetConstructedStructure() -> unit

返回: unit

示例:
```
-- 获取建造的建筑
  local u = jass.GetConstructedStructure()
```

源码: thirdparty/jass/common.lua

##### GetResearchingUnit

研究科技单位

签名: jass.GetResearchingUnit() -> unit

返回: unit

示例:
```
-- 获取研究单位
  local u = jass.GetResearchingUnit()
```

源码: thirdparty/jass/common.lua

##### GetResearched

研究的 科技-类型

签名: jass.GetResearched() -> integer

返回: integer

示例:
```
-- 获取研究项目
  local research = jass.GetResearched()
```

源码: thirdparty/jass/common.lua

##### GetTrainedUnitType

获取训练单位类型

签名: jass.GetTrainedUnitType() -> integer

返回: integer

示例:
```
-- 获取训练单位类型
  local unitType = jass.GetTrainedUnitType()
```

源码: thirdparty/jass/common.lua

##### GetTrainedUnit

获取训练单位

签名: jass.GetTrainedUnit() -> unit

返回: unit

示例:
```
-- 获取训练单位
  local u = jass.GetTrainedUnit()
```

源码: thirdparty/jass/common.lua

##### GetDetectedUnit

获取被侦测单位

签名: jass.GetDetectedUnit() -> unit

返回: unit

示例:
```
-- 获取探测单位
  local u = jass.GetDetectedUnit()
```

源码: thirdparty/jass/common.lua

##### GetSummoningUnit

正在召唤的单位

签名: jass.GetSummoningUnit() -> unit

返回: unit

示例:
```
-- 获取召唤单位
  local u = jass.GetSummoningUnit()
```

源码: thirdparty/jass/common.lua

##### GetSummonedUnit

已召唤单位

签名: jass.GetSummonedUnit() -> unit

返回: unit

示例:
```
-- 获取被召唤单位
  local u = jass.GetSummonedUnit()
```

源码: thirdparty/jass/common.lua

##### GetTransportUnit

获取运输单位

签名: jass.GetTransportUnit() -> unit

返回: unit

示例:
```
-- 获取运输单位
  local u = jass.GetTransportUnit()
```

源码: thirdparty/jass/common.lua

##### GetLoadedUnit

获取被装载单位

签名: jass.GetLoadedUnit() -> unit

返回: unit

示例:
```
-- 获取装载单位
  local u = jass.GetLoadedUnit()
```

源码: thirdparty/jass/common.lua

##### GetSellingUnit

出售单位

签名: jass.GetSellingUnit() -> unit

返回: unit

示例:
```
-- 获取出售者
  local u = jass.GetSellingUnit()
```

源码: thirdparty/jass/common.lua

##### GetSoldUnit

被出售单位

签名: jass.GetSoldUnit() -> unit

返回: unit

示例:
```
-- 获取出售单位
  local u = jass.GetSoldUnit()
```

源码: thirdparty/jass/common.lua

##### GetBuyingUnit

在购买的单位

签名: jass.GetBuyingUnit() -> unit

返回: unit

示例:
```
-- 获取购买单位
  local u = jass.GetBuyingUnit()
```

源码: thirdparty/jass/common.lua

##### GetSoldItem

卖出的物品

签名: jass.GetSoldItem() -> item

返回: item

示例:
```
-- 获取出售物品
  local item = jass.GetSoldItem()
```

源码: thirdparty/jass/common.lua

##### GetChangingUnit

改变了所有者的单位

签名: jass.GetChangingUnit() -> unit

返回: unit

示例:
```
-- 获取变更单位
  local u = jass.GetChangingUnit()
```

源码: thirdparty/jass/common.lua

##### GetChangingUnitPrevOwner

前一个所有者

签名: jass.GetChangingUnitPrevOwner() -> player

返回: player

示例:
```
-- 获取变更单位原所有者
  local p = jass.GetChangingUnitPrevOwner()
```

源码: thirdparty/jass/common.lua

##### GetManipulatingUnit

英雄操作物品

签名: jass.GetManipulatingUnit() -> unit

返回: unit

示例:
```
-- 获取操作单位
  local u = jass.GetManipulatingUnit()
```

源码: thirdparty/jass/common.lua

##### GetManipulatedItem

物品存在操作

签名: jass.GetManipulatedItem() -> item

返回: item

示例:
```
-- 获取被操作物品
  local item = jass.GetManipulatedItem()
```

源码: thirdparty/jass/common.lua

##### GetOrderedUnit

收到命令的单位

签名: jass.GetOrderedUnit() -> unit

返回: unit

示例:
```
-- 获取命令单位
  local u = jass.GetOrderedUnit()
```

源码: thirdparty/jass/common.lua

##### GetIssuedOrderId

获取发布命令ID

签名: jass.GetIssuedOrderId() -> integer

返回: integer

示例:
```
-- 获取发布的命令ID
  local orderId = jass.GetIssuedOrderId()
```

源码: thirdparty/jass/common.lua

##### GetOrderPointX

命令发布点X坐标

签名: jass.GetOrderPointX() -> number

返回: number

示例:
```
-- 获取命令目标点X坐标
  local x = jass.GetOrderPointX()
```

源码: thirdparty/jass/common.lua

##### GetOrderPointY

命令发布点Y坐标

签名: jass.GetOrderPointY() -> number

返回: number

示例:
```
-- 获取命令目标点Y坐标
  local y = jass.GetOrderPointY()
```

源码: thirdparty/jass/common.lua

##### GetOrderPointLoc

目标的位置

签名: jass.GetOrderPointLoc() -> location

返回: location

示例:
```
-- 来源: framework\unit_event_callback.lua
  local unit = lapi.GetTriggerUnit()
      local order = jass.GetIssuedOrderId()
      local p = jass.GetOrderPointLoc()
      print(string.format('点事件:0x%x',order))
      jass.RemoveLocation(p)
```

源码: thirdparty/jass/common.lua

##### GetOrderTarget

获取命令目标

签名: jass.GetOrderTarget() -> widget

返回: widget

示例:
```
-- 获取命令目标
  local target = jass.GetOrderTarget()
```

源码: thirdparty/jass/common.lua

##### GetOrderTargetDestructable

目标的可毁坏物

签名: jass.GetOrderTargetDestructable() -> destructable

返回: destructable

示例:
```
-- 获取命令目标可破坏物
  local d = jass.GetOrderTargetDestructable()
```

源码: thirdparty/jass/common.lua

##### GetOrderTargetItem

目标的物品

签名: jass.GetOrderTargetItem() -> item

返回: item

示例:
```
-- 获取命令目标物品
  local item = jass.GetOrderTargetItem()
```

源码: thirdparty/jass/common.lua

##### GetOrderTargetUnit

目标的单位

签名: jass.GetOrderTargetUnit() -> unit

返回: unit

示例:
```
-- 获取命令目标单位
  local targetUnit = jass.GetOrderTargetUnit()
```

源码: thirdparty/jass/common.lua

##### GetSpellAbilityUnit

技能单位

签名: jass.GetSpellAbilityUnit() -> unit

返回: unit

示例:
```
-- 获取施法单位
  local u = jass.GetSpellAbilityUnit()
```

源码: thirdparty/jass/common.lua

##### GetSpellAbilityId

使用的技能

签名: jass.GetSpellAbilityId() -> integer

返回: integer

示例:
```
-- 来源: game\skills.lua
  local player = jass.GetOwningPlayer(caster)
      local playerId = jass.GetPlayerId(player)
      local abilityId = jass.GetSpellAbilityId()
      local target = jass.GetSpellTargetUnit()
      local targetX = jass.GetSpellTargetX()
```

源码: thirdparty/jass/common.lua

##### GetSpellAbility

使用的技能

签名: jass.GetSpellAbility() -> ability

返回: ability

示例:
```
-- 获取施法技能
  local ability = jass.GetSpellAbility()
```

源码: thirdparty/jass/common.lua

##### GetSpellTargetLoc

对其使用技能的目标点

签名: jass.GetSpellTargetLoc() -> location

返回: location

示例:
```
-- 获取技能目标点
  local loc = jass.GetSpellTargetLoc()
```

源码: thirdparty/jass/common.lua

##### GetSpellTargetX

获取技能目标X坐标

签名: jass.GetSpellTargetX() -> number

返回: number

示例:
```
-- 来源: game\skills.lua
  local abilityId = jass.GetSpellAbilityId()
      local target = jass.GetSpellTargetUnit()
      local targetX = jass.GetSpellTargetX()
      local targetY = jass.GetSpellTargetY()
```

源码: thirdparty/jass/common.lua

##### GetSpellTargetY

获取技能目标Y坐标

签名: jass.GetSpellTargetY() -> number

返回: number

示例:
```
-- 来源: game\skills.lua
  local target = jass.GetSpellTargetUnit()
      local targetX = jass.GetSpellTargetX()
      local targetY = jass.GetSpellTargetY()
      
      local skill = SkillSystem.FindSkillByAbilityId(abilityId)
```

源码: thirdparty/jass/common.lua

##### GetSpellTargetDestructable

对其使用技能的目标可毁坏物

签名: jass.GetSpellTargetDestructable() -> destructable

返回: destructable

示例:
```
-- 获取施法目标可破坏物
  local d = jass.GetSpellTargetDestructable()
```

源码: thirdparty/jass/common.lua

##### GetSpellTargetItem

对其使用技能的目标物品

签名: jass.GetSpellTargetItem() -> item

返回: item

示例:
```
-- 获取施法目标物品
  local item = jass.GetSpellTargetItem()
```

源码: thirdparty/jass/common.lua

##### GetSpellTargetUnit

对其使用技能的目标单位

签名: jass.GetSpellTargetUnit() -> unit

返回: unit

示例:
```
-- 来源: game\skills.lua
  local playerId = jass.GetPlayerId(player)
      local abilityId = jass.GetSpellAbilityId()
      local target = jass.GetSpellTargetUnit()
      local targetX = jass.GetSpellTargetX()
      local targetY = jass.GetSpellTargetY()
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterPlayerAllianceChange

联盟状态改变(特殊)

签名: jass.TriggerRegisterPlayerAllianceChange(whichTrigger:trigger,whichPlayer:player,whichAlliance:alliancetype) -> event

参数:
- 触发器: trigger
- 玩家: player
- whichAlliance: alliancetype

返回: event

示例:
```
-- 注册玩家联盟变更事件
  jass.TriggerRegisterPlayerAllianceChange(trig, p, jass.ALLIANCE_SHARED_VISION, true)
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterPlayerStateEvent

属性

签名: jass.TriggerRegisterPlayerStateEvent(whichTrigger:trigger,whichPlayer:player,whichState:playerstate,opcode:limitop,limitval:number) -> event

参数:
- 触发器: trigger
- 玩家: player
- 玩家状态: playerstate
- 操作码: limitop
- 限制值: number

返回: event

示例:
```
-- 注册玩家状态事件
  jass.TriggerRegisterPlayerStateEvent(trig, p, jass.PLAYER_STATE_RESOURCE_GOLD, jass.EQUAL, 1000)
```

源码: thirdparty/jass/common.lua

##### GetEventPlayerState

获取事件玩家状态

签名: jass.GetEventPlayerState() -> playerstate

返回: playerstate

示例:
```
-- 获取事件玩家状态
  local state = jass.GetEventPlayerState()
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterPlayerChatEvent

玩家输入聊天信息

签名: jass.TriggerRegisterPlayerChatEvent(whichTrigger:trigger,whichPlayer:player,chatMessageToDetect:string,exactMatchOnly:boolean) -> event

参数:
- 触发器: trigger
- 玩家: player
- 检测聊天消息: string
- 是否完全匹配: boolean

返回: event

示例:
```
-- 注册玩家聊天事件
  jass.TriggerRegisterPlayerChatEvent(trigger, player, "", false)
```

源码: thirdparty/jass/common.lua

##### GetEventPlayerChatString

输入的聊天字符

签名: jass.GetEventPlayerChatString() -> string

返回: string

示例:
```
-- 获取玩家聊天字符串
  local chatStr = jass.GetEventPlayerChatString()
```

源码: thirdparty/jass/common.lua

##### GetEventPlayerChatStringMatched

匹配的聊天字符

签名: jass.GetEventPlayerChatStringMatched() -> string

返回: string

示例:
```
-- 获取匹配的聊天字符串
  local str = jass.GetEventPlayerChatStringMatched()
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterDeathEvent

可毁坏物死亡

签名: jass.TriggerRegisterDeathEvent(whichTrigger:trigger,whichWidget:widget) -> event

参数:
- 触发器: trigger
- 物体: widget

返回: event

示例:
```
-- 注册死亡事件
  jass.TriggerRegisterDeathEvent(trig, u)
```

源码: thirdparty/jass/common.lua

##### GetTriggerUnit

触发单位

签名: jass.GetTriggerUnit() -> unit

返回: unit

示例:
```
-- 获取触发单位
  local unit = jass.GetTriggerUnit()
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterUnitStateEvent

注册单位状态事件

签名: jass.TriggerRegisterUnitStateEvent(whichTrigger:trigger,whichUnit:unit,whichState:unitstate,opcode:limitop,limitval:number) -> event

参数:
- 触发器: trigger
- 单位: unit
- 单位状态: unitstate
- 操作码: limitop
- 限制值: number

返回: event

示例:
```
-- 注册单位状态事件
  jass.TriggerRegisterUnitStateEvent(trig, u, jass.UNIT_STATE_LIFE, jass.LESS_THAN, 100)
```

源码: thirdparty/jass/common.lua

##### GetEventUnitState

获取单位状态

签名: jass.GetEventUnitState() -> unitstate

返回: unitstate

示例:
```
-- 获取事件单位状态
  local state = jass.GetEventUnitState(jass.UNIT_STATE_LIFE)
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterUnitEvent

详细单位的事件

签名: jass.TriggerRegisterUnitEvent(whichTrigger:trigger,whichUnit:unit,whichEvent:unitevent) -> event

参数:
- 触发器: trigger
- 单位: unit
- 单位事件: unitevent

返回: event

示例:
```
-- 注册单位事件
  jass.TriggerRegisterUnitEvent(trigger, unit, jass.EVENT_UNIT_DAMAGED)
```

源码: thirdparty/jass/common.lua

##### GetEventDamage

被伤害的生命值

签名: jass.GetEventDamage() -> number

返回: number

示例:
```
-- 来源: quick\unit_event\damageper_event.lua
  ---@return number 伤害值
  function DamagePerEvent.GetEventDamage()
      return jass.GetEventDamage()
  end
-- 来源: quick\unit_event\damage_event.lua
---@return number 伤害值
function DamageEvent.GetEventDamage()
    return jass.GetEventDamage()
end
```

源码: thirdparty/jass/common.lua

##### GetEventDamageSource

伤害来源

签名: jass.GetEventDamageSource() -> unit

返回: unit

示例:
```
-- 获取伤害来源
  local source = jass.GetEventDamageSource()
```

源码: thirdparty/jass/common.lua

##### GetEventDetectingPlayer

获取事件检测玩家

签名: jass.GetEventDetectingPlayer() -> player

返回: player

示例:
```
-- 获取事件探测玩家
  local p = jass.GetEventDetectingPlayer()
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterFilterUnitEvent

注册过滤单位事件

签名: jass.TriggerRegisterFilterUnitEvent(whichTrigger:trigger,whichUnit:unit,whichEvent:unitevent,filter:boolexpr) -> event

参数:
- 触发器: trigger
- 单位: unit
- whichEvent: unitevent
- 过滤函数: boolexpr

返回: event

示例:
```
-- 注册过滤单位事件
  jass.TriggerRegisterFilterUnitEvent(trig, u, jass.UNIT_EVENT_DAMAGED, nil)
```

源码: thirdparty/jass/common.lua

##### GetEventTargetUnit

目标单位

签名: jass.GetEventTargetUnit() -> unit

返回: unit

示例:
```
-- 获取事件目标单位
  local u = jass.GetEventTargetUnit()
```

源码: thirdparty/jass/common.lua

##### TriggerRegisterUnitInRange

注册单位范围事件

签名: jass.TriggerRegisterUnitInRange(whichTrigger:trigger,whichUnit:unit,range:number,filter:boolexpr) -> event

参数:
- 触发器: trigger
- 单位: unit
- 范围: number
- 过滤函数: boolexpr

返回: event

示例:
```
-- 注册单位范围事件
  jass.TriggerRegisterUnitInRange(trig, u, 500, nil)
```

源码: thirdparty/jass/common.lua

##### TriggerAddCondition

添加触发器限制条件

签名: jass.TriggerAddCondition(whichTrigger:trigger,condition:boolexpr) -> triggercondition

参数:
- 触发器: trigger
- 条件: boolexpr

返回: triggercondition

示例:
```
-- 添加触发器条件
  jass.TriggerAddCondition(trigger, jass.Condition(function()
      return true
  end))
```

源码: thirdparty/jass/common.lua

##### TriggerRemoveCondition

移除触发器条件

签名: jass.TriggerRemoveCondition(whichTrigger:trigger,whichCondition:triggercondition)

参数:
- 触发器: trigger
- whichCondition: triggercondition

返回: 无

示例:
```
-- 移除触发条件
  jass.TriggerRemoveCondition(trig, condition)
```

源码: thirdparty/jass/common.lua

##### TriggerClearConditions

清空触发器条件

签名: jass.TriggerClearConditions(whichTrigger:trigger)

参数:
- 触发器: trigger

返回: 无

示例:
```
-- 清除触发条件
  jass.TriggerClearConditions(trig)
```

源码: thirdparty/jass/common.lua

##### TriggerAddAction

添加触发器动作

签名: jass.TriggerAddAction(whichTrigger:trigger,actionFunc:code) -> triggeraction

参数:
- 触发器: trigger
- actionFunc: code

返回: triggeraction

示例:
```
-- 添加触发器动作
  jass.TriggerAddAction(trigger, function()
      -- 触发器动作
  end)
```

源码: thirdparty/jass/common.lua

##### TriggerRemoveAction

移除触发器动作

签名: jass.TriggerRemoveAction(whichTrigger:trigger,whichAction:triggeraction)

参数:
- 触发器: trigger
- whichAction: triggeraction

返回: 无

示例:
```
-- 移除触发动作
  jass.TriggerRemoveAction(trig, action)
```

源码: thirdparty/jass/common.lua

##### TriggerClearActions

清空触发器动作

签名: jass.TriggerClearActions(whichTrigger:trigger)

参数:
- 触发器: trigger

返回: 无

示例:
```
-- 清除触发动作
  jass.TriggerClearActions(trig)
```

源码: thirdparty/jass/common.lua

##### TriggerSleepAction

等待

签名: jass.TriggerSleepAction(timeout:number)

参数:
- 超时时间: number

返回: 无

示例:
```
-- 触发器睡眠动作
  jass.TriggerSleepAction(1.0)
```

源码: thirdparty/jass/common.lua

##### TriggerWaitForSound

触发器等待声音

签名: jass.TriggerWaitForSound(s:sound,offset:number)

参数:
- 声音: sound
- 偏移量: number

返回: 无

示例:
```
-- 等待声音
  jass.TriggerWaitForSound(sound, 0)
```

源码: thirdparty/jass/common.lua

##### TriggerEvaluate

触发器条件成立

签名: jass.TriggerEvaluate(whichTrigger:trigger) -> boolean

参数:
- 触发器: trigger

返回: boolean

示例:
```
-- 评估触发器条件
  local result = jass.TriggerEvaluate(trig)
```

源码: thirdparty/jass/common.lua

##### TriggerExecute

运行触发器 (忽略条件)

签名: jass.TriggerExecute(whichTrigger:trigger)

参数:
- 触发器: trigger

返回: 无

示例:
```
-- 执行触发器
  jass.TriggerExecute(trig)
```

源码: thirdparty/jass/common.lua

##### TriggerExecuteWait

触发器执行等待

签名: jass.TriggerExecuteWait(whichTrigger:trigger)

参数:
- 触发器: trigger

返回: 无

示例:
```
-- 执行触发器并等待
  jass.TriggerExecuteWait(trig)
```

源码: thirdparty/jass/common.lua

##### TriggerSyncStart

触发器同步开始

签名: jass.TriggerSyncStart()

返回: 无

示例:
```
-- 触发器同步开始
  jass.TriggerSyncStart()
```

源码: thirdparty/jass/common.lua

##### TriggerSyncReady

触发器同步就绪

签名: jass.TriggerSyncReady()

返回: 无

示例:
```
-- 触发器同步就绪
  jass.TriggerSyncReady()
```

源码: thirdparty/jass/common.lua

##### GetWidgetLife

获取物件生命值

签名: jass.GetWidgetLife(whichWidget:widget) -> number

参数:
- 物体: widget

返回: number

示例:
```
-- 获取控件生命
  local life = jass.GetWidgetLife(widget)
```

源码: thirdparty/jass/common.lua

##### SetWidgetLife

设置物件生命值

签名: jass.SetWidgetLife(whichWidget:widget,newLife:number)

参数:
- 物体: widget
- 新生命值: number

返回: 无

示例:
```
-- 设置控件生命
  jass.SetWidgetLife(widget, 100)
```

源码: thirdparty/jass/common.lua

##### GetWidgetX

获取物件X坐标

签名: jass.GetWidgetX(whichWidget:widget) -> number

参数:
- 物体: widget

返回: number

示例:
```
-- 获取控件X坐标
  local x = jass.GetWidgetX(widget)
```

源码: thirdparty/jass/common.lua

##### GetWidgetY

获取物件Y坐标

签名: jass.GetWidgetY(whichWidget:widget) -> number

参数:
- 物体: widget

返回: number

示例:
```
-- 获取控件Y坐标
  local y = jass.GetWidgetY(widget)
```

源码: thirdparty/jass/common.lua

##### GetTriggerWidget

获取触发物件

签名: jass.GetTriggerWidget() -> widget

返回: widget

示例:
```
-- 获取触发控件
  local widget = jass.GetTriggerWidget()
```

源码: thirdparty/jass/common.lua

##### CreateDestructable

新建可破坏物

签名: jass.CreateDestructable(objectid:integer,x:number,y:number,face:number,scale:number,variation:integer) -> destructable

参数:
- 对象ID: integer
- X坐标: number
- Y坐标: number
- 朝向: number
- 缩放比例: number
- 变体: integer

返回: destructable

示例:
```
-- 创建可破坏物
  local d = jass.CreateDestructable(s2id('ATtr'), 0, 0, 0, 1, 0)
```

源码: thirdparty/jass/common.lua

##### CreateDestructableZ

新建可破坏物

签名: jass.CreateDestructableZ(objectid:integer,x:number,y:number,z:number,face:number,scale:number,variation:integer) -> destructable

参数:
- 对象ID: integer
- X坐标: number
- Y坐标: number
- Z坐标: number
- 朝向: number
- 缩放比例: number
- 变体: integer

返回: destructable

示例:
```
-- 创建可破坏物（带Z坐标）
  local d = jass.CreateDestructableZ(s2id('ATtr'), 0, 0, 0, 1, 0)
```

源码: thirdparty/jass/common.lua

##### CreateDeadDestructable

新建死亡可破坏物

签名: jass.CreateDeadDestructable(objectid:integer,x:number,y:number,face:number,scale:number,variation:integer) -> destructable

参数:
- 对象ID: integer
- X坐标: number
- Y坐标: number
- 朝向: number
- 缩放比例: number
- 变体: integer

返回: destructable

示例:
```
-- 创建死亡的可破坏物
  local d = jass.CreateDeadDestructable(s2id('ATtr'), 0, 0, 0, 1, 0)
```

源码: thirdparty/jass/common.lua

##### CreateDeadDestructableZ

新建可破坏物(死亡的)

签名: jass.CreateDeadDestructableZ(objectid:integer,x:number,y:number,z:number,face:number,scale:number,variation:integer) -> destructable

参数:
- 对象ID: integer
- X坐标: number
- Y坐标: number
- Z坐标: number
- 朝向: number
- 缩放比例: number
- 变体: integer

返回: destructable

示例:
```
-- 创建死亡的可破坏物（带Z坐标）
  local d = jass.CreateDeadDestructableZ(s2id('ATtr'), 0, 0, 0, 0, 1, 0)
```

源码: thirdparty/jass/common.lua

##### RemoveDestructable

删除 可毁坏物

签名: jass.RemoveDestructable(d:destructable)

参数:
- d: destructable

返回: 无

示例:
```
-- 移除可破坏物
  jass.RemoveDestructable(d)
```

源码: thirdparty/jass/common.lua

##### KillDestructable

杀死 可毁坏物

签名: jass.KillDestructable(d:destructable)

参数:
- d: destructable

返回: 无

示例:
```
-- 杀死可破坏物
  jass.KillDestructable(d)
```

源码: thirdparty/jass/common.lua

##### SetDestructableInvulnerable

设置可破坏物无敌

签名: jass.SetDestructableInvulnerable(d:destructable,flag:boolean)

参数:
- d: destructable
- 标志: boolean

返回: 无

示例:
```
-- 设置可破坏物无敌
  jass.SetDestructableInvulnerable(d, true)
```

源码: thirdparty/jass/common.lua

##### IsDestructableInvulnerable

可破坏物是否无敌

签名: jass.IsDestructableInvulnerable(d:destructable) -> boolean

参数:
- d: destructable

返回: boolean

示例:
```
-- 检查可破坏物是否无敌
  local invul = jass.IsDestructableInvulnerable(d)
```

源码: thirdparty/jass/common.lua

##### EnumDestructablesInRect

选取可破坏物(矩形区域)

签名: jass.EnumDestructablesInRect(r:rect,filter:boolexpr,actionFunc:code?)

参数:
- 红色值: rect
- 过滤函数: boolexpr
- actionFunc: code?

返回: 无

示例:
```
-- 枚举矩形内可破坏物
  jass.EnumDestructablesInRect(r, nil, function() end)
```

源码: thirdparty/jass/common.lua

##### GetDestructableTypeId

建筑的类型

签名: jass.GetDestructableTypeId(d:destructable) -> integer

参数:
- d: destructable

返回: integer

示例:
```
-- 获取可破坏物类型ID
  local typeId = jass.GetDestructableTypeId(d)
```

源码: thirdparty/jass/common.lua

##### GetDestructableX

可破坏物所在X轴坐标

签名: jass.GetDestructableX(d:destructable) -> number

参数:
- d: destructable

返回: number

示例:
```
-- 获取可破坏物X坐标
  local x = jass.GetDestructableX(d)
```

源码: thirdparty/jass/common.lua

##### GetDestructableY

可破坏物所在Y轴坐标

签名: jass.GetDestructableY(d:destructable) -> number

参数:
- d: destructable

返回: number

示例:
```
-- 获取可破坏物Y坐标
  local y = jass.GetDestructableY(d)
```

源码: thirdparty/jass/common.lua

##### SetDestructableLife

设置 可毁坏物 生命 (值)

签名: jass.SetDestructableLife(d:destructable,life:number)

参数:
- 可破坏物: destructable
- 生命值: number

返回: 无

示例:
```
-- 设置可破坏物生命
  jass.SetDestructableLife(d, 100)
```

源码: thirdparty/jass/common.lua

##### GetDestructableLife

生命值 (可毁坏物)

签名: jass.GetDestructableLife(d:destructable) -> number

参数:
- d: destructable

返回: number

示例:
```
-- 获取可破坏物生命
  local life = jass.GetDestructableLife(d)
```

源码: thirdparty/jass/common.lua

##### SetDestructableMaxLife

设置可破坏物最大生命值

签名: jass.SetDestructableMaxLife(d:destructable,max:number)

参数:
- 可破坏物: destructable
- 最大值: number

返回: 无

示例:
```
-- 设置可破坏物最大生命
  jass.SetDestructableMaxLife(d, 100)
```

源码: thirdparty/jass/common.lua

##### GetDestructableMaxLife

最大生命值 (可毁坏物)

签名: jass.GetDestructableMaxLife(d:destructable) -> number

参数:
- d: destructable

返回: number

示例:
```
-- 获取可破坏物最大生命
  local maxLife = jass.GetDestructableMaxLife(d)
```

源码: thirdparty/jass/common.lua

##### DestructableRestoreLife

复活 可毁坏物

签名: jass.DestructableRestoreLife(d:destructable,life:number,birth:boolean)

参数:
- 可破坏物: destructable
- 生命值: number
- 是否播放出生动画: boolean

返回: 无

示例:
```
-- 恢复可破坏物生命
  jass.DestructableRestoreLife(d, 100, true)
```

源码: thirdparty/jass/common.lua

##### QueueDestructableAnimation

排队可破坏物动画

签名: jass.QueueDestructableAnimation(d:destructable,whichAnimation:string)

参数:
- 可破坏物: destructable
- 动画名称: string

返回: 无

示例:
```
-- 队列可破坏物动画
  jass.QueueDestructableAnimation(d, "death")
```

源码: thirdparty/jass/common.lua

##### SetDestructableAnimation

设置可破坏物动画

签名: jass.SetDestructableAnimation(d:destructable,whichAnimation:string)

参数:
- 可破坏物: destructable
- 动画名称: string

返回: 无

示例:
```
-- 设置可破坏物动画
  jass.SetDestructableAnimation(d, "death")
```

源码: thirdparty/jass/common.lua

##### SetDestructableAnimationSpeed

改变可破坏物动画播放速度

签名: jass.SetDestructableAnimationSpeed(d:destructable,speedFactor:number)

参数:
- 可破坏物: destructable
- 速度系数: number

返回: 无

示例:
```
-- 设置可破坏物动画速度
  jass.SetDestructableAnimationSpeed(d, 1.0)
```

源码: thirdparty/jass/common.lua

##### ShowDestructable

显示/隐藏

签名: jass.ShowDestructable(d:destructable,flag:boolean)

参数:
- d: destructable
- 标志: boolean

返回: 无

示例:
```
-- 显示可破坏物
  jass.ShowDestructable(d, true)
```

源码: thirdparty/jass/common.lua

##### GetDestructableOccluderHeight

闭塞高度 (可毁坏物)

签名: jass.GetDestructableOccluderHeight(d:destructable) -> number

参数:
- d: destructable

返回: number

示例:
```
-- 获取可破坏物遮挡高度
  local height = jass.GetDestructableOccluderHeight(d)
```

源码: thirdparty/jass/common.lua

##### SetDestructableOccluderHeight

设置闭塞高度

签名: jass.SetDestructableOccluderHeight(d:destructable,height:number)

参数:
- d: destructable
- 高度: number

返回: 无

示例:
```
-- 设置可破坏物遮挡高度
  jass.SetDestructableOccluderHeight(d, 100)
```

源码: thirdparty/jass/common.lua

##### GetDestructableName

可毁坏物的名字

签名: jass.GetDestructableName(d:destructable) -> string

参数:
- d: destructable

返回: string

示例:
```
-- 获取可破坏物名称
  local name = jass.GetDestructableName(d)
```

源码: thirdparty/jass/common.lua

##### GetTriggerDestructable

获取触发可破坏物

签名: jass.GetTriggerDestructable() -> destructable

返回: destructable

示例:
```
-- 获取触发可破坏物
  local d = jass.GetTriggerDestructable()
```

源码: thirdparty/jass/common.lua

##### CreateItem

创建

签名: jass.CreateItem(itemid:integer,x:number,y:number) -> item

参数:
- 物品ID: integer
- X坐标: number
- Y坐标: number

返回: item

示例:
```
-- 创建物品
  local item = jass.CreateItem(itemTypeId, x, y)
```

源码: thirdparty/jass/common.lua

##### RemoveItem

删除物品

签名: jass.RemoveItem(whichItem:item)

参数:
- 物品: item

返回: 无

示例:
```
-- 删除物品
  jass.RemoveItem(item)
```

源码: thirdparty/jass/common.lua

##### GetItemPlayer

物品的所有者

签名: jass.GetItemPlayer(whichItem:item) -> player

参数:
- 物品: item

返回: player

示例:
```
-- 获取物品所属玩家
  local p = jass.GetItemPlayer(item)
```

源码: thirdparty/jass/common.lua

##### GetItemTypeId

物品的类别

签名: jass.GetItemTypeId(i:item) -> integer

参数:
- i: item

返回: integer

示例:
```
-- 来源: engine\dzapi.lua
  ---@param value item 物品
  function dzapi.DzAPI_Map_Ladder_SubmitItemData(whichPlayer, key, value)
      dzapi.DzAPI_Map_Ladder_SubmitItemIdData(whichPlayer, key, jass.GetItemTypeId(value))
  end
-- 来源: quick\attribute\attribute_preread.lua
-- local function _pickupItem(unit, item)
--     unit = UnitManage.Get(unit)
--     local itemid = jass.GetItemTypeId(item)
--     local attr
--     for i = 1, AttributeItemConfig.GetAttributeCount(itemid) do
-- 来源: quick\attribute\attribute_preread.lua
-- local function _dropItem(unit, item)
--     unit = UnitManage.Get(unit)
--     local itemid = jass.GetItemTypeId(item)
--     local attr
--     for i = 1, AttributeItemConfig.GetAttributeCount(itemid) do
```

源码: thirdparty/jass/common.lua

##### GetItemX

物品的X轴坐标

签名: jass.GetItemX(i:item) -> number

参数:
- i: item

返回: number

示例:
```
-- 获取物品X坐标
  local x = jass.GetItemX(item)
```

源码: thirdparty/jass/common.lua

##### GetItemY

物品的Y轴坐标

签名: jass.GetItemY(i:item) -> number

参数:
- i: item

返回: number

示例:
```
-- 获取物品Y坐标
  local y = jass.GetItemY(item)
```

源码: thirdparty/jass/common.lua

##### SetItemPosition

移动物品到坐标(立即)(指定坐标)

签名: jass.SetItemPosition(i:item,x:number,y:number)

参数:
- i: item
- X坐标: number
- Y坐标: number

返回: 无

示例:
```
-- 设置物品位置
  jass.SetItemPosition(item, 100, 200)
```

源码: thirdparty/jass/common.lua

##### SetItemDropOnDeath

设置物品死亡掉落

签名: jass.SetItemDropOnDeath(whichItem:item,flag:boolean)

参数:
- 物品: item
- 标志: boolean

返回: 无

示例:
```
-- 设置物品死亡掉落
  jass.SetItemDropOnDeath(item, true)
```

源码: thirdparty/jass/common.lua

##### SetItemDroppable

设置物品可丢弃

签名: jass.SetItemDroppable(i:item,flag:boolean)

参数:
- i: item
- 标志: boolean

返回: 无

示例:
```
-- 设置物品可掉落
  jass.SetItemDroppable(item, true)
```

源码: thirdparty/jass/common.lua

##### SetItemPawnable

设置物品能否变卖

签名: jass.SetItemPawnable(i:item,flag:boolean)

参数:
- i: item
- 标志: boolean

返回: 无

示例:
```
-- 设置物品可典当
  jass.SetItemPawnable(item, true)
```

源码: thirdparty/jass/common.lua

##### SetItemPlayer

设置物品玩家

签名: jass.SetItemPlayer(whichItem:item,whichPlayer:player,changeColor:boolean)

参数:
- 物品: item
- 玩家: player
- 是否改变颜色: boolean

返回: 无

示例:
```
-- 设置物品所属玩家
  jass.SetItemPlayer(item, p, true)
```

源码: thirdparty/jass/common.lua

##### SetItemInvulnerable

设置物品无敌

签名: jass.SetItemInvulnerable(whichItem:item,flag:boolean)

参数:
- 物品: item
- 标志: boolean

返回: 无

示例:
```
-- 设置物品无敌
  jass.SetItemInvulnerable(item, true)
```

源码: thirdparty/jass/common.lua

##### IsItemInvulnerable

物品是无敌的

签名: jass.IsItemInvulnerable(whichItem:item) -> boolean

参数:
- 物品: item

返回: boolean

示例:
```
-- 检查物品是否无敌
  local invul = jass.IsItemInvulnerable(item)
```

源码: thirdparty/jass/common.lua

##### SetItemVisible

显示/隐藏

签名: jass.SetItemVisible(whichItem:item,show:boolean)

参数:
- 物品: item
- 是否显示: boolean

返回: 无

示例:
```
-- 来源: quick\item\item.lua
  ---@param b boolean 是否可见
  function QItem:SetVisible(b)
      jass.SetItemVisible(self._item, b)
  end
```

源码: thirdparty/jass/common.lua

##### IsItemVisible

物品可见

签名: jass.IsItemVisible(whichItem:item) -> boolean

参数:
- 物品: item

返回: boolean

示例:
```
-- 来源: quick\item\item.lua
  ---@return boolean 是否可见
  function QItem:IsVisible()
      return jass.IsItemVisible(self._item)
  end
```

源码: thirdparty/jass/common.lua

##### IsItemOwned

物品所有者

签名: jass.IsItemOwned(whichItem:item) -> boolean

参数:
- 物品: item

返回: boolean

示例:
```
-- 检查物品是否被拥有
  local owned = jass.IsItemOwned(item)
```

源码: thirdparty/jass/common.lua

##### IsItemPowerup

物品是拾取时自动使用的

签名: jass.IsItemPowerup(whichItem:item) -> boolean

参数:
- 物品: item

返回: boolean

示例:
```
-- 检查物品是否是强化物品
  local powerup = jass.IsItemPowerup(item)
```

源码: thirdparty/jass/common.lua

##### IsItemSellable

物品可被市场随机出售

签名: jass.IsItemSellable(whichItem:item) -> boolean

参数:
- 物品: item

返回: boolean

示例:
```
-- 检查物品是否可出售
  local sellable = jass.IsItemSellable(item)
```

源码: thirdparty/jass/common.lua

##### IsItemPawnable

物品可被抵押

签名: jass.IsItemPawnable(whichItem:item) -> boolean

参数:
- 物品: item

返回: boolean

示例:
```
-- 检查物品是否可典当
  local pawnable = jass.IsItemPawnable(item)
```

源码: thirdparty/jass/common.lua

##### IsItemIdPowerup

物品ID是否自动使用

签名: jass.IsItemIdPowerup(itemId:integer) -> boolean

参数:
- 物品ID: integer

返回: boolean

示例:
```
-- 检查物品ID是否是强化物品
  local powerup = jass.IsItemIdPowerup(itemId)
```

源码: thirdparty/jass/common.lua

##### IsItemIdSellable

物品ID是否可出售

签名: jass.IsItemIdSellable(itemId:integer) -> boolean

参数:
- 物品ID: integer

返回: boolean

示例:
```
-- 检查物品ID是否可出售
  local sellable = jass.IsItemIdSellable(itemId)
```

源码: thirdparty/jass/common.lua

##### IsItemIdPawnable

物品ID是否可抵押

签名: jass.IsItemIdPawnable(itemId:integer) -> boolean

参数:
- 物品ID: integer

返回: boolean

示例:
```
-- 检查物品ID是否可典当
  local pawnable = jass.IsItemIdPawnable(itemId)
```

源码: thirdparty/jass/common.lua

##### EnumItemsInRect

选取物品(矩形区域)

签名: jass.EnumItemsInRect(r:rect,filter:boolexpr,actionFunc:code|nil)

参数:
- 红色值: rect
- 过滤函数: boolexpr
- actionFunc: code|nil

返回: 无

示例:
```
-- 枚举矩形内的物品
  jass.EnumItemsInRect(r, filter, action)
```

源码: thirdparty/jass/common.lua

##### GetItemLevel

物品等级

签名: jass.GetItemLevel(whichItem:item) -> integer

参数:
- 物品: item

返回: integer

示例:
```
-- 获取物品等级
  local level = jass.GetItemLevel(item)
```

源码: thirdparty/jass/common.lua

##### GetItemType

获取物品类型

签名: jass.GetItemType(whichItem:item) -> itemtype

参数:
- 物品: item

返回: itemtype

示例:
```
-- 获取物品类型
  local itemType = jass.GetItemType(item)
```

源码: thirdparty/jass/common.lua

##### SetItemDropID

设置重生神符的产生单位类型

签名: jass.SetItemDropID(whichItem:item,unitId:integer)

参数:
- 物品: item
- 单位ID: integer

返回: 无

示例:
```
-- 设置物品掉落ID
  jass.SetItemDropID(item, unitId)
```

源码: thirdparty/jass/common.lua

##### GetItemName

物品名

签名: jass.GetItemName(whichItem:item) -> string

参数:
- 物品: item

返回: string

示例:
```
-- 获取物品名称
  local name = jass.GetItemName(item)
```

源码: thirdparty/jass/common.lua

##### GetItemCharges

物品的数量

签名: jass.GetItemCharges(whichItem:item) -> integer

参数:
- 物品: item

返回: integer

示例:
```
-- 获取物品使用次数
  local charges = jass.GetItemCharges(item)
```

源码: thirdparty/jass/common.lua

##### SetItemCharges

设置物品数量[使用次数]

签名: jass.SetItemCharges(whichItem:item,charges:integer)

参数:
- 物品: item
- 使用次数: integer

返回: 无

示例:
```
-- 设置物品使用次数
  jass.SetItemCharges(item, 10)
```

源码: thirdparty/jass/common.lua

##### GetItemUserData

物品自定义值

签名: jass.GetItemUserData(whichItem:item) -> integer

参数:
- 物品: item

返回: integer

示例:
```
-- 获取物品用户数据
  local data = jass.GetItemUserData(item)
```

源码: thirdparty/jass/common.lua

##### SetItemUserData

设置物品自定义数据

签名: jass.SetItemUserData(whichItem:item,data:integer)

参数:
- 物品: item
- 数据: integer

返回: 无

示例:
```
-- 设置物品用户数据
  jass.SetItemUserData(item, 123)
```

源码: thirdparty/jass/common.lua

##### CreateUnit

新建单位(指定坐标)

签名: jass.CreateUnit(id:player,unitid:integer,x:number,y:number,face:number) -> unit

参数:
- ID: player
- 单位ID: integer
- X坐标: number
- Y坐标: number
- 朝向: number

返回: unit

示例:
```
-- 来源: quick\select_character\module.lua
  local x = jass.GetRectCenterX(rect)
      local y = jass.GetRectCenterY(rect)
      local unit = jass.CreateUnit(jass.Player(jass.PLAYER_NEUTRAL_PASSIVE), id, x, y, face)
      jass.SetUnitAnimation(unit, "stand")
      jass.UnitAddAbility(unit, JassHelper.SToId('Avul'))
```

源码: thirdparty/jass/common.lua

##### CreateUnitByName

新建单位(指定名称)

签名: jass.CreateUnitByName(whichPlayer:player,unitname:string,x:number,y:number,face:number) -> unit

参数:
- 玩家: player
- 单位名称: string
- X坐标: number
- Y坐标: number
- 朝向: number

返回: unit

示例:
```
-- 通过名称创建单位
  local u = jass.CreateUnitByName(p, "Peasant", 0, 0, 0)
```

源码: thirdparty/jass/common.lua

##### CreateUnitAtLoc

新建单位(指定点)

签名: jass.CreateUnitAtLoc(id:player,unitid:integer,whichLocation:location,face:number) -> unit

参数:
- ID: player
- 单位ID: integer
- 位置: location
- 朝向: number

返回: unit

示例:
```
-- 在点创建单位
  local u = jass.CreateUnitAtLoc(p, s2id('hfoo'), loc, 0)
```

源码: thirdparty/jass/common.lua

##### CreateUnitAtLocByName

新建单位(指定点，按名称)

签名: jass.CreateUnitAtLocByName(id:player,unitname:string,whichLocation:location,face:number) -> unit

参数:
- ID: player
- 单位名称: string
- 位置: location
- 朝向: number

返回: unit

示例:
```
-- 通过名称在点创建单位
  local u = jass.CreateUnitAtLocByName(p, "Peasant", loc, 0)
```

源码: thirdparty/jass/common.lua

##### CreateCorpse

新建尸体

签名: jass.CreateCorpse(whichPlayer:player,unitid:integer,x:number,y:number,face:number) -> unit

参数:
- 玩家: player
- 单位ID: integer
- X坐标: number
- Y坐标: number
- 朝向: number

返回: unit

示例:
```
-- 创建尸体
  local corpse = jass.CreateCorpse(p, s2id('hfoo'), 0, 0, 0)
```

源码: thirdparty/jass/common.lua

##### KillUnit

杀死单位

签名: jass.KillUnit(whichUnit:unit)

参数:
- 单位: unit

返回: 无

示例:
```
-- 杀死单位
  jass.KillUnit(unit)
```

源码: thirdparty/jass/common.lua

##### RemoveUnit

删除单位

签名: jass.RemoveUnit(whichUnit:unit)

参数:
- 单位: unit

返回: 无

示例:
```
-- 移除单位
  jass.RemoveUnit(unit)
```

源码: thirdparty/jass/common.lua

##### ShowUnit

显示/隐藏

签名: jass.ShowUnit(whichUnit:unit,show:boolean)

参数:
- 单位: unit
- 是否显示: boolean

返回: 无

示例:
```
-- 显示/隐藏单位
  jass.ShowUnit(unit, true)
```

源码: thirdparty/jass/common.lua

##### SetUnitState

设置单位属性

签名: jass.SetUnitState(whichUnit:unit,whichUnitState:unitstate,newVal:number)

参数:
- 单位: unit
- 单位状态: unitstate
- 新值: number

返回: 无

示例:
```
-- 设置单位生命值
  jass.SetUnitState(unit, jass.UNIT_STATE_LIFE, 100)
-- 设置单位最大生命值
jass.SetUnitState(unit, jass.UNIT_STATE_MAX_LIFE, 500)
-- 来源: game\player_system.lua
playerHeroes[playerId] = hero
        
        jass.SetUnitState(hero, jass.UNIT_STATE_MAX_LIFE, 500)
        jass.SetUnitState(hero, jass.UNIT_STATE_LIFE, 500)
        jass.SetUnitState(hero, jass.UNIT_STATE_MAX_MANA, 200)
```

源码: thirdparty/jass/common.lua

##### SetUnitX

设置X坐标

签名: jass.SetUnitX(whichUnit:unit,newX:number)

参数:
- 单位: unit
- 新X: number

返回: 无

示例:
```
-- 来源: framework\unit_helper.lua
  ---@param y number y坐标
  function UnitHelper.SetPosition(unit, x, y)
      jass.SetUnitX(unit, x)
      jass.SetUnitY(unit, y)
  end
```

源码: thirdparty/jass/common.lua

##### SetUnitY

设置Y坐标

签名: jass.SetUnitY(whichUnit:unit,newY:number)

参数:
- 单位: unit
- 新Y: number

返回: 无

示例:
```
-- 来源: framework\unit_helper.lua
  function UnitHelper.SetPosition(unit, x, y)
      jass.SetUnitX(unit, x)
      jass.SetUnitY(unit, y)
  end
```

源码: thirdparty/jass/common.lua

##### SetUnitPosition

移动单位(立即)(指定坐标)

签名: jass.SetUnitPosition(whichUnit:unit,newX:number,newY:number)

参数:
- 单位: unit
- 新X: number
- 新Y: number

返回: 无

示例:
```
-- 来源: framework\unit_pool\unit_pool.lua
  xmapi.DzSetUnitID(unit, s2id(id))
          jass.SetUnitUseFood(unit, false)
          jass.SetUnitPosition(unit, x, y)
          jass.SetUnitFacing(unit, face)
          xmapi.EXSetUnitFacing(unit, face)
```

源码: thirdparty/jass/common.lua

##### SetUnitPositionLoc

移动单位 (立刻)

签名: jass.SetUnitPositionLoc(whichUnit:unit,whichLocation:location)

参数:
- 单位: unit
- 位置: location

返回: 无

示例:
```
-- 设置单位位置（通过点）
  jass.SetUnitPositionLoc(u, loc)
```

源码: thirdparty/jass/common.lua

##### SetUnitFacing

设置单位面向角度

签名: jass.SetUnitFacing(whichUnit:unit,facingAngle:number)

参数:
- 单位: unit
- 面向角度: number

返回: 无

示例:
```
-- 来源: framework\unit_pool\unit_pool.lua
  jass.SetUnitUseFood(unit, false)
          jass.SetUnitPosition(unit, x, y)
          jass.SetUnitFacing(unit, face)
          xmapi.EXSetUnitFacing(unit, face)
          --jass.UnitRemoveAbility(unit, _aloc)
```

源码: thirdparty/jass/common.lua

##### SetUnitFacingTimed

设置单位面对角度

签名: jass.SetUnitFacingTimed(whichUnit:unit,facingAngle:number,duration:number)

参数:
- 单位: unit
- 面向角度: number
- 持续时间: number

返回: 无

示例:
```
-- 定时设置单位朝向
  jass.SetUnitFacingTimed(u, 90, 1.0)
```

源码: thirdparty/jass/common.lua

##### SetUnitMoveSpeed

设置单位移动速度

签名: jass.SetUnitMoveSpeed(whichUnit:unit,newSpeed:number)

参数:
- 单位: unit
- 新速度: number

返回: 无

示例:
```
-- 设置单位移动速度
  jass.SetUnitMoveSpeed(unit, 300)
```

源码: thirdparty/jass/common.lua

##### SetUnitFlyHeight

设置单位飞行高度

签名: jass.SetUnitFlyHeight(whichUnit:unit,newHeight:number,rate:number)

参数:
- 单位: unit
- 新高度: number
- 速率: number

返回: 无

示例:
```
-- 设置单位飞行高度
  jass.SetUnitFlyHeight(u, 200)
```

源码: thirdparty/jass/common.lua

##### SetUnitTurnSpeed

设置单位转向速度

签名: jass.SetUnitTurnSpeed(whichUnit:unit,newTurnSpeed:number)

参数:
- 单位: unit
- 新转向速度: number

返回: 无

示例:
```
-- 来源: quick\mounts\mounts.lua
  xmapi.XMSetUnitAttrInteger(unit, lapi.UNIT_DATA_INTEGER.DISABLE_MOVE_ANIMATE, 1)
      xmapi.XMSetWidgetAnimate(unit, "stand")
      jass.SetUnitTurnSpeed(mounts, jass.GetUnitTurnSpeed(unit))
      jass.SetUnitMoveSpeed(mounts, jass.GetUnitMoveSpeed(unit))
      local face = xmapi.XMGetUnitFacing(mounts)
-- 来源: quick\mounts\mounts.lua
xmapi.XMSetUnitCollisionType(mounts, false, 0xFFFFFFFF)
        xmapi.XMSetUnitCollisionType(mounts, true, data.CollisionType)
        jass.SetUnitTurnSpeed(mounts, data.TurnSpeed)
        jass.SetUnitMoveSpeed(mounts, data.MoveSpeed)
        UnitDestroyEvent.UnregisterTrigger(mounts, "_MOUNTS")
```

源码: thirdparty/jass/common.lua

##### SetUnitPropWindow

改变单位转向角度(弧度制)

签名: jass.SetUnitPropWindow(whichUnit:unit,newPropWindowAngle:number)

参数:
- 单位: unit
- 新属性窗口角度: number

返回: 无

示例:
```
-- 设置单位属性窗口
  jass.SetUnitPropWindow(u, 45)
```

源码: thirdparty/jass/common.lua

##### SetUnitAcquireRange

设置单位主动攻击范围

签名: jass.SetUnitAcquireRange(whichUnit:unit,newAcquireRange:number)

参数:
- 单位: unit
- 新获取范围: number

返回: 无

示例:
```
-- 设置单位获取范围
  jass.SetUnitAcquireRange(u, 500)
```

源码: thirdparty/jass/common.lua

##### SetUnitCreepGuard

锁定指定单位的警戒点

签名: jass.SetUnitCreepGuard(whichUnit:unit,creepGuard:boolean)

参数:
- 单位: unit
- 野怪守卫: boolean

返回: 无

示例:
```
-- 设置单位为野怪守卫
  jass.SetUnitCreepGuard(u, true)
```

源码: thirdparty/jass/common.lua

##### GetUnitAcquireRange

单位射程 (当前)

签名: jass.GetUnitAcquireRange(whichUnit:unit) -> number

参数:
- 单位: unit

返回: number

示例:
```
-- 获取单位获取范围
  local range = jass.GetUnitAcquireRange(u)
```

源码: thirdparty/jass/common.lua

##### GetUnitTurnSpeed

转向速度 (当前)

签名: jass.GetUnitTurnSpeed(whichUnit:unit) -> number

参数:
- 单位: unit

返回: number

示例:
```
-- 获取单位转向速度
  local turnSpeed = jass.GetUnitTurnSpeed(unit)
```

源码: thirdparty/jass/common.lua

##### GetUnitPropWindow

当前转向角度(弧度制)

签名: jass.GetUnitPropWindow(whichUnit:unit) -> number

参数:
- 单位: unit

返回: number

示例:
```
-- 获取单位属性窗口
  local window = jass.GetUnitPropWindow(u)
```

源码: thirdparty/jass/common.lua

##### GetUnitFlyHeight

飞行高度 (当前)

签名: jass.GetUnitFlyHeight(whichUnit:unit) -> number

参数:
- 单位: unit

返回: number

示例:
```
-- 获取单位飞行高度
  local height = jass.GetUnitFlyHeight(u)
```

源码: thirdparty/jass/common.lua

##### GetUnitDefaultAcquireRange

单位射程 (默认)

签名: jass.GetUnitDefaultAcquireRange(whichUnit:unit) -> number

参数:
- 单位: unit

返回: number

示例:
```
-- 获取单位默认获取范围
  local range = jass.GetUnitDefaultAcquireRange(u)
```

源码: thirdparty/jass/common.lua

##### GetUnitDefaultTurnSpeed

转向速度 (默认)

签名: jass.GetUnitDefaultTurnSpeed(whichUnit:unit) -> number

参数:
- 单位: unit

返回: number

示例:
```
-- 获取单位默认转向速度
  local speed = jass.GetUnitDefaultTurnSpeed(u)
```

源码: thirdparty/jass/common.lua

##### GetUnitDefaultPropWindow

获取单位默认转向角度

签名: jass.GetUnitDefaultPropWindow(whichUnit:unit) -> number

参数:
- 单位: unit

返回: number

示例:
```
-- 获取单位默认属性窗口
  local window = jass.GetUnitDefaultPropWindow(u)
```

源码: thirdparty/jass/common.lua

##### GetUnitDefaultFlyHeight

飞行高度 (默认)

签名: jass.GetUnitDefaultFlyHeight(whichUnit:unit) -> number

参数:
- 单位: unit

返回: number

示例:
```
-- 获取单位默认飞行高度
  local height = jass.GetUnitDefaultFlyHeight(u)
```

源码: thirdparty/jass/common.lua

##### SetUnitOwner

改变单位所有者

签名: jass.SetUnitOwner(whichUnit:unit,whichPlayer:player,changeColor:boolean)

参数:
- 单位: unit
- 玩家: player
- 是否改变颜色: boolean

返回: 无

示例:
```
-- 来源: framework\unit_pool\unit_pool.lua
  jass.SetUnitInvulnerable(unit, false)
          --改变所有
          jass.SetUnitOwner(unit, player, true)
          --解除暂停
          jass.PauseUnit(unit, false)
```

源码: thirdparty/jass/common.lua

##### SetUnitColor

改变单位颜色

签名: jass.SetUnitColor(whichUnit:unit,whichColor:playercolor)

参数:
- 单位: unit
- whichColor: playercolor

返回: 无

示例:
```
-- 设置单位颜色
  jass.SetUnitColor(u, jass.PLAYER_COLOR_RED)
```

源码: thirdparty/jass/common.lua

##### SetUnitScale

改变单位尺寸(按倍数)

签名: jass.SetUnitScale(whichUnit:unit,scaleX:number,scaleY:number,scaleZ:number)

参数:
- 单位: unit
- X缩放: number
- Y缩放: number
- Z缩放: number

返回: 无

示例:
```
-- 设置单位缩放
  jass.SetUnitScale(unit, 1.0, 1.0, 1.0)
```

源码: thirdparty/jass/common.lua

##### SetUnitTimeScale

改变单位动画播放速度(按倍数)

签名: jass.SetUnitTimeScale(whichUnit:unit,timeScale:number)

参数:
- 单位: unit
- 时间缩放: number

返回: 无

示例:
```
-- 设置单位时间缩放
  jass.SetUnitTimeScale(u, 2.0)
```

源码: thirdparty/jass/common.lua

##### SetUnitBlendTime

设置单位混合时间

签名: jass.SetUnitBlendTime(whichUnit:unit,blendTime:number)

参数:
- 单位: unit
- 混合时间: number

返回: 无

示例:
```
-- 设置单位混合时间
  jass.SetUnitBlendTime(u, 0.5)
```

源码: thirdparty/jass/common.lua

##### SetUnitVertexColor

改变单位的颜色(RGB:0-255)

签名: jass.SetUnitVertexColor(whichUnit:unit,red:integer,green:integer,blue:integer,alpha:integer)

参数:
- 单位: unit
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 设置单位顶点颜色
  jass.SetUnitVertexColor(u, 255, 0, 0, 255)
```

源码: thirdparty/jass/common.lua

##### QueueUnitAnimation

排队单位动画

签名: jass.QueueUnitAnimation(whichUnit:unit,whichAnimation:string)

参数:
- 单位: unit
- 动画名称: string

返回: 无

示例:
```
-- 队列单位动画
  jass.QueueUnitAnimation(u, "stand")
```

源码: thirdparty/jass/common.lua

##### SetUnitAnimation

播放单位动作

签名: jass.SetUnitAnimation(whichUnit:unit,whichAnimation:string)

参数:
- 单位: unit
- 动画名称: string

返回: 无

示例:
```
-- 设置单位动画
  jass.SetUnitAnimation(unit, "stand")
```

源码: thirdparty/jass/common.lua

##### SetUnitAnimationByIndex

播放单位指定序号动动作

签名: jass.SetUnitAnimationByIndex(whichUnit:unit,whichAnimation:integer)

参数:
- 单位: unit
- 动画索引: integer

返回: 无

示例:
```
-- 通过索引设置单位动画
  jass.SetUnitAnimationByIndex(u, 0)
```

源码: thirdparty/jass/common.lua

##### SetUnitAnimationWithRarity

播放单位动作 (指定概率)

签名: jass.SetUnitAnimationWithRarity(whichUnit:unit,whichAnimation:string,rarity:raritycontrol)

参数:
- 单位: unit
- 动画名称: string
- 稀有度: raritycontrol

返回: 无

示例:
```
-- 设置单位动画（带稀有度）
  jass.SetUnitAnimationWithRarity(u, "attack", jass.RARITY_RARE)
```

源码: thirdparty/jass/common.lua

##### AddUnitAnimationProperties

添加/删除 单位动画附加名

签名: jass.AddUnitAnimationProperties(whichUnit:unit,animProperties:string,add:boolean)

参数:
- 单位: unit
- 动画属性: string
- 添加项: boolean

返回: 无

示例:
```
-- 添加单位动画属性
  jass.AddUnitAnimationProperties(u, "alternate", true)
```

源码: thirdparty/jass/common.lua

##### SetUnitLookAt

锁定单位脸面对方向

签名: jass.SetUnitLookAt(whichUnit:unit,whichBone:string,lookAtTarget:unit,offsetX:number,offsetY:number,offsetZ:number)

参数:
- 单位: unit
- 骨骼名称: string
- 看向目标: unit
- X偏移: number
- Y偏移: number
- Z偏移: number

返回: 无

示例:
```
-- 设置单位看向目标
  jass.SetUnitLookAt(u, "bone_head", target, 0, 0, 0)
```

源码: thirdparty/jass/common.lua

##### ResetUnitLookAt

重置单位面对方向

签名: jass.ResetUnitLookAt(whichUnit:unit)

参数:
- 单位: unit

返回: 无

示例:
```
-- 重置单位看向
  jass.ResetUnitLookAt(u)
```

源码: thirdparty/jass/common.lua

##### SetUnitRescuable

设置可否营救(对玩家)

签名: jass.SetUnitRescuable(whichUnit:unit,byWhichPlayer:player,flag:boolean)

参数:
- 单位: unit
- byWhichPlayer: player
- 标志: boolean

返回: 无

示例:
```
-- 设置单位可营救
  jass.SetUnitRescuable(u, true)
```

源码: thirdparty/jass/common.lua

##### SetUnitRescueRange

设置营救单位的营救距离

签名: jass.SetUnitRescueRange(whichUnit:unit,range:number)

参数:
- 单位: unit
- 范围: number

返回: 无

示例:
```
-- 设置单位营救范围
  jass.SetUnitRescueRange(u, 500)
```

源码: thirdparty/jass/common.lua

##### SetHeroStr

设置英雄力量

签名: jass.SetHeroStr(whichHero:unit,newStr:integer,permanent:boolean)

参数:
- 英雄: unit
- 新力量: integer
- 是否永久: boolean

返回: 无

示例:
```
-- 来源: framework\unit_helper.lua
  ---@param value integer 数值
  function UnitHelper.SetHeroStr(unit, value)
      jass.SetHeroStr(unit, math.floor(value), true)
  end
```

源码: thirdparty/jass/common.lua

##### SetHeroAgi

设置英雄敏捷

签名: jass.SetHeroAgi(whichHero:unit,newAgi:integer,permanent:boolean)

参数:
- 英雄: unit
- 新敏捷: integer
- 是否永久: boolean

返回: 无

示例:
```
-- 来源: framework\unit_helper.lua
  ---@param value number 数值
  function UnitHelper.SetHeroAgi(unit, value)
      jass.SetHeroAgi(unit, math.floor(value), true)
  end
```

源码: thirdparty/jass/common.lua

##### SetHeroInt

设置英雄智力

签名: jass.SetHeroInt(whichHero:unit,newInt:integer,permanent:boolean)

参数:
- 英雄: unit
- 新智力: integer
- 是否永久: boolean

返回: 无

示例:
```
-- 来源: framework\unit_helper.lua
  ---@param value number 数值
  function UnitHelper.SetHeroInt(unit, value)
      jass.SetHeroInt(unit, math.floor(value), true)
  end
```

源码: thirdparty/jass/common.lua

##### GetHeroStr

英雄力量

签名: jass.GetHeroStr(whichHero:unit,includeBonuses:boolean) -> integer

参数:
- 英雄: unit
- 包含加成: boolean

返回: integer

示例:
```
-- 来源: framework\unit_helper.lua
  ---@return integer 力量值
  function UnitHelper.GetHeroStr(unit)
      return jass.GetHeroStr(unit, false)
  end
```

源码: thirdparty/jass/common.lua

##### GetHeroAgi

英雄敏捷

签名: jass.GetHeroAgi(whichHero:unit,includeBonuses:boolean) -> integer

参数:
- 英雄: unit
- 包含加成: boolean

返回: integer

示例:
```
-- 来源: framework\unit_helper.lua
  ---@return integer 敏捷值
  function UnitHelper.GetHeroAgi(unit)
      return jass.GetHeroAgi(unit, false)
  end
```

源码: thirdparty/jass/common.lua

##### GetHeroInt

英雄智力

签名: jass.GetHeroInt(whichHero:unit,includeBonuses:boolean) -> integer

参数:
- 英雄: unit
- 包含加成: boolean

返回: integer

示例:
```
-- 来源: framework\unit_helper.lua
  ---@return integer 智力值
  function UnitHelper.GetHeroInt(unit)
      return jass.GetHeroInt(unit, false)
  end
```

源码: thirdparty/jass/common.lua

##### UnitStripHeroLevel

降低等级

签名: jass.UnitStripHeroLevel(whichHero:unit,howManyLevels:integer) -> boolean

参数:
- 英雄: unit
- 等级数: integer

返回: boolean

示例:
```
-- 剥夺英雄等级
  jass.UnitStripHeroLevel(hero, 5)
```

源码: thirdparty/jass/common.lua

##### GetHeroXP

英雄的经验值

签名: jass.GetHeroXP(whichHero:unit) -> integer

参数:
- whichHero: unit

返回: integer

示例:
```
-- 获取英雄经验
  local xp = jass.GetHeroXP(hero)
```

源码: thirdparty/jass/common.lua

##### SetHeroXP

设置英雄经验值

签名: jass.SetHeroXP(whichHero:unit,newXpVal:integer,showEyeCandy:boolean)

参数:
- 英雄: unit
- 新经验值: integer
- 是否显示特效: boolean

返回: 无

示例:
```
-- 设置英雄经验
  jass.SetHeroXP(hero, 1000, true)
```

源码: thirdparty/jass/common.lua

##### GetHeroSkillPoints

未用完的技能点数

签名: jass.GetHeroSkillPoints(whichHero:unit) -> integer

参数:
- whichHero: unit

返回: integer

示例:
```
-- 获取英雄技能点
  local points = jass.GetHeroSkillPoints(hero)
```

源码: thirdparty/jass/common.lua

##### UnitModifySkillPoints

添加剩余技能点

签名: jass.UnitModifySkillPoints(whichHero:unit,skillPointDelta:integer) -> boolean

参数:
- 英雄: unit
- 技能点变化: integer

返回: boolean

示例:
```
-- 修改技能点
  jass.UnitModifySkillPoints(hero, 1)
```

源码: thirdparty/jass/common.lua

##### AddHeroXP

增加经验值

签名: jass.AddHeroXP(whichHero:unit,xpToAdd:integer,showEyeCandy:boolean)

参数:
- 英雄: unit
- 经验值: integer
- 是否显示特效: boolean

返回: 无

示例:
```
-- 增加英雄经验
  jass.AddHeroXP(hero, 100, true)
```

源码: thirdparty/jass/common.lua

##### SetHeroLevel

设置英雄等级

签名: jass.SetHeroLevel(whichHero:unit,level:integer,showEyeCandy:boolean)

参数:
- 英雄: unit
- 等级: integer
- 是否显示特效: boolean

返回: 无

示例:
```
-- 设置英雄等级
  jass.SetHeroLevel(hero, 5, true)
```

源码: thirdparty/jass/common.lua

##### GetHeroLevel

英雄等级

签名: jass.GetHeroLevel(whichHero:unit) -> integer

参数:
- whichHero: unit

返回: integer

示例:
```
-- 获取英雄等级
  local level = jass.GetHeroLevel(hero)
```

源码: thirdparty/jass/common.lua

##### GetUnitLevel

单位等级

签名: jass.GetUnitLevel(whichUnit:unit) -> integer

参数:
- 单位: unit

返回: integer

示例:
```
-- 获取单位等级
  local level = jass.GetUnitLevel(u)
```

源码: thirdparty/jass/common.lua

##### GetHeroProperName

英雄的姓名

签名: jass.GetHeroProperName(whichHero:unit) -> string

参数:
- whichHero: unit

返回: string

示例:
```
-- 获取英雄本名
  local name = jass.GetHeroProperName(hero)
```

源码: thirdparty/jass/common.lua

##### SuspendHeroXP

允许/禁止经验获取

签名: jass.SuspendHeroXP(whichHero:unit,flag:boolean)

参数:
- whichHero: unit
- 标志: boolean

返回: 无

示例:
```
-- 暂停英雄经验
  jass.SuspendHeroXP(hero, true)
```

源码: thirdparty/jass/common.lua

##### IsSuspendedXP

是禁止获得经验

签名: jass.IsSuspendedXP(whichHero:unit) -> boolean

参数:
- whichHero: unit

返回: boolean

示例:
```
-- 检查经验是否暂停
  local suspended = jass.IsSuspendedXP(hero)
```

源码: thirdparty/jass/common.lua

##### SelectHeroSkill

英雄学习技能

签名: jass.SelectHeroSkill(whichHero:unit,abilcode:integer)

参数:
- 英雄: unit
- 技能代码: integer

返回: 无

示例:
```
-- 选择英雄技能
  jass.SelectHeroSkill(hero, s2id('AHbz'))
```

源码: thirdparty/jass/common.lua

##### GetUnitAbilityLevel

单位技能等级

签名: jass.GetUnitAbilityLevel(whichUnit:unit,abilcode:integer) -> integer

参数:
- 单位: unit
- 技能代码: integer

返回: integer

示例:
```
-- 获取单位技能等级
  local level = jass.GetUnitAbilityLevel(unit, s2id('AHbz'))
```

源码: thirdparty/jass/common.lua

##### DecUnitAbilityLevel

降低技能等级

签名: jass.DecUnitAbilityLevel(whichUnit:unit,abilcode:integer) -> integer

参数:
- 单位: unit
- 技能代码: integer

返回: integer

示例:
```
-- 减少单位技能等级
  local newLevel = jass.DecUnitAbilityLevel(u, s2id('AHbz'))
```

源码: thirdparty/jass/common.lua

##### IncUnitAbilityLevel

提升技能等级

签名: jass.IncUnitAbilityLevel(whichUnit:unit,abilcode:integer) -> integer

参数:
- 单位: unit
- 技能代码: integer

返回: integer

示例:
```
-- 增加单位技能等级
  local newLevel = jass.IncUnitAbilityLevel(u, s2id('AHbz'))
```

源码: thirdparty/jass/common.lua

##### SetUnitAbilityLevel

设置技能等级

签名: jass.SetUnitAbilityLevel(whichUnit:unit,abilcode:integer,level:integer) -> integer

参数:
- 单位: unit
- 技能代码: integer
- 等级: integer

返回: integer

示例:
```
-- 设置单位技能等级
  jass.SetUnitAbilityLevel(unit, s2id('AHbz'), 3)
```

源码: thirdparty/jass/common.lua

##### ReviveHero

立即复活(指定坐标)

签名: jass.ReviveHero(whichHero:unit,x:number,y:number,doEyecandy:boolean) -> boolean

参数:
- 英雄: unit
- X坐标: number
- Y坐标: number
- 是否显示特效: boolean

返回: boolean

示例:
```
-- 复活英雄
  jass.ReviveHero(hero, 0, 0, true)
```

源码: thirdparty/jass/common.lua

##### ReviveHeroLoc

复活英雄（立即）

签名: jass.ReviveHeroLoc(whichHero:unit,loc:location,doEyecandy:boolean) -> boolean

参数:
- 英雄: unit
- 位置: location
- 是否显示特效: boolean

返回: boolean

示例:
```
-- 复活英雄（通过点）
  jass.ReviveHeroLoc(hero, loc, true)
```

源码: thirdparty/jass/common.lua

##### SetUnitExploded

设置单位爆炸

签名: jass.SetUnitExploded(whichUnit:unit,exploded:boolean)

参数:
- 单位: unit
- 是否爆炸: boolean

返回: 无

示例:
```
-- 设置单位爆炸
  jass.SetUnitExploded(u, true)
```

源码: thirdparty/jass/common.lua

##### SetUnitInvulnerable

设置单位 无敌/可攻击

签名: jass.SetUnitInvulnerable(whichUnit:unit,flag:boolean)

参数:
- 单位: unit
- 标志: boolean

返回: 无

示例:
```
-- 来源: quick\mounts\mounts.lua
  xmapi.XMUnitSetFlag1(mounts, xmapi.UnitFlag1.AUTOATTACK_DISABLE, true)
      --lapi.SetUnitAcquireRange(unit, data.AcquireRange)
      jass.SetUnitInvulnerable(mounts, true)
      xmapi.XMWidgetSetTargetable(mounts, false)
      jass.UnitAddAbility(mounts, JassHelper.SToId('AImx'))
-- 来源: quick\mounts\mounts.lua
xmapi.XMUnitSetFlag1(mounts, xmapi.UnitFlag1.AUTOATTACK_DISABLE, true)
    --lapi.SetUnitAcquireRange(mounts, data.AcquireRange)
    jass.SetUnitInvulnerable(mounts, true)
    jass.UnitAddAbility(mounts, JassHelper.SToId('AImx'))
    jass.UnitAddAbility(mounts, JassHelper.SToId('Aloc'))
-- 来源: quick\mounts\mounts.lua
xmapi.XMSetUnitAttrInteger(mounts, lapi.UNIT_DATA_INTEGER.DISABLE_MOVE_MAT, 0)
        if data.Invulnerable == false then
            jass.SetUnitInvulnerable(mounts, false)
        end
```

源码: thirdparty/jass/common.lua

##### PauseUnit

暂停/恢复

签名: jass.PauseUnit(whichUnit:unit,flag:boolean)

参数:
- 单位: unit
- 标志: boolean

返回: 无

示例:
```
-- 来源: framework\unit_pool\unit_pool.lua
  jass.SetUnitInvulnerable(unit, true)
      --暂停
      jass.PauseUnit(unit, true)
      --标记死亡
      xmapi.XMUnitSetFlag2(unit, lapi.UnitFlag2.DEAD, true)
-- 来源: framework\unit_pool\unit_pool.lua
jass.SetUnitOwner(unit, player, true)
        --解除暂停
        jass.PauseUnit(unit, false)
        --显示单位
        jass.ShowUnit(unit, true)
```

源码: thirdparty/jass/common.lua

##### IsUnitPaused

单位是否暂停

签名: jass.IsUnitPaused(whichHero:unit) -> boolean

参数:
- whichHero: unit

返回: boolean

示例:
```
-- 检查单位是否暂停
  local paused = jass.IsUnitPaused(u)
```

源码: thirdparty/jass/common.lua

##### SetUnitPathing

设置碰撞 打开/关闭

签名: jass.SetUnitPathing(whichUnit:unit,flag:boolean)

参数:
- 单位: unit
- 标志: boolean

返回: 无

示例:
```
-- 设置单位寻路
  jass.SetUnitPathing(u, true)
```

源码: thirdparty/jass/common.lua

##### ClearSelection

清除所有选定

签名: jass.ClearSelection()

返回: 无

示例:
```
-- 清除选择
  jass.ClearSelection()
```

源码: thirdparty/jass/common.lua

##### SelectUnit

选择单位

签名: jass.SelectUnit(whichUnit:unit,flag:boolean)

参数:
- 单位: unit
- 标志: boolean

返回: 无

示例:
```
-- 来源: quick\mounts\mounts.lua
  local player = xmapi.XMGetLocalPlayer()
      if jass.IsUnitSelected(mounts, player) then
          jass.SelectUnit(mounts, false)
          jass.SelectUnit(unit, true)
      end
-- 来源: quick\mounts\mounts.lua
if jass.IsUnitSelected(mounts, player) then
        jass.SelectUnit(mounts, false)
        jass.SelectUnit(unit, true)
    end
```

源码: thirdparty/jass/common.lua

##### GetUnitPointValue

单位的 附加值

签名: jass.GetUnitPointValue(whichUnit:unit) -> integer

参数:
- 单位: unit

返回: integer

示例:
```
-- 获取单位点值
  local value = jass.GetUnitPointValue(u)
```

源码: thirdparty/jass/common.lua

##### GetUnitPointValueByType

单位-类型的 附加值

签名: jass.GetUnitPointValueByType(unitType:integer) -> integer

参数:
- 单位类型: integer

返回: integer

示例:
```
-- 通过类型获取单位点值
  local value = jass.GetUnitPointValueByType(unitType)
```

源码: thirdparty/jass/common.lua

##### UnitAddItem

给予物品

签名: jass.UnitAddItem(whichUnit:unit,whichItem:item) -> boolean

参数:
- 单位: unit
- 物品: item

返回: boolean

示例:
```
-- 来源: quick\grid\GridDataWar3.lua
  item = new_item:GetItem()
      self._isMove = true
      jass.UnitAddItem(unit, item)
      self._isMove = false
      jass.UnitDropItemSlot(unit, item, pos)
```

源码: thirdparty/jass/common.lua

##### UnitAddItemById

单位添加物品(按ID)

签名: jass.UnitAddItemById(whichUnit:unit,itemId:integer) -> item

参数:
- 单位: unit
- 物品ID: integer

返回: item

示例:
```
-- 通过ID添加物品
  local item = jass.UnitAddItemById(u, s2id('gold'))
```

源码: thirdparty/jass/common.lua

##### UnitAddItemToSlotById

新建物品到指定物品栏

签名: jass.UnitAddItemToSlotById(whichUnit:unit,itemId:integer,itemSlot:integer) -> boolean

参数:
- 单位: unit
- 物品ID: integer
- 物品槽位: integer

返回: boolean

示例:
```
-- 添加物品到指定槽位
  local success = jass.UnitAddItemToSlotById(unit, itemTypeId, slot)
```

源码: thirdparty/jass/common.lua

##### UnitRemoveItem

单位移除物品

签名: jass.UnitRemoveItem(whichUnit:unit,whichItem:item)

参数:
- 单位: unit
- 物品: item

返回: 无

示例:
```
-- 移除单位物品
  jass.UnitRemoveItem(unit, item)
```

源码: thirdparty/jass/common.lua

##### UnitRemoveItemFromSlot

从物品栏移除物品

签名: jass.UnitRemoveItemFromSlot(whichUnit:unit,itemSlot:integer) -> item

参数:
- 单位: unit
- 物品槽位: integer

返回: item

示例:
```
-- 从槽位移除物品
  jass.UnitRemoveItemFromSlot(u, 0)
```

源码: thirdparty/jass/common.lua

##### UnitHasItem

英雄已有物品

签名: jass.UnitHasItem(whichUnit:unit,whichItem:item) -> boolean

参数:
- 单位: unit
- 物品: item

返回: boolean

示例:
```
-- 检查单位是否有物品
  local hasItem = jass.UnitHasItem(u, item)
```

源码: thirdparty/jass/common.lua

##### UnitItemInSlot

单位持有物品

签名: jass.UnitItemInSlot(whichUnit:unit,itemSlot:integer) -> item

参数:
- 单位: unit
- 物品槽位: integer

返回: item

示例:
```
-- 获取单位物品栏物品
  local item = jass.UnitItemInSlot(unit, 0)
```

源码: thirdparty/jass/common.lua

##### UnitInventorySize

获取单位物品栏大小

签名: jass.UnitInventorySize(whichUnit:unit) -> integer

参数:
- 单位: unit

返回: integer

示例:
```
-- 获取单位物品栏大小
  local size = jass.UnitInventorySize(unit)
```

源码: thirdparty/jass/common.lua

##### UnitDropItemPoint

发布丢弃物品命令(指定坐标)

签名: jass.UnitDropItemPoint(whichUnit:unit,whichItem:item,x:number,y:number) -> boolean

参数:
- 单位: unit
- 物品: item
- X坐标: number
- Y坐标: number

返回: boolean

示例:
```
-- 单位丢弃物品到点
  jass.UnitDropItemPoint(u, item, 0, 0)
```

源码: thirdparty/jass/common.lua

##### UnitDropItemSlot

移动物品到物品栏

签名: jass.UnitDropItemSlot(whichUnit:unit,whichItem:item,slot:integer) -> boolean

参数:
- 单位: unit
- 物品: item
- 槽位: integer

返回: boolean

示例:
```
-- 单位丢弃物品到槽位
  local success = jass.UnitDropItemSlot(unit, item, slot)
```

源码: thirdparty/jass/common.lua

##### UnitDropItemTarget

单位丢弃物品(目标)

签名: jass.UnitDropItemTarget(whichUnit:unit,whichItem:item,target:widget) -> boolean

参数:
- 单位: unit
- 物品: item
- 目标: widget

返回: boolean

示例:
```
-- 单位丢弃物品到目标
  jass.UnitDropItemTarget(u, item, targetUnit)
```

源码: thirdparty/jass/common.lua

##### UnitUseItem

使用物品

签名: jass.UnitUseItem(whichUnit:unit,whichItem:item) -> boolean

参数:
- 单位: unit
- 物品: item

返回: boolean

示例:
```
-- 使用物品
  jass.UnitUseItem(u, item)
```

源码: thirdparty/jass/common.lua

##### UnitUseItemPoint

使用物品(指定坐标)

签名: jass.UnitUseItemPoint(whichUnit:unit,whichItem:item,x:number,y:number) -> boolean

参数:
- 单位: unit
- 物品: item
- X坐标: number
- Y坐标: number

返回: boolean

示例:
```
-- 单位在点使用物品
  jass.UnitUseItemPoint(u, item, 0, 0)
```

源码: thirdparty/jass/common.lua

##### UnitUseItemTarget

对单位使用物品

签名: jass.UnitUseItemTarget(whichUnit:unit,whichItem:item,target:widget) -> boolean

参数:
- 单位: unit
- 物品: item
- 目标: widget

返回: boolean

示例:
```
-- 单位对目标使用物品
  jass.UnitUseItemTarget(u, item, targetUnit)
```

源码: thirdparty/jass/common.lua

##### GetUnitX

单位所在X轴坐标

签名: jass.GetUnitX(whichUnit:unit) -> number

参数:
- 单位: unit

返回: number

示例:
```
-- 来源: engine\xmapi.lua
  ---@type fun(u1:unit,u2:unit,offset:number):number,number
  xmapi.XMLerpUnit = function(u1, u2, offset)
      return xmapi.XMLerp(jass.GetUnitX(u1), jass.GetUnitY(u1), jass.GetUnitX(u2), jass.GetUnitY(u2), offset)
  end
```

源码: thirdparty/jass/common.lua

##### GetUnitY

单位所在Y轴坐标

签名: jass.GetUnitY(whichUnit:unit) -> number

参数:
- 单位: unit

返回: number

示例:
```
-- 来源: engine\xmapi.lua
  ---@type fun(u1:unit,u2:unit,offset:number):number,number
  xmapi.XMLerpUnit = function(u1, u2, offset)
      return xmapi.XMLerp(jass.GetUnitX(u1), jass.GetUnitY(u1), jass.GetUnitX(u2), jass.GetUnitY(u2), offset)
  end
```

源码: thirdparty/jass/common.lua

##### GetUnitLoc

单位的位置

签名: jass.GetUnitLoc(whichUnit:unit) -> location

参数:
- 单位: unit

返回: location

示例:
```
-- 获取单位位置
  local loc = jass.GetUnitLoc(u)
```

源码: thirdparty/jass/common.lua

##### GetUnitFacing

单位面向角度

签名: jass.GetUnitFacing(whichUnit:unit) -> number

参数:
- 单位: unit

返回: number

示例:
```
-- 获取单位朝向
  local facing = jass.GetUnitFacing(u)
```

源码: thirdparty/jass/common.lua

##### GetUnitMoveSpeed

单位移动速度 (当前)

签名: jass.GetUnitMoveSpeed(whichUnit:unit) -> number

参数:
- 单位: unit

返回: number

示例:
```
-- 获取单位移动速度
  local moveSpeed = jass.GetUnitMoveSpeed(unit)
```

源码: thirdparty/jass/common.lua

##### GetUnitDefaultMoveSpeed

单位移动速度 (默认)

签名: jass.GetUnitDefaultMoveSpeed(whichUnit:unit) -> number

参数:
- 单位: unit

返回: number

示例:
```
-- 获取单位默认移动速度
  local speed = jass.GetUnitDefaultMoveSpeed(u)
```

源码: thirdparty/jass/common.lua

##### GetUnitState

获取单位属性

签名: jass.GetUnitState(whichUnit:unit,whichUnitState:unitstate) -> number

参数:
- 单位: unit
- whichUnitState: unitstate

返回: number

示例:
```
-- 获取单位状态
  local hp = jass.GetUnitState(unit, jass.UNIT_STATE_LIFE)
```

源码: thirdparty/jass/common.lua

##### GetOwningPlayer

单位的所有者

签名: jass.GetOwningPlayer(whichUnit:unit) -> player

参数:
- 单位: unit

返回: player

示例:
```
-- 获取单位的所有者
  local player = jass.GetOwningPlayer(unit)
```

源码: thirdparty/jass/common.lua

##### GetUnitTypeId

单位的类型

签名: jass.GetUnitTypeId(whichUnit:unit) -> integer

参数:
- 单位: unit

返回: integer

示例:
```
-- 获取单位的类型ID
  local unitTypeId = jass.GetUnitTypeId(unit)
```

源码: thirdparty/jass/common.lua

##### GetUnitRace

单位的种族

签名: jass.GetUnitRace(whichUnit:unit) -> race

参数:
- 单位: unit

返回: race

示例:
```
-- 获取单位种族
  local race = jass.GetUnitRace(u)
```

源码: thirdparty/jass/common.lua

##### GetUnitName

单位名字

签名: jass.GetUnitName(whichUnit:unit) -> string

参数:
- 单位: unit

返回: string

示例:
```
-- 获取单位名称
  local name = jass.GetUnitName(u)
```

源码: thirdparty/jass/common.lua

##### GetUnitFoodUsed

获取单位使用人口

签名: jass.GetUnitFoodUsed(whichUnit:unit) -> integer

参数:
- 单位: unit

返回: integer

示例:
```
-- 获取单位使用人口
  local food = jass.GetUnitFoodUsed(unitType)
```

源码: thirdparty/jass/common.lua

##### GetUnitFoodMade

获取单位提供人口

签名: jass.GetUnitFoodMade(whichUnit:unit) -> integer

参数:
- 单位: unit

返回: integer

示例:
```
-- 获取单位提供人口
  local food = jass.GetUnitFoodMade(unitType)
```

源码: thirdparty/jass/common.lua

##### GetFoodMade

单位-类型 提供的人口

签名: jass.GetFoodMade(unitId:integer) -> integer

参数:
- 单位ID: integer

返回: integer

示例:
```
-- 获取提供人口
  local food = jass.GetFoodMade(u)
```

源码: thirdparty/jass/common.lua

##### GetFoodUsed

单位-类型 使用的人口

签名: jass.GetFoodUsed(unitId:integer) -> integer

参数:
- 单位ID: integer

返回: integer

示例:
```
-- 获取使用人口
  local food = jass.GetFoodUsed(u)
```

源码: thirdparty/jass/common.lua

##### SetUnitUseFood

允许/禁止 人口占用

签名: jass.SetUnitUseFood(whichUnit:unit,useFood:boolean)

参数:
- 单位: unit
- 是否使用食物: boolean

返回: 无

示例:
```
-- 设置单位是否消耗食物
  jass.SetUnitUseFood(unit, true)
```

源码: thirdparty/jass/common.lua

##### GetUnitRallyPoint

聚集点

签名: jass.GetUnitRallyPoint(whichUnit:unit) -> location

参数:
- 单位: unit

返回: location

示例:
```
-- 获取单位集结点
  local loc = jass.GetUnitRallyPoint(u)
```

源码: thirdparty/jass/common.lua

##### GetUnitRallyUnit

拥有源聚集点单位

签名: jass.GetUnitRallyUnit(whichUnit:unit) -> unit

参数:
- 单位: unit

返回: unit

示例:
```
-- 获取单位集结单位
  local rallyUnit = jass.GetUnitRallyUnit(u)
```

源码: thirdparty/jass/common.lua

##### GetUnitRallyDestructable

单位 聚集点

签名: jass.GetUnitRallyDestructable(whichUnit:unit) -> destructable

参数:
- 单位: unit

返回: destructable

示例:
```
-- 获取单位集结可破坏物
  local d = jass.GetUnitRallyDestructable(u)
```

源码: thirdparty/jass/common.lua

##### IsUnitInGroup

单位在 单位组

签名: jass.IsUnitInGroup(whichUnit:unit,whichGroup:group) -> boolean

参数:
- 单位: unit
- 单位组: group

返回: boolean

示例:
```
-- 检查单位是否在单位组
  local inGroup = jass.IsUnitInGroup(u, g)
```

源码: thirdparty/jass/common.lua

##### IsUnitInForce

是玩家组里玩家的单位

签名: jass.IsUnitInForce(whichUnit:unit,whichForce:force) -> boolean

参数:
- 单位: unit
- 玩家组: force

返回: boolean

示例:
```
-- 检查单位是否在玩家组
  local inForce = jass.IsUnitInForce(u, f)
```

源码: thirdparty/jass/common.lua

##### IsUnitOwnedByPlayer

是玩家的单位

签名: jass.IsUnitOwnedByPlayer(whichUnit:unit,whichPlayer:player) -> boolean

参数:
- 单位: unit
- 玩家: player

返回: boolean

示例:
```
-- 检查单位是否属于玩家
  local owned = jass.IsUnitOwnedByPlayer(unit, player)
```

源码: thirdparty/jass/common.lua

##### IsUnitAlly

单位所属玩家的同盟玩家

签名: jass.IsUnitAlly(whichUnit:unit,whichPlayer:player) -> boolean

参数:
- 单位: unit
- 玩家: player

返回: boolean

示例:
```
-- 检查单位是否是盟友
  local ally = jass.IsUnitAlly(u, p)
```

源码: thirdparty/jass/common.lua

##### IsUnitEnemy

单位所属玩家的敌对玩家

签名: jass.IsUnitEnemy(whichUnit:unit,whichPlayer:player) -> boolean

参数:
- 单位: unit
- 玩家: player

返回: boolean

示例:
```
-- 检查单位是否是敌人
  local isEnemy = jass.IsUnitEnemy(unit, player)
```

源码: thirdparty/jass/common.lua

##### IsUnitVisible

单位对于玩家可见

签名: jass.IsUnitVisible(whichUnit:unit,whichPlayer:player) -> boolean

参数:
- 单位: unit
- 玩家: player

返回: boolean

示例:
```
-- 检查单位是否可见
  local visible = jass.IsUnitVisible(u, p)
```

源码: thirdparty/jass/common.lua

##### IsUnitDetected

被检测到

签名: jass.IsUnitDetected(whichUnit:unit,whichPlayer:player) -> boolean

参数:
- 单位: unit
- 玩家: player

返回: boolean

示例:
```
-- 检查单位是否被探测
  local detected = jass.IsUnitDetected(u, p)
```

源码: thirdparty/jass/common.lua

##### IsUnitInvisible

单位对于玩家不可见

签名: jass.IsUnitInvisible(whichUnit:unit,whichPlayer:player) -> boolean

参数:
- 单位: unit
- 玩家: player

返回: boolean

示例:
```
-- 检查单位是否隐形
  local invisible = jass.IsUnitInvisible(unit, player)
```

源码: thirdparty/jass/common.lua

##### IsUnitFogged

单位被战争迷雾遮挡

签名: jass.IsUnitFogged(whichUnit:unit,whichPlayer:player) -> boolean

参数:
- 单位: unit
- 玩家: player

返回: boolean

示例:
```
-- 检查单位是否在迷雾中
  local fogged = jass.IsUnitFogged(u, p)
```

源码: thirdparty/jass/common.lua

##### IsUnitMasked

单位被黑色阴影遮挡

签名: jass.IsUnitMasked(whichUnit:unit,whichPlayer:player) -> boolean

参数:
- 单位: unit
- 玩家: player

返回: boolean

示例:
```
-- 检查单位是否被遮罩
  local masked = jass.IsUnitMasked(u, p)
```

源码: thirdparty/jass/common.lua

##### IsUnitSelected

玩家已选定单位

签名: jass.IsUnitSelected(whichUnit:unit,whichPlayer:player) -> boolean

参数:
- 单位: unit
- 玩家: player

返回: boolean

示例:
```
-- 检查单位是否被选中
  local selected = jass.IsUnitSelected(unit, player)
```

源码: thirdparty/jass/common.lua

##### IsUnitRace

单位种族检查

签名: jass.IsUnitRace(whichUnit:unit,whichRace:race) -> boolean

参数:
- 单位: unit
- whichRace: race

返回: boolean

示例:
```
-- 检查单位种族
  local isHuman = jass.IsUnitRace(u, jass.RACE_HUMAN)
```

源码: thirdparty/jass/common.lua

##### IsUnitType

检查单位 分类

签名: jass.IsUnitType(whichUnit:unit,whichUnitType:unittype) -> boolean

参数:
- 单位: unit
- whichUnitType: unittype

返回: boolean

示例:
```
-- 检查单位类型
  local isHero = jass.IsUnitType(unit, jass.UNIT_TYPE_HERO)
```

源码: thirdparty/jass/common.lua

##### IsUnit

是否是同一单位

签名: jass.IsUnit(whichUnit:unit,whichSpecifiedUnit:unit) -> boolean

参数:
- 单位: unit
- whichSpecifiedUnit: unit

返回: boolean

示例:
```
-- 检查是否是单位
  local isUnit = jass.IsUnit(u1, u2)
```

源码: thirdparty/jass/common.lua

##### IsUnitInRange

在指定单位范围内

签名: jass.IsUnitInRange(whichUnit:unit,otherUnit:unit,distance:number) -> boolean

参数:
- 单位: unit
- 其他单位: unit
- 距离: number

返回: boolean

示例:
```
-- 检查单位是否在范围内
  local inRange = jass.IsUnitInRange(u1, u2, 500)
```

源码: thirdparty/jass/common.lua

##### IsUnitInRangeXY

在指定坐标范围内

签名: jass.IsUnitInRangeXY(whichUnit:unit,x:number,y:number,distance:number) -> boolean

参数:
- 单位: unit
- X坐标: number
- Y坐标: number
- 距离: number

返回: boolean

示例:
```
-- 检查单位是否在坐标范围内
  local inRange = jass.IsUnitInRangeXY(u, 0, 0, 500)
```

源码: thirdparty/jass/common.lua

##### IsUnitInRangeLoc

在指定点范围内

签名: jass.IsUnitInRangeLoc(whichUnit:unit,whichLocation:location,distance:number) -> boolean

参数:
- 单位: unit
- 位置: location
- 距离: number

返回: boolean

示例:
```
-- 检查单位是否在点范围内
  local inRange = jass.IsUnitInRangeLoc(u, loc, 500)
```

源码: thirdparty/jass/common.lua

##### IsUnitHidden

单位是否隐藏

签名: jass.IsUnitHidden(whichUnit:unit) -> boolean

参数:
- 单位: unit

返回: boolean

示例:
```
-- 检查单位是否隐藏
  local hidden = jass.IsUnitHidden(u)
```

源码: thirdparty/jass/common.lua

##### IsUnitIllusion

单位是否是幻象

签名: jass.IsUnitIllusion(whichUnit:unit) -> boolean

参数:
- 单位: unit

返回: boolean

示例:
```
-- 检查单位是否是幻象
  local illusion = jass.IsUnitIllusion(u)
```

源码: thirdparty/jass/common.lua

##### IsUnitInTransport

单位是否在运输中

签名: jass.IsUnitInTransport(whichUnit:unit,whichTransport:unit) -> boolean

参数:
- 单位: unit
- whichTransport: unit

返回: boolean

示例:
```
-- 检查单位是否在运输中
  local inTransport = jass.IsUnitInTransport(u, transportUnit)
```

源码: thirdparty/jass/common.lua

##### IsUnitLoaded

单位是否被装载

签名: jass.IsUnitLoaded(whichUnit:unit) -> boolean

参数:
- 单位: unit

返回: boolean

示例:
```
-- 检查单位是否已装载
  local loaded = jass.IsUnitLoaded(u)
```

源码: thirdparty/jass/common.lua

##### IsHeroUnitId

单位类型是英雄单位

签名: jass.IsHeroUnitId(unitId:integer) -> boolean

参数:
- 单位ID: integer

返回: boolean

示例:
```
-- 检查是否是英雄单位ID
  local isHero = jass.IsHeroUnitId(unitId)
```

源码: thirdparty/jass/common.lua

##### IsUnitIdType

检查单位-类型 分类

签名: jass.IsUnitIdType(unitId:integer,whichUnitType:unittype) -> boolean

参数:
- 单位ID: integer
- whichUnitType: unittype

返回: boolean

示例:
```
-- 检查单位ID类型
  local isType = jass.IsUnitIdType(unitId, jass.UNIT_TYPE_HERO)
```

源码: thirdparty/jass/common.lua

##### UnitShareVision

共享视野

签名: jass.UnitShareVision(whichUnit:unit,whichPlayer:player,share:boolean)

参数:
- 单位: unit
- 玩家: player
- 是否共享: boolean

返回: 无

示例:
```
-- 共享单位视野
  jass.UnitShareVision(u, p, true)
```

源码: thirdparty/jass/common.lua

##### UnitSuspendDecay

暂停尸体腐烂

签名: jass.UnitSuspendDecay(whichUnit:unit,suspend:boolean)

参数:
- 单位: unit
- 是否暂停: boolean

返回: 无

示例:
```
-- 暂停单位腐化
  jass.UnitSuspendDecay(u, true)
```

源码: thirdparty/jass/common.lua

##### UnitAddType

添加类别

签名: jass.UnitAddType(whichUnit:unit,whichUnitType:unittype) -> boolean

参数:
- 单位: unit
- whichUnitType: unittype

返回: boolean

示例:
```
-- 添加单位类型
  jass.UnitAddType(u, jass.UNIT_TYPE_HERO)
```

源码: thirdparty/jass/common.lua

##### UnitRemoveType

删除类别

签名: jass.UnitRemoveType(whichUnit:unit,whichUnitType:unittype) -> boolean

参数:
- 单位: unit
- whichUnitType: unittype

返回: boolean

示例:
```
-- 移除单位类型
  jass.UnitRemoveType(u, jass.UNIT_TYPE_HERO)
```

源码: thirdparty/jass/common.lua

##### UnitAddAbility

添加技能

签名: jass.UnitAddAbility(whichUnit:unit,abilityId:integer) -> boolean

参数:
- 单位: unit
- 技能ID: integer

返回: boolean

示例:
```
-- 添加单位技能
  jass.UnitAddAbility(unit, s2id('AHbz'))
-- 添加蝗虫技能
jass.UnitAddAbility(unit, JassHelper.SToId('Aloc'))
-- 来源: quick\mounts\mounts.lua
jass.SetUnitInvulnerable(mounts, true)
    xmapi.XMWidgetSetTargetable(mounts, false)
    jass.UnitAddAbility(mounts, JassHelper.SToId('AImx'))
    jass.UnitAddAbility(mounts, JassHelper.SToId('Aloc'))
    xmapi.XMSetUnitAttrInteger(mounts, lapi.UNIT_DATA_INTEGER.DISABLE_MOVE_MAT, 1)
```

源码: thirdparty/jass/common.lua

##### UnitRemoveAbility

删除技能

签名: jass.UnitRemoveAbility(whichUnit:unit,abilityId:integer) -> boolean

参数:
- 单位: unit
- 技能ID: integer

返回: boolean

示例:
```
-- 删除单位技能
  jass.UnitRemoveAbility(unit, s2id('AHbz'))
-- 删除蝗虫技能
jass.UnitRemoveAbility(unit, JassHelper.SToId('Aloc'))
-- 来源: quick\mounts\mounts.lua
jass.UnitRemoveAbility(mounts, JassHelper.SToId('AImx'))
        jass.UnitRemoveAbility(mounts, JassHelper.SToId('Aloc'))
        xmapi.XMUnitSetCanSelect(mounts, true)
        xmapi.XMWidgetSetTargetable(mounts, true)
```

源码: thirdparty/jass/common.lua

##### UnitMakeAbilityPermanent

设置技能永久性

签名: jass.UnitMakeAbilityPermanent(whichUnit:unit,permanent:boolean,abilityId:integer) -> boolean

参数:
- 单位: unit
- 是否永久: boolean
- 技能ID: integer

返回: boolean

示例:
```
-- 使技能永久
  jass.UnitMakeAbilityPermanent(u, true, s2id('AHbz'))
```

源码: thirdparty/jass/common.lua

##### UnitRemoveBuffs

删除魔法效果(指定极性)

签名: jass.UnitRemoveBuffs(whichUnit:unit,removePositive:boolean,removeNegative:boolean)

参数:
- 单位: unit
- 移除正面效果: boolean
- 移除负面效果: boolean

返回: 无

示例:
```
-- 移除单位Buff
  jass.UnitRemoveBuffs(u, true, true)
```

源码: thirdparty/jass/common.lua

##### UnitRemoveBuffsEx

删除魔法效果(详细类别)

签名: jass.UnitRemoveBuffsEx(whichUnit:unit,removePositive:boolean,removeNegative:boolean,magic:boolean,physical:boolean,timedLife:boolean,aura:boolean,autoDispel:boolean)

参数:
- 单位: unit
- 移除正面效果: boolean
- 移除负面效果: boolean
- 魔法效果: boolean
- 物理效果: boolean
- 限时生命: boolean
- 光环效果: boolean
- 自动驱散: boolean

返回: 无

示例:
```
-- 扩展移除单位Buff
  jass.UnitRemoveBuffsEx(u, true, true, true, true)
```

源码: thirdparty/jass/common.lua

##### UnitHasBuffsEx

单位是否有Buff

签名: jass.UnitHasBuffsEx(whichUnit:unit,removePositive:boolean,removeNegative:boolean,magic:boolean,physical:boolean,timedLife:boolean,aura:boolean,autoDispel:boolean) -> boolean

参数:
- 单位: unit
- 移除正面效果: boolean
- 移除负面效果: boolean
- 魔法效果: boolean
- 物理效果: boolean
- 限时生命: boolean
- 光环效果: boolean
- 自动驱散: boolean

返回: boolean

示例:
```
-- 检查单位是否有buff
  local hasBuffs = jass.UnitHasBuffsEx(u, true, true, true, true, true, true, true)
```

源码: thirdparty/jass/common.lua

##### UnitCountBuffsEx

拥有Buff数量

签名: jass.UnitCountBuffsEx(whichUnit:unit,removePositive:boolean,removeNegative:boolean,magic:boolean,physical:boolean,timedLife:boolean,aura:boolean,autoDispel:boolean) -> integer

参数:
- 单位: unit
- 移除正面效果: boolean
- 移除负面效果: boolean
- 魔法效果: boolean
- 物理效果: boolean
- 限时生命: boolean
- 光环效果: boolean
- 自动驱散: boolean

返回: integer

示例:
```
-- 计算单位Buff数量
  local count = jass.UnitCountBuffsEx(u, true, true, true, true)
```

源码: thirdparty/jass/common.lua

##### UnitAddSleep

单位添加睡眠

签名: jass.UnitAddSleep(whichUnit:unit,add:boolean)

参数:
- 单位: unit
- 添加项: boolean

返回: 无

示例:
```
-- 添加睡眠状态
  jass.UnitAddSleep(u, true)
```

源码: thirdparty/jass/common.lua

##### UnitCanSleep

单位可以睡眠

签名: jass.UnitCanSleep(whichUnit:unit) -> boolean

参数:
- 单位: unit

返回: boolean

示例:
```
-- 检查单位是否能睡眠
  local canSleep = jass.UnitCanSleep(u)
```

源码: thirdparty/jass/common.lua

##### UnitAddSleepPerm

设置单位睡眠(无论何时)

签名: jass.UnitAddSleepPerm(whichUnit:unit,add:boolean)

参数:
- 单位: unit
- 添加项: boolean

返回: 无

示例:
```
-- 添加永久睡眠
  jass.UnitAddSleepPerm(u, true)
```

源码: thirdparty/jass/common.lua

##### UnitCanSleepPerm

单位在睡觉

签名: jass.UnitCanSleepPerm(whichUnit:unit) -> boolean

参数:
- 单位: unit

返回: boolean

示例:
```
-- 检查单位是否可以永久睡眠
  local canSleep = jass.UnitCanSleepPerm(u)
```

源码: thirdparty/jass/common.lua

##### UnitIsSleeping

单位是否正在睡眠

签名: jass.UnitIsSleeping(whichUnit:unit) -> boolean

参数:
- 单位: unit

返回: boolean

示例:
```
-- 检查单位是否在睡眠
  local sleeping = jass.UnitIsSleeping(u)
```

源码: thirdparty/jass/common.lua

##### UnitWakeUp

唤醒单位

签名: jass.UnitWakeUp(whichUnit:unit)

参数:
- 单位: unit

返回: 无

示例:
```
-- 唤醒单位
  jass.UnitWakeUp(u)
```

源码: thirdparty/jass/common.lua

##### UnitApplyTimedLife

设置生命周期

签名: jass.UnitApplyTimedLife(whichUnit:unit,buffId:integer,duration:number)

参数:
- 单位: unit
- BuffID: integer
- 持续时间: number

返回: 无

示例:
```
-- 应用定时生命
  jass.UnitApplyTimedLife(u, s2id('BTLF'), 10)
```

源码: thirdparty/jass/common.lua

##### UnitIgnoreAlarm

单位忽略警报

签名: jass.UnitIgnoreAlarm(whichUnit:unit,flag:boolean) -> boolean

参数:
- 单位: unit
- 标志: boolean

返回: boolean

示例:
```
-- 单位忽略警报
  jass.UnitIgnoreAlarm(u, true)
```

源码: thirdparty/jass/common.lua

##### UnitIgnoreAlarmToggled

单位忽略警报切换

签名: jass.UnitIgnoreAlarmToggled(whichUnit:unit) -> boolean

参数:
- 单位: unit

返回: boolean

示例:
```
-- 切换单位忽略警报
  local toggled = jass.UnitIgnoreAlarmToggled(u)
```

源码: thirdparty/jass/common.lua

##### UnitResetCooldown

重设单位技能Cooldown

签名: jass.UnitResetCooldown(whichUnit:unit)

参数:
- 单位: unit

返回: 无

示例:
```
-- 重置单位冷却
  jass.UnitResetCooldown(u)
```

源码: thirdparty/jass/common.lua

##### UnitSetConstructionProgress

设置建筑物 建筑升级比

签名: jass.UnitSetConstructionProgress(whichUnit:unit,constructionPercentage:integer)

参数:
- 单位: unit
- 建造百分比: integer

返回: 无

示例:
```
-- 设置建造进度
  jass.UnitSetConstructionProgress(u, 50)
```

源码: thirdparty/jass/common.lua

##### UnitSetUpgradeProgress

设置建筑物 科技升级比

签名: jass.UnitSetUpgradeProgress(whichUnit:unit,upgradePercentage:integer)

参数:
- 单位: unit
- 升级百分比: integer

返回: 无

示例:
```
-- 设置升级进度
  jass.UnitSetUpgradeProgress(u, 50)
```

源码: thirdparty/jass/common.lua

##### UnitPauseTimedLife

暂停/恢复生命周期

签名: jass.UnitPauseTimedLife(whichUnit:unit,flag:boolean)

参数:
- 单位: unit
- 标志: boolean

返回: 无

示例:
```
-- 暂停计时生命
  jass.UnitPauseTimedLife(u, true)
```

源码: thirdparty/jass/common.lua

##### UnitSetUsesAltIcon

设置单位使用替代图标

签名: jass.UnitSetUsesAltIcon(whichUnit:unit,flag:boolean)

参数:
- 单位: unit
- 标志: boolean

返回: 无

示例:
```
-- 设置单位使用替代图标
  jass.UnitSetUsesAltIcon(u, true)
```

源码: thirdparty/jass/common.lua

##### UnitDamagePoint

伤害区域

签名: jass.UnitDamagePoint(whichUnit:unit,delay:number,radius:number,x:number,y:number,amount:number,attack:boolean,ranged:boolean,attackType:attacktype,damageType:damagetype,weaponType:weapontype) -> boolean

参数:
- 单位: unit
- 延迟时间: number
- 半径: number
- X坐标: number
- Y坐标: number
- 数量: number
- 是否攻击: boolean
- 是否远程: boolean
- attackType: attacktype
- damageType: damagetype
- weaponType: weapontype

返回: boolean

示例:
```
-- 单位伤害点
  jass.UnitDamagePoint(u, 0.5, 100, 0, 0, 100, true, false, jass.ATTACK_TYPE_NORMAL, jass.DAMAGE_TYPE_NORMAL, jass.WEAPON_TYPE_WHOKNOWS)
```

源码: thirdparty/jass/common.lua

##### UnitDamageTarget

伤害目标

签名: jass.UnitDamageTarget(whichUnit:unit,target:widget,amount:number,attack:boolean,ranged:boolean,attackType:attacktype,damageType:damagetype,weaponType:weapontype) -> boolean

参数:
- 单位: unit
- 目标: widget
- 数量: number
- 是否攻击: boolean
- 是否远程: boolean
- attackType: attacktype
- damageType: damagetype
- weaponType: weapontype

返回: boolean

示例:
```
-- 单位伤害目标
  jass.UnitDamageTarget(attacker, target, 100, true, false, jass.ATTACK_TYPE_NORMAL, jass.DAMAGE_TYPE_NORMAL, jass.WEAPON_TYPE_WHOKNOWS)
```

源码: thirdparty/jass/common.lua

##### IssueImmediateOrder

给单位发送命令到 没有目标

签名: jass.IssueImmediateOrder(whichUnit:unit,order:string) -> boolean

参数:
- 单位: unit
- 命令: string

返回: boolean

示例:
```
-- 发送立即命令
  jass.IssueImmediateOrder(u, "stop")
```

源码: thirdparty/jass/common.lua

##### IssueImmediateOrderById

发布命令(无目标)(ID)

签名: jass.IssueImmediateOrderById(whichUnit:unit,order:integer) -> boolean

参数:
- 单位: unit
- 命令ID: integer

返回: boolean

示例:
```
-- 发布立即命令(按ID)
  local success = jass.IssueImmediateOrderById(unit, orderId)
```

源码: thirdparty/jass/common.lua

##### IssuePointOrder

发布命令(指定坐标)

签名: jass.IssuePointOrder(whichUnit:unit,order:string,x:number,y:number) -> boolean

参数:
- 单位: unit
- 命令: string
- X坐标: number
- Y坐标: number

返回: boolean

示例:
```
-- 来源: game\waves.lua
  local baseRegion = MapManager.GetBaseRegion()
          jass.IssuePointOrder(unit, "attack", baseRegion.centerX, baseRegion.centerY)
          
          aliveMonsters = aliveMonsters + 1
```

源码: thirdparty/jass/common.lua

##### IssuePointOrderLoc

给单位发送命令到 点

签名: jass.IssuePointOrderLoc(whichUnit:unit,order:string,whichLocation:location) -> boolean

参数:
- 单位: unit
- 命令: string
- 位置: location

返回: boolean

示例:
```
-- 发出点命令（通过点）
  jass.IssuePointOrderLoc(u, "move", loc)
```

源码: thirdparty/jass/common.lua

##### IssuePointOrderById

发布命令(指定坐标)(ID)

签名: jass.IssuePointOrderById(whichUnit:unit,order:integer,x:number,y:number) -> boolean

参数:
- 单位: unit
- 命令ID: integer
- X坐标: number
- Y坐标: number

返回: boolean

示例:
```
-- 发布点命令(按ID)
  local success = jass.IssuePointOrderById(unit, orderId, x, y)
```

源码: thirdparty/jass/common.lua

##### IssuePointOrderByIdLoc

发布命令(指定点)(ID)

签名: jass.IssuePointOrderByIdLoc(whichUnit:unit,order:integer,whichLocation:location) -> boolean

参数:
- 单位: unit
- 命令ID: integer
- 位置: location

返回: boolean

示例:
```
-- 发出点命令（通过ID和点）
  jass.IssuePointOrderByIdLoc(u, jass.OrderId("move"), loc)
```

源码: thirdparty/jass/common.lua

##### IssueTargetOrder

给单位发送命令到 单位

签名: jass.IssueTargetOrder(whichUnit:unit,order:string,targetWidget:widget) -> boolean

参数:
- 单位: unit
- 命令: string
- 目标物体: widget

返回: boolean

示例:
```
-- 发送目标命令
  jass.IssueTargetOrder(u, "attack", targetUnit)
```

源码: thirdparty/jass/common.lua

##### IssueTargetOrderById

发布命令(指定单位)(ID)

签名: jass.IssueTargetOrderById(whichUnit:unit,order:integer,targetWidget:widget) -> boolean

参数:
- 单位: unit
- 命令ID: integer
- 目标物体: widget

返回: boolean

示例:
```
-- 发布目标命令(按ID)
  local success = jass.IssueTargetOrderById(unit, orderId, target)
```

源码: thirdparty/jass/common.lua

##### IssueInstantPointOrder

发布即时命令(坐标)

签名: jass.IssueInstantPointOrder(whichUnit:unit,order:string,x:number,y:number,instantTargetWidget:widget) -> boolean

参数:
- 单位: unit
- 命令: string
- X坐标: number
- Y坐标: number
- 即时目标物体: widget

返回: boolean

示例:
```
-- 发送即时点命令
  jass.IssueInstantPointOrder(u, "smart", 100, 200, 0)
```

源码: thirdparty/jass/common.lua

##### IssueInstantPointOrderById

发布即时命令(坐标)(ID)

签名: jass.IssueInstantPointOrderById(whichUnit:unit,order:integer,x:number,y:number,instantTargetWidget:widget) -> boolean

参数:
- 单位: unit
- 命令ID: integer
- X坐标: number
- Y坐标: number
- 即时目标物体: widget

返回: boolean

示例:
```
-- 通过ID发送即时点命令
  jass.IssueInstantPointOrderById(u, jass.OrderId("smart"), 100, 200, 0)
```

源码: thirdparty/jass/common.lua

##### IssueInstantTargetOrder

发布即时命令(目标)

签名: jass.IssueInstantTargetOrder(whichUnit:unit,order:string,targetWidget:widget,instantTargetWidget:widget) -> boolean

参数:
- 单位: unit
- 命令: string
- 目标物体: widget
- 即时目标物体: widget

返回: boolean

示例:
```
-- 发送即时目标命令
  jass.IssueInstantTargetOrder(u, "smart", targetUnit, 0, 0)
```

源码: thirdparty/jass/common.lua

##### IssueInstantTargetOrderById

发布即时目标命令(ID)

签名: jass.IssueInstantTargetOrderById(whichUnit:unit,order:integer,targetWidget:widget,instantTargetWidget:widget) -> boolean

参数:
- 单位: unit
- 命令ID: integer
- 目标物体: widget
- 即时目标物体: widget

返回: boolean

示例:
```
-- 通过ID发送即时目标命令
  jass.IssueInstantTargetOrderById(u, jass.OrderId("smart"), targetUnit, 0, 0)
```

源码: thirdparty/jass/common.lua

##### IssueBuildOrder

发布建造命令

签名: jass.IssueBuildOrder(whichPeon:unit,unitToBuild:string,x:number,y:number) -> boolean

参数:
- 农民: unit
- 建造单位: string
- X坐标: number
- Y坐标: number

返回: boolean

示例:
```
-- 发送建造命令
  jass.IssueBuildOrder(u, "hbar", 100, 200)
```

源码: thirdparty/jass/common.lua

##### IssueBuildOrderById

发布建造命令(指定坐标)

签名: jass.IssueBuildOrderById(whichPeon:unit,unitId:integer,x:number,y:number) -> boolean

参数:
- whichPeon: unit
- 单位ID: integer
- X坐标: number
- Y坐标: number

返回: boolean

示例:
```
-- 通过ID发送建造命令
  jass.IssueBuildOrderById(u, jass.UnitId("hbar"), 100, 200)
```

源码: thirdparty/jass/common.lua

##### IssueNeutralImmediateOrder

发布中介命令(无目标)

签名: jass.IssueNeutralImmediateOrder(forWhichPlayer:player,neutralStructure:unit,unitToBuild:string) -> boolean

参数:
- 所属玩家: player
- 中立建筑: unit
- 建造单位: string

返回: boolean

示例:
```
-- 发送中立立即命令
  jass.IssueNeutralImmediateOrder(p, u, "stop")
```

源码: thirdparty/jass/common.lua

##### IssueNeutralImmediateOrderById

发布中介命令(无目标)(ID)

签名: jass.IssueNeutralImmediateOrderById(forWhichPlayer:player,neutralStructure:unit,unitId:integer) -> boolean

参数:
- 所属玩家: player
- 中立建筑: unit
- 单位ID: integer

返回: boolean

示例:
```
-- 通过ID发送中立立即命令
  jass.IssueNeutralImmediateOrderById(p, u, jass.OrderId("stop"))
```

源码: thirdparty/jass/common.lua

##### IssueNeutralPointOrder

发布中介命令(指定坐标)

签名: jass.IssueNeutralPointOrder(forWhichPlayer:player,neutralStructure:unit,unitToBuild:string,x:number,y:number) -> boolean

参数:
- 所属玩家: player
- 中立建筑: unit
- 建造单位: string
- X坐标: number
- Y坐标: number

返回: boolean

示例:
```
-- 发送中立点命令
  jass.IssueNeutralPointOrder(p, u, "move", 100, 200)
```

源码: thirdparty/jass/common.lua

##### IssueNeutralPointOrderById

发布中介命令(指定坐标)(ID)

签名: jass.IssueNeutralPointOrderById(forWhichPlayer:player,neutralStructure:unit,unitId:integer,x:number,y:number) -> boolean

参数:
- 所属玩家: player
- 中立建筑: unit
- 单位ID: integer
- X坐标: number
- Y坐标: number

返回: boolean

示例:
```
-- 通过ID发送中立点命令
  jass.IssueNeutralPointOrderById(p, u, jass.OrderId("move"), 100, 200)
```

源码: thirdparty/jass/common.lua

##### IssueNeutralTargetOrder

发布中介命令(指定单位)

签名: jass.IssueNeutralTargetOrder(forWhichPlayer:player,neutralStructure:unit,unitToBuild:string,target:widget) -> boolean

参数:
- 所属玩家: player
- 中立建筑: unit
- 建造单位: string
- 目标: widget

返回: boolean

示例:
```
-- 发送中立目标命令
  jass.IssueNeutralTargetOrder(p, u, "attack", targetUnit)
```

源码: thirdparty/jass/common.lua

##### IssueNeutralTargetOrderById

发布中介命令(指定单位)(ID)

签名: jass.IssueNeutralTargetOrderById(forWhichPlayer:player,neutralStructure:unit,unitId:integer,target:widget) -> boolean

参数:
- 所属玩家: player
- 中立建筑: unit
- 单位ID: integer
- 目标: widget

返回: boolean

示例:
```
-- 通过ID发送中立目标命令
  jass.IssueNeutralTargetOrderById(p, u, jass.OrderId("attack"), targetUnit)
```

源码: thirdparty/jass/common.lua

##### GetUnitCurrentOrder

单位当前的命令

签名: jass.GetUnitCurrentOrder(whichUnit:unit) -> integer

参数:
- 单位: unit

返回: integer

示例:
```
-- 获取单位当前命令
  local order = jass.GetUnitCurrentOrder(u)
```

源码: thirdparty/jass/common.lua

##### SetResourceAmount

设置金矿资源

签名: jass.SetResourceAmount(whichUnit:unit,amount:integer)

参数:
- 单位: unit
- 数量: integer

返回: 无

示例:
```
-- 设置资源数量
  jass.SetResourceAmount(goldMine, 1000)
```

源码: thirdparty/jass/common.lua

##### AddResourceAmount

添加金矿资源

签名: jass.AddResourceAmount(whichUnit:unit,amount:integer)

参数:
- 单位: unit
- 数量: integer

返回: 无

示例:
```
-- 添加资源数量
  jass.AddResourceAmount(goldMine, 500)
```

源码: thirdparty/jass/common.lua

##### GetResourceAmount

黄金资源数量

签名: jass.GetResourceAmount(whichUnit:unit) -> integer

参数:
- 单位: unit

返回: integer

示例:
```
-- 获取资源数量
  local amount = jass.GetResourceAmount(goldMine)
```

源码: thirdparty/jass/common.lua

##### WaygateGetDestinationX

传送门目的地X坐标

签名: jass.WaygateGetDestinationX(waygate:unit) -> number

参数:
- waygate: unit

返回: number

示例:
```
-- 获取传送门目标X坐标
  local x = jass.WaygateGetDestinationX(waygate)
```

源码: thirdparty/jass/common.lua

##### WaygateGetDestinationY

传送门目的地Y坐标

签名: jass.WaygateGetDestinationY(waygate:unit) -> number

参数:
- waygate: unit

返回: number

示例:
```
-- 获取传送门目标Y坐标
  local y = jass.WaygateGetDestinationY(waygate)
```

源码: thirdparty/jass/common.lua

##### WaygateSetDestination

设置传送门目的坐标

签名: jass.WaygateSetDestination(waygate:unit,x:number,y:number)

参数:
- waygate: unit
- X坐标: number
- Y坐标: number

返回: 无

示例:
```
-- 设置传送门目标
  jass.WaygateSetDestination(waygate, 100, 200)
```

源码: thirdparty/jass/common.lua

##### WaygateActivate

激活传送门

签名: jass.WaygateActivate(waygate:unit,activate:boolean)

参数:
- 传送门: unit
- 是否激活: boolean

返回: 无

示例:
```
-- 激活传送门
  jass.WaygateActivate(waygate, true)
```

源码: thirdparty/jass/common.lua

##### WaygateIsActive

传送门是否激活

签名: jass.WaygateIsActive(waygate:unit) -> boolean

参数:
- waygate: unit

返回: boolean

示例:
```
-- 检查传送门是否激活
  local active = jass.WaygateIsActive(waygate)
```

源码: thirdparty/jass/common.lua

##### AddItemToAllStock

增加 物品-类型 (到所有商店)

签名: jass.AddItemToAllStock(itemId:integer,currentStock:integer,stockMax:integer)

参数:
- 物品ID: integer
- 当前库存: integer
- 最大库存: integer

返回: 无

示例:
```
-- 添加物品到所有商店
  jass.AddItemToAllStock(itemId, 1, 10)
```

源码: thirdparty/jass/common.lua

##### AddItemToStock

添加物品到商店

签名: jass.AddItemToStock(whichUnit:unit,itemId:integer,currentStock:integer,stockMax:integer)

参数:
- 单位: unit
- 物品ID: integer
- 当前库存: integer
- 最大库存: integer

返回: 无

示例:
```
-- 添加物品到商店
  jass.AddItemToStock(shop, itemId, 1, 10)
```

源码: thirdparty/jass/common.lua

##### AddUnitToAllStock

增加 单位-类型 (到所有商店)

签名: jass.AddUnitToAllStock(unitId:integer,currentStock:integer,stockMax:integer)

参数:
- 单位ID: integer
- 当前库存: integer
- 最大库存: integer

返回: 无

示例:
```
-- 添加单位到所有商店
  jass.AddUnitToAllStock(unitId, 1, 10)
```

源码: thirdparty/jass/common.lua

##### AddUnitToStock

添加单位到商店

签名: jass.AddUnitToStock(whichUnit:unit,unitId:integer,currentStock:integer,stockMax:integer)

参数:
- 单位: unit
- 单位ID: integer
- 当前库存: integer
- 最大库存: integer

返回: 无

示例:
```
-- 添加单位到商店
  jass.AddUnitToStock(shop, unitId, 1, 10)
```

源码: thirdparty/jass/common.lua

##### RemoveItemFromAllStock

删除 物品-类型 (从所有商店)

签名: jass.RemoveItemFromAllStock(itemId:integer)

参数:
- 物品ID: integer

返回: 无

示例:
```
-- 从所有商店移除物品
  jass.RemoveItemFromAllStock(itemId)
```

源码: thirdparty/jass/common.lua

##### RemoveItemFromStock

从商店移除物品

签名: jass.RemoveItemFromStock(whichUnit:unit,itemId:integer)

参数:
- 单位: unit
- 物品ID: integer

返回: 无

示例:
```
-- 从商店移除物品
  jass.RemoveItemFromStock(shop, itemId)
```

源码: thirdparty/jass/common.lua

##### RemoveUnitFromAllStock

删除 单位-类型 (从所有商店)

签名: jass.RemoveUnitFromAllStock(unitId:integer)

参数:
- 单位ID: integer

返回: 无

示例:
```
-- 从所有商店移除单位
  jass.RemoveUnitFromAllStock(unitId)
```

源码: thirdparty/jass/common.lua

##### RemoveUnitFromStock

从商店移除单位

签名: jass.RemoveUnitFromStock(whichUnit:unit,unitId:integer)

参数:
- 单位: unit
- 单位ID: integer

返回: 无

示例:
```
-- 从商店移除单位
  jass.RemoveUnitFromStock(shop, unitId)
```

源码: thirdparty/jass/common.lua

##### SetAllItemTypeSlots

限制物品的位置 (从所有商店)

签名: jass.SetAllItemTypeSlots(slots:integer)

参数:
- 槽位: integer

返回: 无

示例:
```
-- 设置所有物品类型槽位
  jass.SetAllItemTypeSlots(10)
```

源码: thirdparty/jass/common.lua

##### SetAllUnitTypeSlots

限制单位的位置 (从所有商店)

签名: jass.SetAllUnitTypeSlots(slots:integer)

参数:
- 槽位: integer

返回: 无

示例:
```
-- 设置所有单位类型槽位
  jass.SetAllUnitTypeSlots(10)
```

源码: thirdparty/jass/common.lua

##### SetItemTypeSlots

限制物品的位置 (从商店)

签名: jass.SetItemTypeSlots(whichUnit:unit,slots:integer)

参数:
- 单位: unit
- 槽位: integer

返回: 无

示例:
```
-- 设置物品类型槽位
  jass.SetItemTypeSlots(shop, 10)
```

源码: thirdparty/jass/common.lua

##### SetUnitTypeSlots

限制单位的位置 (从商店)

签名: jass.SetUnitTypeSlots(whichUnit:unit,slots:integer)

参数:
- 单位: unit
- 槽位: integer

返回: 无

示例:
```
-- 设置单位类型槽位
  jass.SetUnitTypeSlots(shop, 10)
```

源码: thirdparty/jass/common.lua

##### GetUnitUserData

单位自定义值

签名: jass.GetUnitUserData(whichUnit:unit) -> integer

参数:
- 单位: unit

返回: integer

示例:
```
-- 获取单位用户数据
  local data = jass.GetUnitUserData(u)
```

源码: thirdparty/jass/common.lua

##### SetUnitUserData

设置单位自定义数据

签名: jass.SetUnitUserData(whichUnit:unit,data:integer)

参数:
- 单位: unit
- 数据: integer

返回: 无

示例:
```
-- 设置单位用户数据
  jass.SetUnitUserData(u, 123)
```

源码: thirdparty/jass/common.lua

##### Player

获取玩家

签名: jass.Player(number:integer) -> player

参数:
- 玩家编号: integer

返回: player

示例:
```
-- 获取玩家
  local player = jass.Player(0)
```

源码: thirdparty/jass/common.lua

##### GetLocalPlayer

本地玩家

签名: jass.GetLocalPlayer() -> player

返回: player

示例:
```
-- 来源: engine\dzapi.lua
  ---@return string 存储的字符串
  function dzapi.DzAPI_Map_Global_GetStoreString(key)
      return dzapi.RequestExtraStringData(36, jass.GetLocalPlayer(), key, nil, false, 0, 0, 0)
  end
-- 来源: engine\dzapi.lua
---@param value string 值
function dzapi.DzAPI_Map_Global_StoreString(key, value)
    dzapi.RequestExtraBooleanData(37, jass.GetLocalPlayer(), key, value, false, 0, 0, 0)
end
-- 来源: engine\dzapi.lua
---@param value string 游戏模式
function dzapi.DzAPI_Map_GameResult_CommitGameMode(value)
    dzapi.DzAPI_Map_GameResult_CommitData(jass.GetLocalPlayer(), "InnerGameMode", value)
end
```

源码: thirdparty/jass/common.lua

##### IsPlayerAlly

玩家是玩家的同盟

签名: jass.IsPlayerAlly(whichPlayer:player,otherPlayer:player) -> boolean

参数:
- 玩家: player
- otherPlayer: player

返回: boolean

示例:
```
-- 检查玩家是否是盟友
  local ally = jass.IsPlayerAlly(p1, p2)
```

源码: thirdparty/jass/common.lua

##### IsPlayerEnemy

玩家是玩家的敌人

签名: jass.IsPlayerEnemy(whichPlayer:player,otherPlayer:player) -> boolean

参数:
- 玩家: player
- otherPlayer: player

返回: boolean

示例:
```
-- 检查玩家是否是敌人
  local enemy = jass.IsPlayerEnemy(p1, p2)
```

源码: thirdparty/jass/common.lua

##### IsPlayerInForce

玩家在玩家组

签名: jass.IsPlayerInForce(whichPlayer:player,whichForce:force) -> boolean

参数:
- 玩家: player
- 玩家组: force

返回: boolean

示例:
```
-- 检查玩家是否在玩家组
  local inForce = jass.IsPlayerInForce(p, f)
```

源码: thirdparty/jass/common.lua

##### IsPlayerObserver

玩家是裁判或观察者

签名: jass.IsPlayerObserver(whichPlayer:player) -> boolean

参数:
- 玩家: player

返回: boolean

示例:
```
-- 检查玩家是否是观察者
  local observer = jass.IsPlayerObserver(p)
```

源码: thirdparty/jass/common.lua

##### IsVisibleToPlayer

坐标可见

签名: jass.IsVisibleToPlayer(x:number,y:number,whichPlayer:player) -> boolean

参数:
- X坐标: number
- Y坐标: number
- 玩家: player

返回: boolean

示例:
```
-- 检查对玩家是否可见
  local visible = jass.IsVisibleToPlayer(0, 0, p)
```

源码: thirdparty/jass/common.lua

##### IsLocationVisibleToPlayer

点对于玩家可见

签名: jass.IsLocationVisibleToPlayer(whichLocation:location,whichPlayer:player) -> boolean

参数:
- 位置: location
- 玩家: player

返回: boolean

示例:
```
-- 检查点对玩家是否可见
  local visible = jass.IsLocationVisibleToPlayer(loc, p)
```

源码: thirdparty/jass/common.lua

##### IsFoggedToPlayer

坐标在迷雾中

签名: jass.IsFoggedToPlayer(x:number,y:number,whichPlayer:player) -> boolean

参数:
- X坐标: number
- Y坐标: number
- 玩家: player

返回: boolean

示例:
```
-- 检查对玩家是否在迷雾中
  local fogged = jass.IsFoggedToPlayer(0, 0, p)
```

源码: thirdparty/jass/common.lua

##### IsLocationFoggedToPlayer

点被迷雾遮挡

签名: jass.IsLocationFoggedToPlayer(whichLocation:location,whichPlayer:player) -> boolean

参数:
- 位置: location
- 玩家: player

返回: boolean

示例:
```
-- 检查点对玩家是否在迷雾中
  local fogged = jass.IsLocationFoggedToPlayer(loc, p)
```

源码: thirdparty/jass/common.lua

##### IsMaskedToPlayer

坐标在黑色阴影中

签名: jass.IsMaskedToPlayer(x:number,y:number,whichPlayer:player) -> boolean

参数:
- X坐标: number
- Y坐标: number
- 玩家: player

返回: boolean

示例:
```
-- 检查对玩家是否被遮罩
  local masked = jass.IsMaskedToPlayer(0, 0, p)
```

源码: thirdparty/jass/common.lua

##### IsLocationMaskedToPlayer

点被黑色阴影遮挡

签名: jass.IsLocationMaskedToPlayer(whichLocation:location,whichPlayer:player) -> boolean

参数:
- 位置: location
- 玩家: player

返回: boolean

示例:
```
-- 检查点对玩家是否被遮罩
  local masked = jass.IsLocationMaskedToPlayer(loc, p)
```

源码: thirdparty/jass/common.lua

##### GetPlayerRace

玩家的种族

签名: jass.GetPlayerRace(whichPlayer:player) -> race

参数:
- 玩家: player

返回: race

示例:
```
-- 获取玩家种族
  local race = jass.GetPlayerRace(p)
```

源码: thirdparty/jass/common.lua

##### GetPlayerId

玩家ID - 1

签名: jass.GetPlayerId(whichPlayer:player) -> integer

参数:
- 玩家: player

返回: integer

示例:
```
-- 获取玩家ID
  local playerId = jass.GetPlayerId(player)
```

源码: thirdparty/jass/common.lua

##### GetPlayerUnitCount

单位数量

签名: jass.GetPlayerUnitCount(whichPlayer:player,includeIncomplete:boolean) -> integer

参数:
- 玩家: player
- 包含未完成: boolean

返回: integer

示例:
```
-- 获取玩家单位数量
  local count = jass.GetPlayerUnitCount(p, true)
```

源码: thirdparty/jass/common.lua

##### GetPlayerTypedUnitCount

获取玩家指定类型单位数量

签名: jass.GetPlayerTypedUnitCount(whichPlayer:player,unitName:string,includeIncomplete:boolean,includeUpgrades:boolean) -> integer

参数:
- 玩家: player
- 单位名称: string
- 包含未完成: boolean
- 包含升级: boolean

返回: integer

示例:
```
-- 获取玩家指定类型单位数量
  local count = jass.GetPlayerTypedUnitCount(p, "Peasant", true, true)
```

源码: thirdparty/jass/common.lua

##### GetPlayerStructureCount

获得建筑数量

签名: jass.GetPlayerStructureCount(whichPlayer:player,includeIncomplete:boolean) -> integer

参数:
- 玩家: player
- 包含未完成: boolean

返回: integer

示例:
```
-- 获取玩家建筑数量
  local count = jass.GetPlayerStructureCount(p, true)
```

源码: thirdparty/jass/common.lua

##### GetPlayerState

获得玩家属性

签名: jass.GetPlayerState(whichPlayer:player,whichPlayerState:playerstate) -> integer

参数:
- 玩家: player
- whichPlayerState: playerstate

返回: integer

示例:
```
-- 来源: framework\player_helper.lua
  ---@return integer
  function PlayerHelper.GetGold(player)
      return jass.GetPlayerState(player, jass.PLAYER_STATE_RESOURCE_GOLD)
  end
-- 来源: framework\player_helper.lua
---@return integer
function PlayerHelper.GetLumber(player)
    return jass.GetPlayerState(player, jass.PLAYER_STATE_RESOURCE_LUMBER)
end
```

源码: thirdparty/jass/common.lua

##### GetPlayerScore

获得玩家得分

签名: jass.GetPlayerScore(whichPlayer:player,whichPlayerScore:playerscore) -> integer

参数:
- 玩家: player
- whichPlayerScore: playerscore

返回: integer

示例:
```
-- 获取玩家分数
  local score = jass.GetPlayerScore(p, jass.PLAYER_SCORE_UNITS_TRAINED)
```

源码: thirdparty/jass/common.lua

##### GetPlayerAlliance

玩家与玩家结盟

签名: jass.GetPlayerAlliance(sourcePlayer:player,otherPlayer:player,whichAllianceSetting:alliancetype) -> boolean

参数:
- sourcePlayer: player
- otherPlayer: player
- whichAllianceSetting: alliancetype

返回: boolean

示例:
```
-- 获取玩家联盟状态
  local alliance = jass.GetPlayerAlliance(p1, p2, jass.ALLIANCE_SHARED_VISION)
```

源码: thirdparty/jass/common.lua

##### GetPlayerHandicap

获取玩家障碍

签名: jass.GetPlayerHandicap(whichPlayer:player) -> number

参数:
- 玩家: player

返回: number

示例:
```
-- 获取玩家让步
  local handicap = jass.GetPlayerHandicap(p)
```

源码: thirdparty/jass/common.lua

##### GetPlayerHandicapXP

获取玩家经验障碍

签名: jass.GetPlayerHandicapXP(whichPlayer:player) -> number

参数:
- 玩家: player

返回: number

示例:
```
-- 获取玩家经验让步
  local handicap = jass.GetPlayerHandicapXP(p)
```

源码: thirdparty/jass/common.lua

##### SetPlayerHandicap

设置生命上限

签名: jass.SetPlayerHandicap(whichPlayer:player,handicap:number)

参数:
- 玩家: player
- 生命值上限: number

返回: 无

示例:
```
-- 设置玩家让步
  jass.SetPlayerHandicap(p, 100)
```

源码: thirdparty/jass/common.lua

##### SetPlayerHandicapXP

设置经验获得率

签名: jass.SetPlayerHandicapXP(whichPlayer:player,handicap:number)

参数:
- 玩家: player
- 经验加成: number

返回: 无

示例:
```
-- 设置玩家经验让步
  jass.SetPlayerHandicapXP(p, 100)
```

源码: thirdparty/jass/common.lua

##### SetPlayerTechMaxAllowed

设置玩家科技最大允许

签名: jass.SetPlayerTechMaxAllowed(whichPlayer:player,techid:integer,maximum:integer)

参数:
- 玩家: player
- 科技ID: integer
- 最大值: integer

返回: 无

示例:
```
-- 设置玩家科技最大允许
  jass.SetPlayerTechMaxAllowed(p, techId, 10)
```

源码: thirdparty/jass/common.lua

##### GetPlayerTechMaxAllowed

获取玩家科技最大允许

签名: jass.GetPlayerTechMaxAllowed(whichPlayer:player,techid:integer) -> integer

参数:
- 玩家: player
- 科技ID: integer

返回: integer

示例:
```
-- 获取玩家科技最大允许
  local max = jass.GetPlayerTechMaxAllowed(p, techId)
```

源码: thirdparty/jass/common.lua

##### AddPlayerTechResearched

增加科技等级

签名: jass.AddPlayerTechResearched(whichPlayer:player,techid:integer,levels:integer)

参数:
- 玩家: player
- 科技ID: integer
- 等级数: integer

返回: 无

示例:
```
-- 添加玩家已研究科技
  jass.AddPlayerTechResearched(p, techId, 1)
```

源码: thirdparty/jass/common.lua

##### SetPlayerTechResearched

设置玩家科技已研究

签名: jass.SetPlayerTechResearched(whichPlayer:player,techid:integer,setToLevel:integer)

参数:
- 玩家: player
- 科技ID: integer
- 目标等级: integer

返回: 无

示例:
```
-- 设置玩家科技等级
  jass.SetPlayerTechResearched(p, s2id('Rhme'), 3)
```

源码: thirdparty/jass/common.lua

##### GetPlayerTechResearched

获取玩家科技已研究

签名: jass.GetPlayerTechResearched(whichPlayer:player,techid:integer,specificonly:boolean) -> boolean

参数:
- 玩家: player
- 科技ID: integer
- 是否特定: boolean

返回: boolean

示例:
```
-- 获取玩家科技等级
  local level = jass.GetPlayerTechResearched(p, s2id('Rhme'), true)
```

源码: thirdparty/jass/common.lua

##### GetPlayerTechCount

获取玩家科技数量

签名: jass.GetPlayerTechCount(whichPlayer:player,techid:integer,specificonly:boolean) -> integer

参数:
- 玩家: player
- 科技ID: integer
- 是否特定: boolean

返回: integer

示例:
```
-- 获取玩家科技等级
  local count = jass.GetPlayerTechCount(player, s2id('Rhme'), true)
```

源码: thirdparty/jass/common.lua

##### SetPlayerUnitsOwner

设置玩家单位所有者

签名: jass.SetPlayerUnitsOwner(whichPlayer:player,newOwner:integer)

参数:
- 玩家: player
- 新所有者: integer

返回: 无

示例:
```
-- 设置玩家单位所有者
  jass.SetPlayerUnitsOwner(p, newOwner)
```

源码: thirdparty/jass/common.lua

##### CripplePlayer

使玩家残废

签名: jass.CripplePlayer(whichPlayer:player,toWhichPlayers:force,flag:boolean)

参数:
- 玩家: player
- toWhichPlayers: force
- 标志: boolean

返回: 无

示例:
```
-- 使玩家残废
  jass.CripplePlayer(p, true)
```

源码: thirdparty/jass/common.lua

##### SetPlayerAbilityAvailable

设置玩家技能可用

签名: jass.SetPlayerAbilityAvailable(whichPlayer:player,abilid:integer,avail:boolean)

参数:
- 玩家: player
- 技能ID: integer
- 是否可用: boolean

返回: 无

示例:
```
-- 设置玩家技能可用
  jass.SetPlayerAbilityAvailable(p, abilityId, true)
```

源码: thirdparty/jass/common.lua

##### SetPlayerState

设置玩家属性

签名: jass.SetPlayerState(whichPlayer:player,whichPlayerState:playerstate,value:integer)

参数:
- 玩家: player
- whichPlayerState: playerstate
- 值: integer

返回: 无

示例:
```
-- 来源: framework\player_helper.lua
  ---@param v integer
  function PlayerHelper.SetGold(player, v)
      jass.SetPlayerState(player, jass.PLAYER_STATE_RESOURCE_GOLD, v)
  end
-- 来源: framework\player_helper.lua
function PlayerHelper.AddGold(player, v)
    v = PlayerHelper.GetGold(player) + v
    jass.SetPlayerState(player, jass.PLAYER_STATE_RESOURCE_GOLD, v)
    return v
end
-- 来源: framework\player_helper.lua
---@param v integer
function PlayerHelper.SetLumber(player, v)
    jass.SetPlayerState(player, jass.PLAYER_STATE_RESOURCE_LUMBER, v)
end
```

源码: thirdparty/jass/common.lua

##### RemovePlayer

踢除玩家

签名: jass.RemovePlayer(whichPlayer:player,gameResult:playergameresult)

参数:
- 玩家: player
- gameResult: playergameresult

返回: 无

示例:
```
-- 移除玩家
  jass.RemovePlayer(p, jass.PLAYER_GAME_RESULT_DEFEAT)
```

源码: thirdparty/jass/common.lua

##### CachePlayerHeroData

缓存玩家英雄数据

签名: jass.CachePlayerHeroData(whichPlayer:player)

参数:
- 玩家: player

返回: 无

示例:
```
-- 缓存玩家英雄数据
  jass.CachePlayerHeroData(p)
```

源码: thirdparty/jass/common.lua

##### SetFogStateRect

设置地图迷雾(矩形区域)

签名: jass.SetFogStateRect(forWhichPlayer:player,whichState:fogstate,where:rect,useSharedVision:boolean)

参数:
- forWhichPlayer: player
- 迷雾状态: fogstate
- 区域: rect
- 是否共享视野: boolean

返回: 无

示例:
```
-- 设置迷雾状态矩形
  jass.SetFogStateRect(p, jass.FOG_OF_WAR_VISIBLE, r, true)
```

源码: thirdparty/jass/common.lua

##### SetFogStateRadius

设置地图迷雾(圆范围)

签名: jass.SetFogStateRadius(forWhichPlayer:player,whichState:fogstate,centerx:number,centerY:number,radius:number,useSharedVision:boolean)

参数:
- 所属玩家: player
- 迷雾状态: fogstate
- 中心X: number
- 中心Y: number
- 半径: number
- 是否共享视野: boolean

返回: 无

示例:
```
-- 设置迷雾状态半径
  jass.SetFogStateRadius(p, jass.FOG_OF_WAR_VISIBLE, 0, 0, 500, true)
```

源码: thirdparty/jass/common.lua

##### SetFogStateRadiusLoc

设置迷雾状态半径(点)

签名: jass.SetFogStateRadiusLoc(forWhichPlayer:player,whichState:fogstate,center:location,radius:number,useSharedVision:boolean)

参数:
- 所属玩家: player
- 迷雾状态: fogstate
- 中心: location
- 半径: number
- 是否共享视野: boolean

返回: 无

示例:
```
-- 设置迷雾状态半径（通过点）
  jass.SetFogStateRadiusLoc(p, jass.FOG_OF_WAR_VISIBLE, loc, 500, true)
```

源码: thirdparty/jass/common.lua

##### FogMaskEnable

启用/禁用黑色阴影

签名: jass.FogMaskEnable(enable:boolean)

参数:
- 是否启用: boolean

返回: 无

示例:
```
-- 启用迷雾遮罩
  jass.FogMaskEnable(true)
```

源码: thirdparty/jass/common.lua

##### IsFogMaskEnabled

允许黑色阴影

签名: jass.IsFogMaskEnabled() -> boolean

返回: boolean

示例:
```
-- 检查迷雾遮罩是否启用
  local enabled = jass.IsFogMaskEnabled()
```

源码: thirdparty/jass/common.lua

##### FogEnable

启用/禁用 战争迷雾

签名: jass.FogEnable(enable:boolean)

参数:
- 是否启用: boolean

返回: 无

示例:
```
-- 启用迷雾
  jass.FogEnable(true)
```

源码: thirdparty/jass/common.lua

##### IsFogEnabled

允许战争迷雾

签名: jass.IsFogEnabled() -> boolean

返回: boolean

示例:
```
-- 检查迷雾是否启用
  local enabled = jass.IsFogEnabled()
```

源码: thirdparty/jass/common.lua

##### CreateFogModifierRect

新建可见度修正器(矩形区域)

签名: jass.CreateFogModifierRect(forWhichPlayer:player,whichState:fogstate,where:rect,useSharedVision:boolean,afterUnits:boolean) -> fogmodifier

参数:
- 所属玩家: player
- 迷雾状态: fogstate
- 区域: rect
- 是否共享视野: boolean
- 是否滞后单位: boolean

返回: fogmodifier

示例:
```
-- 创建可见度修正器
  local fog = jass.CreateFogModifierRect(p, jass.FOG_OF_WAR_VISIBLE, r, true, false)
```

源码: thirdparty/jass/common.lua

##### CreateFogModifierRadius

新建可见度修正器(圆范围)

签名: jass.CreateFogModifierRadius(forWhichPlayer:player,whichState:fogstate,centerx:number,centerY:number,radius:number,useSharedVision:boolean,afterUnits:boolean) -> fogmodifier

参数:
- 所属玩家: player
- 迷雾状态: fogstate
- 中心X: number
- 中心Y: number
- 半径: number
- 是否共享视野: boolean
- 是否滞后单位: boolean

返回: fogmodifier

示例:
```
-- 创建迷雾修改器半径
  local fogMod = jass.CreateFogModifierRadius(p, jass.FOG_OF_WAR_VISIBLE, 0, 0, 500, true, true)
```

源码: thirdparty/jass/common.lua

##### CreateFogModifierRadiusLoc

创建迷雾修正器半径(点)

签名: jass.CreateFogModifierRadiusLoc(forWhichPlayer:player,whichState:fogstate,center:location,radius:number,useSharedVision:boolean,afterUnits:boolean) -> fogmodifier

参数:
- 所属玩家: player
- 迷雾状态: fogstate
- 中心: location
- 半径: number
- 是否共享视野: boolean
- 是否滞后单位: boolean

返回: fogmodifier

示例:
```
-- 创建迷雾修改器半径（通过点）
  local fogMod = jass.CreateFogModifierRadiusLoc(p, jass.FOG_OF_WAR_VISIBLE, loc, 500, true, true)
```

源码: thirdparty/jass/common.lua

##### DestroyFogModifier

删除可见度修正器

签名: jass.DestroyFogModifier(whichFogModifier:fogmodifier)

参数:
- whichFogModifier: fogmodifier

返回: 无

示例:
```
-- 销毁可见度修正器
  jass.DestroyFogModifier(fog)
```

源码: thirdparty/jass/common.lua

##### FogModifierStart

允许可见度修正器

签名: jass.FogModifierStart(whichFogModifier:fogmodifier)

参数:
- whichFogModifier: fogmodifier

返回: 无

示例:
```
-- 启动可见度修正器
  jass.FogModifierStart(fog)
```

源码: thirdparty/jass/common.lua

##### FogModifierStop

禁止可见度修正器

签名: jass.FogModifierStop(whichFogModifier:fogmodifier)

参数:
- whichFogModifier: fogmodifier

返回: 无

示例:
```
-- 停止迷雾修改器
  jass.FogModifierStop(fogMod)
```

源码: thirdparty/jass/common.lua

##### VersionGet

获取版本

签名: jass.VersionGet() -> version

返回: version

示例:
```
-- 获取版本
  local version = jass.VersionGet()
```

源码: thirdparty/jass/common.lua

##### VersionCompatible

版本兼容

签名: jass.VersionCompatible(whichVersion:version) -> boolean

参数:
- whichVersion: version

返回: boolean

示例:
```
-- 检查版本兼容
  local compatible = jass.VersionCompatible(version)
```

源码: thirdparty/jass/common.lua

##### VersionSupported

版本支持

签名: jass.VersionSupported(whichVersion:version) -> boolean

参数:
- whichVersion: version

返回: boolean

示例:
```
-- 检查版本支持
  local supported = jass.VersionSupported(version)
```

源码: thirdparty/jass/common.lua

##### EndGame

结束游戏

签名: jass.EndGame(doScoreScreen:boolean)

参数:
- 是否显示得分: boolean

返回: 无

示例:
```
-- 结束游戏
  jass.EndGame(true)
```

源码: thirdparty/jass/common.lua

##### ChangeLevel

切换关卡

签名: jass.ChangeLevel(newLevel:string,doScoreScreen:boolean)

参数:
- 新关卡: string
- 是否显示得分: boolean

返回: 无

示例:
```
-- 更改地图等级
  jass.ChangeLevel("nextmap.w3x", true)
```

源码: thirdparty/jass/common.lua

##### RestartGame

重新开始游戏

签名: jass.RestartGame(doScoreScreen:boolean)

参数:
- 是否显示得分: boolean

返回: 无

示例:
```
-- 重新开始游戏
  jass.RestartGame(true)
```

源码: thirdparty/jass/common.lua

##### ReloadGame

重新加载游戏

签名: jass.ReloadGame()

返回: 无

示例:
```
-- 重新加载游戏
  jass.ReloadGame()
```

源码: thirdparty/jass/common.lua

##### SetCampaignMenuRace

设置战役菜单种族

签名: jass.SetCampaignMenuRace(r:race)

参数:
- 红色值: race

返回: 无

示例:
```
-- 设置战役菜单种族
  jass.SetCampaignMenuRace(jass.RACE_HUMAN)
```

源码: thirdparty/jass/common.lua

##### SetCampaignMenuRaceEx

设置战役菜单种族扩展

签名: jass.SetCampaignMenuRaceEx(campaignIndex:integer)

参数:
- 战役索引: integer

返回: 无

示例:
```
-- 设置战役菜单种族扩展
  jass.SetCampaignMenuRaceEx(jass.RACE_HUMAN, 1)
```

源码: thirdparty/jass/common.lua

##### ForceCampaignSelectScreen

强制战役选择屏幕

签名: jass.ForceCampaignSelectScreen()

返回: 无

示例:
```
-- 强制战役选择屏幕
  jass.ForceCampaignSelectScreen()
```

源码: thirdparty/jass/common.lua

##### LoadGame

加载游戏

签名: jass.LoadGame(saveFileName:string,doScoreScreen:boolean)

参数:
- 存档文件名: string
- 是否显示得分: boolean

返回: 无

示例:
```
-- 加载游戏
  jass.LoadGame("save\autosave.sav", true)
```

源码: thirdparty/jass/common.lua

##### SaveGame

保存进度

签名: jass.SaveGame(saveFileName:string)

参数:
- 存档文件名: string

返回: 无

示例:
```
-- 保存游戏
  jass.SaveGame("save\autosave.sav")
```

源码: thirdparty/jass/common.lua

##### RenameSaveDirectory

重命名保存目录

签名: jass.RenameSaveDirectory(sourceDirName:string,destDirName:string) -> boolean

参数:
- 源目录名: string
- 目标目录名: string

返回: boolean

示例:
```
-- 重命名保存目录
  jass.RenameSaveDirectory("oldDir", "newDir")
```

源码: thirdparty/jass/common.lua

##### RemoveSaveDirectory

删除存档文件夹

签名: jass.RemoveSaveDirectory(sourceDirName:string) -> boolean

参数:
- 源目录名: string

返回: boolean

示例:
```
-- 移除保存目录
  jass.RemoveSaveDirectory("dir")
```

源码: thirdparty/jass/common.lua

##### CopySaveGame

复制保存游戏

签名: jass.CopySaveGame(sourceSaveName:string,destSaveName:string) -> boolean

参数:
- 源存档名: string
- 目标存档名: string

返回: boolean

示例:
```
-- 复制保存游戏
  jass.CopySaveGame("source", "dest")
```

源码: thirdparty/jass/common.lua

##### SaveGameExists

游戏进度是存在的

签名: jass.SaveGameExists(saveName:string) -> boolean

参数:
- 存档名: string

返回: boolean

示例:
```
-- 检查保存游戏是否存在
  local exists = jass.SaveGameExists("filename")
```

源码: thirdparty/jass/common.lua

##### SyncSelections

同步选择

签名: jass.SyncSelections()

返回: 无

示例:
```
-- 同步选择
  jass.SyncSelections()
```

源码: thirdparty/jass/common.lua

##### SetFloatGameState

设置浮点游戏状态

签名: jass.SetFloatGameState(whichFloatGameState:fgamestate,value:number)

参数:
- whichFloatGameState: fgamestate
- 值: number

返回: 无

示例:
```
-- 设置浮点游戏状态
  jass.SetFloatGameState(jass.GAME_STATE_TIME_OF_DAY, 12.0)
```

源码: thirdparty/jass/common.lua

##### GetFloatGameState

获取浮点游戏状态

签名: jass.GetFloatGameState(whichFloatGameState:fgamestate) -> number

参数:
- whichFloatGameState: fgamestate

返回: number

示例:
```
-- 获取浮点游戏状态
  local time = jass.GetFloatGameState(jass.GAME_STATE_TIME_OF_DAY)
```

源码: thirdparty/jass/common.lua

##### SetIntegerGameState

设置整数游戏状态

签名: jass.SetIntegerGameState(whichIntegerGameState:igamestate,value:integer)

参数:
- whichIntegerGameState: igamestate
- 值: integer

返回: 无

示例:
```
-- 设置整数游戏状态
  jass.SetIntegerGameState(jass.GAME_STATE_DIVINE_INTERVENTION_COUNT, 1)
```

源码: thirdparty/jass/common.lua

##### GetIntegerGameState

获取整数游戏状态

签名: jass.GetIntegerGameState(whichIntegerGameState:igamestate) -> integer

参数:
- whichIntegerGameState: igamestate

返回: integer

示例:
```
-- 获取整数游戏状态
  local count = jass.GetIntegerGameState(jass.GAME_STATE_DIVINE_INTERVENTION_COUNT)
```

源码: thirdparty/jass/common.lua

##### SetTutorialCleared

设置教程已清除

签名: jass.SetTutorialCleared(cleared:boolean)

参数:
- 是否清除: boolean

返回: 无

示例:
```
-- 设置教程已清除
  jass.SetTutorialCleared(true)
```

源码: thirdparty/jass/common.lua

##### SetMissionAvailable

设置战役完成

签名: jass.SetMissionAvailable(campaignNumber:integer,missionNumber:integer,available:boolean)

参数:
- 战役编号: integer
- 任务编号: integer
- 是否可用: boolean

返回: 无

示例:
```
-- 设置任务可用
  jass.SetMissionAvailable(0, true)
```

源码: thirdparty/jass/common.lua

##### SetCampaignAvailable

设置战役可用

签名: jass.SetCampaignAvailable(campaignNumber:integer,available:boolean)

参数:
- 战役编号: integer
- 是否可用: boolean

返回: 无

示例:
```
-- 设置战役可用
  jass.SetCampaignAvailable(0, true)
```

源码: thirdparty/jass/common.lua

##### SetOpCinematicAvailable

设置开场动画可用

签名: jass.SetOpCinematicAvailable(campaignNumber:integer,available:boolean)

参数:
- 战役编号: integer
- 是否可用: boolean

返回: 无

示例:
```
-- 设置开场动画可用
  jass.SetOpCinematicAvailable(0, true)
```

源码: thirdparty/jass/common.lua

##### SetEdCinematicAvailable

设置结束动画可用

签名: jass.SetEdCinematicAvailable(campaignNumber:integer,available:boolean)

参数:
- 战役编号: integer
- 是否可用: boolean

返回: 无

示例:
```
-- 设置结束动画可用
  jass.SetEdCinematicAvailable(0, true)
```

源码: thirdparty/jass/common.lua

##### GetDefaultDifficulty

获取默认难度

签名: jass.GetDefaultDifficulty() -> gamedifficulty

返回: gamedifficulty

示例:
```
-- 获取默认难度
  local diff = jass.GetDefaultDifficulty()
```

源码: thirdparty/jass/common.lua

##### SetDefaultDifficulty

设置默认难度

签名: jass.SetDefaultDifficulty(g:gamedifficulty)

参数:
- 绿色值: gamedifficulty

返回: 无

示例:
```
-- 设置默认难度
  jass.SetDefaultDifficulty(jass.MAP_DIFFICULTY_NORMAL)
```

源码: thirdparty/jass/common.lua

##### SetCustomCampaignButtonVisible

设置自定义战役按钮可见

签名: jass.SetCustomCampaignButtonVisible(whichButton:integer,visible:boolean)

参数:
- 按钮: integer
- 是否可见: boolean

返回: 无

示例:
```
-- 设置自定义战役按钮可见
  jass.SetCustomCampaignButtonVisible(0, true)
```

源码: thirdparty/jass/common.lua

##### GetCustomCampaignButtonVisible

获取自定义战役按钮可见

签名: jass.GetCustomCampaignButtonVisible(whichButton:integer) -> boolean

参数:
- 按钮: integer

返回: boolean

示例:
```
-- 获取自定义战役按钮可见
  local visible = jass.GetCustomCampaignButtonVisible(0)
```

源码: thirdparty/jass/common.lua

##### DoNotSaveReplay

关闭游戏录像功能

签名: jass.DoNotSaveReplay()

返回: 无

示例:
```
-- 不保存录像
  jass.DoNotSaveReplay()
```

源码: thirdparty/jass/common.lua

##### DialogCreate

新建对话框

签名: jass.DialogCreate() -> dialog

返回: dialog

示例:
```
-- 创建对话框
  local dialog = jass.DialogCreate()
```

源码: thirdparty/jass/common.lua

##### DialogDestroy

删除

签名: jass.DialogDestroy(whichDialog:dialog)

参数:
- 对话框: dialog

返回: 无

示例:
```
-- 销毁对话框
  jass.DialogDestroy(dialog)
```

源码: thirdparty/jass/common.lua

##### DialogClear

清除对话框

签名: jass.DialogClear(whichDialog:dialog)

参数:
- 对话框: dialog

返回: 无

示例:
```
-- 清空对话框
  jass.DialogClear(dialog)
```

源码: thirdparty/jass/common.lua

##### DialogSetMessage

设置对话框消息

签名: jass.DialogSetMessage(whichDialog:dialog,messageText:string)

参数:
- 对话框: dialog
- 消息文本: string

返回: 无

示例:
```
-- 设置对话框消息
  jass.DialogSetMessage(dialog, "选择选项")
```

源码: thirdparty/jass/common.lua

##### DialogAddButton

添加对话框按钮

签名: jass.DialogAddButton(whichDialog:dialog,buttonText:string,hotkey:integer) -> button

参数:
- 对话框: dialog
- 按钮文本: string
- 热键: integer

返回: button

示例:
```
-- 添加对话框按钮
  local button = jass.DialogAddButton(dialog, "确定", 1)
```

源码: thirdparty/jass/common.lua

##### DialogAddQuitButton

添加退出游戏按钮

签名: jass.DialogAddQuitButton(whichDialog:dialog,doScoreScreen:boolean,buttonText:string,hotkey:integer) -> button

参数:
- 对话框: dialog
- 是否显示得分: boolean
- 按钮文本: string
- 热键: integer

返回: button

示例:
```
-- 添加退出按钮
  local button = jass.DialogAddQuitButton(dialog, true, "退出", 2)
```

源码: thirdparty/jass/common.lua

##### DialogDisplay

显示/隐藏

签名: jass.DialogDisplay(whichPlayer:player,whichDialog:dialog,flag:boolean)

参数:
- 玩家: player
- 对话框: dialog
- 标志: boolean

返回: 无

示例:
```
-- 显示对话框
  jass.DialogDisplay(p, dialog, true)
```

源码: thirdparty/jass/common.lua

##### ReloadGameCachesFromDisk

读取所有缓存

签名: jass.ReloadGameCachesFromDisk() -> boolean

返回: boolean

示例:
```
-- 从磁盘重新加载游戏缓存
  jass.ReloadGameCachesFromDisk()
```

源码: thirdparty/jass/common.lua

##### InitGameCache

新建游戏缓存

签名: jass.InitGameCache(campaignFile:string) -> gamecache

参数:
- 战役文件: string

返回: gamecache

示例:
```
-- 初始化游戏缓存
  local cache = jass.InitGameCache("cache.w3v")
```

源码: thirdparty/jass/common.lua

##### SaveGameCache

保存游戏缓存

签名: jass.SaveGameCache(whichCache:gamecache) -> boolean

参数:
- whichCache: gamecache

返回: boolean

示例:
```
-- 保存游戏缓存
  jass.SaveGameCache(cache)
```

源码: thirdparty/jass/common.lua

##### StoreInteger

记录整数

签名: jass.StoreInteger(cache:gamecache,missionKey:string,key:string,value:integer)

参数:
- 缓存: gamecache
- 任务键: string
- 键: string
- 值: integer

返回: 无

示例:
```
-- 存储整数
  jass.StoreInteger(cache, "mission", "key", 100)
```

源码: thirdparty/jass/common.lua

##### StoreReal

记录实数

签名: jass.StoreReal(cache:gamecache,missionKey:string,key:string,value:number)

参数:
- 缓存: gamecache
- 任务键: string
- 键: string
- 值: number

返回: 无

示例:
```
-- 存储实数
  jass.StoreReal(cache, "mission", "key", 100.0)
```

源码: thirdparty/jass/common.lua

##### StoreBoolean

记录布尔值

签名: jass.StoreBoolean(cache:gamecache,missionKey:string,key:string,value:boolean)

参数:
- 缓存: gamecache
- 任务键: string
- 键: string
- 值: boolean

返回: 无

示例:
```
-- 存储布尔值
  jass.StoreBoolean(cache, "mission", "key", true)
```

源码: thirdparty/jass/common.lua

##### StoreUnit

保存单位

签名: jass.StoreUnit(cache:gamecache,missionKey:string,key:string,whichUnit:unit) -> boolean

参数:
- 缓存: gamecache
- 任务键: string
- 键: string
- 单位: unit

返回: boolean

示例:
```
-- 存储单位
  jass.StoreUnit(cache, "mission", "key", u)
```

源码: thirdparty/jass/common.lua

##### StoreString

记录字符串

签名: jass.StoreString(cache:gamecache,missionKey:string,key:string,value:string) -> boolean

参数:
- 缓存: gamecache
- 任务键: string
- 键: string
- 值: string

返回: boolean

示例:
```
-- 存储字符串
  jass.StoreString(cache, "mission", "key", "value")
```

源码: thirdparty/jass/common.lua

##### SyncStoredInteger

同步保存整数

签名: jass.SyncStoredInteger(cache:gamecache,missionKey:string,key:string)

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: 无

示例:
```
-- 同步存储整数
  jass.SyncStoredInteger(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### SyncStoredReal

同步保存实数

签名: jass.SyncStoredReal(cache:gamecache,missionKey:string,key:string)

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: 无

示例:
```
-- 同步存储实数
  jass.SyncStoredReal(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### SyncStoredBoolean

同步保存布尔

签名: jass.SyncStoredBoolean(cache:gamecache,missionKey:string,key:string)

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: 无

示例:
```
-- 同步存储布尔值
  jass.SyncStoredBoolean(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### SyncStoredUnit

同步保存单位

签名: jass.SyncStoredUnit(cache:gamecache,missionKey:string,key:string)

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: 无

示例:
```
-- 同步存储单位
  jass.SyncStoredUnit(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### SyncStoredString

同步保存字符串

签名: jass.SyncStoredString(cache:gamecache,missionKey:string,key:string)

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: 无

示例:
```
-- 同步存储字符串
  jass.SyncStoredString(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### HaveStoredInteger

是否有保存整数

签名: jass.HaveStoredInteger(cache:gamecache,missionKey:string,key:string) -> boolean

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: boolean

示例:
```
-- 检查是否存储整数
  local has = jass.HaveStoredInteger(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### HaveStoredReal

是否有保存实数

签名: jass.HaveStoredReal(cache:gamecache,missionKey:string,key:string) -> boolean

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: boolean

示例:
```
-- 检查是否存储实数
  local has = jass.HaveStoredReal(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### HaveStoredBoolean

是否有保存布尔

签名: jass.HaveStoredBoolean(cache:gamecache,missionKey:string,key:string) -> boolean

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: boolean

示例:
```
-- 检查是否存储布尔值
  local has = jass.HaveStoredBoolean(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### HaveStoredUnit

是否有保存单位

签名: jass.HaveStoredUnit(cache:gamecache,missionKey:string,key:string) -> boolean

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: boolean

示例:
```
-- 检查是否存储单位
  local has = jass.HaveStoredUnit(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### HaveStoredString

是否有保存字符串

签名: jass.HaveStoredString(cache:gamecache,missionKey:string,key:string) -> boolean

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: boolean

示例:
```
-- 检查是否存储字符串
  local has = jass.HaveStoredString(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### FlushGameCache

删除缓存 [C]

签名: jass.FlushGameCache(cache:gamecache)

参数:
- 缓存: gamecache

返回: 无

示例:
```
-- 清空游戏缓存
  jass.FlushGameCache(cache)
```

源码: thirdparty/jass/common.lua

##### FlushStoredMission

删除类别

签名: jass.FlushStoredMission(cache:gamecache,missionKey:string)

参数:
- 缓存: gamecache
- 任务键: string

返回: 无

示例:
```
-- 清空存储任务
  jass.FlushStoredMission(cache, "mission")
```

源码: thirdparty/jass/common.lua

##### FlushStoredInteger

清除保存整数

签名: jass.FlushStoredInteger(cache:gamecache,missionKey:string,key:string)

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: 无

示例:
```
-- 清空存储整数
  jass.FlushStoredInteger(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### FlushStoredReal

清除保存实数

签名: jass.FlushStoredReal(cache:gamecache,missionKey:string,key:string)

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: 无

示例:
```
-- 清空存储实数
  jass.FlushStoredReal(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### FlushStoredBoolean

清除保存布尔

签名: jass.FlushStoredBoolean(cache:gamecache,missionKey:string,key:string)

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: 无

示例:
```
-- 清空存储布尔值
  jass.FlushStoredBoolean(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### FlushStoredUnit

清除保存单位

签名: jass.FlushStoredUnit(cache:gamecache,missionKey:string,key:string)

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: 无

示例:
```
-- 清空存储单位
  jass.FlushStoredUnit(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### FlushStoredString

清除保存字符串

签名: jass.FlushStoredString(cache:gamecache,missionKey:string,key:string)

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: 无

示例:
```
-- 清空存储字符串
  jass.FlushStoredString(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### GetStoredInteger

缓存读取整数 [C]

签名: jass.GetStoredInteger(cache:gamecache,missionKey:string,key:string) -> integer

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: integer

示例:
```
-- 获取存储整数
  local value = jass.GetStoredInteger(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### GetStoredReal

缓存读取实数 [C]

签名: jass.GetStoredReal(cache:gamecache,missionKey:string,key:string) -> number

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: number

示例:
```
-- 获取存储实数
  local value = jass.GetStoredReal(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### GetStoredBoolean

读取布尔值

签名: jass.GetStoredBoolean(cache:gamecache,missionKey:string,key:string) -> boolean

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: boolean

示例:
```
-- 获取存储布尔值
  local value = jass.GetStoredBoolean(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### GetStoredString

读取字符串 [C]

签名: jass.GetStoredString(cache:gamecache,missionKey:string,key:string) -> string

参数:
- 缓存: gamecache
- 任务键: string
- 键: string

返回: string

示例:
```
-- 获取存储字符串
  local value = jass.GetStoredString(cache, "mission", "key")
```

源码: thirdparty/jass/common.lua

##### RestoreUnit

恢复单位

签名: jass.RestoreUnit(cache:gamecache,missionKey:string,key:string,forWhichPlayer:player,x:number,y:number,facing:number) -> unit

参数:
- 缓存: gamecache
- 任务键: string
- 键: string
- 所属玩家: player
- X坐标: number
- Y坐标: number
- 朝向: number

返回: unit

示例:
```
-- 恢复单位
  local u = jass.RestoreUnit(cache, "mission", "key", p, 0, 0, 0)
```

源码: thirdparty/jass/common.lua

##### InitHashtable

[1.24] 新建哈希表 [C]

签名: jass.InitHashtable() -> hashtable

返回: hashtable

示例:
```
-- 初始化哈希表
  local hash = jass.InitHashtable()
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveInteger

[1.24] 保存整数 [C]

签名: jass.SaveInteger(table:hashtable,parentKey:integer,childKey:integer,value:integer)

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 值: integer

返回: 无

示例:
```
-- 保存整数
  jass.SaveInteger(hash, 0, 0, 100)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveReal

[1.24] 保存实数 [C]

签名: jass.SaveReal(table:hashtable,parentKey:integer,childKey:integer,value:number)

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 值: number

返回: 无

示例:
```
-- 保存实数
  jass.SaveReal(hash, 0, 0, 100.0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveBoolean

[1.24] 保存布尔 [C]

签名: jass.SaveBoolean(table:hashtable,parentKey:integer,childKey:integer,value:boolean)

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 值: boolean

返回: 无

示例:
```
-- 保存布尔值
  jass.SaveBoolean(hash, 0, 0, true)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveStr

[1.24] 保存字符串 [C]

签名: jass.SaveStr(table:hashtable,parentKey:integer,childKey:integer,value:string) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 值: string

返回: boolean

示例:
```
-- 保存字符串
  jass.SaveStr(hash, 0, 0, "value")
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SavePlayerHandle

[1.24] 保存玩家 [C]

签名: jass.SavePlayerHandle(table:hashtable,parentKey:integer,childKey:integer,whichPlayer:player) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 玩家: player

返回: boolean

示例:
```
-- 保存玩家句柄
  jass.SavePlayerHandle(hash, 0, 0, p)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveWidgetHandle

[1.24] 保存小部件句柄

签名: jass.SaveWidgetHandle(table:hashtable,parentKey:integer,childKey:integer,whichWidget:widget) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 物体: widget

返回: boolean

示例:
```
-- 保存控件句柄
  jass.SaveWidgetHandle(hash, 0, 0, widget)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveDestructableHandle

[1.24] 保存可破坏物 [C]

签名: jass.SaveDestructableHandle(table:hashtable,parentKey:integer,childKey:integer,whichDestructable:destructable) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 可破坏物: destructable

返回: boolean

示例:
```
-- 保存可破坏物句柄
  jass.SaveDestructableHandle(hash, 0, 0, d)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveItemHandle

[1.24] 保存物品 [C]

签名: jass.SaveItemHandle(table:hashtable,parentKey:integer,childKey:integer,whichItem:item) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 物品: item

返回: boolean

示例:
```
-- 保存物品句柄
  jass.SaveItemHandle(hash, 0, 0, item)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveUnitHandle

[1.24] 保存单位 [C]

签名: jass.SaveUnitHandle(table:hashtable,parentKey:integer,childKey:integer,whichUnit:unit) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 单位: unit

返回: boolean

示例:
```
-- 保存单位句柄
  jass.SaveUnitHandle(hash, 0, 0, u)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveAbilityHandle

[1.24] 保存技能

签名: jass.SaveAbilityHandle(table:hashtable,parentKey:integer,childKey:integer,whichAbility:ability) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 技能: ability

返回: boolean

示例:
```
-- 保存技能句柄
  jass.SaveAbilityHandle(hash, 0, 0, ability)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveTimerHandle

[1.24] 保存计时器 [C]

签名: jass.SaveTimerHandle(table:hashtable,parentKey:integer,childKey:integer,whichTimer:timer) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 计时器: timer

返回: boolean

示例:
```
-- 保存计时器句柄
  jass.SaveTimerHandle(hash, 0, 0, t)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveTriggerHandle

[1.24] 保存触发器 [C]

签名: jass.SaveTriggerHandle(table:hashtable,parentKey:integer,childKey:integer,whichTrigger:trigger) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 触发器: trigger

返回: boolean

示例:
```
-- 保存触发器句柄
  jass.SaveTriggerHandle(hash, 0, 0, trig)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveTriggerConditionHandle

[1.24] 保存触发条件 [C]

签名: jass.SaveTriggerConditionHandle(table:hashtable,parentKey:integer,childKey:integer,whichTriggercondition:triggercondition) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 触发条件: triggercondition

返回: boolean

示例:
```
-- 保存触发条件句柄
  jass.SaveTriggerConditionHandle(hash, 0, 0, cond)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveTriggerActionHandle

[1.24] 保存触发动作 [C]

签名: jass.SaveTriggerActionHandle(table:hashtable,parentKey:integer,childKey:integer,whichTriggeraction:triggeraction) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 触发动作: triggeraction

返回: boolean

示例:
```
-- 保存触发动作句柄
  jass.SaveTriggerActionHandle(hash, 0, 0, action)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveTriggerEventHandle

[1.24] 保存触发事件 [C]

签名: jass.SaveTriggerEventHandle(table:hashtable,parentKey:integer,childKey:integer,whichEvent:event) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 事件: event

返回: boolean

示例:
```
-- 保存触发事件句柄
  jass.SaveTriggerEventHandle(hash, 0, 0, event)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveForceHandle

[1.24] 保存玩家组 [C]

签名: jass.SaveForceHandle(table:hashtable,parentKey:integer,childKey:integer,whichForce:force) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 玩家组: force

返回: boolean

示例:
```
-- 保存玩家组句柄
  jass.SaveForceHandle(hash, 0, 0, f)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveGroupHandle

[1.24] 保存单位组 [C]

签名: jass.SaveGroupHandle(table:hashtable,parentKey:integer,childKey:integer,whichGroup:group) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 单位组: group

返回: boolean

示例:
```
-- 保存单位组句柄
  jass.SaveGroupHandle(hash, 0, 0, g)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveLocationHandle

[1.24] 保存点 [C]

签名: jass.SaveLocationHandle(table:hashtable,parentKey:integer,childKey:integer,whichLocation:location) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 位置: location

返回: boolean

示例:
```
-- 保存位置句柄
  jass.SaveLocationHandle(hash, 0, 0, loc)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveRectHandle

[1.24] 保存区域(矩型) [C]

签名: jass.SaveRectHandle(table:hashtable,parentKey:integer,childKey:integer,whichRect:rect) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 矩形区域: rect

返回: boolean

示例:
```
-- 保存矩形句柄
  jass.SaveRectHandle(hash, 0, 0, r)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveBooleanExprHandle

[1.24] 保存布尔表达式 [C]

签名: jass.SaveBooleanExprHandle(table:hashtable,parentKey:integer,childKey:integer,whichBoolexpr:boolexpr) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 布尔表达式: boolexpr

返回: boolean

示例:
```
-- 保存布尔表达式句柄
  jass.SaveBooleanExprHandle(hash, 0, 0, boolexpr)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveSoundHandle

[1.24] 保存音效 [C]

签名: jass.SaveSoundHandle(table:hashtable,parentKey:integer,childKey:integer,whichSound:sound) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 音效: sound

返回: boolean

示例:
```
-- 保存声音句柄
  jass.SaveSoundHandle(hash, 0, 0, sound)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveEffectHandle

[1.24] 保存特效 [C]

签名: jass.SaveEffectHandle(table:hashtable,parentKey:integer,childKey:integer,whichEffect:effect) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 特效: effect

返回: boolean

示例:
```
-- 保存特效句柄
  jass.SaveEffectHandle(hash, 0, 0, effect)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveUnitPoolHandle

[1.24] 保存单位池 [C]

签名: jass.SaveUnitPoolHandle(table:hashtable,parentKey:integer,childKey:integer,whichUnitpool:unitpool) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 单位池: unitpool

返回: boolean

示例:
```
-- 保存单位池句柄
  jass.SaveUnitPoolHandle(hash, 0, 0, unitPool)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveItemPoolHandle

[1.24] 保存物品池 [C]

签名: jass.SaveItemPoolHandle(table:hashtable,parentKey:integer,childKey:integer,whichItempool:itempool) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 物品池: itempool

返回: boolean

示例:
```
-- 保存物品池句柄
  jass.SaveItemPoolHandle(hash, 0, 0, itemPool)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveQuestHandle

[1.24] 保存任务 [C]

签名: jass.SaveQuestHandle(table:hashtable,parentKey:integer,childKey:integer,whichQuest:quest) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 任务: quest

返回: boolean

示例:
```
-- 保存任务句柄
  jass.SaveQuestHandle(hash, 0, 0, quest)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveQuestItemHandle

[1.24] 保存任务要求 [C]

签名: jass.SaveQuestItemHandle(table:hashtable,parentKey:integer,childKey:integer,whichQuestitem:questitem) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 任务项: questitem

返回: boolean

示例:
```
-- 保存任务项句柄
  jass.SaveQuestItemHandle(hash, 0, 0, questItem)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveDefeatConditionHandle

[1.24] 保存失败条件 [C]

签名: jass.SaveDefeatConditionHandle(table:hashtable,parentKey:integer,childKey:integer,whichDefeatcondition:defeatcondition) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 失败条件: defeatcondition

返回: boolean

示例:
```
-- 保存失败条件句柄
  jass.SaveDefeatConditionHandle(hash, 0, 0, defeatCond)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveTimerDialogHandle

[1.24] 保存计时器窗口 [C]

签名: jass.SaveTimerDialogHandle(table:hashtable,parentKey:integer,childKey:integer,whichTimerdialog:timerdialog) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 计时器对话框: timerdialog

返回: boolean

示例:
```
-- 保存计时器对话框句柄
  jass.SaveTimerDialogHandle(hash, 0, 0, timerDialog)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveLeaderboardHandle

[1.24] 保存排行榜 [C]

签名: jass.SaveLeaderboardHandle(table:hashtable,parentKey:integer,childKey:integer,whichLeaderboard:leaderboard) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 排行榜: leaderboard

返回: boolean

示例:
```
-- 保存排行榜句柄
  jass.SaveLeaderboardHandle(hash, 0, 0, leaderboard)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveMultiboardHandle

[1.24] 保存多面板 [C]

签名: jass.SaveMultiboardHandle(table:hashtable,parentKey:integer,childKey:integer,whichMultiboard:multiboard) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 多面板: multiboard

返回: boolean

示例:
```
-- 保存多面板句柄
  jass.SaveMultiboardHandle(hash, 0, 0, multiboard)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveMultiboardItemHandle

[1.24] 保存多面板项目 [C]

签名: jass.SaveMultiboardItemHandle(table:hashtable,parentKey:integer,childKey:integer,whichMultiboarditem:multiboarditem) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 多面板项: multiboarditem

返回: boolean

示例:
```
-- 保存多面板项句柄
  jass.SaveMultiboardItemHandle(hash, 0, 0, mbItem)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveTrackableHandle

[1.24] 保存可追踪物 [C]

签名: jass.SaveTrackableHandle(table:hashtable,parentKey:integer,childKey:integer,whichTrackable:trackable) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 可追踪对象: trackable

返回: boolean

示例:
```
-- 保存可追踪物句柄
  jass.SaveTrackableHandle(hash, 0, 0, trackable)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveDialogHandle

[1.24] 保存对话框 [C]

签名: jass.SaveDialogHandle(table:hashtable,parentKey:integer,childKey:integer,whichDialog:dialog) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 对话框: dialog

返回: boolean

示例:
```
-- 保存对话框句柄
  jass.SaveDialogHandle(hash, 0, 0, dialog)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveButtonHandle

[1.24] 保存对话框按钮 [C]

签名: jass.SaveButtonHandle(table:hashtable,parentKey:integer,childKey:integer,whichButton:button) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 按钮: button

返回: boolean

示例:
```
-- 保存按钮句柄
  jass.SaveButtonHandle(hash, 0, 0, button)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveTextTagHandle

[1.24] 保存漂浮文字 [C]

签名: jass.SaveTextTagHandle(table:hashtable,parentKey:integer,childKey:integer,whichTexttag:texttag) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 漂浮字: texttag

返回: boolean

示例:
```
-- 保存文本标签句柄
  jass.SaveTextTagHandle(hash, 0, 0, textTag)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveLightningHandle

[1.24] 保存闪电效果 [C]

签名: jass.SaveLightningHandle(table:hashtable,parentKey:integer,childKey:integer,whichLightning:lightning) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 闪电效果: lightning

返回: boolean

示例:
```
-- 保存闪电句柄
  jass.SaveLightningHandle(hash, 0, 0, lightning)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveImageHandle

[1.24] 保存图像 [C]

签名: jass.SaveImageHandle(table:hashtable,parentKey:integer,childKey:integer,whichImage:image) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 图像: image

返回: boolean

示例:
```
-- 保存图像句柄
  jass.SaveImageHandle(hash, 0, 0, image)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveUbersplatHandle

[1.24] 保存地面纹理变化 [C]

签名: jass.SaveUbersplatHandle(table:hashtable,parentKey:integer,childKey:integer,whichUbersplat:ubersplat) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 地面纹理: ubersplat

返回: boolean

示例:
```
-- 保存地面纹理句柄
  jass.SaveUbersplatHandle(hash, 0, 0, uber)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveRegionHandle

[1.24] 保存区域(不规则) [C]

签名: jass.SaveRegionHandle(table:hashtable,parentKey:integer,childKey:integer,whichRegion:region) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 区域: region

返回: boolean

示例:
```
-- 保存区域句柄
  jass.SaveRegionHandle(hash, 0, 0, reg)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveFogStateHandle

[1.24] 保存迷雾状态 [C]

签名: jass.SaveFogStateHandle(table:hashtable,parentKey:integer,childKey:integer,whichFogState:fogstate) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 迷雾状态: fogstate

返回: boolean

示例:
```
-- 保存迷雾状态句柄
  jass.SaveFogStateHandle(hash, 0, 0, fogState)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveFogModifierHandle

[1.24] 保存可见度修正器 [C]

签名: jass.SaveFogModifierHandle(table:hashtable,parentKey:integer,childKey:integer,whichFogModifier:fogmodifier) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 可见度修正器: fogmodifier

返回: boolean

示例:
```
-- 保存迷雾修改器句柄
  jass.SaveFogModifierHandle(hash, 0, 0, fogMod)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveAgentHandle

[1.24] 保存实体对象 [C]

签名: jass.SaveAgentHandle(table:hashtable,parentKey:integer,childKey:integer,whichAgent:agent) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 实体: agent

返回: boolean

示例:
```
-- 保存代理句柄
  jass.SaveAgentHandle(hash, 0, 0, agent)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### SaveHashtableHandle

[1.24] 保存哈希表 [C]

签名: jass.SaveHashtableHandle(table:hashtable,parentKey:integer,childKey:integer,whichHashtable:hashtable) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer
- 哈希表: hashtable

返回: boolean

示例:
```
-- 保存哈希表句柄
  jass.SaveHashtableHandle(hash, 0, 0, hash2)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadInteger

[1.24] 从哈希表提取整数 [C]

签名: jass.LoadInteger(table:hashtable,parentKey:integer,childKey:integer) -> integer

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: integer

示例:
```
-- 从哈希表加载整数
  local value = jass.LoadInteger(hashTable, parentKey, childKey)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadReal

[1.24] 从哈希表提取实数 [C]

签名: jass.LoadReal(table:hashtable,parentKey:integer,childKey:integer) -> number

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: number

示例:
```
-- 加载实数
  local value = jass.LoadReal(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadBoolean

[1.24] 从哈希表提取布尔 [C]

签名: jass.LoadBoolean(table:hashtable,parentKey:integer,childKey:integer) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: boolean

示例:
```
-- 加载布尔值
  local value = jass.LoadBoolean(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadStr

[1.24] 从哈希表提取字符串 [C]

签名: jass.LoadStr(table:hashtable,parentKey:integer,childKey:integer) -> string

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: string

示例:
```
-- 加载字符串
  local value = jass.LoadStr(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadPlayerHandle

[1.24] 从哈希表提取玩家 [C]

签名: jass.LoadPlayerHandle(table:hashtable,parentKey:integer,childKey:integer) -> player

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: player

示例:
```
-- 加载玩家句柄
  local p = jass.LoadPlayerHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadWidgetHandle

加载小部件

签名: jass.LoadWidgetHandle(table:hashtable,parentKey:integer,childKey:integer) -> widget

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: widget

示例:
```
-- 加载控件句柄
  local widget = jass.LoadWidgetHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadDestructableHandle

[1.24] 从哈希表提取可破坏物 [C]

签名: jass.LoadDestructableHandle(table:hashtable,parentKey:integer,childKey:integer) -> destructable

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: destructable

示例:
```
-- 加载可破坏物句柄
  local d = jass.LoadDestructableHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadItemHandle

[1.24] 从哈希表提取物品 [C]

签名: jass.LoadItemHandle(table:hashtable,parentKey:integer,childKey:integer) -> item

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: item

示例:
```
-- 加载物品句柄
  local item = jass.LoadItemHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadUnitHandle

[1.24] 从哈希表提取单位 [C]

签名: jass.LoadUnitHandle(table:hashtable,parentKey:integer,childKey:integer) -> unit

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: unit

示例:
```
-- 加载单位句柄
  local u = jass.LoadUnitHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadAbilityHandle

加载技能

签名: jass.LoadAbilityHandle(table:hashtable,parentKey:integer,childKey:integer) -> ability

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: ability

示例:
```
-- 加载技能句柄
  local ability = jass.LoadAbilityHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadTimerHandle

[1.24] 从哈希表提取计时器 [C]

签名: jass.LoadTimerHandle(table:hashtable,parentKey:integer,childKey:integer) -> timer

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: timer

示例:
```
-- 加载计时器句柄
  local t = jass.LoadTimerHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadTriggerHandle

[1.24] 从哈希表提取触发器 [C]

签名: jass.LoadTriggerHandle(table:hashtable,parentKey:integer,childKey:integer) -> trigger

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: trigger

示例:
```
-- 从哈希表加载触发器句柄
  local trigger = jass.LoadTriggerHandle(hashTable, parentKey, childKey)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadTriggerConditionHandle

[1.24] 从哈希表提取触发条件 [C]

签名: jass.LoadTriggerConditionHandle(table:hashtable,parentKey:integer,childKey:integer) -> triggercondition

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: triggercondition

示例:
```
-- 加载触发条件句柄
  local cond = jass.LoadTriggerConditionHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadTriggerActionHandle

[1.24] 从哈希表提取触发动作 [C]

签名: jass.LoadTriggerActionHandle(table:hashtable,parentKey:integer,childKey:integer) -> triggeraction

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: triggeraction

示例:
```
-- 加载触发动作句柄
  local action = jass.LoadTriggerActionHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadTriggerEventHandle

[1.24] 从哈希表提取触发事件 [C]

签名: jass.LoadTriggerEventHandle(table:hashtable,parentKey:integer,childKey:integer) -> event

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: event

示例:
```
-- 加载触发事件句柄
  local event = jass.LoadTriggerEventHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadForceHandle

[1.24] 从哈希表提取玩家组 [C]

签名: jass.LoadForceHandle(table:hashtable,parentKey:integer,childKey:integer) -> force

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: force

示例:
```
-- 加载玩家组句柄
  local f = jass.LoadForceHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadGroupHandle

[1.24] 从哈希表提取单位组 [C]

签名: jass.LoadGroupHandle(table:hashtable,parentKey:integer,childKey:integer) -> group

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: group

示例:
```
-- 加载单位组句柄
  local g = jass.LoadGroupHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadLocationHandle

[1.24] 从哈希表提取点 [C]

签名: jass.LoadLocationHandle(table:hashtable,parentKey:integer,childKey:integer) -> location

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: location

示例:
```
-- 加载位置句柄
  local loc = jass.LoadLocationHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadRectHandle

[1.24] 从哈希表提取区域(矩型) [C]

签名: jass.LoadRectHandle(table:hashtable,parentKey:integer,childKey:integer) -> rect

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: rect

示例:
```
-- 加载矩形句柄
  local r = jass.LoadRectHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadBooleanExprHandle

[1.24] 从哈希表提取布尔表达式 [C]

签名: jass.LoadBooleanExprHandle(table:hashtable,parentKey:integer,childKey:integer) -> boolexpr

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: boolexpr

示例:
```
-- 加载布尔表达式句柄
  local boolexpr = jass.LoadBooleanExprHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadSoundHandle

[1.24] 从哈希表提取音效 [C]

签名: jass.LoadSoundHandle(table:hashtable,parentKey:integer,childKey:integer) -> sound

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: sound

示例:
```
-- 加载声音句柄
  local sound = jass.LoadSoundHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadEffectHandle

[1.24] 从哈希表提取特效 [C]

签名: jass.LoadEffectHandle(table:hashtable,parentKey:integer,childKey:integer) -> effect

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: effect

示例:
```
-- 加载特效句柄
  local effect = jass.LoadEffectHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadUnitPoolHandle

[1.24] 从哈希表提取单位池 [C]

签名: jass.LoadUnitPoolHandle(table:hashtable,parentKey:integer,childKey:integer) -> unitpool

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: unitpool

示例:
```
-- 加载单位池句柄
  local unitPool = jass.LoadUnitPoolHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadItemPoolHandle

[1.24] 从哈希表提取物品池 [C]

签名: jass.LoadItemPoolHandle(table:hashtable,parentKey:integer,childKey:integer) -> itempool

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: itempool

示例:
```
-- 加载物品池句柄
  local itemPool = jass.LoadItemPoolHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadQuestHandle

[1.24] 从哈希表提取任务 [C]

签名: jass.LoadQuestHandle(table:hashtable,parentKey:integer,childKey:integer) -> quest

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: quest

示例:
```
-- 加载任务句柄
  local quest = jass.LoadQuestHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadQuestItemHandle

[1.24] 从哈希表提取任务要求 [C]

签名: jass.LoadQuestItemHandle(table:hashtable,parentKey:integer,childKey:integer) -> questitem

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: questitem

示例:
```
-- 加载任务项句柄
  local questItem = jass.LoadQuestItemHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadDefeatConditionHandle

[1.24] 从哈希表提取失败条件 [C]

签名: jass.LoadDefeatConditionHandle(table:hashtable,parentKey:integer,childKey:integer) -> defeatcondition

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: defeatcondition

示例:
```
-- 加载失败条件句柄
  local defeatCond = jass.LoadDefeatConditionHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadTimerDialogHandle

[1.24] 从哈希表提取计时器窗口 [C]

签名: jass.LoadTimerDialogHandle(table:hashtable,parentKey:integer,childKey:integer) -> timerdialog

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: timerdialog

示例:
```
-- 加载计时器对话框句柄
  local timerDialog = jass.LoadTimerDialogHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadLeaderboardHandle

[1.24] 从哈希表提取排行榜 [C]

签名: jass.LoadLeaderboardHandle(table:hashtable,parentKey:integer,childKey:integer) -> leaderboard

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: leaderboard

示例:
```
-- 加载排行榜句柄
  local leaderboard = jass.LoadLeaderboardHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadMultiboardHandle

[1.24] 从哈希表提取多面板 [C]

签名: jass.LoadMultiboardHandle(table:hashtable,parentKey:integer,childKey:integer) -> multiboard

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: multiboard

示例:
```
-- 加载多面板句柄
  local multiboard = jass.LoadMultiboardHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadMultiboardItemHandle

[1.24] 从哈希表提取多面板项目 [C]

签名: jass.LoadMultiboardItemHandle(table:hashtable,parentKey:integer,childKey:integer) -> multiboarditem

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: multiboarditem

示例:
```
-- 加载多面板项句柄
  local mbItem = jass.LoadMultiboardItemHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadTrackableHandle

[1.24] 从哈希表提取可追踪物 [C]

签名: jass.LoadTrackableHandle(table:hashtable,parentKey:integer,childKey:integer) -> trackable

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: trackable

示例:
```
-- 加载可追踪物句柄
  local trackable = jass.LoadTrackableHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadDialogHandle

[1.24] 从哈希表提取对话框 [C]

签名: jass.LoadDialogHandle(table:hashtable,parentKey:integer,childKey:integer) -> dialog

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: dialog

示例:
```
-- 加载对话框句柄
  local dialog = jass.LoadDialogHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadButtonHandle

[1.24] 从哈希表提取对话框按钮 [C]

签名: jass.LoadButtonHandle(table:hashtable,parentKey:integer,childKey:integer) -> button

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: button

示例:
```
-- 加载按钮句柄
  local button = jass.LoadButtonHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadTextTagHandle

[1.24] 从哈希表提取漂浮文字 [C]

签名: jass.LoadTextTagHandle(table:hashtable,parentKey:integer,childKey:integer) -> texttag

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: texttag

示例:
```
-- 加载文本标签句柄
  local textTag = jass.LoadTextTagHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadLightningHandle

[1.24] 从哈希表提取闪电效果 [C]

签名: jass.LoadLightningHandle(table:hashtable,parentKey:integer,childKey:integer) -> lightning

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: lightning

示例:
```
-- 加载闪电句柄
  local lightning = jass.LoadLightningHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadImageHandle

[1.24] 从哈希表提取图象 [C]

签名: jass.LoadImageHandle(table:hashtable,parentKey:integer,childKey:integer) -> image

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: image

示例:
```
-- 加载图像句柄
  local image = jass.LoadImageHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadUbersplatHandle

[1.24] 从哈希表提取地面纹理变化 [C]

签名: jass.LoadUbersplatHandle(table:hashtable,parentKey:integer,childKey:integer) -> ubersplat

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: ubersplat

示例:
```
-- 加载地面纹理句柄
  local uber = jass.LoadUbersplatHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadRegionHandle

[1.24] 从哈希表提取区域(不规则) [C]

签名: jass.LoadRegionHandle(table:hashtable,parentKey:integer,childKey:integer) -> region

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: region

示例:
```
-- 加载区域句柄
  local reg = jass.LoadRegionHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadFogStateHandle

[1.24] 从哈希表提取迷雾状态 [C]

签名: jass.LoadFogStateHandle(table:hashtable,parentKey:integer,childKey:integer) -> fogstate

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: fogstate

示例:
```
-- 加载迷雾状态句柄
  local fogState = jass.LoadFogStateHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadFogModifierHandle

[1.24] 从哈希表提取可见度修正器 [C]

签名: jass.LoadFogModifierHandle(table:hashtable,parentKey:integer,childKey:integer) -> fogmodifier

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: fogmodifier

示例:
```
-- 加载迷雾修改器句柄
  local fogMod = jass.LoadFogModifierHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### LoadHashtableHandle

[1.24] 从哈希表提取哈希表 [C]

签名: jass.LoadHashtableHandle(table:hashtable,parentKey:integer,childKey:integer) -> hashtable

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: hashtable

示例:
```
-- 加载哈希表句柄
  local hash2 = jass.LoadHashtableHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### HaveSavedInteger

是否有保存整数

签名: jass.HaveSavedInteger(table:hashtable,parentKey:integer,childKey:integer) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: boolean

示例:
```
-- 检查是否保存整数
  local has = jass.HaveSavedInteger(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### HaveSavedReal

是否有保存实数

签名: jass.HaveSavedReal(table:hashtable,parentKey:integer,childKey:integer) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: boolean

示例:
```
-- 检查是否保存实数
  local has = jass.HaveSavedReal(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### HaveSavedBoolean

是否有保存布尔

签名: jass.HaveSavedBoolean(table:hashtable,parentKey:integer,childKey:integer) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: boolean

示例:
```
-- 检查是否保存布尔值
  local has = jass.HaveSavedBoolean(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### HaveSavedString

是否有保存字符串

签名: jass.HaveSavedString(table:hashtable,parentKey:integer,childKey:integer) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: boolean

示例:
```
-- 检查是否保存字符串
  local has = jass.HaveSavedString(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### HaveSavedHandle

是否有保存句柄

签名: jass.HaveSavedHandle(table:hashtable,parentKey:integer,childKey:integer) -> boolean

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: boolean

示例:
```
-- 检查是否保存句柄
  local has = jass.HaveSavedHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### RemoveSavedInteger

移除保存整数

签名: jass.RemoveSavedInteger(table:hashtable,parentKey:integer,childKey:integer)

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: 无

示例:
```
-- 移除保存整数
  jass.RemoveSavedInteger(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### RemoveSavedReal

移除保存实数

签名: jass.RemoveSavedReal(table:hashtable,parentKey:integer,childKey:integer)

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: 无

示例:
```
-- 移除保存实数
  jass.RemoveSavedReal(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### RemoveSavedBoolean

移除保存布尔

签名: jass.RemoveSavedBoolean(table:hashtable,parentKey:integer,childKey:integer)

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: 无

示例:
```
-- 移除保存布尔值
  jass.RemoveSavedBoolean(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### RemoveSavedString

移除保存字符串

签名: jass.RemoveSavedString(table:hashtable,parentKey:integer,childKey:integer)

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: 无

示例:
```
-- 移除保存字符串
  jass.RemoveSavedString(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### RemoveSavedHandle

移除保存句柄

签名: jass.RemoveSavedHandle(table:hashtable,parentKey:integer,childKey:integer)

参数:
- 表: hashtable
- 父键: integer
- 子键: integer

返回: 无

示例:
```
-- 移除保存句柄
  jass.RemoveSavedHandle(hash, 0, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### FlushParentHashtable

[1.24] 清空哈希表 [C]

签名: jass.FlushParentHashtable(table:hashtable)

参数:
- 表: hashtable

返回: 无

示例:
```
-- 清空父哈希表
  jass.FlushParentHashtable(hash)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### FlushChildHashtable

[1.24] 清空哈希表主索引 [C]

签名: jass.FlushChildHashtable(table:hashtable,parentKey:integer)

参数:
- 表: hashtable
- 父键: integer

返回: 无

示例:
```
-- 清空子哈希表
  jass.FlushChildHashtable(hash, 0)
```

源码: thirdparty/jass/common.lua

ignore: true

status: deprecated

##### GetRandomInt

随机数字

签名: jass.GetRandomInt(lowBound:integer,highBound:integer) -> integer

参数:
- 最小值: integer
- 最大值: integer

返回: integer

示例:
```
-- 获取随机整数
  local rand = jass.GetRandomInt(1, 100)
```

源码: thirdparty/jass/common.lua

##### GetRandomReal

随机数

签名: jass.GetRandomReal(lowBound:number,highBound:number) -> number

参数:
- 最小值: number
- 最大值: number

返回: number

示例:
```
-- 获取随机实数
  local r = jass.GetRandomReal(0, 100)
```

源码: thirdparty/jass/common.lua

##### CreateUnitPool

新建单位池

签名: jass.CreateUnitPool() -> unitpool

返回: unitpool

示例:
```
-- 创建单位池
  local pool = jass.CreateUnitPool()
```

源码: thirdparty/jass/common.lua

##### DestroyUnitPool

删除单位池

签名: jass.DestroyUnitPool(whichPool:unitpool)

参数:
- 单位池: unitpool

返回: 无

示例:
```
-- 销毁单位池
  jass.DestroyUnitPool(pool)
```

源码: thirdparty/jass/common.lua

##### UnitPoolAddUnitType

添加单位类型

签名: jass.UnitPoolAddUnitType(whichPool:unitpool,unitId:integer,weight:number)

参数:
- 单位池: unitpool
- 单位ID: integer
- 权重: number

返回: 无

示例:
```
-- 添加单位类型到单位池
  jass.UnitPoolAddUnitType(pool, jass.UnitId('hfoo'), 1)
```

源码: thirdparty/jass/common.lua

##### UnitPoolRemoveUnitType

删除单位类型

签名: jass.UnitPoolRemoveUnitType(whichPool:unitpool,unitId:integer)

参数:
- 单位池: unitpool
- 单位ID: integer

返回: 无

示例:
```
-- 从单位池移除单位类型
  jass.UnitPoolRemoveUnitType(pool, jass.UnitId('hfoo'))
```

源码: thirdparty/jass/common.lua

##### PlaceRandomUnit

选择放置单位

签名: jass.PlaceRandomUnit(whichPool:unitpool,forWhichPlayer:player,x:number,y:number,facing:number) -> unit

参数:
- 单位池: unitpool
- 玩家: player
- X坐标: number
- Y坐标: number
- 朝向: number

返回: unit

示例:
```
-- 放置随机单位
  local u = jass.PlaceRandomUnit(pool, p, 0, 0, 270)
```

源码: thirdparty/jass/common.lua

##### CreateItemPool

新建物品池

签名: jass.CreateItemPool() -> itempool

返回: itempool

示例:
```
-- 创建物品池
  local pool = jass.CreateItemPool()
```

源码: thirdparty/jass/common.lua

##### DestroyItemPool

删除物品池

签名: jass.DestroyItemPool(whichItemPool:itempool)

参数:
- 物品池: itempool

返回: 无

示例:
```
-- 销毁物品池
  jass.DestroyItemPool(pool)
```

源码: thirdparty/jass/common.lua

##### ItemPoolAddItemType

添加物品类型

签名: jass.ItemPoolAddItemType(whichItemPool:itempool,itemId:integer,weight:number)

参数:
- 物品池: itempool
- 物品ID: integer
- 权重: number

返回: 无

示例:
```
-- 添加物品类型到物品池
  jass.ItemPoolAddItemType(pool, s2id('gold'), 1)
```

源码: thirdparty/jass/common.lua

##### ItemPoolRemoveItemType

删除物品类型

签名: jass.ItemPoolRemoveItemType(whichItemPool:itempool,itemId:integer)

参数:
- 物品池: itempool
- 物品ID: integer

返回: 无

示例:
```
-- 从物品池移除物品类型
  jass.ItemPoolRemoveItemType(pool, s2id('gold'))
```

源码: thirdparty/jass/common.lua

##### PlaceRandomItem

选择放置物品

签名: jass.PlaceRandomItem(whichItemPool:itempool,x:number,y:number) -> item

参数:
- 物品池: itempool
- X坐标: number
- Y坐标: number

返回: item

示例:
```
-- 放置随机物品
  local item = jass.PlaceRandomItem(pool, 0, 0)
```

源码: thirdparty/jass/common.lua

##### ChooseRandomCreep

随机中立单位类型

签名: jass.ChooseRandomCreep(level:integer) -> integer

参数:
- 等级: integer

返回: integer

示例:
```
-- 选择随机野怪
  local creepId = jass.ChooseRandomCreep(1)
```

源码: thirdparty/jass/common.lua

##### ChooseRandomNPBuilding

随机中立建筑类型

签名: jass.ChooseRandomNPBuilding() -> integer

返回: integer

示例:
```
-- 选择随机中立建筑
  local buildingId = jass.ChooseRandomNPBuilding()
```

源码: thirdparty/jass/common.lua

##### ChooseRandomItem

随机选择物品

签名: jass.ChooseRandomItem(level:integer) -> integer

参数:
- 等级: integer

返回: integer

示例:
```
-- 选择随机物品
  local itemId = jass.ChooseRandomItem(1)
```

源码: thirdparty/jass/common.lua

##### ChooseRandomItemEx

选择随机物品(扩展)

签名: jass.ChooseRandomItemEx(whichType:itemtype,level:integer) -> integer

参数:
- whichType: itemtype
- 等级: integer

返回: integer

示例:
```
-- 选择随机物品（扩展）
  local itemId = jass.ChooseRandomItemEx(jass.ITEM_TYPE_PERMANENT, 1)
```

源码: thirdparty/jass/common.lua

##### SetRandomSeed

设置随机种子

签名: jass.SetRandomSeed(seed:integer)

参数:
- 种子: integer

返回: 无

示例:
```
-- 设置随机种子
  jass.SetRandomSeed(12345)
```

源码: thirdparty/jass/common.lua

##### SetTerrainFog

设置地形迷雾

签名: jass.SetTerrainFog(a:number,b:number,c:number,d:number,e:number)

参数:
- 透明度: number
- 蓝色值: number
- C值: number
- D值: number
- E值: number

返回: 无

示例:
```
-- 设置地形迷雾
  jass.SetTerrainFog(0, 1000, 0.5, 0.5, 0.5)
```

源码: thirdparty/jass/common.lua

##### ResetTerrainFog

重置地形迷雾

签名: jass.ResetTerrainFog()

返回: 无

示例:
```
-- 重置地形迷雾
  jass.ResetTerrainFog()
```

源码: thirdparty/jass/common.lua

##### SetUnitFog

设置单位迷雾

签名: jass.SetUnitFog(a:number,b:number,c:number,d:number,e:number)

参数:
- 透明度: number
- 蓝色值: number
- C值: number
- D值: number
- E值: number

返回: 无

示例:
```
-- 设置单位迷雾
  jass.SetUnitFog(0, 1000, 0.5, 0.5, 0.5)
```

源码: thirdparty/jass/common.lua

##### SetTerrainFogEx

设置迷雾

签名: jass.SetTerrainFogEx(style:integer,zstart:number,zend:number,density:number,red:number,green:number,blue:number)

参数:
- 样式: integer
- Z起始: number
- Z结束: number
- 密度: number
- 红色值: number
- 绿色值: number
- 蓝色值: number

返回: 无

示例:
```
-- 设置地形迷雾（扩展）
  jass.SetTerrainFogEx(0, 1000, 0.5, 0.5, 0.5)
```

源码: thirdparty/jass/common.lua

##### DisplayTextToPlayer

对玩家显示文本消息(自动限时)

签名: jass.DisplayTextToPlayer(toPlayer:player,x:number,y:number,message:string)

参数:
- toPlayer: player
- X坐标: number
- Y坐标: number
- 消息: string

返回: 无

示例:
```
-- 对本地玩家显示文本
  jass.DisplayTextToPlayer(jass.GetLocalPlayer(), 0, 0, "Hello World!")
```

源码: thirdparty/jass/common.lua

##### DisplayTimedTextToPlayer

对玩家显示文本消息(指定时间)

签名: jass.DisplayTimedTextToPlayer(toPlayer:player,x:number,y:number,duration:number,message:string)

参数:
- toPlayer: player
- X坐标: number
- Y坐标: number
- 持续时间: number
- 消息: string

返回: 无

示例:
```
-- 显示定时文本
  jass.DisplayTimedTextToPlayer(jass.Player(0), 0, 0, 5.0, "5秒后消失")
```

源码: thirdparty/jass/common.lua

##### DisplayTimedTextFromPlayer

对玩家显示文本消息(指定时间)(玩家)

签名: jass.DisplayTimedTextFromPlayer(toPlayer:player,x:number,y:number,duration:number,message:string)

参数:
- toPlayer: player
- X坐标: number
- Y坐标: number
- 持续时间: number
- 消息: string

返回: 无

示例:
```
-- 显示定时文本（来自玩家）
  jass.DisplayTimedTextFromPlayer(p, 0, 0, 10, "Hello World")
```

源码: thirdparty/jass/common.lua

##### ClearTextMessages

清空文本信息(所有玩家)

签名: jass.ClearTextMessages()

返回: 无

示例:
```
-- 清除文本消息
  jass.ClearTextMessages()
```

源码: thirdparty/jass/common.lua

##### SetDayNightModels

设置昼夜模型

签名: jass.SetDayNightModels(terrainDNCFile:string,unitDNCFile:string)

参数:
- 地形DNC文件: string
- 单位DNC文件: string

返回: 无

示例:
```
-- 设置昼夜模型
  jass.SetDayNightModels("Environment\\DNC\\DNCLordaeron\\DNCLordaeronTerrain\\DNCLordaeronTerrain.mdl", "Environment\\DNC\\DNCLordaeron\\DNCLordaeronUnit\\DNCLordaeronUnit.mdl")
```

源码: thirdparty/jass/common.lua

##### SetSkyModel

设置天空

签名: jass.SetSkyModel(skyModelFile:string)

参数:
- 天空模型文件: string

返回: 无

示例:
```
-- 设置天空模型
  jass.SetSkyModel("Environment\\Skies\\LordaeronFallSky\\LordaeronFallSky.mdl")
```

源码: thirdparty/jass/common.lua

##### EnableUserControl

启用/禁用玩家控制权(所有玩家)

签名: jass.EnableUserControl(b:boolean)

参数:
- 蓝色值: boolean

返回: 无

示例:
```
-- 启用用户控制
  jass.EnableUserControl(true)
```

源码: thirdparty/jass/common.lua

##### EnableUserUI

启用用户UI

签名: jass.EnableUserUI(b:boolean)

参数:
- 蓝色值: boolean

返回: 无

示例:
```
-- 启用用户界面
  jass.EnableUserUI(true)
```

源码: thirdparty/jass/common.lua

##### SuspendTimeOfDay

暂停昼夜循环

签名: jass.SuspendTimeOfDay(b:boolean)

参数:
- 蓝色值: boolean

返回: 无

示例:
```
-- 暂停时间
  jass.SuspendTimeOfDay(true)
```

源码: thirdparty/jass/common.lua

##### SetTimeOfDayScale

设置昼夜时间流逝速度

签名: jass.SetTimeOfDayScale(r:number)

参数:
- 红色值: number

返回: 无

示例:
```
-- 设置时间流逝速度
  jass.SetTimeOfDayScale(100)
```

源码: thirdparty/jass/common.lua

##### GetTimeOfDayScale

获取昼夜时间流逝速度

签名: jass.GetTimeOfDayScale() -> number

返回: number

示例:
```
-- 获取时间流逝速度
  local scale = jass.GetTimeOfDayScale()
```

源码: thirdparty/jass/common.lua

##### ShowInterface

开启/关闭 信箱模式(所有玩家)

签名: jass.ShowInterface(flag:boolean,fadeDuration:number)

参数:
- 标志: boolean
- 淡入时间: number

返回: 无

示例:
```
-- 显示界面
  jass.ShowInterface(true, 0)
```

源码: thirdparty/jass/common.lua

##### PauseGame

暂停/恢复游戏

签名: jass.PauseGame(flag:boolean)

参数:
- 标志: boolean

返回: 无

示例:
```
-- 暂停游戏
  jass.PauseGame(true)
```

源码: thirdparty/jass/common.lua

##### UnitAddIndicator

闪动指示器(对单位)

签名: jass.UnitAddIndicator(whichUnit:unit,red:integer,green:integer,blue:integer,alpha:integer)

参数:
- 单位: unit
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 添加单位指示器
  jass.UnitAddIndicator(u, 255, 0, 0, 255)
```

源码: thirdparty/jass/common.lua

##### AddIndicator

添加指示器

签名: jass.AddIndicator(whichWidget:widget,red:integer,green:integer,blue:integer,alpha:integer)

参数:
- 物体: widget
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 添加指示器
  jass.AddIndicator(u, 255, 255, 255, 255)
```

源码: thirdparty/jass/common.lua

##### PingMinimap

小地图信号(所有玩家)

签名: jass.PingMinimap(x:number,y:number,duration:number)

参数:
- X坐标: number
- Y坐标: number
- 持续时间: number

返回: 无

示例:
```
-- 小地图Ping
  jass.PingMinimap(0, 0, 1.0)
```

源码: thirdparty/jass/common.lua

##### PingMinimapEx

小地图信号(指定颜色)(所有玩家)

签名: jass.PingMinimapEx(x:number,y:number,duration:number,red:integer,green:integer,blue:integer,extraEffects:boolean)

参数:
- X坐标: number
- Y坐标: number
- 持续时间: number
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 额外效果: boolean

返回: 无

示例:
```
-- 小地图Ping（扩展）
  jass.PingMinimapEx(0, 0, 1.0, 255, 0, 0, true)
```

源码: thirdparty/jass/common.lua

##### EnableOcclusion

允许/禁止闭塞(所有玩家)

签名: jass.EnableOcclusion(flag:boolean)

参数:
- 标志: boolean

返回: 无

示例:
```
-- 启用遮挡
  jass.EnableOcclusion(true)
```

源码: thirdparty/jass/common.lua

##### SetIntroShotText

设置开场文字

签名: jass.SetIntroShotText(introText:string)

参数:
- 开场文本: string

返回: 无

示例:
```
-- 设置介绍镜头文本
  jass.SetIntroShotText("Welcome")
```

源码: thirdparty/jass/common.lua

##### SetIntroShotModel

设置开场模型

签名: jass.SetIntroShotModel(introModelPath:string)

参数:
- 开场模型路径: string

返回: 无

示例:
```
-- 设置介绍镜头模型
  jass.SetIntroShotModel("Units\\Human\\HeroMountainKing\\HeroMountainKing.mdl")
```

源码: thirdparty/jass/common.lua

##### EnableWorldFogBoundary

允许/禁止 边界染色(所有玩家)

签名: jass.EnableWorldFogBoundary(b:boolean)

参数:
- 蓝色值: boolean

返回: 无

示例:
```
-- 启用世界迷雾边界
  jass.EnableWorldFogBoundary(true)
```

源码: thirdparty/jass/common.lua

##### PlayModelCinematic

播放模型动画

签名: jass.PlayModelCinematic(modelName:string)

参数:
- 模型名称: string

返回: 无

示例:
```
-- 播放模型动画
  jass.PlayModelCinematic("Cinematics\\Intro\\Human\\HumanIntro.mdl")
```

源码: thirdparty/jass/common.lua

##### PlayCinematic

播放电影

签名: jass.PlayCinematic(movieName:string)

参数:
- 电影名称: string

返回: 无

示例:
```
-- 播放过场动画
  jass.PlayCinematic("Cinematics\\Intro\\Human\\HumanIntro.w3m")
```

源码: thirdparty/jass/common.lua

##### ForceUIKey

强制UI按键

签名: jass.ForceUIKey(key:string)

参数:
- 键: string

返回: 无

示例:
```
-- 强制UI按键
  jass.ForceUIKey("ESC")
```

源码: thirdparty/jass/common.lua

##### ForceUICancel

强制UI取消

签名: jass.ForceUICancel()

返回: 无

示例:
```
-- 强制UI取消
  jass.ForceUICancel()
```

源码: thirdparty/jass/common.lua

##### DisplayLoadDialog

显示加载对话框

签名: jass.DisplayLoadDialog()

返回: 无

示例:
```
-- 显示加载对话框
  jass.DisplayLoadDialog()
```

源码: thirdparty/jass/common.lua

##### SetAltMinimapIcon

改变小地图的特殊图标

签名: jass.SetAltMinimapIcon(iconPath:string)

参数:
- 图标路径: string

返回: 无

示例:
```
-- 设置替代小地图图标
  jass.SetAltMinimapIcon("ReplaceableTextures\\CommandButtons\\BTNAmbush.blp")
```

源码: thirdparty/jass/common.lua

##### DisableRestartMission

禁用 重新开始任务按钮

签名: jass.DisableRestartMission(flag:boolean)

参数:
- 标志: boolean

返回: 无

示例:
```
-- 禁用重新开始任务
  jass.DisableRestartMission(true)
```

源码: thirdparty/jass/common.lua

##### CreateTextTag

新建漂浮文字

签名: jass.CreateTextTag() -> texttag

返回: texttag

示例:
```
-- 来源: game\map_manager.lua
  -- 创建漂浮文字标记
      local texttag = jass.CreateTextTag()
      jass.SetTextTagText(texttag, name, 0.023)
      jass.SetTextTagPos(texttag, x, y, 100)
```

源码: thirdparty/jass/common.lua

##### DestroyTextTag

销毁漂浮文字

签名: jass.DestroyTextTag(t:texttag)

参数:
- 漂浮字: texttag

返回: 无

示例:
```
-- 销毁漂浮文字
  jass.DestroyTextTag(tt)
```

源码: thirdparty/jass/common.lua

##### SetTextTagText

改变文字内容

签名: jass.SetTextTagText(t:texttag,s:string,height:number)

参数:
- 漂浮字: texttag
- 字符串: string
- 高度: number

返回: 无

示例:
```
-- 来源: game\map_manager.lua
  -- 创建漂浮文字标记
      local texttag = jass.CreateTextTag()
      jass.SetTextTagText(texttag, name, 0.023)
      jass.SetTextTagPos(texttag, x, y, 100)
      jass.SetTextTagColor(texttag, 255, 255, 0, 255)
```

源码: thirdparty/jass/common.lua

##### SetTextTagPos

改变位置(坐标)

签名: jass.SetTextTagPos(t:texttag,x:number,y:number,heightOffset:number)

参数:
- 漂浮字: texttag
- X坐标: number
- Y坐标: number
- 高度偏移: number

返回: 无

示例:
```
-- 来源: game\map_manager.lua
  local texttag = jass.CreateTextTag()
      jass.SetTextTagText(texttag, name, 0.023)
      jass.SetTextTagPos(texttag, x, y, 100)
      jass.SetTextTagColor(texttag, 255, 255, 0, 255)
      jass.SetTextTagVelocity(texttag, 0, 0.03)
```

源码: thirdparty/jass/common.lua

##### SetTextTagPosUnit

设置漂浮文字位置(单位)

签名: jass.SetTextTagPosUnit(t:texttag,whichUnit:unit,heightOffset:number)

参数:
- 漂浮字: texttag
- 单位: unit
- 高度偏移: number

返回: 无

示例:
```
-- 设置文本标签位置（单位）
  jass.SetTextTagPosUnit(textTag, u, 0)
```

源码: thirdparty/jass/common.lua

##### SetTextTagColor

改变颜色

签名: jass.SetTextTagColor(t:texttag,red:integer,green:integer,blue:integer,alpha:integer)

参数:
- 漂浮字: texttag
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 来源: game\map_manager.lua
  jass.SetTextTagText(texttag, name, 0.023)
      jass.SetTextTagPos(texttag, x, y, 100)
      jass.SetTextTagColor(texttag, 255, 255, 0, 255)
      jass.SetTextTagVelocity(texttag, 0, 0.03)
      jass.SetTextTagLifespan(texttag, 60)
```

源码: thirdparty/jass/common.lua

##### SetTextTagVelocity

设置速率

签名: jass.SetTextTagVelocity(t:texttag,xvel:number,yvel:number)

参数:
- 漂浮字: texttag
- X速度: number
- Y速度: number

返回: 无

示例:
```
-- 来源: game\map_manager.lua
  jass.SetTextTagPos(texttag, x, y, 100)
      jass.SetTextTagColor(texttag, 255, 255, 0, 255)
      jass.SetTextTagVelocity(texttag, 0, 0.03)
      jass.SetTextTagLifespan(texttag, 60)
      jass.SetTextTagFadepoint(texttag, 55)
```

源码: thirdparty/jass/common.lua

##### SetTextTagVisibility

显示/隐藏 (所有玩家)

签名: jass.SetTextTagVisibility(t:texttag,flag:boolean)

参数:
- 漂浮字: texttag
- 标志: boolean

返回: 无

示例:
```
-- 设置漂浮文字可见性
  jass.SetTextTagVisibility(tt, true)
```

源码: thirdparty/jass/common.lua

##### SetTextTagSuspended

设置漂浮文字暂停

签名: jass.SetTextTagSuspended(t:texttag,flag:boolean)

参数:
- 漂浮字: texttag
- 标志: boolean

返回: 无

示例:
```
-- 设置文本标签暂停
  jass.SetTextTagSuspended(textTag, true)
```

源码: thirdparty/jass/common.lua

##### SetTextTagPermanent

设置漂浮文字永久

签名: jass.SetTextTagPermanent(t:texttag,flag:boolean)

参数:
- 漂浮字: texttag
- 标志: boolean

返回: 无

示例:
```
-- 设置文本标签永久
  jass.SetTextTagPermanent(textTag, true)
```

源码: thirdparty/jass/common.lua

##### SetTextTagAge

设置漂浮文字年龄

签名: jass.SetTextTagAge(t:texttag,age:number)

参数:
- 漂浮字: texttag
- 年龄: number

返回: 无

示例:
```
-- 设置文本标签年龄
  jass.SetTextTagAge(textTag, 10)
```

源码: thirdparty/jass/common.lua

##### SetTextTagLifespan

设置漂浮文字生命期

签名: jass.SetTextTagLifespan(t:texttag,lifespan:number)

参数:
- 漂浮字: texttag
- 生命期: number

返回: 无

示例:
```
-- 设置文本标签生命期
  jass.SetTextTagLifespan(textTag, 60)
```

源码: thirdparty/jass/common.lua

##### SetTextTagFadepoint

设置漂浮文字淡出点

签名: jass.SetTextTagFadepoint(t:texttag,fadepoint:number)

参数:
- 漂浮字: texttag
- 淡出点: number

返回: 无

示例:
```
-- 设置文本标签淡出点
  jass.SetTextTagFadepoint(textTag, 10)
```

源码: thirdparty/jass/common.lua

##### SetReservedLocalHeroButtons

保留英雄按钮

签名: jass.SetReservedLocalHeroButtons(reserved:integer)

参数:
- 保留数量: integer

返回: 无

示例:
```
-- 设置保留本地英雄按钮
  jass.SetReservedLocalHeroButtons(1)
```

源码: thirdparty/jass/common.lua

##### GetAllyColorFilterState

结盟滤色镜的设置值

签名: jass.GetAllyColorFilterState() -> integer

返回: integer

示例:
```
-- 获取盟友颜色过滤状态
  local state = jass.GetAllyColorFilterState()
```

源码: thirdparty/jass/common.lua

##### SetAllyColorFilterState

设置结盟滤色镜

签名: jass.SetAllyColorFilterState(state:integer)

参数:
- 状态: integer

返回: 无

示例:
```
-- 设置盟友颜色过滤状态
  jass.SetAllyColorFilterState(1)
```

源码: thirdparty/jass/common.lua

##### GetCreepCampFilterState

野生单位显示是开启的

签名: jass.GetCreepCampFilterState() -> boolean

返回: boolean

示例:
```
-- 获取野怪营地过滤状态
  local state = jass.GetCreepCampFilterState()
```

源码: thirdparty/jass/common.lua

##### SetCreepCampFilterState

显示/隐藏野生生物图标在小地图

签名: jass.SetCreepCampFilterState(state:boolean)

参数:
- 状态: boolean

返回: 无

示例:
```
-- 设置野怪营地过滤状态
  jass.SetCreepCampFilterState(1)
```

源码: thirdparty/jass/common.lua

##### EnableMinimapFilterButtons

允许/禁止小地图按钮

签名: jass.EnableMinimapFilterButtons(enableAlly:boolean,enableCreep:boolean)

参数:
- 启用盟友: boolean
- 启用野怪: boolean

返回: 无

示例:
```
-- 启用小地图过滤按钮
  jass.EnableMinimapFilterButtons(true, true)
```

源码: thirdparty/jass/common.lua

##### EnableDragSelect

允许/禁止框选

签名: jass.EnableDragSelect(state:boolean,ui:boolean)

参数:
- 状态: boolean
- 界面: boolean

返回: 无

示例:
```
-- 启用框选功能
  jass.EnableDragSelect(true, true)
```

源码: thirdparty/jass/common.lua

##### EnablePreSelect

允许/禁止预选

签名: jass.EnablePreSelect(state:boolean,ui:boolean)

参数:
- 状态: boolean
- 界面: boolean

返回: 无

示例:
```
-- 启用预选择功能
  jass.EnablePreSelect(true, true)
```

源码: thirdparty/jass/common.lua

##### EnableSelect

允许/禁止选择

签名: jass.EnableSelect(state:boolean,ui:boolean)

参数:
- 状态: boolean
- 界面: boolean

返回: 无

示例:
```
-- 启用选择功能
  jass.EnableSelect(true, true)
```

源码: thirdparty/jass/common.lua

##### CreateTrackable

新建可追踪物

签名: jass.CreateTrackable(trackableModelPath:string,x:number,y:number,facing:number) -> trackable

参数:
- 追踪物模型路径: string
- X坐标: number
- Y坐标: number
- 朝向: number

返回: trackable

示例:
```
-- 创建可追踪物
  local t = jass.CreateTrackable("war3mapImported\trackable.mdl", 0, 0, 0)
```

源码: thirdparty/jass/common.lua

##### CreateQuest

新建任务

签名: jass.CreateQuest() -> quest

返回: quest

示例:
```
-- 创建任务
  local quest = jass.CreateQuest()
  jass.QuestSetTitle(quest, "主线任务")
```

源码: thirdparty/jass/common.lua

##### DestroyQuest

销毁任务

签名: jass.DestroyQuest(whichQuest:quest)

参数:
- whichQuest: quest

返回: 无

示例:
```
-- 销毁任务
  jass.DestroyQuest(quest)
```

源码: thirdparty/jass/common.lua

##### QuestSetTitle

设置任务标题

签名: jass.QuestSetTitle(whichQuest:quest,title:string)

参数:
- 任务: quest
- 标题: string

返回: 无

示例:
```
-- 设置任务标题
  jass.QuestSetTitle(quest, "主线任务")
```

源码: thirdparty/jass/common.lua

##### QuestSetDescription

设置任务描述

签名: jass.QuestSetDescription(whichQuest:quest,description:string)

参数:
- whichQuest: quest
- 描述: string

返回: 无

示例:
```
-- 设置任务描述
  jass.QuestSetDescription(quest, "完成任务")
```

源码: thirdparty/jass/common.lua

##### QuestSetIconPath

设置任务图标路径

签名: jass.QuestSetIconPath(whichQuest:quest,iconPath:string)

参数:
- 任务: quest
- 图标路径: string

返回: 无

示例:
```
-- 设置任务图标路径
  jass.QuestSetIconPath(quest, "ReplaceableTextures\\CommandButtons\\BTNHeroBlademaster.blp")
```

源码: thirdparty/jass/common.lua

##### QuestSetRequired

设置任务必须

签名: jass.QuestSetRequired(whichQuest:quest,required:boolean)

参数:
- 任务: quest
- 必需: boolean

返回: 无

示例:
```
-- 设置任务为必需
  jass.QuestSetRequired(quest, true)
```

源码: thirdparty/jass/common.lua

##### QuestSetCompleted

设置任务完成

签名: jass.QuestSetCompleted(whichQuest:quest,completed:boolean)

参数:
- 任务: quest
- 完成: boolean

返回: 无

示例:
```
-- 设置任务完成
  jass.QuestSetCompleted(quest, true)
```

源码: thirdparty/jass/common.lua

##### QuestSetDiscovered

设置任务发现

签名: jass.QuestSetDiscovered(whichQuest:quest,discovered:boolean)

参数:
- 任务: quest
- 发现: boolean

返回: 无

示例:
```
-- 设置任务发现
  jass.QuestSetDiscovered(quest, true)
```

源码: thirdparty/jass/common.lua

##### QuestSetFailed

设置任务失败

签名: jass.QuestSetFailed(whichQuest:quest,failed:boolean)

参数:
- 任务: quest
- 失败: boolean

返回: 无

示例:
```
-- 设置任务失败
  jass.QuestSetFailed(quest, true)
```

源码: thirdparty/jass/common.lua

##### QuestSetEnabled

启用/禁用 任务

签名: jass.QuestSetEnabled(whichQuest:quest,enabled:boolean)

参数:
- 任务: quest
- 启用: boolean

返回: 无

示例:
```
-- 设置任务启用
  jass.QuestSetEnabled(quest, true)
```

源码: thirdparty/jass/common.lua

##### IsQuestRequired

任务是必须完成的

签名: jass.IsQuestRequired(whichQuest:quest) -> boolean

参数:
- whichQuest: quest

返回: boolean

示例:
```
-- 检查任务是否必需
  local required = jass.IsQuestRequired(quest)
```

源码: thirdparty/jass/common.lua

##### IsQuestCompleted

任务完成

签名: jass.IsQuestCompleted(whichQuest:quest) -> boolean

参数:
- whichQuest: quest

返回: boolean

示例:
```
-- 检查任务是否完成
  local completed = jass.IsQuestCompleted(quest)
```

源码: thirdparty/jass/common.lua

##### IsQuestDiscovered

任务已发现

签名: jass.IsQuestDiscovered(whichQuest:quest) -> boolean

参数:
- whichQuest: quest

返回: boolean

示例:
```
-- 检查任务是否发现
  local discovered = jass.IsQuestDiscovered(quest)
```

源码: thirdparty/jass/common.lua

##### IsQuestFailed

任务失败

签名: jass.IsQuestFailed(whichQuest:quest) -> boolean

参数:
- whichQuest: quest

返回: boolean

示例:
```
-- 检查任务是否失败
  local failed = jass.IsQuestFailed(quest)
```

源码: thirdparty/jass/common.lua

##### IsQuestEnabled

允许任务

签名: jass.IsQuestEnabled(whichQuest:quest) -> boolean

参数:
- whichQuest: quest

返回: boolean

示例:
```
-- 检查任务是否启用
  local enabled = jass.IsQuestEnabled(quest)
```

源码: thirdparty/jass/common.lua

##### QuestCreateItem

创建任务条件

签名: jass.QuestCreateItem(whichQuest:quest) -> questitem

参数:
- whichQuest: quest

返回: questitem

示例:
```
-- 创建任务项
  local item = jass.QuestCreateItem(quest)
```

源码: thirdparty/jass/common.lua

##### QuestItemSetDescription

设置任务条件描述

签名: jass.QuestItemSetDescription(whichQuestItem:questitem,description:string)

参数:
- whichQuestItem: questitem
- 描述: string

返回: 无

示例:
```
-- 设置任务项描述
  jass.QuestItemSetDescription(item, "子任务描述")
```

源码: thirdparty/jass/common.lua

##### QuestItemSetCompleted

设置任务条件完成

签名: jass.QuestItemSetCompleted(whichQuestItem:questitem,completed:boolean)

参数:
- 任务项: questitem
- 完成: boolean

返回: 无

示例:
```
-- 设置任务项完成
  jass.QuestItemSetCompleted(item, true)
```

源码: thirdparty/jass/common.lua

##### IsQuestItemCompleted

任务条件完成

签名: jass.IsQuestItemCompleted(whichQuestItem:questitem) -> boolean

参数:
- whichQuestItem: questitem

返回: boolean

示例:
```
-- 检查任务项是否完成
  local completed = jass.IsQuestItemCompleted(item)
```

源码: thirdparty/jass/common.lua

##### CreateDefeatCondition

创建失败条件

签名: jass.CreateDefeatCondition() -> defeatcondition

返回: defeatcondition

示例:
```
-- 创建失败条件
  local cond = jass.CreateDefeatCondition()
```

源码: thirdparty/jass/common.lua

##### DestroyDefeatCondition

销毁失败条件

签名: jass.DestroyDefeatCondition(whichCondition:defeatcondition)

参数:
- whichCondition: defeatcondition

返回: 无

示例:
```
-- 销毁失败条件
  jass.DestroyDefeatCondition(cond)
```

源码: thirdparty/jass/common.lua

##### DefeatConditionSetDescription

设置失败条件描述

签名: jass.DefeatConditionSetDescription(whichCondition:defeatcondition,description:string)

参数:
- whichCondition: defeatcondition
- 描述: string

返回: 无

示例:
```
-- 设置失败条件描述
  jass.DefeatConditionSetDescription(cond, "失败条件描述")
```

源码: thirdparty/jass/common.lua

##### FlashQuestDialogButton

闪动任务对话框按钮

签名: jass.FlashQuestDialogButton()

返回: 无

示例:
```
-- 闪烁任务对话框按钮
  jass.FlashQuestDialogButton()
```

源码: thirdparty/jass/common.lua

##### ForceQuestDialogUpdate

强制任务对话框更新

签名: jass.ForceQuestDialogUpdate()

返回: 无

示例:
```
-- 强制任务对话框更新
  jass.ForceQuestDialogUpdate()
```

源码: thirdparty/jass/common.lua

##### CreateTimerDialog

新建计时器窗口

签名: jass.CreateTimerDialog(t:timer) -> timerdialog

参数:
- t: timer

返回: timerdialog

示例:
```
-- 创建计时器对话框
  local dialog = jass.CreateTimerDialog(t)
```

源码: thirdparty/jass/common.lua

##### DestroyTimerDialog

销毁计时器窗口

签名: jass.DestroyTimerDialog(whichDialog:timerdialog)

参数:
- 对话框: timerdialog

返回: 无

示例:
```
-- 销毁计时器对话框
  jass.DestroyTimerDialog(dialog)
```

源码: thirdparty/jass/common.lua

##### TimerDialogSetTitle

设置计时器窗口标题

签名: jass.TimerDialogSetTitle(whichDialog:timerdialog,title:string)

参数:
- 对话框: timerdialog
- 标题: string

返回: 无

示例:
```
-- 设置计时器对话框标题
  jass.TimerDialogSetTitle(dialog, "倒计时")
```

源码: thirdparty/jass/common.lua

##### TimerDialogSetTitleColor

改变计时器窗口文字颜色

签名: jass.TimerDialogSetTitleColor(whichDialog:timerdialog,red:integer,green:integer,blue:integer,alpha:integer)

参数:
- 对话框: timerdialog
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 设置计时器对话框标题颜色
  jass.TimerDialogSetTitleColor(dialog, 255, 255, 255, 255)
```

源码: thirdparty/jass/common.lua

##### TimerDialogSetTimeColor

改变计时器窗口计时颜色

签名: jass.TimerDialogSetTimeColor(whichDialog:timerdialog,red:integer,green:integer,blue:integer,alpha:integer)

参数:
- 对话框: timerdialog
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 设置计时器对话框时间颜色
  jass.TimerDialogSetTimeColor(dialog, 255, 255, 255, 255)
```

源码: thirdparty/jass/common.lua

##### TimerDialogSetSpeed

设置计时器窗口速率

签名: jass.TimerDialogSetSpeed(whichDialog:timerdialog,speedMultFactor:number)

参数:
- 对话框: timerdialog
- 速度倍率: number

返回: 无

示例:
```
-- 设置计时器对话框速度
  jass.TimerDialogSetSpeed(dialog, 1.0)
```

源码: thirdparty/jass/common.lua

##### TimerDialogDisplay

显示/隐藏 计时器窗口(所有玩家)

签名: jass.TimerDialogDisplay(whichDialog:timerdialog,display:boolean)

参数:
- 对话框: timerdialog
- 显示: boolean

返回: 无

示例:
```
-- 显示计时器对话框
  jass.TimerDialogDisplay(dialog, true)
```

源码: thirdparty/jass/common.lua

##### IsTimerDialogDisplayed

判断计时器窗口是否显示

签名: jass.IsTimerDialogDisplayed(whichDialog:timerdialog) -> boolean

参数:
- 对话框: timerdialog

返回: boolean

示例:
```
-- 检查计时器对话框是否显示
  local displayed = jass.IsTimerDialogDisplayed(dialog)
```

源码: thirdparty/jass/common.lua

##### TimerDialogSetRealTimeRemaining

设置计时器窗口剩余时间

签名: jass.TimerDialogSetRealTimeRemaining(whichDialog:timerdialog,timeRemaining:number)

参数:
- 对话框: timerdialog
- 剩余时间: number

返回: 无

示例:
```
-- 设置计时器对话框剩余时间
  jass.TimerDialogSetRealTimeRemaining(dialog, 60)
```

源码: thirdparty/jass/common.lua

##### CreateLeaderboard

新建排行榜

签名: jass.CreateLeaderboard() -> leaderboard

返回: leaderboard

示例:
```
-- 创建排行榜
  local lb = jass.CreateLeaderboard()
  jass.LeaderboardSetLabel(lb, "排行榜")
```

源码: thirdparty/jass/common.lua

##### DestroyLeaderboard

销毁排行榜

签名: jass.DestroyLeaderboard(lb:leaderboard)

参数:
- lb: leaderboard

返回: 无

示例:
```
-- 销毁排行榜
  jass.DestroyLeaderboard(lb)
```

源码: thirdparty/jass/common.lua

##### LeaderboardDisplay

显示/隐藏

签名: jass.LeaderboardDisplay(lb:leaderboard,show:boolean)

参数:
- lb: leaderboard
- 是否显示: boolean

返回: 无

示例:
```
-- 显示排行榜
  jass.LeaderboardDisplay(lb, true)
```

源码: thirdparty/jass/common.lua

##### IsLeaderboardDisplayed

排行榜是否显示

签名: jass.IsLeaderboardDisplayed(lb:leaderboard) -> boolean

参数:
- lb: leaderboard

返回: boolean

示例:
```
-- 检查排行榜是否显示
  local displayed = jass.IsLeaderboardDisplayed(lb)
```

源码: thirdparty/jass/common.lua

##### LeaderboardGetItemCount

行数

签名: jass.LeaderboardGetItemCount(lb:leaderboard) -> integer

参数:
- lb: leaderboard

返回: integer

示例:
```
-- 获取排行榜项目数量
  local count = jass.LeaderboardGetItemCount(lb)
```

源码: thirdparty/jass/common.lua

##### LeaderboardSetSizeByItemCount

设置排行榜大小

签名: jass.LeaderboardSetSizeByItemCount(lb:leaderboard,count:integer)

参数:
- lb: leaderboard
- 数量: integer

返回: 无

示例:
```
-- 根据项目数量设置排行榜大小
  jass.LeaderboardSetSizeByItemCount(lb, 10)
```

源码: thirdparty/jass/common.lua

##### LeaderboardAddItem

添加排行榜项目

签名: jass.LeaderboardAddItem(lb:leaderboard,label:string,value:integer,p:player)

参数:
- 排行榜: leaderboard
- 标签: string
- 值: integer
- 玩家: player

返回: 无

示例:
```
-- 添加排行榜项目
  jass.LeaderboardAddItem(lb, "玩家1", 100, p)
```

源码: thirdparty/jass/common.lua

##### LeaderboardRemoveItem

移除排行榜项目

签名: jass.LeaderboardRemoveItem(lb:leaderboard,index:integer)

参数:
- lb: leaderboard
- 索引: integer

返回: 无

示例:
```
-- 移除排行榜项目
  jass.LeaderboardRemoveItem(lb, 0)
```

源码: thirdparty/jass/common.lua

##### LeaderboardRemovePlayerItem

移除排行榜玩家项目

签名: jass.LeaderboardRemovePlayerItem(lb:leaderboard,p:player)

参数:
- lb: leaderboard
- p: player

返回: 无

示例:
```
-- 移除玩家排行榜项目
  jass.LeaderboardRemovePlayerItem(lb, p)
```

源码: thirdparty/jass/common.lua

##### LeaderboardClear

清空

签名: jass.LeaderboardClear(lb:leaderboard)

参数:
- lb: leaderboard

返回: 无

示例:
```
-- 清空排行榜
  jass.LeaderboardClear(lb)
```

源码: thirdparty/jass/common.lua

##### LeaderboardSortItemsByValue

按值排序排行榜项目

签名: jass.LeaderboardSortItemsByValue(lb:leaderboard,ascending:boolean)

参数:
- 排行榜: leaderboard
- 升序: boolean

返回: 无

示例:
```
-- 按值排序排行榜项
  jass.LeaderboardSortItemsByValue(lb, jass.SORT_TYPE_ASCENDING)
```

源码: thirdparty/jass/common.lua

##### LeaderboardSortItemsByPlayer

按玩家排序排行榜项目

签名: jass.LeaderboardSortItemsByPlayer(lb:leaderboard,ascending:boolean)

参数:
- 排行榜: leaderboard
- 升序: boolean

返回: 无

示例:
```
-- 按玩家排序排行榜项目
  jass.LeaderboardSortItemsByPlayer(lb, jass.SORT_TYPE_ASCENDING)
```

源码: thirdparty/jass/common.lua

##### LeaderboardSortItemsByLabel

按标签排序排行榜项目

签名: jass.LeaderboardSortItemsByLabel(lb:leaderboard,ascending:boolean)

参数:
- 排行榜: leaderboard
- 升序: boolean

返回: 无

示例:
```
-- 按标签排序排行榜项
  jass.LeaderboardSortItemsByLabel(lb, jass.SORT_TYPE_ASCENDING)
```

源码: thirdparty/jass/common.lua

##### LeaderboardHasPlayerItem

排行榜是否有玩家项目

签名: jass.LeaderboardHasPlayerItem(lb:leaderboard,p:player) -> boolean

参数:
- lb: leaderboard
- p: player

返回: boolean

示例:
```
-- 检查玩家是否有排行榜项目
  local has = jass.LeaderboardHasPlayerItem(lb, p)
```

源码: thirdparty/jass/common.lua

##### LeaderboardGetPlayerIndex

获取排行榜玩家索引

签名: jass.LeaderboardGetPlayerIndex(lb:leaderboard,p:player) -> integer

参数:
- lb: leaderboard
- p: player

返回: integer

示例:
```
-- 获取玩家索引
  local index = jass.LeaderboardGetPlayerIndex(lb, p)
```

源码: thirdparty/jass/common.lua

##### LeaderboardSetLabel

设置排行榜标签

签名: jass.LeaderboardSetLabel(lb:leaderboard,label:string)

参数:
- 排行榜: leaderboard
- 标签: string

返回: 无

示例:
```
-- 设置排行榜标签
  jass.LeaderboardSetLabel(lb, "排行榜")
```

源码: thirdparty/jass/common.lua

##### LeaderboardGetLabelText

获取排行榜标签文本

签名: jass.LeaderboardGetLabelText(lb:leaderboard) -> string

参数:
- lb: leaderboard

返回: string

示例:
```
-- 获取排行榜标签文本
  local text = jass.LeaderboardGetLabelText(lb)
```

源码: thirdparty/jass/common.lua

##### PlayerSetLeaderboard

设置玩家使用的排行榜

签名: jass.PlayerSetLeaderboard(toPlayer:player,lb:leaderboard)

参数:
- toPlayer: player
- lb: leaderboard

返回: 无

示例:
```
-- 设置玩家排行榜
  jass.PlayerSetLeaderboard(p, lb)
```

源码: thirdparty/jass/common.lua

##### PlayerGetLeaderboard

获取玩家排行榜

签名: jass.PlayerGetLeaderboard(toPlayer:player) -> leaderboard

参数:
- toPlayer: player

返回: leaderboard

示例:
```
-- 获取玩家排行榜
  local lb = jass.PlayerGetLeaderboard(p)
```

源码: thirdparty/jass/common.lua

##### LeaderboardSetLabelColor

设置文字颜色

签名: jass.LeaderboardSetLabelColor(lb:leaderboard,red:integer,green:integer,blue:integer,alpha:integer)

参数:
- lb: leaderboard
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 设置排行榜标签颜色
  jass.LeaderboardSetLabelColor(lb, 255, 255, 255, 255)
```

源码: thirdparty/jass/common.lua

##### LeaderboardSetValueColor

设置数值颜色

签名: jass.LeaderboardSetValueColor(lb:leaderboard,red:integer,green:integer,blue:integer,alpha:integer)

参数:
- lb: leaderboard
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 设置排行榜值颜色
  jass.LeaderboardSetValueColor(lb, 255, 255, 255, 255)
```

源码: thirdparty/jass/common.lua

##### LeaderboardSetStyle

设置排行榜样式

签名: jass.LeaderboardSetStyle(lb:leaderboard,showLabel:boolean,showNames:boolean,showValues:boolean,showIcons:boolean)

参数:
- 排行榜: leaderboard
- 显示标签: boolean
- 显示名称: boolean
- 显示值: boolean
- 显示图标: boolean

返回: 无

示例:
```
-- 设置排行榜样式
  jass.LeaderboardSetStyle(lb, true, true, true, true)
```

源码: thirdparty/jass/common.lua

##### LeaderboardSetItemValue

设置排行榜项目值

签名: jass.LeaderboardSetItemValue(lb:leaderboard,whichItem:integer,val:integer)

参数:
- 排行榜: leaderboard
- 物品: integer
- 值: integer

返回: 无

示例:
```
-- 设置排行榜项目值
  jass.LeaderboardSetItemValue(lb, 0, 100)
```

源码: thirdparty/jass/common.lua

##### LeaderboardSetItemLabel

设置排行榜项目标签

签名: jass.LeaderboardSetItemLabel(lb:leaderboard,whichItem:integer,val:string)

参数:
- 排行榜: leaderboard
- 物品: integer
- 值: string

返回: 无

示例:
```
-- 设置排行榜项目标签
  jass.LeaderboardSetItemLabel(lb, 0, "新标签")
```

源码: thirdparty/jass/common.lua

##### LeaderboardSetItemStyle

设置排行榜项目样式

签名: jass.LeaderboardSetItemStyle(lb:leaderboard,whichItem:integer,showLabel:boolean,showValue:boolean,showIcon:boolean)

参数:
- 排行榜: leaderboard
- 物品: integer
- 显示标签: boolean
- 显示值: boolean
- 显示图标: boolean

返回: 无

示例:
```
-- 设置排行榜项目样式
  jass.LeaderboardSetItemStyle(lb, 0, true, true, true, true)
```

源码: thirdparty/jass/common.lua

##### LeaderboardSetItemLabelColor

设置排行榜项目标签颜色

签名: jass.LeaderboardSetItemLabelColor(lb:leaderboard,whichItem:integer,red:integer,green:integer,blue:integer,alpha:integer)

参数:
- lb: leaderboard
- 物品: integer
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 设置排行榜项目标签颜色
  jass.LeaderboardSetItemLabelColor(lb, 0, 255, 255, 255, 255)
```

源码: thirdparty/jass/common.lua

##### LeaderboardSetItemValueColor

设置排行榜项目值颜色

签名: jass.LeaderboardSetItemValueColor(lb:leaderboard,whichItem:integer,red:integer,green:integer,blue:integer,alpha:integer)

参数:
- lb: leaderboard
- 物品: integer
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 设置排行榜项目值颜色
  jass.LeaderboardSetItemValueColor(lb, 0, 255, 255, 255, 255)
```

源码: thirdparty/jass/common.lua

##### CreateMultiboard

新建多面板

签名: jass.CreateMultiboard() -> multiboard

返回: multiboard

示例:
```
-- 创建多面板
  local mb = jass.CreateMultiboard()
  jass.MultiboardSetRowCount(mb, 5)
```

源码: thirdparty/jass/common.lua

##### DestroyMultiboard

销毁多面板

签名: jass.DestroyMultiboard(lb:multiboard)

参数:
- lb: multiboard

返回: 无

示例:
```
-- 销毁多面板
  jass.DestroyMultiboard(mb)
```

源码: thirdparty/jass/common.lua

##### MultiboardDisplay

显示/隐藏

签名: jass.MultiboardDisplay(lb:multiboard,show:boolean)

参数:
- lb: multiboard
- 是否显示: boolean

返回: 无

示例:
```
-- 显示多面板
  jass.MultiboardDisplay(mb, true)
```

源码: thirdparty/jass/common.lua

##### IsMultiboardDisplayed

多列面板 是已显示的

签名: jass.IsMultiboardDisplayed(lb:multiboard) -> boolean

参数:
- lb: multiboard

返回: boolean

示例:
```
-- 检查多面板是否显示
  local displayed = jass.IsMultiboardDisplayed(mb)
```

源码: thirdparty/jass/common.lua

##### MultiboardMinimize

最大/最小化

签名: jass.MultiboardMinimize(lb:multiboard,minimize:boolean)

参数:
- 多面板: multiboard
- 最小化: boolean

返回: 无

示例:
```
-- 最小化多面板
  jass.MultiboardMinimize(mb, true)
```

源码: thirdparty/jass/common.lua

##### IsMultiboardMinimized

多列面板 是最小化的

签名: jass.IsMultiboardMinimized(lb:multiboard) -> boolean

参数:
- lb: multiboard

返回: boolean

示例:
```
-- 检查多面板是否最小化
  local minimized = jass.IsMultiboardMinimized(mb)
```

源码: thirdparty/jass/common.lua

##### MultiboardClear

清除 多列面板

签名: jass.MultiboardClear(lb:multiboard)

参数:
- lb: multiboard

返回: 无

示例:
```
-- 清空多面板
  jass.MultiboardClear(mb)
```

源码: thirdparty/jass/common.lua

##### MultiboardSetTitleText

改变 多列面板 标题

签名: jass.MultiboardSetTitleText(lb:multiboard,label:string)

参数:
- 多面板: multiboard
- 标签: string

返回: 无

示例:
```
-- 设置多面板标题
  jass.MultiboardSetTitleText(mb, "信息面板")
```

源码: thirdparty/jass/common.lua

##### MultiboardGetTitleText

多列面板 的标题

签名: jass.MultiboardGetTitleText(lb:multiboard) -> string

参数:
- lb: multiboard

返回: string

示例:
```
-- 获取多面板标题文本
  local text = jass.MultiboardGetTitleText(mb)
```

源码: thirdparty/jass/common.lua

##### MultiboardSetTitleTextColor

设置标题颜色

签名: jass.MultiboardSetTitleTextColor(lb:multiboard,red:integer,green:integer,blue:integer,alpha:integer)

参数:
- lb: multiboard
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 设置多面板标题文本颜色
  jass.MultiboardSetTitleTextColor(mb, 255, 255, 255, 255)
```

源码: thirdparty/jass/common.lua

##### MultiboardGetRowCount

获得多列面板 的行数

签名: jass.MultiboardGetRowCount(lb:multiboard) -> integer

参数:
- lb: multiboard

返回: integer

示例:
```
-- 获取多面板行数
  local count = jass.MultiboardGetRowCount(mb)
```

源码: thirdparty/jass/common.lua

##### MultiboardGetColumnCount

获得多列面板 的列数

签名: jass.MultiboardGetColumnCount(lb:multiboard) -> integer

参数:
- lb: multiboard

返回: integer

示例:
```
-- 获取多面板列数
  local count = jass.MultiboardGetColumnCount(mb)
```

源码: thirdparty/jass/common.lua

##### MultiboardSetColumnCount

改变多列面板'列数'

签名: jass.MultiboardSetColumnCount(lb:multiboard,count:integer)

参数:
- lb: multiboard
- 数量: integer

返回: 无

示例:
```
-- 设置多面板列数
  jass.MultiboardSetColumnCount(mb, 3)
```

源码: thirdparty/jass/common.lua

##### MultiboardSetRowCount

改变多列面板'行数'

签名: jass.MultiboardSetRowCount(lb:multiboard,count:integer)

参数:
- lb: multiboard
- 数量: integer

返回: 无

示例:
```
-- 设置多面板行数
  jass.MultiboardSetRowCount(mb, 5)
```

源码: thirdparty/jass/common.lua

##### MultiboardSetItemsStyle

设置所有项目显示风格

签名: jass.MultiboardSetItemsStyle(lb:multiboard,showValues:boolean,showIcons:boolean)

参数:
- 多面板: multiboard
- 显示值: boolean
- 显示图标: boolean

返回: 无

示例:
```
-- 设置多面板项样式
  jass.MultiboardSetItemsStyle(mb, true, true)
```

源码: thirdparty/jass/common.lua

##### MultiboardSetItemsValue

设置所有项目文本

签名: jass.MultiboardSetItemsValue(lb:multiboard,value:string)

参数:
- lb: multiboard
- 值: string

返回: 无

示例:
```
-- 设置多面板项值
  jass.MultiboardSetItemsValue(mb, "值")
```

源码: thirdparty/jass/common.lua

##### MultiboardSetItemsValueColor

设置所有项目颜色

签名: jass.MultiboardSetItemsValueColor(lb:multiboard,red:integer,green:integer,blue:integer,alpha:integer)

参数:
- lb: multiboard
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 设置多面板项值颜色
  jass.MultiboardSetItemsValueColor(mb, 255, 255, 255, 255)
```

源码: thirdparty/jass/common.lua

##### MultiboardSetItemsWidth

设置所有项目宽度

签名: jass.MultiboardSetItemsWidth(lb:multiboard,width:number)

参数:
- lb: multiboard
- 宽度: number

返回: 无

示例:
```
-- 设置多面板项宽度
  jass.MultiboardSetItemsWidth(mb, 0.1)
```

源码: thirdparty/jass/common.lua

##### MultiboardSetItemsIcon

设置所有项目图标

签名: jass.MultiboardSetItemsIcon(lb:multiboard,iconPath:string)

参数:
- 多面板: multiboard
- 图标路径: string

返回: 无

示例:
```
-- 设置多面板项图标
  jass.MultiboardSetItemsIcon(multiboard, "ReplaceableTextures\\CommandButtons\\BTNHeroBlademaster.blp")
```

源码: thirdparty/jass/common.lua

##### MultiboardGetItem

多面板项目

签名: jass.MultiboardGetItem(lb:multiboard,row:integer,column:integer) -> multiboarditem

参数:
- 多面板: multiboard
- 行: integer
- 列: integer

返回: multiboarditem

示例:
```
-- 获取多面板项
  local item = jass.MultiboardGetItem(mb, 0, 0)
```

源码: thirdparty/jass/common.lua

##### MultiboardReleaseItem

删除多面板项目

签名: jass.MultiboardReleaseItem(mbi:multiboarditem)

参数:
- mbi: multiboarditem

返回: 无

示例:
```
-- 释放多面板项
  jass.MultiboardReleaseItem(item)
```

源码: thirdparty/jass/common.lua

##### MultiboardSetItemStyle

设置指定项目显示风格

签名: jass.MultiboardSetItemStyle(mbi:multiboarditem,showValue:boolean,showIcon:boolean)

参数:
- 多面板项: multiboarditem
- 显示值: boolean
- 显示图标: boolean

返回: 无

示例:
```
-- 设置多面板项样式
  jass.MultiboardSetItemStyle(item, true, true)
```

源码: thirdparty/jass/common.lua

##### MultiboardSetItemValue

设置指定项目文本

签名: jass.MultiboardSetItemValue(mbi:multiboarditem,val:string)

参数:
- 多面板项: multiboarditem
- 值: string

返回: 无

示例:
```
-- 设置多面板项值
  jass.MultiboardSetItemValue(item, "值")
```

源码: thirdparty/jass/common.lua

##### MultiboardSetItemValueColor

设置指定项目颜色

签名: jass.MultiboardSetItemValueColor(mbi:multiboarditem,red:integer,green:integer,blue:integer,alpha:integer)

参数:
- mbi: multiboarditem
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 设置多面板项值颜色
  jass.MultiboardSetItemValueColor(item, 255, 255, 255, 255)
```

源码: thirdparty/jass/common.lua

##### MultiboardSetItemWidth

设置指定项目宽度

签名: jass.MultiboardSetItemWidth(mbi:multiboarditem,width:number)

参数:
- mbi: multiboarditem
- 宽度: number

返回: 无

示例:
```
-- 设置多面板项宽度
  jass.MultiboardSetItemWidth(item, 0.1)
```

源码: thirdparty/jass/common.lua

##### MultiboardSetItemIcon

设置指定项目图标

签名: jass.MultiboardSetItemIcon(mbi:multiboarditem,iconFileName:string)

参数:
- 多面板项: multiboarditem
- 图标文件名: string

返回: 无

示例:
```
-- 设置多面板单个项图标
  jass.MultiboardSetItemIcon(item, "ReplaceableTextures\\CommandButtons\\BTNHeroBlademaster.blp")
```

源码: thirdparty/jass/common.lua

##### MultiboardSuppressDisplay

显示/隐藏多面板模式

签名: jass.MultiboardSuppressDisplay(flag:boolean)

参数:
- 标志: boolean

返回: 无

示例:
```
-- 抑制多面板显示
  jass.MultiboardSuppressDisplay(true)
```

源码: thirdparty/jass/common.lua

##### SetCameraPosition

设置相机位置

签名: jass.SetCameraPosition(x:number,y:number)

参数:
- X坐标: number
- Y坐标: number

返回: 无

示例:
```
-- 设置镜头位置
  jass.SetCameraPosition(0, 0)
```

源码: thirdparty/jass/common.lua

##### SetCameraQuickPosition

设置空格键转向点(所有玩家)

签名: jass.SetCameraQuickPosition(x:number,y:number)

参数:
- X坐标: number
- Y坐标: number

返回: 无

示例:
```
-- 设置镜头快速位置
  jass.SetCameraQuickPosition(0, 0)
```

源码: thirdparty/jass/common.lua

##### SetCameraBounds

设置可用镜头区域(所有玩家)

签名: jass.SetCameraBounds(x1:number,y1:number,x2:number,y2:number,x3:number,y3:number,x4:number,y4:number)

参数:
- X坐标1: number
- Y坐标1: number
- X坐标2: number
- Y坐标2: number
- X坐标3: number
- Y坐标3: number
- X坐标4: number
- Y坐标4: number

返回: 无

示例:
```
-- 设置镜头边界
  jass.SetCameraBounds(0, 0, 0, 0, 5000, 5000, 5000, 5000)
```

源码: thirdparty/jass/common.lua

##### StopCamera

停止播放镜头(所有玩家)

签名: jass.StopCamera()

返回: 无

示例:
```
-- 停止镜头
  jass.StopCamera()
```

源码: thirdparty/jass/common.lua

##### ResetToGameCamera

重置游戏镜头(所有玩家)

签名: jass.ResetToGameCamera(duration:number)

参数:
- 持续时间: number

返回: 无

示例:
```
-- 重置到游戏镜头
  jass.ResetToGameCamera(0)
```

源码: thirdparty/jass/common.lua

##### PanCameraTo

平移相机到

签名: jass.PanCameraTo(x:number,y:number)

参数:
- X坐标: number
- Y坐标: number

返回: 无

示例:
```
-- 平移镜头
  jass.PanCameraTo(100, 200)
```

源码: thirdparty/jass/common.lua

##### PanCameraToTimed

平移镜头(所有玩家)(限时)

签名: jass.PanCameraToTimed(x:number,y:number,duration:number)

参数:
- X坐标: number
- Y坐标: number
- 持续时间: number

返回: 无

示例:
```
-- 定时平移镜头
  jass.PanCameraToTimed(100, 200, 1.0)
```

源码: thirdparty/jass/common.lua

##### PanCameraToWithZ

平移相机到指定Z

签名: jass.PanCameraToWithZ(x:number,y:number,zOffsetDest:number)

参数:
- X坐标: number
- Y坐标: number
- Z目标偏移: number

返回: 无

示例:
```
-- 平移镜头（带Z）
  jass.PanCameraToWithZ(0, 0, 100)
```

源码: thirdparty/jass/common.lua

##### PanCameraToTimedWithZ

指定高度平移镜头(所有玩家)(限时)

签名: jass.PanCameraToTimedWithZ(x:number,y:number,zOffsetDest:number,duration:number)

参数:
- X坐标: number
- Y坐标: number
- Z目标偏移: number
- 持续时间: number

返回: 无

示例:
```
-- 定时平移镜头（带Z）
  jass.PanCameraToTimedWithZ(0, 0, 100, 1.0)
```

源码: thirdparty/jass/common.lua

##### SetCinematicCamera

播放电影镜头(所有玩家)

签名: jass.SetCinematicCamera(cameraModelFile:string)

参数:
- 镜头模型文件: string

返回: 无

示例:
```
-- 设置过场镜头
  jass.SetCinematicCamera("Cameras\\Human\\Cameras\\HumanCamera00.mdl")
```

源码: thirdparty/jass/common.lua

##### SetCameraRotateMode

指定点旋转镜头(所有玩家)(弧度)(限时)

签名: jass.SetCameraRotateMode(x:number,y:number,radiansToSweep:number,duration:number)

参数:
- X坐标: number
- Y坐标: number
- 弧度扫过: number
- 持续时间: number

返回: 无

示例:
```
-- 设置镜头旋转模式
  jass.SetCameraRotateMode(0, 0, 1.0, 500)
```

源码: thirdparty/jass/common.lua

##### SetCameraField

设置镜头属性(所有玩家)(限时)

签名: jass.SetCameraField(whichField:camerafield,value:number,duration:number)

参数:
- whichField: camerafield
- 值: number
- 持续时间: number

返回: 无

示例:
```
-- 设置镜头属性
  jass.SetCameraField(jass.CAMERA_FIELD_ZOFFSET, 100, 0)
```

源码: thirdparty/jass/common.lua

##### AdjustCameraField

调整相机字段

签名: jass.AdjustCameraField(whichField:camerafield,offset:number,duration:number)

参数:
- 镜头字段: camerafield
- 偏移: number
- 持续时间: number

返回: 无

示例:
```
-- 调整镜头字段
  jass.AdjustCameraField(jass.CAMERA_FIELD_ZOFFSET, 100, 1.0)
```

源码: thirdparty/jass/common.lua

##### SetCameraTargetController

锁定镜头到单位(所有玩家)

签名: jass.SetCameraTargetController(whichUnit:unit,xoffset:number,yoffset:number,inheritOrientation:boolean)

参数:
- 单位: unit
- X偏移: number
- Y偏移: number
- 继承朝向: boolean

返回: 无

示例:
```
-- 来源: game\player_system.lua
  jass.SetUnitState(hero, jass.UNIT_STATE_MANA, 200)
          
          jass.SetCameraTargetController(player, hero, 0, 0, false)
          
          jass.PanCameraToTimedForPlayer(player, x, y, 0)
```

源码: thirdparty/jass/common.lua

##### SetCameraOrientController

锁定镜头到单位(固定镜头源)(所有玩家)

签名: jass.SetCameraOrientController(whichUnit:unit,xoffset:number,yoffset:number)

参数:
- 单位: unit
- X偏移: number
- Y偏移: number

返回: 无

示例:
```
-- 设置镜头方向控制器
  jass.SetCameraOrientController(u, 0, 0)
```

源码: thirdparty/jass/common.lua

##### CreateCameraSetup

创建相机设置

签名: jass.CreateCameraSetup() -> camerasetup

返回: camerasetup

示例:
```
-- 创建镜头设置
  local cam = jass.CreateCameraSetup()
```

源码: thirdparty/jass/common.lua

##### CameraSetupSetField

相机设置字段

签名: jass.CameraSetupSetField(whichSetup:camerasetup,whichField:camerafield,value:number,duration:number)

参数:
- whichSetup: camerasetup
- whichField: camerafield
- 值: number
- 持续时间: number

返回: 无

示例:
```
-- 设置镜头设置字段
  jass.CameraSetupSetField(cam, jass.CAMERA_FIELD_ZOFFSET, 100, 0)
```

源码: thirdparty/jass/common.lua

##### CameraSetupGetField

镜头属性(指定镜头)

签名: jass.CameraSetupGetField(whichSetup:camerasetup,whichField:camerafield) -> number

参数:
- whichSetup: camerasetup
- whichField: camerafield

返回: number

示例:
```
-- 获取镜头Z轴偏移
  local zOffset = jass.CameraSetupGetField(camerasetup, jass.CAMERA_FIELD_ZOFFSET)
```

源码: thirdparty/jass/common.lua

##### CameraSetupSetDestPosition

相机设置目标位置

签名: jass.CameraSetupSetDestPosition(whichSetup:camerasetup,x:number,y:number,duration:number)

参数:
- whichSetup: camerasetup
- X坐标: number
- Y坐标: number
- 持续时间: number

返回: 无

示例:
```
-- 设置镜头设置目标位置
  jass.CameraSetupSetDestPosition(cam, 0, 0, 0)
```

源码: thirdparty/jass/common.lua

##### CameraSetupGetDestPositionLoc

摄象机的目标

签名: jass.CameraSetupGetDestPositionLoc(whichSetup:camerasetup) -> location

参数:
- whichSetup: camerasetup

返回: location

示例:
```
-- 获取镜头设置目标位置
  local loc = jass.CameraSetupGetDestPositionLoc(cam)
```

源码: thirdparty/jass/common.lua

##### CameraSetupGetDestPositionX

获取相机目标X坐标

签名: jass.CameraSetupGetDestPositionX(whichSetup:camerasetup) -> number

参数:
- whichSetup: camerasetup

返回: number

示例:
```
-- 获取镜头设置目标X坐标
  local x = jass.CameraSetupGetDestPositionX(cam)
```

源码: thirdparty/jass/common.lua

##### CameraSetupGetDestPositionY

获取相机目标Y坐标

签名: jass.CameraSetupGetDestPositionY(whichSetup:camerasetup) -> number

参数:
- whichSetup: camerasetup

返回: number

示例:
```
-- 获取镜头设置目标Y坐标
  local y = jass.CameraSetupGetDestPositionY(cam)
```

源码: thirdparty/jass/common.lua

##### CameraSetupApply

应用相机设置

签名: jass.CameraSetupApply(whichSetup:camerasetup,doPan:boolean,panTimed:boolean)

参数:
- 镜头设置: camerasetup
- 平移: boolean
- 平移限时: boolean

返回: 无

示例:
```
-- 应用镜头设置
  jass.CameraSetupApply(cam, true, true)
```

源码: thirdparty/jass/common.lua

##### CameraSetupApplyWithZ

应用相机设置(带Z)

签名: jass.CameraSetupApplyWithZ(whichSetup:camerasetup,zDestOffset:number)

参数:
- 镜头设置: camerasetup
- Z目标偏移: number

返回: 无

示例:
```
-- 应用镜头设置（带Z）
  jass.CameraSetupApplyWithZ(cam, true, 100)
```

源码: thirdparty/jass/common.lua

##### CameraSetupApplyForceDuration

应用镜头(所有玩家)(限时)

签名: jass.CameraSetupApplyForceDuration(whichSetup:camerasetup,doPan:boolean,forceDuration:number)

参数:
- 镜头设置: camerasetup
- 平移: boolean
- 强制持续时间: number

返回: 无

示例:
```
-- 强制应用镜头设置
  jass.CameraSetupApplyForceDuration(cam, true, 1.0)
```

源码: thirdparty/jass/common.lua

##### CameraSetupApplyForceDurationWithZ

应用相机设置强制持续时间(带Z)

签名: jass.CameraSetupApplyForceDurationWithZ(whichSetup:camerasetup,zDestOffset:number,forceDuration:number)

参数:
- 镜头设置: camerasetup
- Z目标偏移: number
- 强制持续时间: number

返回: 无

示例:
```
-- 强制应用镜头设置（带Z）
  jass.CameraSetupApplyForceDurationWithZ(cam, true, 1.0, 100)
```

源码: thirdparty/jass/common.lua

##### CameraSetTargetNoise

设置相机目标噪音

签名: jass.CameraSetTargetNoise(mag:number,velocity:number)

参数:
- 幅度: number
- 速度: number

返回: 无

示例:
```
-- 设置镜头目标噪声
  jass.CameraSetTargetNoise(1.0, 1.0)
```

源码: thirdparty/jass/common.lua

##### CameraSetSourceNoise

设置相机源噪音

签名: jass.CameraSetSourceNoise(mag:number,velocity:number)

参数:
- 幅度: number
- 速度: number

返回: 无

示例:
```
-- 设置镜头源噪声
  jass.CameraSetSourceNoise(1.0, 1.0)
```

源码: thirdparty/jass/common.lua

##### CameraSetTargetNoiseEx

摇晃镜头目标(所有玩家)

签名: jass.CameraSetTargetNoiseEx(mag:number,velocity:number,vertOnly:boolean)

参数:
- 幅度: number
- 速度: number
- 仅垂直: boolean

返回: 无

示例:
```
-- 设置镜头目标噪声（扩展）
  jass.CameraSetTargetNoiseEx(1.0, 1.0, true)
```

源码: thirdparty/jass/common.lua

##### CameraSetSourceNoiseEx

摇晃镜头源(所有玩家)

签名: jass.CameraSetSourceNoiseEx(mag:number,velocity:number,vertOnly:boolean)

参数:
- 幅度: number
- 速度: number
- 仅垂直: boolean

返回: 无

示例:
```
-- 设置镜头源噪声（扩展）
  jass.CameraSetSourceNoiseEx(1.0, 1.0, true)
```

源码: thirdparty/jass/common.lua

##### CameraSetSmoothingFactor

设置相机平滑因子

签名: jass.CameraSetSmoothingFactor(factor:number)

参数:
- 因子: number

返回: 无

示例:
```
-- 设置镜头平滑因子
  jass.CameraSetSmoothingFactor(1.0)
```

源码: thirdparty/jass/common.lua

##### SetCineFilterTexture

设置电影滤镜纹理

签名: jass.SetCineFilterTexture(filename:string)

参数:
- 文件名: string

返回: 无

示例:
```
-- 设置过场滤镜纹理
  jass.SetCineFilterTexture("ReplaceableTextures\\CameraMasks\\CamMaskDeath.blp")
```

源码: thirdparty/jass/common.lua

##### SetCineFilterBlendMode

设置电影滤镜混合模式

签名: jass.SetCineFilterBlendMode(whichMode:blendmode)

参数:
- whichMode: blendmode

返回: 无

示例:
```
-- 设置电影滤镜混合模式
  jass.SetCineFilterBlendMode(jass.BLEND_MODE_BLEND)
```

源码: thirdparty/jass/common.lua

##### SetCineFilterTexMapFlags

设置电影滤镜纹理映射标志

签名: jass.SetCineFilterTexMapFlags(whichFlags:texmapflags)

参数:
- whichFlags: texmapflags

返回: 无

示例:
```
-- 设置电影滤镜纹理映射标志
  jass.SetCineFilterTexMapFlags(jass.TEXMAP_FLAG_NONE)
```

源码: thirdparty/jass/common.lua

##### SetCineFilterStartUV

设置电影滤镜起始UV

签名: jass.SetCineFilterStartUV(minu:number,minv:number,maxu:number,maxv:number)

参数:
- 最小U: number
- 最小V: number
- 最大U: number
- 最大V: number

返回: 无

示例:
```
-- 设置电影滤镜起始UV
  jass.SetCineFilterStartUV(0, 0, 1, 1)
```

源码: thirdparty/jass/common.lua

##### SetCineFilterEndUV

设置电影滤镜结束UV

签名: jass.SetCineFilterEndUV(minu:number,minv:number,maxu:number,maxv:number)

参数:
- 最小U: number
- 最小V: number
- 最大U: number
- 最大V: number

返回: 无

示例:
```
-- 设置电影滤镜结束UV
  jass.SetCineFilterEndUV(0, 0, 1, 1)
```

源码: thirdparty/jass/common.lua

##### SetCineFilterStartColor

设置电影滤镜起始颜色

签名: jass.SetCineFilterStartColor(red:integer,green:integer,blue:integer,alpha:integer)

参数:
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 设置电影滤镜起始颜色
  jass.SetCineFilterStartColor(255, 255, 255, 255)
```

源码: thirdparty/jass/common.lua

##### SetCineFilterEndColor

设置电影滤镜结束颜色

签名: jass.SetCineFilterEndColor(red:integer,green:integer,blue:integer,alpha:integer)

参数:
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 设置电影滤镜结束颜色
  jass.SetCineFilterEndColor(255, 255, 255, 255)
```

源码: thirdparty/jass/common.lua

##### SetCineFilterDuration

设置电影滤镜持续时间

签名: jass.SetCineFilterDuration(duration:number)

参数:
- 持续时间: number

返回: 无

示例:
```
-- 设置电影滤镜持续时间
  jass.SetCineFilterDuration(1.0)
```

源码: thirdparty/jass/common.lua

##### DisplayCineFilter

显示电影滤镜

签名: jass.DisplayCineFilter(flag:boolean)

参数:
- 标志: boolean

返回: 无

示例:
```
-- 显示电影滤镜
  jass.DisplayCineFilter(true)
```

源码: thirdparty/jass/common.lua

##### IsCineFilterDisplayed

是否显示电影滤镜

签名: jass.IsCineFilterDisplayed() -> boolean

返回: boolean

示例:
```
-- 检查电影滤镜是否显示
  local displayed = jass.IsCineFilterDisplayed()
```

源码: thirdparty/jass/common.lua

##### SetCinematicScene

设置电影场景

签名: jass.SetCinematicScene(portraitUnitId:integer,color:playercolor,speakerTitle:string,text:string,sceneDuration:number,voiceoverDuration:number)

参数:
- 头像单位ID: integer
- 颜色: playercolor
- 说话者标题: string
- 文本: string
- 场景持续时间: number
- 配音持续时间: number

返回: 无

示例:
```
-- 设置动画场景
  jass.SetCinematicScene(1, jass.PLAYER_COLOR_RED, "Speaker", "Text", 0, 0)
```

源码: thirdparty/jass/common.lua

##### EndCinematicScene

结束电影场景

签名: jass.EndCinematicScene()

返回: 无

示例:
```
-- 结束动画场景
  jass.EndCinematicScene()
```

源码: thirdparty/jass/common.lua

##### ForceCinematicSubtitles

强制电影字幕

签名: jass.ForceCinematicSubtitles(flag:boolean)

参数:
- 标志: boolean

返回: 无

示例:
```
-- 强制动画字幕
  jass.ForceCinematicSubtitles(true)
```

源码: thirdparty/jass/common.lua

##### GetCameraMargin

获取镜头边距

签名: jass.GetCameraMargin(whichMargin:integer) -> number

参数:
- 边距: integer

返回: number

示例:
```
-- 获取镜头边距
  local margin = jass.GetCameraMargin(jass.CAMERA_MARGIN_LEFT)
```

源码: thirdparty/jass/common.lua

##### GetCameraBoundMinX

获取镜头X最小边界

签名: jass.GetCameraBoundMinX() -> number

返回: number

示例:
```
-- 来源: quick\console\minimap_detail.lua
  ---修补移动后点击小地图不正确
      local minX = jass.GetCameraBoundMinX()
      local minY = jass.GetCameraBoundMinY()
      local maxX = jass.GetCameraBoundMaxX()
```

源码: thirdparty/jass/common.lua

##### GetCameraBoundMinY

获取镜头Y最小边界

签名: jass.GetCameraBoundMinY() -> number

返回: number

示例:
```
-- 来源: quick\console\minimap_detail.lua
  ---修补移动后点击小地图不正确
      local minX = jass.GetCameraBoundMinX()
      local minY = jass.GetCameraBoundMinY()
      local maxX = jass.GetCameraBoundMaxX()
      local maxY = jass.GetCameraBoundMaxY()
```

源码: thirdparty/jass/common.lua

##### GetCameraBoundMaxX

获取镜头X最大边界

签名: jass.GetCameraBoundMaxX() -> number

返回: number

示例:
```
-- 来源: quick\console\minimap_detail.lua
  local minX = jass.GetCameraBoundMinX()
      local minY = jass.GetCameraBoundMinY()
      local maxX = jass.GetCameraBoundMaxX()
      local maxY = jass.GetCameraBoundMaxY()
      jass.SetCameraBounds(minX, minY, minX, maxY, maxX, maxY, maxX, minY)
```

源码: thirdparty/jass/common.lua

##### GetCameraBoundMaxY

获取镜头Y最大边界

签名: jass.GetCameraBoundMaxY() -> number

返回: number

示例:
```
-- 获取镜头边界最大Y
  local maxY = jass.GetCameraBoundMaxY()
```

源码: thirdparty/jass/common.lua

##### GetCameraField

当前摄象机的数值

签名: jass.GetCameraField(whichField:camerafield) -> number

参数:
- whichField: camerafield

返回: number

示例:
```
-- 获取镜头字段
  local field = jass.GetCameraField(jass.CAMERA_FIELD_ZOFFSET)
```

源码: thirdparty/jass/common.lua

##### GetCameraTargetPositionX

当前摄象机的目标的 X 坐标

签名: jass.GetCameraTargetPositionX() -> number

返回: number

示例:
```
-- 获取镜头目标X坐标
  local x = jass.GetCameraTargetPositionX()
```

源码: thirdparty/jass/common.lua

##### GetCameraTargetPositionY

当前摄象机的目标的 Y 坐标

签名: jass.GetCameraTargetPositionY() -> number

返回: number

示例:
```
-- 获取镜头目标Y坐标
  local y = jass.GetCameraTargetPositionY()
```

源码: thirdparty/jass/common.lua

##### GetCameraTargetPositionZ

当前摄象机的目标的 Z 坐标

签名: jass.GetCameraTargetPositionZ() -> number

返回: number

示例:
```
-- 获取镜头目标Z坐标
  local z = jass.GetCameraTargetPositionZ()
```

源码: thirdparty/jass/common.lua

##### GetCameraTargetPositionLoc

当前摄象机的目标

签名: jass.GetCameraTargetPositionLoc() -> location

返回: location

示例:
```
-- 获取镜头目标位置
  local loc = jass.GetCameraTargetPositionLoc()
```

源码: thirdparty/jass/common.lua

##### GetCameraEyePositionX

当前摄象机的位置的 X 坐标

签名: jass.GetCameraEyePositionX() -> number

返回: number

示例:
```
-- 获取镜头眼睛X坐标
  local x = jass.GetCameraEyePositionX()
```

源码: thirdparty/jass/common.lua

##### GetCameraEyePositionY

当前摄象机的位置的 Y 坐标

签名: jass.GetCameraEyePositionY() -> number

返回: number

示例:
```
-- 获取镜头眼睛Y坐标
  local y = jass.GetCameraEyePositionY()
```

源码: thirdparty/jass/common.lua

##### GetCameraEyePositionZ

当前摄象机的位置的 Z 坐标

签名: jass.GetCameraEyePositionZ() -> number

返回: number

示例:
```
-- 获取镜头眼睛Z坐标
  local z = jass.GetCameraEyePositionZ()
```

源码: thirdparty/jass/common.lua

##### GetCameraEyePositionLoc

当前照相机的位置

签名: jass.GetCameraEyePositionLoc() -> location

返回: location

示例:
```
-- 获取镜头眼睛位置
  local loc = jass.GetCameraEyePositionLoc()
```

源码: thirdparty/jass/common.lua

##### NewSoundEnvironment

新建声音环境

签名: jass.NewSoundEnvironment(environmentName:string)

参数:
- 环境名称: string

返回: 无

示例:
```
-- 新建声音环境
  jass.NewSoundEnvironment("Default")
```

源码: thirdparty/jass/common.lua

##### CreateSound

创建声音

签名: jass.CreateSound(fileName:string,looping:boolean,is3D:boolean,stopwhenoutofrange:boolean,fadeInRate:integer,fadeOutRate:integer,eaxSetting:string) -> sound

参数:
- 文件名: string
- 循环: boolean
- 是3D: boolean
- 超出范围停止: boolean
- 淡入速率: integer
- 淡出速率: integer
- EAX设置: string

返回: sound

示例:
```
-- 来源: quick\sound\soundex.lua
  ---@param is3D boolean 是否为3D音效
  function SoundEx:ctor(path, is3D)
      self.id = jass.CreateSound(path, false, is3D, false, 10, 10, "DefaultEAXON")
  end
```

源码: thirdparty/jass/common.lua

##### CreateSoundFilenameWithLabel

创建带标签的声音文件名

签名: jass.CreateSoundFilenameWithLabel(fileName:string,looping:boolean,is3D:boolean,stopwhenoutofrange:boolean,fadeInRate:integer,fadeOutRate:integer,SLKEntryName:string) -> sound

参数:
- 文件名: string
- 循环: boolean
- 是3D: boolean
- 超出范围停止: boolean
- 淡入速率: integer
- 淡出速率: integer
- SLK条目名称: string

返回: sound

示例:
```
-- 创建带标签的声音
  local sound = jass.CreateSoundFilenameWithLabel("Sound\\Ambient\\Ambient.wav", false, false, false, 10, 10, "Default")
```

源码: thirdparty/jass/common.lua

##### CreateSoundFromLabel

从标签创建声音

签名: jass.CreateSoundFromLabel(soundLabel:string,looping:boolean,is3D:boolean,stopwhenoutofrange:boolean,fadeInRate:integer,fadeOutRate:integer) -> sound

参数:
- 声音标签: string
- 循环: boolean
- 是3D: boolean
- 超出范围停止: boolean
- 淡入速率: integer
- 淡出速率: integer

返回: sound

示例:
```
-- 通过标签创建声音
  local sound = jass.CreateSoundFromLabel("SoundLabel", false, false, false, 10, 10)
```

源码: thirdparty/jass/common.lua

##### CreateMIDISound

创建MIDI声音

签名: jass.CreateMIDISound(soundLabel:string,fadeInRate:integer,fadeOutRate:integer) -> sound

参数:
- 声音标签: string
- 淡入速率: integer
- 淡出速率: integer

返回: sound

示例:
```
-- 创建MIDI声音
  local sound = jass.CreateMIDISound("Sound\\Music\\mp3Music\\Human1.mp3", 10, 10)
```

源码: thirdparty/jass/common.lua

##### SetSoundParamsFromLabel

从标签设置声音参数

签名: jass.SetSoundParamsFromLabel(soundHandle:sound,soundLabel:string)

参数:
- 声音句柄: sound
- 声音标签: string

返回: 无

示例:
```
-- 从标签设置声音参数
  jass.SetSoundParamsFromLabel(sound, "SoundLabel")
```

源码: thirdparty/jass/common.lua

##### SetSoundDistanceCutoff

设置声音距离截止

签名: jass.SetSoundDistanceCutoff(soundHandle:sound,cutoff:number)

参数:
- 声音句柄: sound
- 截止距离: number

返回: 无

示例:
```
-- 来源: quick\sound\sound.lua
  jass.SetSoundPitch(sound, 1.0)
              jass.SetSoundDistances(sound, mode.minDist, mode.maxDist)
              jass.SetSoundDistanceCutoff(sound, mode.cutoff)
              jass.SetSoundConeAngles(sound, 0.0, 0.0, 127)
              jass.SetSoundConeOrientation(sound, 0.0, 0.0, 0.0)
```

源码: thirdparty/jass/common.lua

##### SetSoundChannel

设置声音通道

签名: jass.SetSoundChannel(soundHandle:sound,channel:integer)

参数:
- 声音句柄: sound
- 通道: integer

返回: 无

示例:
```
-- 设置声音通道
  jass.SetSoundChannel(sound, 0)
```

源码: thirdparty/jass/common.lua

##### SetSoundVolume

设置音效音量

签名: jass.SetSoundVolume(soundHandle:sound,volume:integer)

参数:
- 声音句柄: sound
- 音量: integer

返回: 无

示例:
```
-- 设置声音音量
  jass.SetSoundVolume(sound, 127)
```

源码: thirdparty/jass/common.lua

##### SetSoundPitch

设置声音音调

签名: jass.SetSoundPitch(soundHandle:sound,pitch:number)

参数:
- 声音句柄: sound
- 音调: number

返回: 无

示例:
```
-- 设置声音音调
  jass.SetSoundPitch(sound, 1.0)
```

源码: thirdparty/jass/common.lua

##### SetSoundPlayPosition

设置音效播放时间点

签名: jass.SetSoundPlayPosition(soundHandle:sound,millisecs:integer)

参数:
- 声音句柄: sound
- 毫秒: integer

返回: 无

示例:
```
-- 设置声音播放位置
  jass.SetSoundPlayPosition(sound, 0)
```

源码: thirdparty/jass/common.lua

##### SetSoundDistances

设置3D声音距离

签名: jass.SetSoundDistances(soundHandle:sound,minDist:number,maxDist:number)

参数:
- 声音句柄: sound
- 最小距离: number
- 最大距离: number

返回: 无

示例:
```
-- 设置声音距离
  jass.SetSoundDistances(sound, 100.0, 1000.0)
```

源码: thirdparty/jass/common.lua

##### SetSoundConeAngles

设置声音锥角

签名: jass.SetSoundConeAngles(soundHandle:sound,inside:number,outside:number,outsideVolume:integer)

参数:
- 声音句柄: sound
- 内部角度: number
- 外部角度: number
- 外部音量: integer

返回: 无

示例:
```
-- 设置声音锥形角度
  jass.SetSoundConeAngles(sound, 0, 180, 1.0)
```

源码: thirdparty/jass/common.lua

##### SetSoundConeOrientation

设置声音锥方向

签名: jass.SetSoundConeOrientation(soundHandle:sound,x:number,y:number,z:number)

参数:
- 声音句柄: sound
- X坐标: number
- Y坐标: number
- Z坐标: number

返回: 无

示例:
```
-- 设置声音锥形方向
  jass.SetSoundConeOrientation(sound, 0, 0, 0)
```

源码: thirdparty/jass/common.lua

##### SetSoundPosition

设置3D音效位置(指定坐标)

签名: jass.SetSoundPosition(soundHandle:sound,x:number,y:number,z:number)

参数:
- 声音句柄: sound
- X坐标: number
- Y坐标: number
- Z坐标: number

返回: 无

示例:
```
-- 设置声音位置
  jass.SetSoundPosition(sound, 0.0, 0.0, 0.0)
```

源码: thirdparty/jass/common.lua

##### SetSoundVelocity

设置声音速度

签名: jass.SetSoundVelocity(soundHandle:sound,x:number,y:number,z:number)

参数:
- 声音句柄: sound
- X坐标: number
- Y坐标: number
- Z坐标: number

返回: 无

示例:
```
-- 设置声音速度
  jass.SetSoundVelocity(sound, 0, 0, 0)
```

源码: thirdparty/jass/common.lua

##### AttachSoundToUnit

附加声音到单位

签名: jass.AttachSoundToUnit(soundHandle:sound,whichUnit:unit)

参数:
- soundHandle: sound
- 单位: unit

返回: 无

示例:
```
-- 将声音附加到单位
  jass.AttachSoundToUnit(sound, unit)
```

源码: thirdparty/jass/common.lua

##### StartSound

开始播放声音

签名: jass.StartSound(soundHandle:sound)

参数:
- 声音句柄: sound

返回: 无

示例:
```
-- 播放声音
  jass.StartSound(sound)
```

源码: thirdparty/jass/common.lua

##### StopSound

停止声音

签名: jass.StopSound(soundHandle:sound,killWhenDone:boolean,fadeOut:boolean)

参数:
- 声音句柄: sound
- 完成时销毁: boolean
- 淡出: boolean

返回: 无

示例:
```
-- 停止声音
  jass.StopSound(sound, true, true)
```

源码: thirdparty/jass/common.lua

##### KillSoundWhenDone

完成时销毁声音

签名: jass.KillSoundWhenDone(soundHandle:sound)

参数:
- 声音句柄: sound

返回: 无

示例:
```
-- 来源: quick\sound\soundex.lua
  ---删除音效
  function SoundEx:Remove()
      jass.KillSoundWhenDone(self.id)
      self = nil
  end
```

源码: thirdparty/jass/common.lua

##### SetMapMusic

设置背景音乐列表

签名: jass.SetMapMusic(musicName:string,random:boolean,index:integer)

参数:
- 音乐名称: string
- 随机: boolean
- 索引: integer

返回: 无

示例:
```
-- 设置地图音乐
  jass.SetMapMusic("Sound\\Music\\mp3Music\\Human1.mp3", false, 0)
```

源码: thirdparty/jass/common.lua

##### ClearMapMusic

清除地图音乐

签名: jass.ClearMapMusic()

返回: 无

示例:
```
-- 清空地图音乐
  jass.ClearMapMusic()
```

源码: thirdparty/jass/common.lua

##### PlayMusic

播放音乐

签名: jass.PlayMusic(musicName:string)

参数:
- 音乐名称: string

返回: 无

示例:
```
-- 播放音乐
  jass.PlayMusic("Sound\\Music\\mp3Music\\Human1.mp3")
```

源码: thirdparty/jass/common.lua

##### PlayMusicEx

播放音乐(扩展)

签名: jass.PlayMusicEx(musicName:string,frommsecs:integer,fadeinmsecs:integer)

参数:
- 音乐名称: string
- 起始毫秒: integer
- 淡入毫秒: integer

返回: 无

示例:
```
-- 播放音乐(扩展)
  jass.PlayMusicEx("Sound\\Music\\mp3Music\\Human1.mp3", 0, 0)
```

源码: thirdparty/jass/common.lua

##### StopMusic

停止音乐

签名: jass.StopMusic(fadeOut:boolean)

参数:
- 淡出: boolean

返回: 无

示例:
```
-- 停止音乐
  jass.StopMusic(true)
```

源码: thirdparty/jass/common.lua

##### ResumeMusic

恢复音乐

签名: jass.ResumeMusic()

返回: 无

示例:
```
-- 恢复音乐
  jass.ResumeMusic()
```

源码: thirdparty/jass/common.lua

##### PlayThematicMusic

播放主题音乐

签名: jass.PlayThematicMusic(musicFileName:string)

参数:
- 音乐文件名: string

返回: 无

示例:
```
-- 播放主题音乐
  jass.PlayThematicMusic("Sound\\Music\\mp3Music\\Human1.mp3")
```

源码: thirdparty/jass/common.lua

##### PlayThematicMusicEx

跳播主题音乐

签名: jass.PlayThematicMusicEx(musicFileName:string,frommsecs:integer)

参数:
- 音乐文件名: string
- 起始毫秒: integer

返回: 无

示例:
```
-- 播放主题音乐(扩展)
  jass.PlayThematicMusicEx("Sound\\Music\\mp3Music\\Human1.mp3", 0, 0)
```

源码: thirdparty/jass/common.lua

##### EndThematicMusic

停止主题音乐[C]

签名: jass.EndThematicMusic()

返回: 无

示例:
```
-- 结束主题音乐
  jass.EndThematicMusic()
```

源码: thirdparty/jass/common.lua

##### SetMusicVolume

设置背景音乐音量

签名: jass.SetMusicVolume(volume:integer)

参数:
- 音量: integer

返回: 无

示例:
```
-- 设置音乐音量
  jass.SetMusicVolume(100)
```

源码: thirdparty/jass/common.lua

##### SetMusicPlayPosition

设置背景音乐播放时间点

签名: jass.SetMusicPlayPosition(millisecs:integer)

参数:
- 毫秒: integer

返回: 无

示例:
```
-- 设置音乐播放位置
  jass.SetMusicPlayPosition(0)
```

源码: thirdparty/jass/common.lua

##### SetThematicMusicPlayPosition

设置主题音乐播放时间点

签名: jass.SetThematicMusicPlayPosition(millisecs:integer)

参数:
- 毫秒: integer

返回: 无

示例:
```
-- 设置主题音乐播放位置
  jass.SetThematicMusicPlayPosition(0)
```

源码: thirdparty/jass/common.lua

##### SetSoundDuration

设置声音持续时间

签名: jass.SetSoundDuration(soundHandle:sound,duration:integer)

参数:
- 声音句柄: sound
- 持续时间: integer

返回: 无

示例:
```
-- 设置声音持续时间
  jass.SetSoundDuration(sound, 1000)
```

源码: thirdparty/jass/common.lua

##### GetSoundDuration

获取声音持续时间

签名: jass.GetSoundDuration(soundHandle:sound) -> integer

参数:
- 声音句柄: sound

返回: integer

示例:
```
-- 获取声音时长
  local duration = jass.GetSoundDuration(sound)
```

源码: thirdparty/jass/common.lua

##### GetSoundFileDuration

获取声音文件持续时间

签名: jass.GetSoundFileDuration(musicFileName:string) -> integer

参数:
- 音乐文件名: string

返回: integer

示例:
```
-- 获取声音文件时长
  local duration = jass.GetSoundFileDuration("Sound\\Ambient\\Ambient.wav")
```

源码: thirdparty/jass/common.lua

##### VolumeGroupSetVolume

设置多通道音量

签名: jass.VolumeGroupSetVolume(vgroup:volumegroup,scale:number)

参数:
- 音量组: volumegroup
- 缩放比例: number

返回: 无

示例:
```
-- 设置音量组音量
  jass.VolumeGroupSetVolume(jass.SOUND_VOLUMEGROUP_UNITMOVEMENT, 1.0)
```

源码: thirdparty/jass/common.lua

##### VolumeGroupReset

重置音量组

签名: jass.VolumeGroupReset()

返回: 无

示例:
```
-- 重置音量组
  jass.VolumeGroupReset()
```

源码: thirdparty/jass/common.lua

##### GetSoundIsPlaying

获取声音是否播放中

签名: jass.GetSoundIsPlaying(soundHandle:sound) -> boolean

参数:
- 声音句柄: sound

返回: boolean

示例:
```
-- 检查声音是否播放
  local playing = jass.GetSoundIsPlaying(sound)
```

源码: thirdparty/jass/common.lua

##### GetSoundIsLoading

获取声音是否加载中

签名: jass.GetSoundIsLoading(soundHandle:sound) -> boolean

参数:
- 声音句柄: sound

返回: boolean

示例:
```
-- 检查声音是否加载
  local loading = jass.GetSoundIsLoading(sound)
```

源码: thirdparty/jass/common.lua

##### RegisterStackedSound

注册堆叠声音

签名: jass.RegisterStackedSound(soundHandle:sound,byPosition:boolean,rectwidth:number,rectheight:number)

参数:
- 声音句柄: sound
- 按位置: boolean
- 矩形宽度: number
- 矩形高度: number

返回: 无

示例:
```
-- 注册堆叠声音
  jass.RegisterStackedSound(sound, true, 10)
```

源码: thirdparty/jass/common.lua

##### UnregisterStackedSound

注销堆叠声音

签名: jass.UnregisterStackedSound(soundHandle:sound,byPosition:boolean,rectwidth:number,rectheight:number)

参数:
- 声音句柄: sound
- 按位置: boolean
- 矩形宽度: number
- 矩形高度: number

返回: 无

示例:
```
-- 取消注册堆叠声音
  jass.UnregisterStackedSound(sound, true, 10)
```

源码: thirdparty/jass/common.lua

##### AddWeatherEffect

新建天气效果

签名: jass.AddWeatherEffect(where:rect,effectID:integer) -> weathereffect

参数:
- 区域: rect
- 特效ID: integer

返回: weathereffect

示例:
```
-- 在区域上添加天气效果(雨)
  local weatherEffect = jass.AddWeatherEffect(rect, s2id("Rdnw"))
```

源码: thirdparty/jass/common.lua

##### RemoveWeatherEffect

移除天气效果

签名: jass.RemoveWeatherEffect(whichEffect:weathereffect)

参数:
- 特效: weathereffect

返回: 无

示例:
```
-- 移除天气效果
  jass.RemoveWeatherEffect(weather)
```

源码: thirdparty/jass/common.lua

##### EnableWeatherEffect

打开/关闭天气效果

签名: jass.EnableWeatherEffect(whichEffect:weathereffect,enable:boolean)

参数:
- 特效: weathereffect
- 是否启用: boolean

返回: 无

示例:
```
-- 来源: game\map_manager.lua
  if weatherEffect then
              jass.EnableWeatherEffect(weatherEffect, true)
          end
```

源码: thirdparty/jass/common.lua

##### TerrainDeformCrater

新建地形变化:弹坑

签名: jass.TerrainDeformCrater(x:number,y:number,radius:number,depth:number,duration:integer,permanent:boolean) -> terraindeformation

参数:
- X坐标: number
- Y坐标: number
- 半径: number
- 深度: number
- 持续时间: integer
- 永久: boolean

返回: terraindeformation

示例:
```
-- 地形变形（弹坑）
  local deform = jass.TerrainDeformCrater(0, 0, 100, 50, 5000, false)
```

源码: thirdparty/jass/common.lua

##### TerrainDeformRipple

新建地形变化:波纹

签名: jass.TerrainDeformRipple(x:number,y:number,radius:number,depth:number,duration:integer,count:integer,spaceWaves:number,timeWaves:number,radiusStartPct:number,limitNeg:boolean) -> terraindeformation

参数:
- X坐标: number
- Y坐标: number
- 半径: number
- 深度: number
- 持续时间: integer
- 数量: integer
- 空间波: number
- 时间波: number
- 半径起始百分比: number
- 限制负值: boolean

返回: terraindeformation

示例:
```
-- 地形变形（波纹）
  local deform = jass.TerrainDeformRipple(0, 0, 100, 50, 5000, 1.0, 1.0, false, false)
```

源码: thirdparty/jass/common.lua

##### TerrainDeformWave

新建地形变化:冲击波

签名: jass.TerrainDeformWave(x:number,y:number,dirX:number,dirY:number,distance:number,speed:number,radius:number,depth:number,trailTime:integer,count:integer) -> terraindeformation

参数:
- X坐标: number
- Y坐标: number
- 方向X: number
- 方向Y: number
- 距离: number
- 速度: number
- 半径: number
- 深度: number
- 拖尾时间: integer
- 数量: integer

返回: terraindeformation

示例:
```
-- 地形变形（波浪）
  local deform = jass.TerrainDeformWave(0, 0, 100, 0, 50, 5000, 1.0, 1.0, false, false)
```

源码: thirdparty/jass/common.lua

##### TerrainDeformRandom

新建地形变化:随机

签名: jass.TerrainDeformRandom(x:number,y:number,radius:number,minDelta:number,maxDelta:number,duration:integer,updateInterval:integer) -> terraindeformation

参数:
- X坐标: number
- Y坐标: number
- 半径: number
- 最小增量: number
- 最大增量: number
- 持续时间: integer
- 更新间隔: integer

返回: terraindeformation

示例:
```
-- 地形变形（随机）
  local deform = jass.TerrainDeformRandom(0, 0, 100, 50, 5000, 1.0, 1.0, false, false)
```

源码: thirdparty/jass/common.lua

##### TerrainDeformStop

停止地形变化

签名: jass.TerrainDeformStop(deformation:terraindeformation,duration:integer)

参数:
- 变形: terraindeformation
- 持续时间: integer

返回: 无

示例:
```
-- 停止地形变形
  jass.TerrainDeformStop(deform, 1000)
```

源码: thirdparty/jass/common.lua

##### TerrainDeformStopAll

停止所有地域变形

签名: jass.TerrainDeformStopAll()

返回: 无

示例:
```
-- 停止所有地形变形
  jass.TerrainDeformStopAll()
```

源码: thirdparty/jass/common.lua

##### AddSpecialEffect

新建特效(创建到坐标)

签名: jass.AddSpecialEffect(modelName:string,x:number,y:number) -> effect

参数:
- 模型名称: string
- X坐标: number
- Y坐标: number

返回: effect

示例:
```
-- 添加特效
  local effect = jass.AddSpecialEffect("Abilities\\Spells\\Human\\ThunderClap\\ThunderClapCaster.mdl", 0.0, 0.0)
```

源码: thirdparty/jass/common.lua

##### AddSpecialEffectLoc

新建特效(创建到点)

签名: jass.AddSpecialEffectLoc(modelName:string,where:location) -> effect

参数:
- 模型名称: string
- 位置: location

返回: effect

示例:
```
-- 在位置添加特效
  local effect = jass.AddSpecialEffectLoc("Abilities\\Spells\\Human\\ThunderClap\\ThunderClapCaster.mdl", location)
```

源码: thirdparty/jass/common.lua

##### AddSpecialEffectTarget

新建特效(创建到单位)

签名: jass.AddSpecialEffectTarget(modelName:string,targetWidget:widget,attachPointName:string) -> effect

参数:
- 模型名称: string
- 目标控件: widget
- 附着点名称: string

返回: effect

示例:
```
-- 在目标上添加特效
  local effect = jass.AddSpecialEffectTarget("Abilities\\Spells\\Human\\ThunderClap\\ThunderClapCaster.mdl", unit, "origin")
```

源码: thirdparty/jass/common.lua

##### DestroyEffect

销毁特效

签名: jass.DestroyEffect(whichEffect:effect)

参数:
- 特效: effect

返回: 无

示例:
```
-- 销毁特效
  jass.DestroyEffect(effect)
```

源码: thirdparty/jass/common.lua

##### AddSpellEffect

添加法术效果

签名: jass.AddSpellEffect(abilityString:string,t:effecttype,x:number,y:number) -> effect

参数:
- 技能字符串: string
- 特效类型: effecttype
- X坐标: number
- Y坐标: number

返回: effect

示例:
```
-- 添加技能特效
  local effect = jass.AddSpellEffect(s2id('AHbz'), jass.EFFECT_TYPE_EFFECT, 0, 0)
```

源码: thirdparty/jass/common.lua

##### AddSpellEffectLoc

添加法术效果(位置)

签名: jass.AddSpellEffectLoc(abilityString:string,t:effecttype,where:location) -> effect

参数:
- 技能字符串: string
- 特效类型: effecttype
- 位置: location

返回: effect

示例:
```
-- 添加技能特效（通过点）
  local effect = jass.AddSpellEffectLoc(s2id('AHbz'), jass.EFFECT_TYPE_EFFECT, loc)
```

源码: thirdparty/jass/common.lua

##### AddSpellEffectById

新建特效(指定技能，创建到坐标)

签名: jass.AddSpellEffectById(abilityId:integer,t:effecttype,x:number,y:number) -> effect

参数:
- 技能ID: integer
- 特效类型: effecttype
- X坐标: number
- Y坐标: number

返回: effect

示例:
```
-- 通过ID添加技能特效
  local effect = jass.AddSpellEffectById(s2id('AHbz'), jass.EFFECT_TYPE_EFFECT, 0, 0)
```

源码: thirdparty/jass/common.lua

##### AddSpellEffectByIdLoc

新建特效(指定技能，创建到点)

签名: jass.AddSpellEffectByIdLoc(abilityId:integer,t:effecttype,where:location) -> effect

参数:
- 技能ID: integer
- 特效类型: effecttype
- 位置: location

返回: effect

示例:
```
-- 通过ID添加技能特效（通过点）
  local effect = jass.AddSpellEffectByIdLoc(s2id('AHbz'), jass.EFFECT_TYPE_EFFECT, loc)
```

源码: thirdparty/jass/common.lua

##### AddSpellEffectTarget

添加法术效果目标

签名: jass.AddSpellEffectTarget(modelName:string,t:effecttype,targetWidget:widget,attachPoint:string) -> effect

参数:
- 模型名称: string
- 特效类型: effecttype
- 目标控件: widget
- 附着点: string

返回: effect

示例:
```
-- 添加技能特效目标
  local effect = jass.AddSpellEffectTarget(s2id('AHbz'), jass.EFFECT_TYPE_EFFECT, u, "origin")
```

源码: thirdparty/jass/common.lua

##### AddSpellEffectTargetById

新建特效(指定技能，创建到单位)

签名: jass.AddSpellEffectTargetById(abilityId:integer,t:effecttype,targetWidget:widget,attachPoint:string) -> effect

参数:
- 技能ID: integer
- 特效类型: effecttype
- 目标控件: widget
- 附着点: string

返回: effect

示例:
```
-- 通过ID添加技能特效目标
  local effect = jass.AddSpellEffectTargetById(s2id('AHbz'), jass.EFFECT_TYPE_EFFECT, u, "origin")
```

源码: thirdparty/jass/common.lua

##### AddLightning

新建闪电效果

签名: jass.AddLightning(codeName:string,checkVisibility:boolean,x1:number,y1:number,x2:number,y2:number) -> lightning

参数:
- 代码名称: string
- 检查可见性: boolean
- X坐标1: number
- Y坐标1: number
- X坐标2: number
- Y坐标2: number

返回: lightning

示例:
```
-- 添加闪电效果
  local ln = jass.AddLightning("CLPB", true, 0, 0, 100, 100)
```

源码: thirdparty/jass/common.lua

##### AddLightningEx

新建闪电效果(指定Z轴)

签名: jass.AddLightningEx(codeName:string,checkVisibility:boolean,x1:number,y1:number,z1:number,x2:number,y2:number,z2:number) -> lightning

参数:
- 代码名称: string
- 检查可见性: boolean
- X坐标1: number
- Y坐标1: number
- Z坐标1: number
- X坐标2: number
- Y坐标2: number
- Z坐标2: number

返回: lightning

示例:
```
-- 添加闪电（扩展）
  local lightning = jass.AddLightningEx("CLPB", true, 0, 0, 0, 100, 100, 100)
```

源码: thirdparty/jass/common.lua

##### DestroyLightning

销毁闪电

签名: jass.DestroyLightning(whichBolt:lightning) -> boolean

参数:
- 闪电效果: lightning

返回: boolean

示例:
```
-- 销毁闪电效果
  jass.DestroyLightning(ln)
```

源码: thirdparty/jass/common.lua

##### MoveLightning

移动闪电

签名: jass.MoveLightning(whichBolt:lightning,checkVisibility:boolean,x1:number,y1:number,x2:number,y2:number) -> boolean

参数:
- 闪电效果: lightning
- 检查可见性: boolean
- X坐标1: number
- Y坐标1: number
- X坐标2: number
- Y坐标2: number

返回: boolean

示例:
```
-- 移动闪电
  jass.MoveLightning(lightning, true, 0, 0, 100, 100)
```

源码: thirdparty/jass/common.lua

##### MoveLightningEx

移动闪电效果(指定坐标)

签名: jass.MoveLightningEx(whichBolt:lightning,checkVisibility:boolean,x1:number,y1:number,z1:number,x2:number,y2:number,z2:number) -> boolean

参数:
- 闪电效果: lightning
- 检查可见性: boolean
- X坐标1: number
- Y坐标1: number
- Z坐标1: number
- X坐标2: number
- Y坐标2: number
- Z坐标2: number

返回: boolean

示例:
```
-- 移动闪电（扩展）
  jass.MoveLightningEx(lightning, true, 0, 0, 0, 100, 100, 100)
```

源码: thirdparty/jass/common.lua

##### GetLightningColorA

获取闪电颜色A

签名: jass.GetLightningColorA(whichBolt:lightning) -> number

参数:
- 闪电效果: lightning

返回: number

示例:
```
-- 获取闪电颜色A
  local a = jass.GetLightningColorA(lightning)
```

源码: thirdparty/jass/common.lua

##### GetLightningColorR

获取闪电颜色R

签名: jass.GetLightningColorR(whichBolt:lightning) -> number

参数:
- 闪电效果: lightning

返回: number

示例:
```
-- 获取闪电颜色R
  local r = jass.GetLightningColorR(lightning)
```

源码: thirdparty/jass/common.lua

##### GetLightningColorG

获取闪电颜色G

签名: jass.GetLightningColorG(whichBolt:lightning) -> number

参数:
- 闪电效果: lightning

返回: number

示例:
```
-- 获取闪电颜色G
  local g = jass.GetLightningColorG(lightning)
```

源码: thirdparty/jass/common.lua

##### GetLightningColorB

获取闪电颜色B

签名: jass.GetLightningColorB(whichBolt:lightning) -> number

参数:
- 闪电效果: lightning

返回: number

示例:
```
-- 获取闪电颜色B
  local b = jass.GetLightningColorB(lightning)
```

源码: thirdparty/jass/common.lua

##### SetLightningColor

设置闪电颜色

签名: jass.SetLightningColor(whichBolt:lightning,r:number,g:number,b:number,a:number) -> boolean

参数:
- 闪电效果: lightning
- 红色值: number
- 绿色值: number
- 蓝色值: number
- 透明度: number

返回: boolean

示例:
```
-- 设置闪电颜色
  jass.SetLightningColor(lightning, 1.0, 1.0, 1.0, 1.0)
```

源码: thirdparty/jass/common.lua

##### GetAbilityEffect

获取技能效果

签名: jass.GetAbilityEffect(abilityString:string,t:effecttype,index:integer) -> string

参数:
- 技能字符串: string
- 特效类型: effecttype
- 索引: integer

返回: string

示例:
```
-- 获取技能特效
  local effect = jass.GetAbilityEffect(abilityId, jass.EFFECT_TYPE_EFFECT, 0)
```

源码: thirdparty/jass/common.lua

##### GetAbilityEffectById

获取技能效果(按ID)

签名: jass.GetAbilityEffectById(abilityId:integer,t:effecttype,index:integer) -> string

参数:
- 技能ID: integer
- 特效类型: effecttype
- 索引: integer

返回: string

示例:
```
-- 通过ID获取技能特效
  local effect = jass.GetAbilityEffectById(abilityId, jass.EFFECT_TYPE_EFFECT, 0)
```

源码: thirdparty/jass/common.lua

##### GetAbilitySound

获取技能声音

签名: jass.GetAbilitySound(abilityString:string,t:soundtype) -> string

参数:
- 技能字符串: string
- 声音类型: soundtype

返回: string

示例:
```
-- 获取技能声音
  local sound = jass.GetAbilitySound(abilityId, jass.SOUND_TYPE_EFFECT)
```

源码: thirdparty/jass/common.lua

##### GetAbilitySoundById

获取技能声音(按ID)

签名: jass.GetAbilitySoundById(abilityId:integer,t:soundtype) -> string

参数:
- 技能ID: integer
- 声音类型: soundtype

返回: string

示例:
```
-- 通过ID获取技能声音
  local sound = jass.GetAbilitySoundById(abilityId, jass.SOUND_TYPE_EFFECT)
```

源码: thirdparty/jass/common.lua

##### GetTerrainCliffLevel

地形悬崖高度(指定坐标)

签名: jass.GetTerrainCliffLevel(x:number,y:number) -> integer

参数:
- X坐标: number
- Y坐标: number

返回: integer

示例:
```
-- 获取地形悬崖等级
  local level = jass.GetTerrainCliffLevel(0, 0)
```

源码: thirdparty/jass/common.lua

##### SetWaterBaseColor

设置水颜色

签名: jass.SetWaterBaseColor(red:integer,green:integer,blue:integer,alpha:integer)

参数:
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 设置水面基础颜色
  jass.SetWaterBaseColor(100, 150, 200, 255)
```

源码: thirdparty/jass/common.lua

##### SetWaterDeforms

设置 水变形 开/关

签名: jass.SetWaterDeforms(val:boolean)

参数:
- 值: boolean

返回: 无

示例:
```
-- 设置水面变形
  jass.SetWaterDeforms(true)
```

源码: thirdparty/jass/common.lua

##### GetTerrainType

指定坐标地形

签名: jass.GetTerrainType(x:number,y:number) -> integer

参数:
- X坐标: number
- Y坐标: number

返回: integer

示例:
```
-- 获取地形类型
  local terrainType = jass.GetTerrainType(0, 0)
```

源码: thirdparty/jass/common.lua

##### GetTerrainVariance

地形样式(指定坐标)

签名: jass.GetTerrainVariance(x:number,y:number) -> integer

参数:
- X坐标: number
- Y坐标: number

返回: integer

示例:
```
-- 获取地形变化
  local variance = jass.GetTerrainVariance(0, 0)
```

源码: thirdparty/jass/common.lua

##### SetTerrainType

改变地形类型(指定坐标)

签名: jass.SetTerrainType(x:number,y:number,terrainType:integer,variation:integer,area:integer,shape:integer)

参数:
- X坐标: number
- Y坐标: number
- 地形类型: integer
- 变化: integer
- 区域: integer
- 形状: integer

返回: 无

示例:
```
-- 设置地形类型
  jass.SetTerrainType(0, 0, s2id('Ldrt'), 1, 1, 1)
```

源码: thirdparty/jass/common.lua

##### IsTerrainPathable

地形通行状态关闭(指定坐标)

签名: jass.IsTerrainPathable(x:number,y:number,t:pathingtype) -> boolean

参数:
- X坐标: number
- Y坐标: number
- 通行类型: pathingtype

返回: boolean

示例:
```
-- 检查地形是否可通行
  local pathable = jass.IsTerrainPathable(0, 0, jass.PATHING_TYPE_WALKABILITY)
```

源码: thirdparty/jass/common.lua

##### SetTerrainPathable

设置地形通行状态(指定坐标)

签名: jass.SetTerrainPathable(x:number,y:number,t:pathingtype,flag:boolean)

参数:
- X坐标: number
- Y坐标: number
- 通行类型: pathingtype
- 标志: boolean

返回: 无

示例:
```
-- 设置地形可通行
  jass.SetTerrainPathable(0, 0, jass.PATHING_TYPE_WALKABILITY, true)
```

源码: thirdparty/jass/common.lua

##### CreateImage

新建图像

签名: jass.CreateImage(file:string,sizeX:number,sizeY:number,sizeZ:number,posX:number,posY:number,posZ:number,originX:number,originY:number,originZ:number,imageType:integer) -> image

参数:
- 文件: string
- 尺寸X: number
- 尺寸Y: number
- 尺寸Z: number
- 位置X: number
- 位置Y: number
- 位置Z: number
- 原点X: number
- 原点Y: number
- 原点Z: number
- 图像类型: integer

返回: image

示例:
```
-- 创建图像
  local img = jass.CreateImage("BTNFootman.blp", 64, 64, 0, 0, 0, 0, 0, 0, 0, true)
```

源码: thirdparty/jass/common.lua

##### DestroyImage

删除图像

签名: jass.DestroyImage(whichImage:image)

参数:
- 图像: image

返回: 无

示例:
```
-- 销毁图像
  jass.DestroyImage(img)
```

源码: thirdparty/jass/common.lua

##### ShowImage

显示/隐藏

签名: jass.ShowImage(whichImage:image,flag:boolean)

参数:
- 图像: image
- 标志: boolean

返回: 无

示例:
```
-- 显示图像
  jass.ShowImage(img, true)
```

源码: thirdparty/jass/common.lua

##### SetImageConstantHeight

改变图像高度

签名: jass.SetImageConstantHeight(whichImage:image,flag:boolean,height:number)

参数:
- 图像: image
- 标志: boolean
- 高度: number

返回: 无

示例:
```
-- 设置图像恒定高度
  jass.SetImageConstantHeight(image, true, 100)
```

源码: thirdparty/jass/common.lua

##### SetImagePosition

改变图像位置(指定坐标)

签名: jass.SetImagePosition(whichImage:image,x:number,y:number,z:number)

参数:
- 图像: image
- X坐标: number
- Y坐标: number
- Z坐标: number

返回: 无

示例:
```
-- 设置图像位置
  jass.SetImagePosition(img, 100, 200, 0)
```

源码: thirdparty/jass/common.lua

##### SetImageColor

改变图像颜色

签名: jass.SetImageColor(whichImage:image,red:integer,green:integer,blue:integer,alpha:integer)

参数:
- 图像: image
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer

返回: 无

示例:
```
-- 设置图像颜色
  jass.SetImageColor(image, 255, 255, 255, 255)
```

源码: thirdparty/jass/common.lua

##### SetImageRender

改变图像着色状态

签名: jass.SetImageRender(whichImage:image,flag:boolean)

参数:
- 图像: image
- 标志: boolean

返回: 无

示例:
```
-- 设置图像渲染
  jass.SetImageRender(image, true)
```

源码: thirdparty/jass/common.lua

##### SetImageRenderAlways

改变图像永久着色状态

签名: jass.SetImageRenderAlways(whichImage:image,flag:boolean)

参数:
- 图像: image
- 标志: boolean

返回: 无

示例:
```
-- 设置图像始终渲染
  jass.SetImageRenderAlways(image, true)
```

源码: thirdparty/jass/common.lua

##### SetImageAboveWater

改变图像水上状态

签名: jass.SetImageAboveWater(whichImage:image,flag:boolean,useWaterAlpha:boolean)

参数:
- 图像: image
- 标志: boolean
- 使用水透明度: boolean

返回: 无

示例:
```
-- 设置图像在水面上
  jass.SetImageAboveWater(image, true, true)
```

源码: thirdparty/jass/common.lua

##### SetImageType

改变图像类型

签名: jass.SetImageType(whichImage:image,imageType:integer)

参数:
- 图像: image
- 图像类型: integer

返回: 无

示例:
```
-- 设置图像类型
  jass.SetImageType(image, jass.IMAGE_TYPE_SELECTION)
```

源码: thirdparty/jass/common.lua

##### CreateUbersplat

新建地面纹理变化

签名: jass.CreateUbersplat(x:number,y:number,name:string,red:integer,green:integer,blue:integer,alpha:integer,forcePaused:boolean,noBirthTime:boolean) -> ubersplat

参数:
- X坐标: number
- Y坐标: number
- 名称: string
- 红色值: integer
- 绿色值: integer
- 蓝色值: integer
- 透明度: integer
- 强制暂停: boolean
- 无出生时间: boolean

返回: ubersplat

示例:
```
-- 创建地面纹理
  local uber = jass.CreateUbersplat(0, 0, "DIRT", 255, 255, 255, 255, true, false, false)
```

源码: thirdparty/jass/common.lua

##### DestroyUbersplat

删除地面纹理

签名: jass.DestroyUbersplat(whichSplat:ubersplat)

参数:
- 地面纹理: ubersplat

返回: 无

示例:
```
-- 销毁地面纹理
  jass.DestroyUbersplat(uber)
```

源码: thirdparty/jass/common.lua

##### ResetUbersplat

重置地面纹理

签名: jass.ResetUbersplat(whichSplat:ubersplat)

参数:
- 地面纹理: ubersplat

返回: 无

示例:
```
-- 重置地面纹理
  jass.ResetUbersplat(uber)
```

源码: thirdparty/jass/common.lua

##### FinishUbersplat

完成地面纹理

签名: jass.FinishUbersplat(whichSplat:ubersplat)

参数:
- 地面纹理: ubersplat

返回: 无

示例:
```
-- 完成地面纹理
  jass.FinishUbersplat(uber)
```

源码: thirdparty/jass/common.lua

##### ShowUbersplat

显示/隐藏 地面纹理变化

签名: jass.ShowUbersplat(whichSplat:ubersplat,flag:boolean)

参数:
- 地面纹理: ubersplat
- 标志: boolean

返回: 无

示例:
```
-- 显示地面纹理
  jass.ShowUbersplat(uber, true)
```

源码: thirdparty/jass/common.lua

##### SetUbersplatRender

改变地面纹理着色状态

签名: jass.SetUbersplatRender(whichSplat:ubersplat,flag:boolean)

参数:
- 地面纹理: ubersplat
- 标志: boolean

返回: 无

示例:
```
-- 设置地面纹理渲染
  jass.SetUbersplatRender(uber, true)
```

源码: thirdparty/jass/common.lua

##### SetUbersplatRenderAlways

改变地面纹理永久着色状态

签名: jass.SetUbersplatRenderAlways(whichSplat:ubersplat,flag:boolean)

参数:
- 地面纹理: ubersplat
- 标志: boolean

返回: 无

示例:
```
-- 设置地面纹理永久渲染
  jass.SetUbersplatRenderAlways(uber, true)
```

源码: thirdparty/jass/common.lua

##### SetBlight

创建/删除荒芜地表(圆范围)(指定坐标)

签名: jass.SetBlight(whichPlayer:player,x:number,y:number,radius:number,addBlight:boolean)

参数:
- 玩家: player
- X坐标: number
- Y坐标: number
- 半径: number
- 添加荒芜: boolean

返回: 无

示例:
```
-- 设置荒芜
  jass.SetBlight(p, 0, 0, 500, true)
```

源码: thirdparty/jass/common.lua

##### SetBlightRect

创建/删除荒芜地表(矩形区域)

签名: jass.SetBlightRect(whichPlayer:player,r:rect,addBlight:boolean)

参数:
- 玩家: player
- 区域: rect
- 添加荒芜: boolean

返回: 无

示例:
```
-- 设置荒芜矩形
  jass.SetBlightRect(p, r, true)
```

源码: thirdparty/jass/common.lua

##### SetBlightPoint

设置荒芜点

签名: jass.SetBlightPoint(whichPlayer:player,x:number,y:number,addBlight:boolean)

参数:
- 玩家: player
- X坐标: number
- Y坐标: number
- 添加荒芜: boolean

返回: 无

示例:
```
-- 设置荒芜点
  jass.SetBlightPoint(p, 0, 0, true)
```

源码: thirdparty/jass/common.lua

##### SetBlightLoc

设置荒芜位置

签名: jass.SetBlightLoc(whichPlayer:player,whichLocation:location,radius:number,addBlight:boolean)

参数:
- 玩家: player
- 位置: location
- 半径: number
- 添加荒芜: boolean

返回: 无

示例:
```
-- 设置荒芜位置
  jass.SetBlightLoc(p, loc, true)
```

源码: thirdparty/jass/common.lua

##### CreateBlightedGoldmine

新建不死族金矿

签名: jass.CreateBlightedGoldmine(id:player,x:number,y:number,face:number) -> unit

参数:
- ID: player
- X坐标: number
- Y坐标: number
- 朝向: number

返回: unit

示例:
```
-- 创建荒芜金矿
  local mine = jass.CreateBlightedGoldmine(p, 0, 0, 0)
```

源码: thirdparty/jass/common.lua

##### IsPointBlighted

坐标点被荒芜地表覆盖

签名: jass.IsPointBlighted(x:number,y:number) -> boolean

参数:
- X坐标: number
- Y坐标: number

返回: boolean

示例:
```
-- 检查点是否荒芜
  local blighted = jass.IsPointBlighted(0, 0)
```

源码: thirdparty/jass/common.lua

##### SetDoodadAnimation

播放圆范围内地形装饰物动画

签名: jass.SetDoodadAnimation(x:number,y:number,radius:number,doodadID:integer,nearestOnly:boolean,animName:string,animRandom:boolean)

参数:
- X坐标: number
- Y坐标: number
- 半径: number
- 装饰物ID: integer
- 仅最近: boolean
- 动画名称: string
- 动画随机: boolean

返回: 无

示例:
```
-- 设置装饰物动画
  jass.SetDoodadAnimation(0, 0, 500, s2id('DTrp'), false, "stand", false)
```

源码: thirdparty/jass/common.lua

##### SetDoodadAnimationRect

播放矩形区域内地形装饰物动画

签名: jass.SetDoodadAnimationRect(r:rect,doodadID:integer,animName:string,animRandom:boolean)

参数:
- 区域: rect
- 装饰物ID: integer
- 动画名称: string
- 动画随机: boolean

返回: 无

示例:
```
-- 设置装饰物动画矩形
  jass.SetDoodadAnimationRect(r, s2id('DTrp'), "stand", false)
```

源码: thirdparty/jass/common.lua

##### StartMeleeAI

启动对战 AI

签名: jass.StartMeleeAI(num:player,script:string)

参数:
- 玩家: player
- 脚本: string

返回: 无

示例:
```
-- 启动近战AI
  jass.StartMeleeAI(0, "Scripts\\MeleeAI.ai")
```

源码: thirdparty/jass/common.lua

##### StartCampaignAI

启动战役 AI

签名: jass.StartCampaignAI(num:player,script:string)

参数:
- 玩家: player
- 脚本: string

返回: 无

示例:
```
-- 启动战役AI
  jass.StartCampaignAI(0, "Scripts\\CampaignAI.ai")
```

源码: thirdparty/jass/common.lua

##### CommandAI

发送 AI 命令

签名: jass.CommandAI(num:player,command:integer,data:integer)

参数:
- 玩家: player
- 命令: integer
- 数据: integer

返回: 无

示例:
```
-- 命令AI
  jass.CommandAI(p, 0, 0)
```

源码: thirdparty/jass/common.lua

##### PauseCompAI

暂停/恢复 AI脚本运行

签名: jass.PauseCompAI(p:player,pause:boolean)

参数:
- 玩家: player
- 是否暂停: boolean

返回: 无

示例:
```
-- 暂停电脑AI
  jass.PauseCompAI(p, true)
```

源码: thirdparty/jass/common.lua

##### GetAIDifficulty

对战 AI

签名: jass.GetAIDifficulty(num:player) -> aidifficulty

参数:
- 玩家: player

返回: aidifficulty

示例:
```
-- 获取AI难度
  local diff = jass.GetAIDifficulty(p)
```

源码: thirdparty/jass/common.lua

##### RemoveGuardPosition

忽略单位的警戒点

签名: jass.RemoveGuardPosition(hUnit:unit)

参数:
- 单位: unit

返回: 无

示例:
```
-- 移除守卫位置
  jass.RemoveGuardPosition(u)
```

源码: thirdparty/jass/common.lua

##### RecycleGuardPosition

恢复指定单位的警戒点

签名: jass.RecycleGuardPosition(hUnit:unit)

参数:
- 单位: unit

返回: 无

示例:
```
-- 回收守卫位置
  jass.RecycleGuardPosition(u)
```

源码: thirdparty/jass/common.lua

##### RemoveAllGuardPositions

忽略所有单位的警戒点

签名: jass.RemoveAllGuardPositions(num:player)

参数:
- 玩家: player

返回: 无

示例:
```
-- 移除所有守卫位置
  jass.RemoveAllGuardPositions(p)
```

源码: thirdparty/jass/common.lua

##### Cheat

Cheat标签

签名: jass.Cheat(cheatStr:string)

参数:
- 作弊字符串: string

返回: 无

示例:
```
-- 作弊
  jass.Cheat("greedisgood 1000")
```

源码: thirdparty/jass/common.lua

##### IsNoVictoryCheat

无法胜利

签名: jass.IsNoVictoryCheat() -> boolean

返回: boolean

示例:
```
-- 检查是否无胜利作弊
  local noVictory = jass.IsNoVictoryCheat()
```

源码: thirdparty/jass/common.lua

##### IsNoDefeatCheat

无法失败

签名: jass.IsNoDefeatCheat() -> boolean

返回: boolean

示例:
```
-- 检查是否无失败作弊
  local noDefeat = jass.IsNoDefeatCheat()
```

源码: thirdparty/jass/common.lua

##### Preload

预读文件

签名: jass.Preload(filename:string)

参数:
- 文件名: string

返回: 无

示例:
```
-- 预加载文件
  jass.Preload("war3mapImported\\model.mdl")
```

源码: thirdparty/jass/common.lua

##### PreloadEnd

开始预读

签名: jass.PreloadEnd(timeout:number)

参数:
- 超时: number

返回: 无

示例:
```
-- 预加载结束
  jass.PreloadEnd(0)
```

源码: thirdparty/jass/common.lua

##### PreloadStart

开始预读

签名: jass.PreloadStart()

返回: 无

示例:
```
-- 预加载开始
  jass.PreloadStart()
```

源码: thirdparty/jass/common.lua

##### PreloadRefresh

预读刷新

签名: jass.PreloadRefresh()

返回: 无

示例:
```
-- 预加载刷新
  jass.PreloadRefresh()
```

源码: thirdparty/jass/common.lua

##### PreloadEndEx

预读结束(扩展)

签名: jass.PreloadEndEx()

返回: 无

示例:
```
-- 预加载结束（扩展）
  jass.PreloadEndEx(0)
```

源码: thirdparty/jass/common.lua

##### PreloadGenClear

预读生成清除

签名: jass.PreloadGenClear()

返回: 无

示例:
```
-- 预加载生成清空
  jass.PreloadGenClear()
```

源码: thirdparty/jass/common.lua

##### PreloadGenStart

预读生成开始

签名: jass.PreloadGenStart()

返回: 无

示例:
```
-- 预加载生成开始
  jass.PreloadGenStart()
```

源码: thirdparty/jass/common.lua

##### PreloadGenEnd

预读生成结束

签名: jass.PreloadGenEnd(filename:string)

参数:
- 文件名: string

返回: 无

示例:
```
-- 预加载生成结束
  local filename = jass.PreloadGenEnd()
```

源码: thirdparty/jass/common.lua

##### Preloader

预读一批文件

签名: jass.Preloader(filename:string)

参数:
- 文件名: string

返回: 无

示例:
```
-- 预加载器
  jass.Preloader("war3mapImported\\preload.pld")
```

源码: thirdparty/jass/common.lua

