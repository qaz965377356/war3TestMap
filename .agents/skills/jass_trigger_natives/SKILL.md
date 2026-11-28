---
name: "jass_trigger_natives"
description: "提供 War3 JASS 触发器、事件、条件、过滤器、计时器相关原生函数与常量参考。当用户需要直接创建触发器、注册事件、使用布尔表达式或原生计时时调用。"
---

# JASS 触发器与事件原生 API

本 Skill 基于 `thirdparty/jass/common.lua`，整理 JASS 原生 API 中与本模块相关的类型、常量与函数。

> **注意**：框架 API 优先级为 `xmapi` > `lapi` > `jass`。仅在高级封装不满足需求时，才直接调用 JASS 原生函数。

## 相关类型

- `event` - 事件类型
- `trigger` : handle - 触发器类型
- `triggercondition` - 触发器条件类型
- `triggeraction` - 触发器动作类型
- `timer` - 计时器类型
- `boolexpr` - 布尔表达式类型
- `conditionfunc` - 条件函数类型
- `filterfunc` : boolexpr - 过滤函数类型
- `eventid` - 事件ID类型
- `gameevent` - 游戏事件类型
- `playerevent` - 玩家事件类型
- `playerunitevent` - 玩家单位事件类型
- `unitevent` - 单位事件类型
- `limitop` - 限制操作类型
- `widgetevent` - 控件事件类型
- `dialogevent` - 对话框事件类型
- `timerdialog` - 计时器对话框类型

## 常用 API

