---玩家互动指令模块（同时支持 UI 同步回调 与 聊天快捷命令）
---同时管理防御塔的波次成长、军团强化协同与寒霜多重齐射战术能力。

local Bridge = require "bridge.engine_bridge"
local UiSync = require "core.ui_sync"
local Config = require "config.init"
local Defense = require "modules.defense"
local Hero = require "modules.hero_system"
local Waves = require "modules.wave_director"
local PetUI = require "ui.panel_pet"
local Frontline = require "modules.frontline"

---@class GameCommands
local Commands = {}

-- 本图的 hgtw 来自开局建筑与 buildTower。按真实句柄登记，false 表示赠塔（不占个人名额）。
local _builderByTower = {}
local _towerDmgByHandle = {}
local _towerModeByPid = {}
local _towerElemTick = 0
local _inited = false
local TOWER_ELEMENTS = { "fire", "frost", "thunder" }

-- 建塔确定性 8 方向候选偏移（正右/正左/正上/正下 + 四个斜向，减少单一方向地形卡死）
local TOWER_OFFSETS = {
    { 90, 0 }, { -90, 0 }, { 0, 95 }, { 0, -95 },
    { 95, 95 }, { -95, 95 }, { 95, -95 }, { -95, -95 },
}

local TOWER_ARMOR_ABILITIES = {
    { 8, "AId8" },
    { 7, "AId7" },
    { 5, "AId5" },
    { 4, "AId4" },
    { 3, "AId3" },
    { 2, "AId2" },
    { 1, "AId1" },
}

local VFX_TOWER_FROST = [[Abilities\Spells\Other\FrostDamage\FrostDamage.mdx]]
local VFX_TOWER_WAVE = [[Abilities\Spells\Other\BreathOfFrost\BreathOfFrostMissile.mdx]]

local function countLiveTowers(pid)
    local n = 0
    for tower, builder in pairs(_builderByTower) do
        if (pid == nil or pid == builder) and Frontline.isLiveTower(tower) then n = n + 1 end
    end
    return n
end

local function applyTowerArmorBonus(tower, bonusArmor)
    if type(Bridge.Unit.removeAbility) ~= "function" or type(Bridge.Unit.addAbility) ~= "function" then
        return
    end
    for i = 1, #TOWER_ARMOR_ABILITIES do
        Bridge.Unit.removeAbility(tower, Bridge.Util.s2id(TOWER_ARMOR_ABILITIES[i][2]))
    end
    local remaining = math.max(0, math.min(30, math.floor(bonusArmor or 0)))
    for i = 1, #TOWER_ARMOR_ABILITIES do
        local value = TOWER_ARMOR_ABILITIES[i][1]
        if remaining >= value then
            remaining = remaining - value
            Bridge.Unit.addAbility(tower, Bridge.Util.s2id(TOWER_ARMOR_ABILITIES[i][2]))
        end
    end
end

---计算指定防御塔在当前波次与军团强化下的完整属性（纯函数，可用于 UI/测试校验）
---@param isBuilt boolean true=玩家自建塔，false=开局赠塔
---@return { maxHp:integer, damage:integer, bonusArmor:integer }
function Commands.computeTowerStats(isBuilt)
    local baseStats = isBuilt and (Config.builtTowerStats or { maxHp = 1350, damage = 88, armor = 10 })
        or (Config.initialTowerStats or { maxHp = 650, damage = 58, armor = 8 })
    local sc = Config.towerScaling or {}
    local growthMul = isBuilt and 1.0 or (sc.giftGrowthRatio or 0.5)
    local wave = math.max(0, Defense.state.currentWave or 0)
    local levels = Defense.state.armyLevels or { atk = 0, hp = 0, armor = 0 }
    local talentArmy = Defense.state.talentArmy or { atk = 0, hp = 0, armor = 0 }
    local armyUp = Config.armyUpgrades or {}
    local atkPer = armyUp.atk and armyUp.atk.per or 12
    local hpPer = armyUp.hp and armyUp.hp.per or 150
    local armorPer = armyUp.armor and armyUp.armor.per or 2

    local waveDmg = math.floor(wave * (sc.waveDmg or 14) * growthMul + 0.5)
    local waveHp = math.floor(wave * (sc.waveHp or 110) * growthMul + 0.5)
    local waveArmor = math.floor(math.floor(wave / 2) * (sc.waveArmorPer2 or 1) * growthMul)

    local armyDmg = math.floor(((levels.atk or 0) * atkPer + (talentArmy.atk or 0)) * (sc.armyAtkMult or 1.5) + 0.5)
    local armyHp = math.floor(((levels.hp or 0) * hpPer + (talentArmy.hp or 0)) * (sc.armyHpMult or 1.0) + 0.5)
    local armyArmor = math.floor(((levels.armor or 0) * armorPer + (talentArmy.armor or 0)) * (sc.armyArmorMult or 1.0))

    return {
        maxHp = (baseStats.maxHp or 650) + waveHp + armyHp,
        damage = (baseStats.damage or 58) + waveDmg + armyDmg,
        bonusArmor = waveArmor + armyArmor,
    }
