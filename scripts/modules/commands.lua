---玩家互动指令模块（同时支持 UI 同步回调 与 聊天快捷命令）

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local Config = require "config.init"
local Defense = require "modules.defense"
local Hero = require "modules.hero_system"
local Waves = require "modules.wave_director"
local EquipConfig = require "config.items_cfg"
local Equipment = require "modules.equip_system"
local EquipUI = require "ui.panel_equip"

---@class GameCommands
local Commands = {}

---@type table<unit, integer> 记录玩家自建箭塔归属 playerId，阵亡时释放名额
local _towerOwnerByUnit = {}

---获取玩家当前存活的自建箭塔数量
---@param p player|nil
---@return integer
function Commands.getTowerCount(p)
    if p == nil then
        return 0
    end
    local pid = Bridge.Player.idOf(p)
    return Defense.state.playerBuiltTowers[pid] or 0
end

---获取玩家下一座自建箭塔所需金币
---@param p player|nil
---@return integer
function Commands.getTowerCost(p)
    local built = Commands.getTowerCount(p)
    return Config.costs.towerBase + built * Config.costs.towerStep
end

---输出帮助列表给指定玩家聊天区
---@param p player|nil
function Commands.sendHelp(p)
    if p == nil then
        return
    end
    Bridge.Player.msg(p, Bridge.Util.colorText("ffcc00", "=== 烈阳守望 · 快捷指令列表 ==="), 10)
    Bridge.Player.msg(p, "-pick N  : 开局选择第 N 号英雄（也可点击中央选人面板）", 10)
    Bridge.Player.msg(p, "-hero    : 查看可选英雄列表", 10)
    Bridge.Player.msg(p, "-shop    : 查看补给商店（药水）列表；装备商城点侧栏按钮或 -eqshop", 10)
    Bridge.Player.msg(p, "-buy N   : 购买商店第 N 件商品", 10)
    Bridge.Player.msg(p, "-eq      : 打开/关闭装备面板（按部位穿戴）", 10)
    Bridge.Player.msg(p, "-army    : 打开/关闭军团强化面板（花钱强化 AI 部队）", 10)
    Bridge.Player.msg(p, "-talent  : 重新打开升级三选一面板（如有待选天赋）", 10)
    Bridge.Player.msg(p, "-chal    : 查看挑战训练场说明（基地西侧魔法宝库购买挑战令）", 10)
    Bridge.Player.msg(p, "-eqw N   : 穿戴背包第 N 格装备", 10)
    Bridge.Player.msg(
        p,
        "-equ X   : 卸下部位装备（" .. table.concat(EquipConfig.slots, "/") .. "）",
        10
    )
    Bridge.Player.msg(p, "-sell N  : 出售背包第 N 格装备", 10)
    Bridge.Player.msg(p, "-hg      : 英雄立即回城到基地前方", 10)
    Bridge.Player.msg(
        p,
        string.format("-up      : 强化全属性 +%d 并回血回蓝（当前 %d 金币）",
            Config.costs.upgradeAmount, Hero.getUpgradeCost(p)),
        10
    )
    Bridge.Player.msg(
        p,
        string.format("-tower   : 在英雄旁建箭塔（当前 %d 金币，上限 %d 座）",
            Commands.getTowerCost(p), Config.costs.maxTowersPerPlayer),
        10
    )
    Bridge.Player.msg(
        p,
        string.format("-repair  : 花费 %d 金币修理基地 +%d 生命",
            Config.costs.repairBase, Config.costs.repairAmount),
        10
    )
    Bridge.Player.msg(
        p,
        string.format("-next    : 跳过准备倒计时立即出怪（全员 +%d 金币）", Config.costs.skipWaveBonus),
        10
    )
    Bridge.Player.msg(p, string.format("-gold    : 测试指令，增加 %d 金币", Config.costs.testGold), 10)
end

---英雄回城
---@param p player|nil
function Commands.recall(p)
    if p == nil or Defense.state.isGameOver then
        return
    end
    Hero.recall(p)
