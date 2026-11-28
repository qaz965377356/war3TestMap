---
name: "jass_player_natives"
description: "提供 War3 JASS 玩家、玩家组、联盟、玩家状态相关原生函数与常量参考。当用户需要直接操作玩家/玩家组、联盟关系、玩家状态时调用。"
---

# JASS 玩家与玩家组原生 API

本 Skill 基于 `thirdparty/jass/common.lua`，整理 JASS 原生 API 中与本模块相关的类型、常量与函数。

> **注意**：框架 API 优先级为 `xmapi` > `lapi` > `jass`。仅在高级封装不满足需求时，才直接调用 JASS 原生函数。

## 相关类型

- `player` - 玩家类型
- `force` - 玩家组类型
- `race` - 种族类型
- `alliancetype` - 联盟类型
- `racepreference` - 种族偏好类型
- `playerstate` - 玩家状态类型
- `playerscore` - 玩家得分类型
- `playergameresult` - 玩家游戏结果类型
- `playerevent` - 玩家事件类型
- `playerunitevent` - 玩家单位事件类型
- `playerslotstate` - 玩家槽位状态类型
- `playercolor` - 玩家颜色类型

## 常用 API

| 名称 | 签名 / 类型 | 说明 |
|------|----------|------|
| `ALLIANCE_HELP_REQUEST` | `alliancetype` | _ConvertAllianceType(1) |
| `ALLIANCE_HELP_RESPONSE` | `alliancetype` | _ConvertAllianceType(2) |
| `ALLIANCE_PASSIVE` | `alliancetype` | _ConvertAllianceType(0) |
| `ALLIANCE_RESCUABLE` | `alliancetype` | _ConvertAllianceType(8) |
| `ALLIANCE_SHARED_ADVANCED_CONTROL` | `alliancetype` | _ConvertAllianceType(7) |
| `ALLIANCE_SHARED_CONTROL` | `alliancetype` | _ConvertAllianceType(6) |
| `ALLIANCE_SHARED_SPELLS` | `alliancetype` | _ConvertAllianceType(4) |
| `ALLIANCE_SHARED_VISION` | `alliancetype` | _ConvertAllianceType(5) |
| `ALLIANCE_SHARED_VISION_FORCED` | `alliancetype` | _ConvertAllianceType(9) |
| `ALLIANCE_SHARED_XP` | `alliancetype` | _ConvertAllianceType(3) |
| `ConvertAllianceType` | `fun(i:integer):alliancetype` | 转换联盟类型 |
| `ConvertPlayerColor` | `fun(i:integer):playercolor` | 转换玩家颜色 |
| `ConvertPlayerEvent` | `fun(i:integer):playerevent` | 转换玩家事件 |
| `ConvertPlayerGameResult` | `fun(i:integer):playergameresult` | 转换玩家游戏结果 |
| `ConvertPlayerScore` | `fun(i:integer):playerscore` | 转换玩家分数 |
| `ConvertPlayerSlotState` | `fun(i:integer):playerslotstate` | 转换玩家槽状态 |
| `ConvertPlayerState` | `fun(i:integer):playerstate` | 转换玩家状态 |
| `ConvertPlayerUnitEvent` | `fun(i:integer):playerunitevent` | 转换玩家单位事件 |
| `ConvertRace` | `fun(i:integer):race` | 转换种族 |
| `ConvertRacePref` | `fun(i:integer):racepreference` | 转换种族偏好 |
| `ForceAddPlayer` | `fun(whichForce:force,whichPlayer:player)` | 添加玩家 |
| `ForceCampaignSelectScreen` | `fun()` | 强制战役选择屏幕 |
| `ForceCinematicSubtitles` | `fun(flag:boolean)` | 强制电影字幕 |
| `ForceClear` | `fun(whichForce:force)` | 清除玩家 |
| `ForceEnumAllies` | `fun(whichForce:force,whichPlayer:player,filter:boolexpr)` | 玩家组选取盟友 |
| `ForceEnumEnemies` | `fun(whichForce:force,whichPlayer:player,filter:boolexpr)` | 玩家组选取敌人 |
| `ForceEnumPlayers` | `fun(whichForce:force,filter:boolexpr?)` | 玩家组选取玩家 |
| `ForceEnumPlayersCounted` | `fun(whichForce:force,filter:boolexpr,countLimit:integer)` | 玩家组选取玩家(限制数量) |
| `ForcePlayerStartLocation` | `fun(whichPlayer:player,startLocIndex:integer)` | 强制设置玩家起始位置 |
| `ForceQuestDialogUpdate` | `fun()` | 强制任务对话框更新 |
| `ForceRemovePlayer` | `fun(whichForce:force,whichPlayer:player)` | 移除玩家 |
| `ForceUICancel` | `fun()` | 强制UI取消 |
| `ForceUIKey` | `fun(key:string)` | 强制UI按键 |
| `GetLocalPlayer` | `fun():player` | 本地玩家 |
| `GetPlayerAlliance` | `fun(sourcePlayer:player,otherPlayer:player,whichAllianceSetting:alliancetype):boolean` | 玩家与玩家结盟 |
| `GetPlayerColor` | `fun(whichPlayer:player):playercolor` | 玩家的颜色 |
| `GetPlayerController` | `fun(whichPlayer:player):mapcontrol` | 玩家控制者 |
| `GetPlayerHandicap` | `fun(whichPlayer:player):number` | 获取玩家障碍 |
| `GetPlayerHandicapXP` | `fun(whichPlayer:player):number` | 获取玩家经验障碍 |
| `GetPlayerId` | `fun(whichPlayer:player):integer` | 玩家ID - 1 |
| `GetPlayerName` | `fun(whichPlayer:player):string` | 玩家名字 |
| `GetPlayerRace` | `fun(whichPlayer:player):race` | 玩家的种族 |
| `GetPlayers` | `fun():integer` | 玩家数量 |
| `GetPlayerScore` | `fun(whichPlayer:player,whichPlayerScore:playerscore):integer` | 获得玩家得分 |
| `GetPlayerSelectable` | `fun(whichPlayer:player):boolean` | 玩家是否可选 |
| `GetPlayerSlotState` | `fun(whichPlayer:player):playerslotstate` | 玩家游戏属性 |
| `GetPlayerStartLocation` | `fun(whichPlayer:player):integer` | 获取玩家起始位置 |
| `GetPlayerState` | `fun(whichPlayer:player,whichPlayerState:playerstate):integer` | 获得玩家属性 |
| `GetPlayerStructureCount` | `fun(whichPlayer:player,includeIncomplete:boolean):integer` | 获得建筑数量 |
| `GetPlayerTaxRate` | `fun(sourcePlayer:player,otherPlayer:player,whichResource:playerstate):integer` | 玩家税率 |
| `GetPlayerTeam` | `fun(whichPlayer:player):integer` | 玩家在的队伍 |
| `GetPlayerTechCount` | `fun(whichPlayer:player,techid:integer,specificonly:boolean):integer` | 获取玩家科技数量 |
| `GetPlayerTechMaxAllowed` | `fun(whichPlayer:player,techid:integer):integer` | 获取玩家科技最大允许 |
| `GetPlayerTechResearched` | `fun(whichPlayer:player,techid:integer,specificonly:boolean):boolean` | 获取玩家科技已研究 |
| `GetPlayerTypedUnitCount` | `fun(whichPlayer:player,unitName:string,includeIncomplete:boolean,includeUpgrades:boolean):integer` | 获取玩家指定类型单位数量 |
| `GetPlayerUnitCount` | `fun(whichPlayer:player,includeIncomplete:boolean):integer` | 单位数量 |
| `Player` | `fun(number:integer):player` | 获取玩家 |
| `PLAYER_COLOR_AQUA` | `playercolor` | _ConvertPlayerColor(10) |
| `PLAYER_COLOR_BLUE` | `playercolor` | _ConvertPlayerColor(1) |
| `PLAYER_COLOR_BROWN` | `playercolor` | _ConvertPlayerColor(11) |
| `PLAYER_COLOR_COAL` | `playercolor` | _ConvertPlayerColor(20) |
| `PLAYER_COLOR_CYAN` | `playercolor` | _ConvertPlayerColor(2) |
| `PLAYER_COLOR_EMERALD` | `playercolor` | _ConvertPlayerColor(22) |
| `PLAYER_COLOR_GREEN` | `playercolor` | _ConvertPlayerColor(6) |
| `PLAYER_COLOR_LAVENDER` | `playercolor` | _ConvertPlayerColor(19) |
| `PLAYER_COLOR_LIGHT_BLUE` | `playercolor` | _ConvertPlayerColor(9) |
| `PLAYER_COLOR_LIGHT_GRAY` | `playercolor` | _ConvertPlayerColor(8) |
| `PLAYER_COLOR_MAROON` | `playercolor` | _ConvertPlayerColor(12) |
| `PLAYER_COLOR_MINT` | `playercolor` | _ConvertPlayerColor(18) |
| `PLAYER_COLOR_NAVY` | `playercolor` | _ConvertPlayerColor(13) |
| `PLAYER_COLOR_ORANGE` | `playercolor` | _ConvertPlayerColor(5) |
| `PLAYER_COLOR_PEACH` | `playercolor` | _ConvertPlayerColor(17) |
| `PLAYER_COLOR_PEANUT` | `playercolor` | _ConvertPlayerColor(23) |
| `PLAYER_COLOR_PINK` | `playercolor` | _ConvertPlayerColor(7) |
| `PLAYER_COLOR_PURPLE` | `playercolor` | _ConvertPlayerColor(3) |
| `PLAYER_COLOR_RED` | `playercolor` | _ConvertPlayerColor(0) |
| `PLAYER_COLOR_SNOW` | `playercolor` | _ConvertPlayerColor(21) |
| `PLAYER_COLOR_TURQUOISE` | `playercolor` | _ConvertPlayerColor(14) |
| `PLAYER_COLOR_VIOLET` | `playercolor` | _ConvertPlayerColor(15) |
| `PLAYER_COLOR_WHEAT` | `playercolor` | _ConvertPlayerColor(16) |
| `PLAYER_COLOR_YELLOW` | `playercolor` | _ConvertPlayerColor(4) |
| `PLAYER_GAME_RESULT_DEFEAT` | `playergameresult` | _ConvertPlayerGameResult(1) |
| `PLAYER_GAME_RESULT_NEUTRAL` | `playergameresult` | _ConvertPlayerGameResult(3) |
| `PLAYER_GAME_RESULT_TIE` | `playergameresult` | _ConvertPlayerGameResult(2) |
| `PLAYER_GAME_RESULT_VICTORY` | `playergameresult` | _ConvertPlayerGameResult(0) |
| `PLAYER_NEUTRAL_AGGRESSIVE` | `integer` | _GetPlayerNeutralAggressive() |
| `PLAYER_NEUTRAL_PASSIVE` | `integer` | _GetPlayerNeutralPassive() |
| `PLAYER_SCORE_FOOD_MAXPROD` | `playerscore` | _ConvertPlayerScore(5) |
| `PLAYER_SCORE_FOOD_MAXUSED` | `playerscore` | _ConvertPlayerScore(6) |
| `PLAYER_SCORE_GOLD_GIVEN` | `playerscore` | _ConvertPlayerScore(14) |
| `PLAYER_SCORE_GOLD_LOST_TAX` | `playerscore` | _ConvertPlayerScore(13) |
| `PLAYER_SCORE_GOLD_LOST_UPKEEP` | `playerscore` | _ConvertPlayerScore(12) |
| `PLAYER_SCORE_GOLD_MINED_TOTAL` | `playerscore` | _ConvertPlayerScore(10) |
| `PLAYER_SCORE_GOLD_MINED_UPKEEP` | `playerscore` | _ConvertPlayerScore(11) |
| `PLAYER_SCORE_GOLD_RECEIVED` | `playerscore` | _ConvertPlayerScore(15) |
| `PLAYER_SCORE_HERO_TOTAL` | `playerscore` | _ConvertPlayerScore(22) |
| `PLAYER_SCORE_HEROES_KILLED` | `playerscore` | _ConvertPlayerScore(7) |
| `PLAYER_SCORE_ITEMS_GAINED` | `playerscore` | _ConvertPlayerScore(8) |
| `PLAYER_SCORE_LUMBER_GIVEN` | `playerscore` | _ConvertPlayerScore(19) |
| `PLAYER_SCORE_LUMBER_LOST_TAX` | `playerscore` | _ConvertPlayerScore(18) |
| `PLAYER_SCORE_LUMBER_LOST_UPKEEP` | `playerscore` | _ConvertPlayerScore(17) |
| `PLAYER_SCORE_LUMBER_RECEIVED` | `playerscore` | _ConvertPlayerScore(20) |
| `PLAYER_SCORE_LUMBER_TOTAL` | `playerscore` | _ConvertPlayerScore(16) |
| `PLAYER_SCORE_MERCS_HIRED` | `playerscore` | _ConvertPlayerScore(9) |
| `PLAYER_SCORE_RESOURCE_TOTAL` | `playerscore` | _ConvertPlayerScore(23) |
| `PLAYER_SCORE_STRUCT_BUILT` | `playerscore` | _ConvertPlayerScore(2) |
| `PLAYER_SCORE_STRUCT_RAZED` | `playerscore` | _ConvertPlayerScore(3) |
| `PLAYER_SCORE_TECH_PERCENT` | `playerscore` | _ConvertPlayerScore(4) |
| `PLAYER_SCORE_TOTAL` | `playerscore` | _ConvertPlayerScore(24) |
| `PLAYER_SCORE_UNIT_TOTAL` | `playerscore` | _ConvertPlayerScore(21) |
| `PLAYER_SCORE_UNITS_KILLED` | `playerscore` | _ConvertPlayerScore(1) |
| `PLAYER_SCORE_UNITS_TRAINED` | `playerscore` | _ConvertPlayerScore(0) |
| `PLAYER_SLOT_STATE_EMPTY` | `playerslotstate` | _ConvertPlayerSlotState(0) |
| `PLAYER_SLOT_STATE_LEFT` | `playerslotstate` | _ConvertPlayerSlotState(2) |
| `PLAYER_SLOT_STATE_PLAYING` | `playerslotstate` | _ConvertPlayerSlotState(1) |
| `PLAYER_STATE_ALLIED_VICTORY` | `playerstate` | _ConvertPlayerState(8) |
| `PLAYER_STATE_FOOD_CAP_CEILING` | `playerstate` | _ConvertPlayerState(6) |
| `PLAYER_STATE_GAME_RESULT` | `playerstate` | _ConvertPlayerState(0) |
| `PLAYER_STATE_GIVES_BOUNTY` | `playerstate` | _ConvertPlayerState(7) |
| `PLAYER_STATE_GOLD_GATHERED` | `playerstate` | _ConvertPlayerState(15) |
| `PLAYER_STATE_GOLD_UPKEEP_RATE` | `playerstate` | _ConvertPlayerState(13) |
| `PLAYER_STATE_LUMBER_GATHERED` | `playerstate` | _ConvertPlayerState(16) |
| `PLAYER_STATE_LUMBER_UPKEEP_RATE` | `playerstate` | _ConvertPlayerState(14) |
| `PLAYER_STATE_NO_CREEP_SLEEP` | `playerstate` | _ConvertPlayerState(25) |
| `PLAYER_STATE_OBSERVER` | `playerstate` | _ConvertPlayerState(11) |
| `PLAYER_STATE_OBSERVER_ON_DEATH` | `playerstate` | _ConvertPlayerState(10) |
| `PLAYER_STATE_PLACED` | `playerstate` | _ConvertPlayerState(9) |
| `PLAYER_STATE_RESOURCE_FOOD_CAP` | `playerstate` | _ConvertPlayerState(4) |
| `PLAYER_STATE_RESOURCE_FOOD_USED` | `playerstate` | _ConvertPlayerState(5) |
| `PLAYER_STATE_RESOURCE_GOLD` | `playerstate` | _ConvertPlayerState(1) |
| `PLAYER_STATE_RESOURCE_HERO_TOKENS` | `playerstate` | _ConvertPlayerState(3) |
| `PLAYER_STATE_RESOURCE_LUMBER` | `playerstate` | _ConvertPlayerState(2) |
| `PLAYER_STATE_UNFOLLOWABLE` | `playerstate` | _ConvertPlayerState(12) |
| `PlayerGetLeaderboard` | `fun(toPlayer:player):leaderboard` | 获取玩家排行榜 |
| `PlayerSetLeaderboard` | `fun(toPlayer:player,lb:leaderboard)` | 设置玩家使用的排行榜 |
| `RACE_DEMON` | `race` | _ConvertRace(5) |
| `RACE_HUMAN` | `race` | _ConvertRace(1) |
| `RACE_NIGHTELF` | `race` | _ConvertRace(4) |
| `RACE_ORC` | `race` | _ConvertRace(2) |
| `RACE_OTHER` | `race` | _ConvertRace(7) |
| `RACE_PREF_DEMON` | `racepreference` | _ConvertRacePref(16) |
| `RACE_PREF_HUMAN` | `racepreference` | _ConvertRacePref(1) |
| `RACE_PREF_NIGHTELF` | `racepreference` | _ConvertRacePref(4) |
| `RACE_PREF_ORC` | `racepreference` | _ConvertRacePref(2) |
| `RACE_PREF_RANDOM` | `racepreference` | _ConvertRacePref(32) |
| `RACE_PREF_UNDEAD` | `racepreference` | _ConvertRacePref(8) |
| `RACE_PREF_USER_SELECTABLE` | `racepreference` | _ConvertRacePref(64) |
| `RACE_UNDEAD` | `race` | _ConvertRace(3) |
| `SetPlayerAbilityAvailable` | `fun(whichPlayer:player,abilid:integer,avail:boolean)` | 允许/禁用 技能 |
| `SetPlayerAlliance` | `fun(sourcePlayer:player,otherPlayer:player,whichAllianceSetting:alliancetype,value:boolean)` | 设置联盟状态(指定项目) |
| `SetPlayerColor` | `fun(whichPlayer:player,color:playercolor)` | 改变玩家颜色 |
| `SetPlayerController` | `fun(whichPlayer:player,controlType:mapcontrol)` | 设置玩家控制者 |
| `SetPlayerHandicap` | `fun(whichPlayer:player,handicap:number)` | 设置生命上限 |
| `SetPlayerHandicapXP` | `fun(whichPlayer:player,handicap:number)` | 设置经验获得率 |
| `SetPlayerName` | `fun(whichPlayer:player,name:string)` | 设置玩家名字 |
| `SetPlayerOnScoreScreen` | `fun(whichPlayer:player,flag:boolean)` | 显示/隐藏计分屏显示 |
| `SetPlayerRacePreference` | `fun(whichPlayer:player,whichRacePreference:racepreference)` | 设置玩家种族偏好 |
| `SetPlayerRaceSelectable` | `fun(whichPlayer:player,value:boolean)` | 设置玩家种族可选 |
| `SetPlayers` | `fun(playercount:integer)` | 设置玩家数量 |
| `SetPlayerStartLocation` | `fun(whichPlayer:player,startLocIndex:integer)` | 设置玩家起始位置 |
| `SetPlayerState` | `fun(whichPlayer:player,whichPlayerState:playerstate,value:integer)` | 设置玩家属性 |
| `SetPlayerTaxRate` | `fun(sourcePlayer:player,otherPlayer:player,whichResource:playerstate,rate:integer)` | 设置税率 |
| `SetPlayerTeam` | `fun(whichPlayer:player,whichTeam:integer)` | 设置玩家队伍 |
| `SetPlayerTechMaxAllowed` | `fun(whichPlayer:player,techid:integer,maximum:integer)` | 设置玩家科技最大允许 |
| `SetPlayerTechResearched` | `fun(whichPlayer:player,techid:integer,setToLevel:integer)` | 设置玩家科技已研究 |
| `SetPlayerUnitsOwner` | `fun(whichPlayer:player,newOwner:integer)` | 设置玩家单位所有者 |

## 使用示例

```lua
-- 直接调用 JASS 原生函数（示例）
local p = JASS.Player(0)
JASS.SetPlayerState(p, JASS.PLAYER_STATE_RESOURCE_GOLD, 1000)
```

