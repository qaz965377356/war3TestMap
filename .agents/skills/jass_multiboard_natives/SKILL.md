---
name: "jass_multiboard_natives"
description: "提供 War3 JASS 多面板（multiboard）、排行榜（leaderboard）相关原生函数参考。当用户需要直接创建、更新多面板/排行榜时调用。"
---

# JASS 多面板与排行榜原生 API

本 Skill 基于 `thirdparty/jass/common.lua`，整理 JASS 原生 API 中与本模块相关的类型、常量与函数。

> **注意**：框架 API 优先级为 `xmapi` > `lapi` > `jass`。仅在高级封装不满足需求时，才直接调用 JASS 原生函数。

## 相关类型

- `leaderboard` - 排行榜类型
- `multiboard` - 多面板类型
- `multiboarditem` - 多面板项类型

## 常用 API

| 名称 | 签名 / 类型 | 说明 |
|------|----------|------|
| `CreateLeaderboard` | `fun():leaderboard` | 新建排行榜 |
| `CreateMultiboard` | `fun():multiboard` | 新建多面板 |
| `DestroyLeaderboard` | `fun(lb:leaderboard)` | 销毁排行榜 |
| `DestroyMultiboard` | `fun(lb:multiboard)` | 销毁多面板 |
| `LeaderboardAddItem` | `fun(lb:leaderboard,label:string,value:integer,p:player)` | 添加排行榜项目 |
| `LeaderboardClear` | `fun(lb:leaderboard)` | 清空 |
| `LeaderboardDisplay` | `fun(lb:leaderboard,show:boolean)` | 显示/隐藏 |
| `LeaderboardGetItemCount` | `fun(lb:leaderboard):integer` | 行数 |
| `LeaderboardGetLabelText` | `fun(lb:leaderboard):string` | 获取排行榜标签文本 |
| `LeaderboardGetPlayerIndex` | `fun(lb:leaderboard,p:player):integer` | 获取排行榜玩家索引 |
| `LeaderboardHasPlayerItem` | `fun(lb:leaderboard,p:player):boolean` | 排行榜是否有玩家项目 |
| `LeaderboardRemoveItem` | `fun(lb:leaderboard,index:integer)` | 移除排行榜项目 |
| `LeaderboardRemovePlayerItem` | `fun(lb:leaderboard,p:player)` | 移除排行榜玩家项目 |
| `LeaderboardSetItemLabel` | `fun(lb:leaderboard,whichItem:integer,val:string)` | 设置排行榜项目标签 |
| `LeaderboardSetItemLabelColor` | `fun(lb:leaderboard,whichItem:integer,red:integer,green:integer,blue:integer,alpha:integer)` | 设置排行榜项目标签颜色 |
| `LeaderboardSetItemStyle` | `fun(lb:leaderboard,whichItem:integer,showLabel:boolean,showValue:boolean,showIcon:boolean)` | 设置排行榜项目样式 |
| `LeaderboardSetItemValue` | `fun(lb:leaderboard,whichItem:integer,val:integer)` | 设置排行榜项目值 |
| `LeaderboardSetItemValueColor` | `fun(lb:leaderboard,whichItem:integer,red:integer,green:integer,blue:integer,alpha:integer)` | 设置排行榜项目值颜色 |
| `LeaderboardSetLabel` | `fun(lb:leaderboard,label:string)` | 设置排行榜标签 |
| `LeaderboardSetLabelColor` | `fun(lb:leaderboard,red:integer,green:integer,blue:integer,alpha:integer)` | 设置文字颜色 |
| `LeaderboardSetSizeByItemCount` | `fun(lb:leaderboard,count:integer)` | 设置排行榜大小 |
| `LeaderboardSetStyle` | `fun(lb:leaderboard,showLabel:boolean,showNames:boolean,showValues:boolean,showIcons:boolean)` | 设置排行榜样式 |
| `LeaderboardSetValueColor` | `fun(lb:leaderboard,red:integer,green:integer,blue:integer,alpha:integer)` | 设置数值颜色 |
| `LeaderboardSortItemsByLabel` | `fun(lb:leaderboard,ascending:boolean)` | 按标签排序排行榜项目 |
| `LeaderboardSortItemsByPlayer` | `fun(lb:leaderboard,ascending:boolean)` | 按玩家排序排行榜项目 |
| `LeaderboardSortItemsByValue` | `fun(lb:leaderboard,ascending:boolean)` | 按值排序排行榜项目 |
| `MultiboardClear` | `fun(lb:multiboard)` | 清除 多列面板 |
| `MultiboardDisplay` | `fun(lb:multiboard,show:boolean)` | 显示/隐藏 |
| `MultiboardGetColumnCount` | `fun(lb:multiboard):integer` | 获得多列面板 的列数 |
| `MultiboardGetItem` | `fun(lb:multiboard,row:integer,column:integer):multiboarditem` | 多面板项目 |
| `MultiboardGetRowCount` | `fun(lb:multiboard):integer` | 获得多列面板 的行数 |
| `MultiboardGetTitleText` | `fun(lb:multiboard):string` | 多列面板 的标题 |
| `MultiboardMinimize` | `fun(lb:multiboard,minimize:boolean)` | 最大/最小化 |
| `MultiboardReleaseItem` | `fun(mbi:multiboarditem)` | 删除多面板项目 |
| `MultiboardSetColumnCount` | `fun(lb:multiboard,count:integer)` | 改变多列面板'列数' |
| `MultiboardSetItemIcon` | `fun(mbi:multiboarditem,iconFileName:string)` | 设置指定项目图标 |
| `MultiboardSetItemsIcon` | `fun(lb:multiboard,iconPath:string)` | 设置所有项目图标 |
| `MultiboardSetItemsStyle` | `fun(lb:multiboard,showValues:boolean,showIcons:boolean)` | 设置所有项目显示风格 |
| `MultiboardSetItemStyle` | `fun(mbi:multiboarditem,showValue:boolean,showIcon:boolean)` | 设置指定项目显示风格 |
| `MultiboardSetItemsValue` | `fun(lb:multiboard,value:string)` | 设置所有项目文本 |
| `MultiboardSetItemsValueColor` | `fun(lb:multiboard,red:integer,green:integer,blue:integer,alpha:integer)` | 设置所有项目颜色 |
| `MultiboardSetItemsWidth` | `fun(lb:multiboard,width:number)` | 设置所有项目宽度 |
| `MultiboardSetItemValue` | `fun(mbi:multiboarditem,val:string)` | 设置指定项目文本 |
| `MultiboardSetItemValueColor` | `fun(mbi:multiboarditem,red:integer,green:integer,blue:integer,alpha:integer)` | 设置指定项目颜色 |
| `MultiboardSetItemWidth` | `fun(mbi:multiboarditem,width:number)` | 设置指定项目宽度 |
| `MultiboardSetRowCount` | `fun(lb:multiboard,count:integer)` | 改变多列面板'行数' |
| `MultiboardSetTitleText` | `fun(lb:multiboard,label:string)` | 改变 多列面板 标题 |
| `MultiboardSetTitleTextColor` | `fun(lb:multiboard,red:integer,green:integer,blue:integer,alpha:integer)` | 设置标题颜色 |
| `MultiboardSuppressDisplay` | `fun(flag:boolean)` | 显示/隐藏多面板模式 |

## 使用示例

```lua
-- 直接调用 JASS 原生函数（示例）
local mb = JASS.CreateMultiboard()
JASS.MultiboardSetRowCount(mb, 2)
JASS.MultiboardSetColumnCount(mb, 3)
JASS.MultiboardDisplay(mb, true)
```