end

---强化英雄全属性
---@param p player|nil
function Commands.upgrade(p)
    if p == nil or Defense.state.isGameOver then
        return
    end
    Hero.upgradeStats(p)
end

---在英雄位置建造一座箭塔
---@param p player|nil
function Commands.buildTower(p)
    if p == nil or Defense.state.isGameOver then
        return
    end
    local hero = Hero.get(p)
    if not Bridge.Unit.isAlive(hero) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "英雄存活时才能就地建塔！"), 4)
        return
    end

    local pid = Bridge.Player.idOf(p)
    local curCount = Defense.state.playerBuiltTowers[pid] or 0
    local maxCount = Config.costs.maxTowersPerPlayer
    if curCount >= maxCount then
        Bridge.Player.msg(
            p,
            Bridge.Util.colorText("ff9933", string.format("已达个人建塔上限 (%d/%d)！", curCount, maxCount)),
            4
        )
        return
    end

    local cost = Commands.getTowerCost(p)
    if not Bridge.Player.spendGold(p, cost) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", string.format("金币不足（需要 %d 金币）。", cost)), 4)
        return
    end

    local hx, hy = Bridge.Unit.getXY(hero)
    local tx, ty = hx + 90, hy
    local tower = Bridge.Unit.create(p, "hgtw", tx, ty, 90)
    if tower == nil then
        Bridge.Player.addGold(p, cost)
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "当前位置无法建造箭塔，已退还金币！"), 4)
        return
    end

    Bridge.Unit.setStats(tower, Config.builtTowerStats)
    _towerOwnerByUnit[tower] = pid
    Defense.state.playerBuiltTowers[pid] = curCount + 1
    Defense.refreshBoard()

    Bridge.Effect.burst(Config.hero.reviveModel, tx, ty)
    Bridge.Player.msg(
        p,
        Bridge.Util.colorText("66ff66", string.format("消耗 %d 金币建造了防御塔！（%d/%d）", cost, curCount + 1, maxCount)),
        5
    )
end

---消耗金币修理基地生命
---@param p player|nil
function Commands.repairBase(p)
    if p == nil or Defense.state.isGameOver then
        return
    end
    local base = Defense.state.baseUnit
    if not Bridge.Unit.isAlive(base) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "基地已被摧毁，无法修理！"), 4)
        return
    end
    if Bridge.Unit.getHp(base) >= Bridge.Unit.getMaxHp(base) - 1 then
        Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "基地当前为满血状态，无需修理。"), 4)
        return
    end

    local cost = Config.costs.repairBase
    if not Bridge.Player.spendGold(p, cost) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", string.format("金币不足（需要 %d 金币）。", cost)), 4)
        return
    end

    Bridge.Unit.heal(base, Config.costs.repairAmount)
    Bridge.Effect.burst(Config.hero.reviveModel, Config.base.x, Config.base.y)
    Bridge.Player.broadcast(
        Bridge.Util.colorText("66ff66", string.format("基地已紧急维修 +%d 生命！", Config.costs.repairAmount)),
        5
    )
end

---提前开启下一波并提供勇敢奖励
---@param p player|nil
function Commands.nextWave(p)
    if p == nil or Defense.state.isGameOver then
        return
    end
    if Waves.skipCountdown() then
        local bonus = Config.costs.skipWaveBonus or 0
        if bonus > 0 then
            Bridge.Player.forEachUser(function(user)
                Bridge.Player.addGold(user, bonus)
            end)
        end
        Bridge.Player.broadcast(
            Bridge.Util.colorText("66ccff", string.format("已跳过准备倒计时立即出怪！全员获得勇敢奖励 +%d 金币。", bonus)),
            5
        )
    else
        Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "当前不在倒计时准备阶段。"), 4)
    end
end