| 名称 | 签名 / 类型 | 说明 |
|------|----------|------|
| `And` | `fun(operandA:boolexpr,operandB:boolexpr):boolexpr` | 布尔与运算 |
| `Condition` | `fun(func:code):conditionfunc` | 限制条件为 |
| `ConvertDialogEvent` | `fun(i:integer):dialogevent` | 转换对话框事件 |
| `ConvertGameEvent` | `fun(i:integer):gameevent` | 转换游戏事件 |
| `ConvertLimitOp` | `fun(i:integer):limitop` | 转换限制操作符 |
| `ConvertPlayerEvent` | `fun(i:integer):playerevent` | 转换玩家事件 |
| `ConvertPlayerUnitEvent` | `fun(i:integer):playerunitevent` | 转换玩家单位事件 |
| `ConvertUnitEvent` | `fun(i:integer):unitevent` | 转换单位事件 |
| `CreateTimer` | `fun():timer` | 新建计时器 |
| `CreateTimerDialog` | `fun(t:timer):timerdialog` | 新建计时器窗口 |
| `CreateTrigger` | `fun():trigger` | 新建触发 |
| `DestroyTimer` | `fun(whichTimer:timer)` | 删除计时器 |
| `DestroyTimerDialog` | `fun(whichDialog:timerdialog)` | 销毁计时器窗口 |
| `DestroyTrigger` | `fun(whichTrigger:trigger)` | 删除触发器 |
| `EVENT_DIALOG_BUTTON_CLICK` | `dialogevent` | _ConvertDialogEvent(90) |
| `EVENT_DIALOG_CLICK` | `dialogevent` | _ConvertDialogEvent(91) |
| `EVENT_GAME_BUILD_SUBMENU` | `gameevent` | _ConvertGameEvent(10) |
| `EVENT_GAME_CUSTOM_UI_FRAME` | `gameevent` | _ConvertGameEvent(310) |
| `EVENT_GAME_END_LEVEL` | `gameevent` | _ConvertGameEvent(1) |
| `EVENT_GAME_ENTER_REGION` | `gameevent` | _ConvertGameEvent(5) |
| `EVENT_GAME_LEAVE_REGION` | `gameevent` | _ConvertGameEvent(6) |
| `EVENT_GAME_LOADED` | `gameevent` | _ConvertGameEvent(256) |
| `EVENT_GAME_SAVE` | `gameevent` | _ConvertGameEvent(259) |
| `EVENT_GAME_SHOW_SKILL` | `gameevent` | _ConvertGameEvent(9) |
| `EVENT_GAME_STATE_LIMIT` | `gameevent` | _ConvertGameEvent(3) |
| `EVENT_GAME_TIMER_EXPIRED` | `gameevent` | _ConvertGameEvent(4) |
| `EVENT_GAME_TOURNAMENT_FINISH_NOW` | `gameevent` | _ConvertGameEvent(258) |
| `EVENT_GAME_TOURNAMENT_FINISH_SOON` | `gameevent` | _ConvertGameEvent(257) |
| `EVENT_GAME_TRACKABLE_HIT` | `gameevent` | _ConvertGameEvent(7) |
| `EVENT_GAME_TRACKABLE_TRACK` | `gameevent` | _ConvertGameEvent(8) |
| `EVENT_GAME_VARIABLE_LIMIT` | `gameevent` | _ConvertGameEvent(2) |
| `EVENT_GAME_VICTORY` | `gameevent` | _ConvertGameEvent(0) |
| `EVENT_PLAYER_ALLIANCE_CHANGED` | `playerevent` | _ConvertPlayerEvent(12) |
| `EVENT_PLAYER_ARROW_DOWN_DOWN` | `playerevent` | _ConvertPlayerEvent(265) |
| `EVENT_PLAYER_ARROW_DOWN_UP` | `playerevent` | _ConvertPlayerEvent(266) |
| `EVENT_PLAYER_ARROW_LEFT_DOWN` | `playerevent` | _ConvertPlayerEvent(261) |
| `EVENT_PLAYER_ARROW_LEFT_UP` | `playerevent` | _ConvertPlayerEvent(262) |
| `EVENT_PLAYER_ARROW_RIGHT_DOWN` | `playerevent` | _ConvertPlayerEvent(263) |
| `EVENT_PLAYER_ARROW_RIGHT_UP` | `playerevent` | _ConvertPlayerEvent(264) |
| `EVENT_PLAYER_ARROW_UP_DOWN` | `playerevent` | _ConvertPlayerEvent(267) |
| `EVENT_PLAYER_ARROW_UP_UP` | `playerevent` | _ConvertPlayerEvent(268) |
| `EVENT_PLAYER_CHAT` | `playerevent` | _ConvertPlayerEvent(16) |
| `EVENT_PLAYER_DEFEAT` | `playerevent` | _ConvertPlayerEvent(13) |
| `EVENT_PLAYER_END_CINEMATIC` | `playerevent` | _ConvertPlayerEvent(17) |
| `EVENT_PLAYER_HERO_LEVEL` | `playerunitevent` | _ConvertPlayerUnitEvent(41) |
| `EVENT_PLAYER_HERO_REVIVABLE` | `playerunitevent` | _ConvertPlayerUnitEvent(43) |
| `EVENT_PLAYER_HERO_REVIVE_CANCEL` | `playerunitevent` | _ConvertPlayerUnitEvent(45) |
| `EVENT_PLAYER_HERO_REVIVE_FINISH` | `playerunitevent` | _ConvertPlayerUnitEvent(46) |
| `EVENT_PLAYER_HERO_REVIVE_START` | `playerunitevent` | _ConvertPlayerUnitEvent(44) |
| `EVENT_PLAYER_HERO_SKILL` | `playerunitevent` | _ConvertPlayerUnitEvent(42) |
| `EVENT_PLAYER_LEAVE` | `playerevent` | _ConvertPlayerEvent(15) |
| `EVENT_PLAYER_STATE_LIMIT` | `playerevent` | _ConvertPlayerEvent(11) |
| `EVENT_PLAYER_UNIT_ATTACKED` | `playerunitevent` | _ConvertPlayerUnitEvent(18) |
| `EVENT_PLAYER_UNIT_CHANGE_OWNER` | `playerunitevent` | _ConvertPlayerUnitEvent(270) |
| `EVENT_PLAYER_UNIT_CONSTRUCT_CANCEL` | `playerunitevent` | _ConvertPlayerUnitEvent(27) |
| `EVENT_PLAYER_UNIT_CONSTRUCT_FINISH` | `playerunitevent` | _ConvertPlayerUnitEvent(28) |
| `EVENT_PLAYER_UNIT_CONSTRUCT_START` | `playerunitevent` | _ConvertPlayerUnitEvent(26) |
| `EVENT_PLAYER_UNIT_DAMAGED` | `playerunitevent` | _ConvertPlayerUnitEvent(308) |
| `EVENT_PLAYER_UNIT_DAMAGING` | `playerunitevent` | _ConvertPlayerUnitEvent(315) |
| `EVENT_PLAYER_UNIT_DEATH` | `playerunitevent` | _ConvertPlayerUnitEvent(20) |
| `EVENT_PLAYER_UNIT_DECAY` | `playerunitevent` | _ConvertPlayerUnitEvent(21) |
| `EVENT_PLAYER_UNIT_DESELECTED` | `playerunitevent` | _ConvertPlayerUnitEvent(25) |
| `EVENT_PLAYER_UNIT_DETECTED` | `playerunitevent` | _ConvertPlayerUnitEvent(22) |
| `EVENT_PLAYER_UNIT_DROP_ITEM` | `playerunitevent` | _ConvertPlayerUnitEvent(48) |
| `EVENT_PLAYER_UNIT_HIDDEN` | `playerunitevent` | _ConvertPlayerUnitEvent(23) |
| `EVENT_PLAYER_UNIT_ISSUED_ORDER` | `playerunitevent` | _ConvertPlayerUnitEvent(38) |
| `EVENT_PLAYER_UNIT_ISSUED_POINT_ORDER` | `playerunitevent` | _ConvertPlayerUnitEvent(39) |
| `EVENT_PLAYER_UNIT_ISSUED_TARGET_ORDER` | `playerunitevent` | _ConvertPlayerUnitEvent(40) |
| `EVENT_PLAYER_UNIT_ISSUED_UNIT_ORDER` | `playerunitevent` | _ConvertPlayerUnitEvent(40) |
| `EVENT_PLAYER_UNIT_LOADED` | `playerunitevent` | _ConvertPlayerUnitEvent(51) |
| `EVENT_PLAYER_UNIT_PAWN_ITEM` | `playerunitevent` | _ConvertPlayerUnitEvent(277) |
| `EVENT_PLAYER_UNIT_PICKUP_ITEM` | `playerunitevent` | _ConvertPlayerUnitEvent(49) |
| `EVENT_PLAYER_UNIT_RESCUED` | `playerunitevent` | _ConvertPlayerUnitEvent(19) |
| `EVENT_PLAYER_UNIT_RESEARCH_CANCEL` | `playerunitevent` | _ConvertPlayerUnitEvent(36) |
| `EVENT_PLAYER_UNIT_RESEARCH_FINISH` | `playerunitevent` | _ConvertPlayerUnitEvent(37) |
| `EVENT_PLAYER_UNIT_RESEARCH_START` | `playerunitevent` | _ConvertPlayerUnitEvent(35) |
| `EVENT_PLAYER_UNIT_SELECTED` | `playerunitevent` | _ConvertPlayerUnitEvent(24) |
| `EVENT_PLAYER_UNIT_SELL` | `playerunitevent` | _ConvertPlayerUnitEvent(269) |
| `EVENT_PLAYER_UNIT_SELL_ITEM` | `playerunitevent` | _ConvertPlayerUnitEvent(271) |
| `EVENT_PLAYER_UNIT_SPELL_CAST` | `playerunitevent` | _ConvertPlayerUnitEvent(273) |
| `EVENT_PLAYER_UNIT_SPELL_CHANNEL` | `playerunitevent` | _ConvertPlayerUnitEvent(272) |
| `EVENT_PLAYER_UNIT_SPELL_EFFECT` | `playerunitevent` | _ConvertPlayerUnitEvent(274) |
| `EVENT_PLAYER_UNIT_SPELL_ENDCAST` | `playerunitevent` | _ConvertPlayerUnitEvent(276) |
| `EVENT_PLAYER_UNIT_SPELL_FINISH` | `playerunitevent` | _ConvertPlayerUnitEvent(275) |
| `EVENT_PLAYER_UNIT_SUMMON` | `playerunitevent` | _ConvertPlayerUnitEvent(47) |
| `EVENT_PLAYER_UNIT_TRAIN_CANCEL` | `playerunitevent` | _ConvertPlayerUnitEvent(33) |
| `EVENT_PLAYER_UNIT_TRAIN_FINISH` | `playerunitevent` | _ConvertPlayerUnitEvent(34) |
| `EVENT_PLAYER_UNIT_TRAIN_START` | `playerunitevent` | _ConvertPlayerUnitEvent(32) |
| `EVENT_PLAYER_UNIT_UPGRADE_CANCEL` | `playerunitevent` | _ConvertPlayerUnitEvent(30) |
| `EVENT_PLAYER_UNIT_UPGRADE_FINISH` | `playerunitevent` | _ConvertPlayerUnitEvent(31) |
| `EVENT_PLAYER_UNIT_UPGRADE_START` | `playerunitevent` | _ConvertPlayerUnitEvent(29) |
| `EVENT_PLAYER_UNIT_USE_ITEM` | `playerunitevent` | _ConvertPlayerUnitEvent(50) |
| `EVENT_PLAYER_VICTORY` | `playerevent` | _ConvertPlayerEvent(14) |
| `EVENT_UNIT_ACQUIRED_TARGET` | `unitevent` | _ConvertUnitEvent(60) |
| `EVENT_UNIT_ATTACKED` | `unitevent` | _ConvertUnitEvent(62) |
| `EVENT_UNIT_CHANGE_OWNER` | `unitevent` | _ConvertUnitEvent(287) |
| `EVENT_UNIT_CONSTRUCT_CANCEL` | `unitevent` | _ConvertUnitEvent(64) |
| `EVENT_UNIT_CONSTRUCT_FINISH` | `unitevent` | _ConvertUnitEvent(65) |
| `EVENT_UNIT_DAMAGED` | `unitevent` | _ConvertUnitEvent(52) |
| `EVENT_UNIT_DAMAGING` | `unitevent` | _ConvertUnitEvent(314) |
| `EVENT_UNIT_DEATH` | `unitevent` | _ConvertUnitEvent(53) |
| `EVENT_UNIT_DECAY` | `unitevent` | _ConvertUnitEvent(54) |
| `EVENT_UNIT_DESELECTED` | `unitevent` | _ConvertUnitEvent(58) |
| `EVENT_UNIT_DETECTED` | `unitevent` | _ConvertUnitEvent(55) |
| `EVENT_UNIT_DROP_ITEM` | `unitevent` | _ConvertUnitEvent(85) |
| `EVENT_UNIT_HERO_LEVEL` | `unitevent` | _ConvertUnitEvent(78) |
| `EVENT_UNIT_HERO_REVIVABLE` | `unitevent` | _ConvertUnitEvent(80) |
| `EVENT_UNIT_HERO_REVIVE_CANCEL` | `unitevent` | _ConvertUnitEvent(82) |
| `EVENT_UNIT_HERO_REVIVE_FINISH` | `unitevent` | _ConvertUnitEvent(83) |
| `EVENT_UNIT_HERO_REVIVE_START` | `unitevent` | _ConvertUnitEvent(81) |
| `EVENT_UNIT_HERO_SKILL` | `unitevent` | _ConvertUnitEvent(79) |
| `EVENT_UNIT_HIDDEN` | `unitevent` | _ConvertUnitEvent(56) |
| `EVENT_UNIT_ISSUED_ORDER` | `unitevent` | _ConvertUnitEvent(75) |
| `EVENT_UNIT_ISSUED_POINT_ORDER` | `unitevent` | _ConvertUnitEvent(76) |
| `EVENT_UNIT_ISSUED_TARGET_ORDER` | `unitevent` | _ConvertUnitEvent(77) |
| `EVENT_UNIT_LOADED` | `unitevent` | _ConvertUnitEvent(88) |
| `EVENT_UNIT_PAWN_ITEM` | `unitevent` | _ConvertUnitEvent(294) |
| `EVENT_UNIT_PICKUP_ITEM` | `unitevent` | _ConvertUnitEvent(86) |
| `EVENT_UNIT_RESCUED` | `unitevent` | _ConvertUnitEvent(63) |
| `EVENT_UNIT_RESEARCH_CANCEL` | `unitevent` | _ConvertUnitEvent(73) |
| `EVENT_UNIT_RESEARCH_FINISH` | `unitevent` | _ConvertUnitEvent(74) |
| `EVENT_UNIT_RESEARCH_START` | `unitevent` | _ConvertUnitEvent(72) |
| `EVENT_UNIT_SELECTED` | `unitevent` | _ConvertUnitEvent(57) |
| `EVENT_UNIT_SELL` | `unitevent` | _ConvertUnitEvent(286) |
| `EVENT_UNIT_SELL_ITEM` | `unitevent` | _ConvertUnitEvent(288) |
| `EVENT_UNIT_SPELL_CAST` | `unitevent` | _ConvertUnitEvent(290) |
| `EVENT_UNIT_SPELL_CHANNEL` | `unitevent` | _ConvertUnitEvent(289) |
| `EVENT_UNIT_SPELL_EFFECT` | `unitevent` | _ConvertUnitEvent(291) |
| `EVENT_UNIT_SPELL_ENDCAST` | `unitevent` | _ConvertUnitEvent(293) |
| `EVENT_UNIT_SPELL_FINISH` | `unitevent` | _ConvertUnitEvent(292) |
| `EVENT_UNIT_STATE_LIMIT` | `unitevent` | _ConvertUnitEvent(59) |
| `EVENT_UNIT_SUMMON` | `unitevent` | _ConvertUnitEvent(84) |
| `EVENT_UNIT_TARGET_IN_RANGE` | `unitevent` | _ConvertUnitEvent(61) |
| `EVENT_UNIT_TRAIN_CANCEL` | `unitevent` | _ConvertUnitEvent(70) |
| `EVENT_UNIT_TRAIN_FINISH` | `unitevent` | _ConvertUnitEvent(71) |
| `EVENT_UNIT_TRAIN_START` | `unitevent` | _ConvertUnitEvent(69) |
| `EVENT_UNIT_UPGRADE_CANCEL` | `unitevent` | _ConvertUnitEvent(67) |
| `EVENT_UNIT_UPGRADE_FINISH` | `unitevent` | _ConvertUnitEvent(68) |
| `EVENT_UNIT_UPGRADE_START` | `unitevent` | _ConvertUnitEvent(66) |
| `EVENT_UNIT_USE_ITEM` | `unitevent` | _ConvertUnitEvent(87) |
| `EVENT_WIDGET_DEATH` | `widgetevent` | _ConvertWidgetEvent(89) |
| `Filter` | `fun(func:code):filterfunc` | 过滤器 |
| `GetTriggerDestructable` | `fun():destructable` | 获取触发可破坏物 |
| `GetTriggerEvalCount` | `fun(whichTrigger:trigger):integer` | 触发器赋值统计 |
| `GetTriggerEventId` | `fun():eventid` | 获取触发事件ID |
| `GetTriggerExecCount` | `fun(whichTrigger:trigger):integer` | 触发器运行次数统计 |
| `GetTriggeringRegion` | `fun():region` | 触发区域 |
| `GetTriggeringTrackable` | `fun():trackable` | 事件响应 - 触发可追踪物 |
| `GetTriggeringTrigger` | `fun():trigger` | 当前触发器 |
| `GetTriggerPlayer` | `fun():player` | 触发玩家 |
| `GetTriggerUnit` | `fun():unit` | 触发单位 |
| `GetTriggerWidget` | `fun():widget` | 获取触发物件 |
| `Not` | `fun(operand:boolexpr):boolexpr` | 布尔非运算 |
| `NOT_EQUAL` | `limitop` | _ConvertLimitOp(5) |
| `Or` | `fun(operandA:boolexpr,operandB:boolexpr):boolexpr` | 布尔或运算 |
| `OrderId` | `fun(orderIdString:string):integer` | 命令ID(字符串转整数) |
| `OrderId2String` | `fun(orderId:integer):string` | 命令ID转字符串 |
| `TimerDialogDisplay` | `fun(whichDialog:timerdialog,display:boolean)` | 显示/隐藏 计时器窗口(所有玩家) |
| `TimerDialogSetRealTimeRemaining` | `fun(whichDialog:timerdialog,timeRemaining:number)` | 设置计时器窗口剩余时间 |
| `TimerDialogSetSpeed` | `fun(whichDialog:timerdialog,speedMultFactor:number)` | 设置计时器窗口速率 |
| `TimerDialogSetTimeColor` | `fun(whichDialog:timerdialog,red:integer,green:integer,blue:integer,alpha:integer)` | 改变计时器窗口计时颜色 |
| `TimerDialogSetTitle` | `fun(whichDialog:timerdialog,title:string)` | 设置计时器窗口标题 |
| `TimerDialogSetTitleColor` | `fun(whichDialog:timerdialog,red:integer,green:integer,blue:integer,alpha:integer)` | 改变计时器窗口文字颜色 |
| `TimerGetElapsed` | `fun(whichTimer:timer):number` | 计时器经过的时间 |
| `TimerGetRemaining` | `fun(whichTimer:timer):number` | 计时器剩余时间 |
| `TimerGetTimeout` | `fun(whichTimer:timer):number` | 计时器初始的时间 |
| `TimerStart` | `fun(whichTimer:timer,timeout:number,periodic:boolean,handlerFunc:code?)` | 运行计时器 [C] |
| `TriggerAddAction` | `fun(whichTrigger:trigger,actionFunc:code):triggeraction` | 添加触发器动作 |
| `TriggerAddCondition` | `fun(whichTrigger:trigger,condition:boolexpr):triggercondition` | 添加触发器限制条件 |
| `TriggerClearActions` | `fun(whichTrigger:trigger)` | 清空触发器动作 |
| `TriggerClearConditions` | `fun(whichTrigger:trigger)` | 清空触发器条件 |
| `TriggerEvaluate` | `fun(whichTrigger:trigger):boolean` | 触发器条件成立 |
| `TriggerExecute` | `fun(whichTrigger:trigger)` | 运行触发器 (忽略条件) |
| `TriggerExecuteWait` | `fun(whichTrigger:trigger)` | 触发器执行等待 |
| `TriggerRegisterDeathEvent` | `fun(whichTrigger:trigger,whichWidget:widget):event` | 可毁坏物死亡 |
| `TriggerRegisterDialogButtonEvent` | `fun(whichTrigger:trigger,whichButton:button):event` | 对话框按钮被点击 |
| `TriggerRegisterDialogEvent` | `fun(whichTrigger:trigger,whichDialog:dialog):event` | 注册对话框事件 |
| `TriggerRegisterEnterRegion` | `fun(whichTrigger:trigger,whichRegion:region,filter:boolexpr\\|nil):event` | 单位进入不规则区域(指定条件) |
| `TriggerRegisterFilterUnitEvent` | `fun(whichTrigger:trigger,whichUnit:unit,whichEvent:unitevent,filter:boolexpr):event` | 注册过滤单位事件 |
| `TriggerRegisterGameEvent` | `fun(whichTrigger:trigger,whichGameEvent:gameevent):event` | 比赛游戏事件 |
| `TriggerRegisterGameStateEvent` | `fun(whichTrigger:trigger,whichState:gamestate,opcode:limitop,limitval:number):event` | 注册游戏状态事件 |
| `TriggerRegisterLeaveRegion` | `fun(whichTrigger:trigger,whichRegion:region,filter:boolexpr\\|nil):event` | 单位离开不规则区域(指定条件) |
| `TriggerRegisterPlayerAllianceChange` | `fun(whichTrigger:trigger,whichPlayer:player,whichAlliance:alliancetype):event` | 联盟状态改变(特殊) |
| `TriggerRegisterPlayerChatEvent` | `fun(whichTrigger:trigger,whichPlayer:player,chatMessageToDetect:string,exactMatchOnly:boolean):event` | 玩家输入聊天信息 |
| `TriggerRegisterPlayerEvent` | `fun(whichTrigger:trigger,whichPlayer:player,whichPlayerEvent:playerevent):event` | 注册玩家事件 |
| `TriggerRegisterPlayerStateEvent` | `fun(whichTrigger:trigger,whichPlayer:player,whichState:playerstate,opcode:limitop,limitval:number):event` | 属性 |
| `TriggerRegisterPlayerUnitEvent` | `fun(whichTrigger:trigger,whichPlayer:player,whichPlayerUnitEvent:playerunitevent,filter:boolexpr\\|nil):event` | 注册玩家单位事件 |
| `TriggerRegisterTimerEvent` | `fun(whichTrigger:trigger,timeout:number,periodic:boolean):event` | 注册计时器事件 |
| `TriggerRegisterTimerExpireEvent` | `fun(whichTrigger:trigger,t:timer):event` | 注册计时器过期事件 |
| `TriggerRegisterTrackableHitEvent` | `fun(whichTrigger:trigger,t:trackable):event` | 鼠标点击可追踪物 |
| `TriggerRegisterTrackableTrackEvent` | `fun(whichTrigger:trigger,t:trackable):event` | 鼠标移动到追踪对象 |
| `TriggerRegisterUnitEvent` | `fun(whichTrigger:trigger,whichUnit:unit,whichEvent:unitevent):event` | 详细单位的事件 |
| `TriggerRegisterUnitInRange` | `fun(whichTrigger:trigger,whichUnit:unit,range:number,filter:boolexpr):event` | 注册单位范围事件 |
| `TriggerRegisterUnitStateEvent` | `fun(whichTrigger:trigger,whichUnit:unit,whichState:unitstate,opcode:limitop,limitval:number):event` | 注册单位状态事件 |
| `TriggerRegisterVariableEvent` | `fun(whichTrigger:trigger,varName:string,opcode:limitop,limitval:number):event` | 变量的值 |
| `TriggerRemoveAction` | `fun(whichTrigger:trigger,whichAction:triggeraction)` | 移除触发器动作 |
| `TriggerRemoveCondition` | `fun(whichTrigger:trigger,whichCondition:triggercondition)` | 移除触发器条件 |
| `TriggerSleepAction` | `fun(timeout:number)` | 等待 |
| `TriggerSyncReady` | `fun()` | 触发器同步就绪 |
| `TriggerSyncStart` | `fun()` | 触发器同步开始 |
| `TriggerWaitForSound` | `fun(s:sound,offset:number)` | 触发器等待声音 |
| `TriggerWaitOnSleeps` | `fun(whichTrigger:trigger,flag:boolean)` | 触发器等待睡眠 |

## 使用示例

```lua
-- 直接调用 JASS 原生函数（示例）
local t = JASS.CreateTrigger()
JASS.TriggerRegisterTimerEvent(t, 1.0, true)
JASS.TriggerAddAction(t, function() print('tick') end)
```