end

---刷新单座存活防御塔的属性（按当前波次 + 军团强化幂等重算）
---@param tower unit
---@param fillLife boolean|nil 是否补满生命（新建塔时为 true）
function Commands.refreshTowerStats(tower, fillLife)
    local builder = _builderByTower[tower]
    if builder == nil or not Frontline.isLiveTower(tower) then
        return
    end
    local computed = Commands.computeTowerStats(builder ~= false)
    _towerDmgByHandle[tower] = computed.damage
    if type(Bridge.Unit.setBaseDamage) == "function" then
        Bridge.Unit.setBaseDamage(tower, computed.damage)
    end
    if type(Bridge.Unit.setMaxHp) == "function" then
        Bridge.Unit.setMaxHp(tower, computed.maxHp, fillLife == true)
    end
    applyTowerArmorBonus(tower, computed.bonusArmor)
end

---刷新全场所有存活防御塔的属性（军团强化 / 波次推进时调用）
---@param fillLife boolean|nil
function Commands.refreshAllTowers(fillLife)
    local list = {}
    for tower in pairs(_builderByTower) do
        if Frontline.isLiveTower(tower) then
            list[#list + 1] = tower
        end
    end
    table.sort(list, function(a, b)
        return Bridge.Unit.handleId(a) < Bridge.Unit.handleId(b)
    end)
    for i = 1, #list do
        Commands.refreshTowerStats(list[i], fillLife)
    end
end

---切换或查询玩家自建防御塔的战术模组（"frost" | "sniper" | "element"；GP4）
---@param p player|nil
---@param mode string|nil 缺省则按 frost -> sniper -> element 轮换
---@return string
function Commands.setTowerMode(p, mode)
    if p == nil or Defense.state.isGameOver then
        return "frost"
    end
    local pid = Bridge.Player.idOf(p)
    local order = { "frost", "sniper", "element" }
    local nextMode = mode
    if nextMode == nil or nextMode == "" then
        local cur = _towerModeByPid[pid] or "frost"
        for i = 1, #order do
            if order[i] == cur then
                nextMode = order[(i % #order) + 1]
                break
            end
        end
        nextMode = nextMode or "frost"
    end
    if nextMode ~= "frost" and nextMode ~= "sniper" and nextMode ~= "element" then
        nextMode = "frost"
    end
    _towerModeByPid[pid] = nextMode
    local modeCfg = Config.towerModes and Config.towerModes[nextMode] or nil
    Bridge.Player.msg(p, Bridge.Util.colorText("38bdf8",
        string.format("自建防御塔战术模组已切换为：%s（%s）",
            modeCfg ~= nil and modeCfg.name or nextMode,
            modeCfg ~= nil and modeCfg.desc or "")), 5)
    return nextMode
end

---读取玩家当前自建防御塔战术模组
---@param p player|nil
---@return string
function Commands.getTowerMode(p)
    if p == nil then
        return "frost"
    end
    return _towerModeByPid[Bridge.Player.idOf(p)] or "frost"
end

---防御塔攻击战术效果：全塔附带寒霜减速，自建箭塔按建造者当前模组触发战术特效
local function onTowerAttacked(attackedUnit, attackerUnit)
    if Defense.state.isGameOver or attackerUnit == nil or attackedUnit == nil then
        return
    end
    local builder = _builderByTower[attackerUnit]
    if builder == nil or not Frontline.isLiveTower(attackerUnit) then
        return
    end
    local owner = Bridge.Player.owner(attackerUnit)
    if not Bridge.Unit.isAlive(attackedUnit) or not Bridge.Unit.isEnemy(attackedUnit, owner) then
        return
    end

    local sc = Config.towerScaling or {}
    local okBuff, BuffManager = pcall(require, "core.buff_manager")
    if okBuff and type(BuffManager) == "table" and type(BuffManager.get) == "function" and type(BuffManager.apply) == "function" then
        if BuffManager.get(attackerUnit, "tower_volley_icd") ~= nil then
            return
        end
        BuffManager.apply(attackerUnit, { key = "tower_volley_icd", duration = sc.multishotIcd or 1.1 })
    end

    local okSkills, Skills = pcall(require, "modules.skills")
    local applySlow = (okSkills and type(Skills) == "table" and type(Skills.applySlow) == "function") and Skills.applySlow or nil
    if applySlow ~= nil then
        applySlow(attackedUnit, sc.slowRatio or 0.22, sc.slowDuration or 1.8)
    end

    -- 仅玩家自建箭塔具备战术模组特效（开局赠塔保持基础单体减速，维护前期破阵节奏）
    if builder == false then
        return
    end

    local mode = _towerModeByPid[builder] or "frost"
    local towerDmg = _towerDmgByHandle[attackerUnit]
    if towerDmg == nil then
        towerDmg = Commands.computeTowerStats(true).damage
    end
    local Damage = require "core.damage_pipeline"
    local tx, ty = Bridge.Unit.getXY(attackedUnit)

    if mode == "sniper" then
        local mCfg = (Config.towerModes and Config.towerModes.sniper) or {}
        local bonusDmg = math.max(1, math.floor(towerDmg * (mCfg.dmgRatio or 0.85) + 0.5))
        if Bridge.Effect ~= nil and type(Bridge.Effect.timed) == "function" then
            Bridge.Effect.timed([[Abilities\Spells\Human\Thunderclap\ThunderClapCaster.mdx]], tx, ty, 0.40, 0.65)
        end
        if okBuff and type(BuffManager) == "table" and type(BuffManager.apply) == "function" then
            BuffManager.apply(attackedUnit, { key = "tower_sunder", duration = mCfg.sunderDuration or 4.0 })
        end
        Damage.fire {
            source = attackerUnit,
            target = attackedUnit,
            amount = bonusDmg,
            type = Damage.TYPE_PHYSICAL or "physical",
            isSecondary = true,
            silent = true,
        }
        return
    end

    if mode == "element" then
        local mCfg = (Config.towerModes and Config.towerModes.element) or {}
        _towerElemTick = (_towerElemTick % #TOWER_ELEMENTS) + 1
        local elem = TOWER_ELEMENTS[_towerElemTick]
        local okEl, ElementSystem = pcall(require, "core.element_system")
        if okEl and type(ElementSystem) == "table" and type(ElementSystem.apply) == "function" then
            ElementSystem.apply(attackedUnit, elem, attackerUnit)
        end
        local radius = mCfg.radius or 240
        local nearby = Bridge.Unit.enumInRange(tx, ty, radius, function(u)
            return Bridge.Unit.isAlive(u)
                and (type(Bridge.Unit.isStructure) ~= "function" or not Bridge.Unit.isStructure(u))
                and Bridge.Unit.isEnemy(u, owner)
        end)
        table.sort(nearby, function(a, b)
            return Bridge.Unit.handleId(a) < Bridge.Unit.handleId(b)
        end)
        local splashDmg = math.max(1, math.floor(towerDmg * (mCfg.dmgRatio or 0.45) + 0.5))
        local maxCount = math.min((mCfg.extraTargets or 2) + 1, #nearby)
        for i = 1, maxCount do
            local target = nearby[i]
            if target ~= attackedUnit and okEl and type(ElementSystem) == "table" and type(ElementSystem.apply) == "function" then
                ElementSystem.apply(target, elem, attackerUnit)
            end
            Damage.fire {
                source = attackerUnit,
                target = target,
                amount = splashDmg,
                type = Damage.TYPE_MAGIC or "magic",
                element = elem,
                isSecondary = true,
                silent = true,
            }
        end
        return
    end

    local radius = sc.multishotRadius or 360
    local extraMax = sc.multishotExtraTargets or 2
    local nearby = Bridge.Unit.enumInRange(tx, ty, radius, function(u)
        return u ~= attackedUnit
            and Bridge.Unit.isAlive(u)
            and (type(Bridge.Unit.isStructure) ~= "function" or not Bridge.Unit.isStructure(u))
            and Bridge.Unit.isEnemy(u, owner)
    end)
    if #nearby == 0 then
        return
    end
    table.sort(nearby, function(a, b)
        return Bridge.Unit.handleId(a) < Bridge.Unit.handleId(b)
    end)

    local splitDmg = math.max(1, math.floor(towerDmg * (sc.multishotDamageRatio or 0.65) + 0.5))
    local count = math.min(extraMax, #nearby)
    for i = 1, count do
        local target = nearby[i]
        local ux, uy = Bridge.Unit.getXY(target)
        if Bridge.Effect ~= nil and type(Bridge.Effect.timed) == "function" then
            Bridge.Effect.timed(VFX_TOWER_FROST, ux, uy, 0.45, 0.9)
        end
        Damage.fire {
            source = attackerUnit,
            target = target,
            amount = splitDmg,
            type = Damage.TYPE_PHYSICAL or "physical",
            isSecondary = true,
            silent = true,
        }
        if applySlow ~= nil and Bridge.Unit.isAlive(target) then
            applySlow(target, sc.multishotSlowRatio or 0.18, sc.multishotSlowDuration or 1.2)
        end
    end
    if Bridge.Effect ~= nil and type(Bridge.Effect.timed) == "function" then
        Bridge.Effect.timed(VFX_TOWER_WAVE, tx, ty, 0.35, 0.75)
    end
end

---当前全队存活的防守箭塔（含赠塔），只读；不会在本地 HUD 分支枚举单位组。
---@return integer
function Commands.getLiveTowerCount()
    return countLiveTowers(nil)
end

---该玩家建造且仍在我方防线的存活箭塔；赠塔从不占名额。
---@param p player|nil
---@return integer
function Commands.getTowerCount(p)
    return p ~= nil and countLiveTowers(Bridge.Player.idOf(p)) or 0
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
    Bridge.Player.msg(p, Bridge.Util.colorText("ffcc00", "=== 烈阳守望 · 快捷键与指令列表 ==="), 10)
    Bridge.Player.msg(p, "热键：F2 回城 | F3 装备中心 | F5 装备商城 | F7 战场挑战 | V 军团强化 | T 天赋 | ESC 关窗", 10)
    Bridge.Player.msg(p, "-pick N  : 开局选择第 N 号英雄（也可点击中央选人面板）", 10)
    Bridge.Player.msg(p, "-hero    : 查看可选英雄列表", 10)
    Bridge.Player.msg(p, "-eqshop  : 打开/关闭装备商城（F5；选中地图商店建筑也可打开）", 10)
    Bridge.Player.msg(p, "-eq/-pet : 打开/关闭装备中心（F3；升星/洗炼/锁装/熔炼/出售/跨栏合成/吞噬/备用背包）", 10)
    Bridge.Player.msg(p, "-loot    : 一键拾取英雄附近 1200 码内地面装备进 6 格/备用背包", 10)
    Bridge.Player.msg(p, "-devour  : 打开吞噬丹装备选择面板", 10)
    Bridge.Player.msg(p, "-army    : 打开/关闭军团强化面板（V；同时强化 AI 部队与全部防御塔）", 10)
    Bridge.Player.msg(p, "-talent  : 打开升级三选一面板（T；激战期自动收纳为顶部角标不打断战斗）", 10)
    Bridge.Player.msg(p, "-chal    : 查看挑战训练场说明（F7 打开全整合挑战面板，支持开启后自动传送）", 10)
    Bridge.Player.msg(p, "-hg      : 英雄立即回城到基地前方（F2）", 10)
    Bridge.Player.msg(
        p,
        string.format("-up      : 强化全属性 +%d 并回血回蓝（当前 %d 金币；左侧栏支持 ×5 批量）",
            Config.costs.upgradeAmount, Hero.getUpgradeCost(p)),
        10
    )
    Bridge.Player.msg(
        p,
        string.format("-tower   : 在英雄旁智能选位建塔（%d 金；个人自建 %d/%d，全队存活 %d；自带寒霜减速与 3 目标齐射）",
            Commands.getTowerCost(p), Commands.getTowerCount(p), Config.costs.maxTowersPerPlayer,
            Commands.getLiveTowerCount()),
        10
    )
    Bridge.Player.msg(
        p,
        string.format("-repair  : 花费 %d 金币修理基地 +%d 生命（-repairfull 一键修满）",
            Config.costs.repairBase, Config.costs.repairAmount),
        10
    )
    Bridge.Player.msg(
        p,
        string.format("-next    : 跳过准备倒计时立即出怪（全员 +%d 金币，连跳递增） | -cam 1200..3000 调整视距", Config.costs.skipWaveBonus),
        10
    )
    Bridge.Player.msg(p, "-autoloot 开关自动吸装 | -towermode 切塔模组 | -lane 0..3 AI集火 | -endless 开启无尽", 10)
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

---强化英雄全属性（支持批量次数或 "max"）
---@param p player|nil
---@param times integer|string|nil
function Commands.upgrade(p, times)
    if p == nil or Defense.state.isGameOver then
        return
    end
    if times == nil or times == "" then
        Hero.upgradeStats(p)
    else
        Hero.upgradeStatsBatch(p, times)
    end
end

---在英雄位置智能选位建造一座箭塔（8 方向候选偏移，避免单一方向卡地形失败）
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
    local curCount = Commands.getTowerCount(p)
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
    local tower, tx, ty = nil, hx + 90, hy
    for i = 1, #TOWER_OFFSETS do
        local cx = hx + TOWER_OFFSETS[i][1]
        local cy = hy + TOWER_OFFSETS[i][2]
        local created = Bridge.Unit.create(p, "hgtw", cx, cy, 90)
        if created ~= nil and created ~= 0 then
            tower, tx, ty = created, cx, cy
            break
        end
    end
    if tower == nil or tower == 0 then
        Bridge.Player.addGold(p, cost)
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "周围均无法建造箭塔，已退还金币！"), 4)
        return
    end

    Bridge.Unit.setStats(tower, Config.builtTowerStats)
    _builderByTower[tower] = pid
    Commands.refreshTowerStats(tower, true)
    Defense.state.playerBuiltTowers[pid] = curCount + 1
    Defense.refreshBoard()

    Bridge.Effect.burst(Config.hero.reviveModel, tx, ty)
    Bridge.Player.msg(
        p,
        Bridge.Util.colorText("66ff66", string.format("消耗 %d 金币建造了寒霜多重箭塔！（%d/%d）", cost, curCount + 1, maxCount)),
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

---一键将基地修理至满血或金币耗尽（UX12）
---@param p player|nil
---@return integer 修城次数
function Commands.repairBaseFull(p)
    if p == nil or Defense.state.isGameOver then
        return 0
    end
    local base = Defense.state.baseUnit
    if not Bridge.Unit.isAlive(base) then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", "基地已被摧毁，无法修理！"), 4)
        return 0
    end
    local maxHp = Bridge.Unit.getMaxHp(base) or 1
    if Bridge.Unit.getHp(base) >= maxHp - 1 then
        Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "基地当前为满血状态，无需修理。"), 4)
        return 0
    end
    local cost = Config.costs.repairBase
    local amount = Config.costs.repairAmount
    local count = 0
    local totalSpent = 0
    while Bridge.Unit.getHp(base) < maxHp - 1 and count < 40 do
        if not Bridge.Player.spendGold(p, cost) then
            break
        end
        Bridge.Unit.heal(base, amount)
        count = count + 1
        totalSpent = totalSpent + cost
    end
    if count <= 0 then
        Bridge.Player.msg(p, Bridge.Util.colorText("ff6666", string.format("金币不足（需要 %d 金币）。", cost)), 4)
        return 0
    end
    Bridge.Effect.burst(Config.hero.reviveModel, Config.base.x, Config.base.y)
    Bridge.Player.broadcast(
        Bridge.Util.colorText("66ff66", string.format("基地已连续维修 %d 次（消耗 %dG，共 +%d 生命）！",
            count, totalSpent, count * amount)),
        5
    )
    return count
end

---异步安全设置本地视距（UX12）
---@param p player|nil
---@param distance number
function Commands.setCameraDistance(p, distance)
    if p == nil then
        return
    end
    local dist = math.max(1200, math.min(3000, math.floor(tonumber(distance) or 1650)))
    if type(Bridge.Player.setCameraDistance) == "function" then
        Bridge.Player.setCameraDistance(p, dist, 0.25)
    end
    Bridge.Player.msg(p, Bridge.Util.colorText("38bdf8", string.format("镜头视距已调整为 %d。", dist)), 3)
end

---提前开启下一波并提供勇敢奖励（连跳递增；3 连及以上附赠强化石；GP6）
---@param p player|nil
function Commands.nextWave(p)
    if p == nil or Defense.state.isGameOver then
        return
    end
    if Waves.skipCountdown() then
        local streak = math.max(1, Defense.state.skipStreak or 1)
        local baseBonus = Config.costs.skipWaveBonus or 0
        local bonus = math.floor(baseBonus * (1 + 0.25 * math.min(streak - 1, 4)) + 0.5)
        if bonus > 0 then
            Bridge.Player.forEachUser(function(user)
                Bridge.Player.addGold(user, bonus)
            end)
        end
        local stoneNote = ""
        if streak >= 3 then
            local okEq, Equipment = pcall(require, "modules.equip_system")
            if okEq and type(Equipment) == "table" and type(Equipment.addForgeStones) == "function" then
                Equipment.addForgeStones(1)
                stoneNote = "（连战激励：全员强化石 +1！）"
            end
        end
        local streakTag = streak >= 2 and string.format(" [连跳×%d]", streak) or ""
        Bridge.Player.broadcast(
            Bridge.Util.colorText("66ccff",
                string.format("已跳过准备倒计时立即出怪%s！全员获得勇敢奖励 +%d 金币%s。", streakTag, bonus, stoneNote)),
            5
        )
    else
        Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "当前不在倒计时准备阶段。"), 4)
    end
end

---注册全部同步通道处理器与聊天快捷指令
function Commands.init()
    if _inited then return end
    _inited = true
    -- 在 Defense.init 创建赠塔、AITeam 建好同盟之后同步扫描一次（20000 覆盖本图）。
    -- 读取的一定是成功出生、仍然存活的实塔；本地刷新只读这份登记，不创建引擎句柄。
    local initial = Bridge.Unit.enumInRange(0, 0, 20000, Frontline.isLiveTower)
    for i = 1, #initial do _builderByTower[initial[i]] = false end
    Commands.refreshAllTowers(false)
    Defense.refreshBoard()

    -- 1. 监听来自 UI 按钮的异步->同步动作
    UiSync.register("recall", function(p)
        Commands.recall(p)
    end)
    UiSync.register("upgrade", function(p, payload)
        Commands.upgrade(p, payload)
    end)
    UiSync.register("tower", function(p)
        Commands.buildTower(p)
    end)
    UiSync.register("repair", function(p)
        Commands.repairBase(p)
    end)
    UiSync.register("repairFull", function(p)
        Commands.repairBaseFull(p)
    end)
    UiSync.register("towerMode", function(p, payload)
        Commands.setTowerMode(p, payload)
    end)
    UiSync.register("next", function(p)
        Commands.nextWave(p)
    end)

    -- 2. 赠塔只影响全队总数；自建塔另给原建造者返还一个名额。
    Bridge.Event.onUnitDeath(function(dyingUnit)
        local builder = _builderByTower[dyingUnit]
        if builder == nil then return end
        _builderByTower[dyingUnit] = nil
        _towerDmgByHandle[dyingUnit] = nil
        if builder ~= false then Defense.state.playerBuiltTowers[builder] = countLiveTowers(builder) end
        Defense.refreshBoard()
    end)

    -- 3. 防御塔攻击寒霜减速 + 自建塔多重齐射 + 每波自动成长
    if type(Bridge.Event.onUnitAttacked) == "function" then
        Bridge.Event.onUnitAttacked(onTowerAttacked)
    end
    local okBus, EventBus = pcall(require, "core.event_bus")
    if okBus and type(EventBus) == "table" and type(EventBus.on) == "function" then
        EventBus.on("ON_WAVE_STATE", function(_, phase)
            if phase == "spawn" or phase == "fighting" then
                Commands.refreshAllTowers(false)
            end
        end)
        EventBus.on("ON_DAMAGE_PRE", function(ctx)
            if ctx == nil or ctx.cancel or ctx.target == nil then
                return
            end
            local okBuff, BuffManager = pcall(require, "core.buff_manager")
            if okBuff and type(BuffManager) == "table" and type(BuffManager.get) == "function"
                and BuffManager.get(ctx.target, "tower_sunder") ~= nil then
                local mCfg = (Config.towerModes and Config.towerModes.sniper) or {}
                ctx.amount = (ctx.amount or 0) * (1 + (mCfg.sunderAmp or 0.20))
            end
        end)
    end

    -- 4. 保留聊天指令作为快捷键支持
    Bridge.Event.onChat("-help", true, Commands.sendHelp)
    Bridge.Event.onChat("-hg", true, Commands.recall)
    Bridge.Event.onChat("-up", true, function(p) Commands.upgrade(p, 1) end)
    Bridge.Event.onChat("-up5", true, function(p) Commands.upgrade(p, 5) end)
    Bridge.Event.onChat("-tower", true, Commands.buildTower)
    Bridge.Event.onChat("-repair", true, Commands.repairBase)
    Bridge.Event.onChat("-repairfull", true, Commands.repairBaseFull)
    Bridge.Event.onChat("-next", true, Commands.nextWave)
    Bridge.Event.onChat("-cam", false, function(p, msg)
        local dist = string.match(tostring(msg or ""), "%-cam%s+(%d+)")
        Commands.setCameraDistance(p, tonumber(dist) or 2150)
    end)
    Bridge.Event.onChat("-autoloot", true, function(p)
        local okEq, Equipment = pcall(require, "modules.equip_system")
        if okEq and type(Equipment) == "table" and type(Equipment.setAutoLoot) == "function" then
            Equipment.setAutoLoot(p, nil)
        end
    end)
    Bridge.Event.onChat("-towermode", false, function(p, msg)
        local m = string.match(tostring(msg or ""), "%-towermode%s+(%a+)")
        Commands.setTowerMode(p, m)
    end)
    Bridge.Event.onChat("-lane", false, function(p, msg)
        local idx = string.match(tostring(msg or ""), "%-lane%s+(%d+)")
        require("modules.ally_ai").setFocusLane(tonumber(idx) or 0, p)
    end)
    Bridge.Event.onChat("-endless", true, function(p)
        Waves.startEndless(p)
    end)
    Bridge.Event.onChat("-loot", true, function(p)
        local okEq, Equipment = pcall(require, "modules.equip_system")
        if okEq and type(Equipment) == "table" and type(Equipment.lootNearbyGroundItems) == "function" then
            Equipment.lootNearbyGroundItems(p, 1200)
        end
    end)
    Bridge.Event.onChat("-eq", true, function(p)
        if Bridge.Player.isLocal(p) then
            PetUI.toggleModal()
        end
    end)
    Bridge.Event.onChat("-pet", true, function(p)
        if Bridge.Player.isLocal(p) then
            PetUI.toggleModal()
        end
    end)
    Bridge.Event.onChat("-gold", true, function(p)
        Bridge.Player.addGold(p, Config.costs.testGold)
        Bridge.Player.msg(p, Bridge.Util.colorText("ffdd44", string.format("测试指令：获得 %d 金币。", Config.costs.testGold)), 4)
    end)

    -- 调试：导出原生界面框架树（名称 / 层级 / 矩形）到日志，用于校准自绘英雄状态栏的原生控件名与布局。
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

    Bridge.Log.info("[Commands] UI 同步处理器、防御塔成长/多重齐射与聊天快捷指令注册完成")
end

return Commands