---注册全部同步通道处理器与聊天快捷指令
function Commands.init()
    -- 1. 监听来自 UI 按钮的异步->同步动作
    UiSync.register("recall", function(p)
        Commands.recall(p)
    end)
    UiSync.register("upgrade", function(p)
        Commands.upgrade(p)
    end)
    UiSync.register("tower", function(p)
        Commands.buildTower(p)
    end)
    UiSync.register("repair", function(p)
        Commands.repairBase(p)
    end)
    UiSync.register("next", function(p)
        Commands.nextWave(p)
    end)

    -- 2. 监听自建箭塔阵亡以回收建造名额
    Bridge.Event.onUnitDeath(function(dyingUnit)
        local pid = _towerOwnerByUnit[dyingUnit]
        if pid == nil then
            return
        end
        _towerOwnerByUnit[dyingUnit] = nil
        local cur = Defense.state.playerBuiltTowers[pid] or 0
        Defense.state.playerBuiltTowers[pid] = math.max(0, cur - 1)
        Defense.refreshBoard()
    end)

    -- 3. 保留聊天指令作为快捷键支持
    Bridge.Event.onChat("-help", true, Commands.sendHelp)
    Bridge.Event.onChat("-hg", true, Commands.recall)
    Bridge.Event.onChat("-up", true, Commands.upgrade)
    Bridge.Event.onChat("-tower", true, Commands.buildTower)
    Bridge.Event.onChat("-repair", true, Commands.repairBase)
    Bridge.Event.onChat("-next", true, Commands.nextWave)
    Bridge.Event.onChat("-eq", true, function(p)
        if Bridge.Player.isLocal(p) then
            EquipUI.toggleModal()
        end
    end)
    Bridge.Event.onChat("-eqw", false, function(p, msg)
        local num = tonumber(string.match(msg, "%-eqw%s+(%d+)"))
        if num == nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "用法：-eqw 背包编号（1 ~ " .. EquipConfig.bagSize .. "）"), 4)
            return
        end
        Equipment.wearFromBag(p, num)
    end)
    Bridge.Event.onChat("-equ", false, function(p, msg)
        local key = string.match(msg, "%-equ%s+(%S+)")
        if key == nil or EquipConfig.slotNames[key] == nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff6666",
                "用法：-equ 部位（" .. table.concat(EquipConfig.slots, "/") .. "）"), 4)
            return
        end
        Equipment.unwear(p, key)
    end)
    Bridge.Event.onChat("-sell", false, function(p, msg)
        local num = tonumber(string.match(msg, "%-sell%s+(%d+)"))
        if num == nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "用法：-sell 背包编号"), 4)
            return
        end
        Equipment.sellFromBag(p, num)
    end)
    Bridge.Event.onChat("-gold", true, function(p)
        Bridge.Player.addGold(p, Config.costs.testGold)
        Bridge.Player.msg(p, Bridge.Util.colorText("ffdd44", string.format("测试指令：获得 %d 金币。", Config.costs.testGold)), 4)
    end)

    -- 调试：导出原生界面框架树（名称 / 层级 / 矩形）到日志，用于校准自绘英雄状态栏的原生控件名与布局。
    -- 只读取本机框架信息并写日志，不改任何游戏状态；仅指令发送者本机执行。
    Bridge.Event.onChat("-uidump", true, function(p)
        if not Bridge.Player.isLocal(p) then
            return
        end
        local lines = Bridge.UI.describeFrameTree(Bridge.UI.getGameUI(), 6, 600)
        Bridge.Log.info("[UIDump] 原生框架树开始，共 " .. #lines .. " 行")
        for i = 1, #lines do
            Bridge.Log.info("[UIDump] " .. lines[i])
        end
        Bridge.Log.info("[UIDump] 原生框架树结束")
        Bridge.Player.msg(p, Bridge.Util.colorText("66ff66",
            "原生框架树已写入日志（" .. #lines .. " 行），请在 log 目录查看。"), 5)
    end)

    Bridge.Log.info("[Commands] UI 同步处理器与聊天快捷指令注册完成")
end

return Commands
