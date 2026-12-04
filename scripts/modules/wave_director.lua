---[L3] 波次导演（进攻波次 / 刷怪 / 精英词缀 / BOSS 技能 / 波次间隙随机事件 / 赏金结算）
---词缀：8 种（狂暴/迅捷/坚韧/元素护盾/亡语分裂/回复光环/加速光环/荆棘），
---第 3 波起每波抽 1 个，第 5 波起 1~2 个（见 config.waves_cfg.affixes）。
---随机事件：每 4 波保底触发（黄金雨/英雄祝福/敌方突袭），其余波小概率额外触发；
---事件横幅数据经 Waves.getActiveEvent() 供 HUD 顶栏渲染。
---波次状态经 ON_WAVE_STATE(wave, phase, affixes) 派发（prepare/spawn/clear/reward）；
---击杀统一派发 ON_UNIT_KILL（旧通道 enemy.killed 同时保留）。

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Config = require "config.init"
local Defense = require "modules.defense"
local Equipment = require "modules.equip_system"
local EnemyScaling = require "modules.enemy_scaling"
local Damage = require "core.damage_pipeline"
local Talent = require "modules.talent_system"
local Hero = require "modules.hero_system"
local UnitMarker = require "core.unit_marker"
local BuffManager = require "core.buff_manager"
local GroundShock = require "modules.encounters.ground_shock"
local Frontline = require "modules.frontline"

---@class GameWaves
local Waves = {}

local BOSS_VFX_DOOM = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]]
local BOSS_VFX_STOMP = [[Abilities\Spells\Orc\WarStomp\WarStompCaster.mdx]]
local ELITE_VFX_WAVE = [[Abilities\Spells\Orc\Shockwave\ShockwaveMissile.mdx]]
local VFX_BLESS = [[Abilities\Spells\Human\HolyBolt\HolyBoltSpecialArt.mdx]]
local VFX_SPAWN = [[Abilities\Spells\Other\Doom\DoomDeath.mdx]]
local VFX_GOLD = [[Abilities\Spells\Human\Resurrect\ResurrectCaster.mdx]]

-- 精英词缀光环的常驻表现（挂在精英身上；被影响单位的标记见 config.buff_vfx_cfg.affix_haste_mark）
local ELITE_AURA_FX = {
    elementShield = [[Abilities\Spells\Undead\AntiMagicShell\AntiMagicShellTarget.mdx]],
    thorns = [[Abilities\Spells\Orc\LightningShield\LightningShieldTarget.mdl]],
    regenAura = [[Abilities\Spells\Human\Brilliance\Brilliance.mdl]],
    hasteAura = [[Abilities\Spells\Undead\UnholyAura\UnholyAura.mdl]],
}
local HASTE_MARK_DURATION = 1.5 -- 加速光环影响标记时长（秒）；精英 1s 心跳刷新，离开范围/精英死亡后自然消失

---@type table<unit, { bounty:integer, isBoss:boolean|nil, elite:boolean|nil, wave:integer }>
local _activeMonsters = {}
---@type table<unit, table> 精英单位 -> 词缀行为状态（flags 与多词缀合并）
local _eliteUnits = {}
---@type table<unit, number> 加速光环已抬升移速的单位 -> 基准移速
local _auraBoosted = {}
---@type CoreCountdownHandle|nil
local _countdownHandle = nil
---@type CoreTimerHandle|nil
local _spawnTimer = nil
---@type unit|nil
local _bossUnit = nil
local _spawningFinished = false
---@type table[] 本波词缀列表（1~2 个）
local _waveAffixes = {}

local startCountdown -- 前向声明（checkWaveClear 在其后引用）

------------------------------------------------------------------
-- 波次间隙随机事件（每 EVENT_INTERVAL 波保底 + 概率额外触发）
------------------------------------------------------------------
---@type table<unit, integer> 突袭单位 -> 赏金
local _raidUnits = {}
---@type unit[] 有序突袭单位列表（实时追踪事件坐标）
local _raidList = {}
local _raidPingTick = 0
local _raidRemain = 0
---@type table|nil 当前事件横幅数据（供 HUD：{ key, name, desc, x, y, secondsLeft, duration, total, remain }）
local _activeEvent = nil

---设置事件横幅（HUD 顶栏读取；instant 事件展示 6 秒）
local function setEventBanner(key, name, desc, x, y, duration, total)
    _activeEvent = {
        key = key,
        name = name,
        desc = desc,
        x = x,
        y = y,
        duration = duration or 6,
        secondsLeft = duration or 6,
        total = total,
        remain = total,
    }
end

---按波数生成一波突袭怪（从随机一路杀向基地）
---@param wave integer
local function spawnRaid(wave)
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local lane = Config.spawnPoints[math.random(#Config.spawnPoints)]
    local count = 4 + math.floor(wave / 2)
    _raidRemain = count

    local typeId = "ugho"
    local sm = EnemyScaling.getSpawnMult()
    local hp, dmg, armor = (550 + wave * 80) * sm.hp, (20 + wave * 5) * sm.dmg, 2 + math.floor(wave / 2) + sm.armor
    if wave >= 6 then
        typeId = "uabo"
        hp = (1150 + wave * 100) * sm.hp
    elseif wave >= 3 then
        typeId = "ucry"
        hp = (850 + wave * 90) * sm.hp
    end

    for i = #_raidList, 1, -1 do
        if not Bridge.Unit.isAlive(_raidList[i]) or _raidUnits[_raidList[i]] == nil then
            table.remove(_raidList, i)
        end
    end
    _raidPingTick = 0

    for i = 1, count do
        local px, py = Bridge.Util.polarOffset(lane.x, lane.y, 140, (i - 1) * (360 / count))
        local u = Bridge.Unit.create(enemy, typeId, px, py, 270)
        if u ~= nil then
            Bridge.Unit.setStats(u, { maxHp = hp, damage = dmg, armor = armor })
            _raidUnits[u] = 15 + wave * 3
            _raidList[#_raidList + 1] = u
            UnitMarker.attach(u, {
                overheadFx = [[Abilities\Spells\Other\TalkToMe\TalkToMe.mdl]],
                originFx = [[Abilities\Spells\Human\MarkOfChaos\MarkOfChaosTarget.mdl]],
                tint = { 255, 110, 90, 255 },
                scale = 1.22,
                label = "【事件·突袭】",
                color = { 255, 90, 70 },
            })
            Equipment.watchUnit(u)
            Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
        end
    end

    Bridge.Effect.timed(VFX_SPAWN, lane.x, lane.y, 1.2, 1.4, { core = true })
    setEventBanner("raid", "敌方突袭", "亡灵偏师从侧翼杀出！击杀全部突袭部队", lane.x, lane.y, 40.0, count)
end

---黄金雨：全员获得金币
---@param wave integer
local function triggerGoldenRain(wave)
    local gold = 60 + wave * 12
    Bridge.Player.forEachUser(function(p)
        Bridge.Player.addGold(p, gold)
    end)
    Bridge.Effect.burst(VFX_GOLD, Config.base.x, Config.base.y, { core = true })
    setEventBanner("gold", "黄金雨", "天降财宝！全员获得 " .. gold .. " 金币", Config.base.x, Config.base.y, 6.0, 0)
    Bridge.Player.broadcast(Bridge.Util.colorText("ffdd44",
        string.format("【随机事件 · 黄金雨】天降财宝！全员获得 %d 金币！", gold)), 6)
    Bridge.Log.info("[Waves] 随机事件:黄金雨 wave=", wave, "gold=", gold)
end

---英雄祝福：所有玩家英雄回满生命与魔法
local function triggerHeroesBlessing()
    local healed = 0
    Bridge.Player.forEachUser(function(p)
        local hero = Hero.get(p)
        if hero ~= nil and Bridge.Unit.isAlive(hero) then
            local hx, hy = Bridge.Unit.getXY(hero)
            Bridge.Unit.setHp(hero, Bridge.Unit.getMaxHp(hero))
            local maxMana = Bridge.Unit.getState(hero, Bridge.CONST.UNIT_STATE_MAX_MANA) or 0
            Bridge.Unit.setState(hero, Bridge.CONST.UNIT_STATE_MANA, maxMana)
            Bridge.Effect.onUnit(VFX_BLESS, hero, "origin", 1.4)
            Bridge.Effect.floatText("英雄祝福!", hx, hy, { r = 130, g = 230, b = 255, size = 0.024 })
            healed = healed + 1
        end
    end)
    if healed > 0 then
        setEventBanner("bless", "英雄祝福", "星辰之力灌注，所有英雄生命与魔法全部恢复", Config.base.x, Config.base.y, 6.0, 0)
        Bridge.Player.broadcast(Bridge.Util.colorText("66ddff",
            "【随机事件 · 英雄祝福】星辰之力灌注，所有英雄生命与魔法全部恢复！"), 6)
    end
    Bridge.Log.info("[Waves] 随机事件:英雄祝福 healed=", healed)
end

---敌方突袭：额外一波怪从随机一路杀出（不影响清波判定）
---@param wave integer
local function triggerEnemyRaid(wave)
    spawnRaid(wave)
    Bridge.Player.broadcast(Bridge.Util.colorText("ff6644",
        "【随机事件 · 敌方突袭】亡灵偏师从侧翼杀出！击杀可获额外赏金！"), 6)
    for i = 1, #Config.spawnPoints do
        local pt = Config.spawnPoints[i]
        Bridge.Player.pingMinimap(pt.x, pt.y, 4, 255, 60, 60)
    end
    Bridge.Log.info("[Waves] 随机事件:敌方突袭 wave=", wave)
end

---倒计时开始时的随机事件判定（每 4 波保底 + 概率额外触发）
---@param wave integer 即将到来的波次
local function tryTriggerWaveEvent(wave)
    if Defense.state.isGameOver or wave <= 1 or _activeEvent ~= nil then
        return
    end
    local evCfg = Config.waveEvents
    local guaranteed = (wave % (evCfg.interval or 4)) == 0
    if not guaranteed and math.random(1, 100) > (evCfg.chance or 0.2) * 100 then
        return
    end

    local roll = math.random(3)
    if roll == 1 then
        triggerGoldenRain(wave)
    elseif roll == 2 then
        triggerHeroesBlessing()
    else
        triggerEnemyRaid(wave)
    end
end

---读取当前事件横幅数据（HUD 顶栏渲染用；过期/结束返回 nil）
---@return table|nil
function Waves.getActiveEvent()
    return _activeEvent -- 本地 HUD 查询只读；生命周期只能由同步心跳/死亡事件推进
end

------------------------------------------------------------------
-- 精英词缀（8 种，第 3 波起 1 个 / 第 5 波起 1~2 个）
------------------------------------------------------------------

---按波次抽取本波词缀（不重复；有序数组；高难度可提前开放与提高双词缀概率）
---@param waveIdx integer
---@return table[]
local function pickWaveAffixes(waveIdx)
    local startWave = Config.affixStartWave or 3
    local multiChance = Config.affixMultiChance or 0.4
    local extraAffix = 0
    if type(EnemyScaling.getDifficultyConfig) == "function" then
        local dc = EnemyScaling.getDifficultyConfig()
        extraAffix = (dc ~= nil and dc.extraAffix) or 0
    end
    if extraAffix > 0 then
        startWave = math.max(2, startWave - 1)
        multiChance = math.min(0.85, multiChance + 0.25)
    end
    if waveIdx < startWave then
        return {}
    end
    local pool = Config.affixes
    local count = 1
    if (waveIdx >= (Config.affixMultiStartWave or 5) or extraAffix > 0) and math.random() < multiChance then
        count = 2
    end
    -- 抽取不重复词缀（有序 bag 洗牌，防异步）
    local bag = {}
    for i = 1, #pool do
        bag[i] = pool[i]
    end
    for i = #bag, 2, -1 do
        local j = math.random(i)
        bag[i], bag[j] = bag[j], bag[i]
    end
    local picked = {}
    for i = 1, math.min(count, #bag) do
        picked[i] = bag[i]
    end
    return picked
end

---应用全部词缀到精英单位（体型、染色、多词缀乘区合并）
---@param u unit
---@param item table 出怪队列项
local function applyElite(u, item)
    local damage = item.damage
    local flags = { aoe = false, elementShield = false, thorns = false, regenAura = false, hasteAura = false, deathSplit = false }
    local hpMul = 1.0
    local armorBonus = 0
    local spdMul = 1.0

    for i = 1, #_waveAffixes do
        local affix = _waveAffixes[i]
        if affix.dmgMul ~= nil then
            damage = damage * affix.dmgMul
        end
        if affix.hpMul ~= nil then
            hpMul = hpMul * affix.hpMul
        end
        if affix.armorBonus ~= nil then
            armorBonus = armorBonus + affix.armorBonus
        end
        if affix.spdMul ~= nil then
            spdMul = spdMul * affix.spdMul
        end
        if affix.aoe and not (item.isBoss and item.shockWindup > 0) then
            -- 锁地首领已有可反制的震荡，不叠一层无预警结算；狂暴的攻击乘区照常。
            flags.aoe = true
        end
        if affix.elementShield then
            flags.elementShield = true
        end
        if affix.thorns then
            flags.thorns = true
        end
        if affix.regenAura then
            flags.regenAura = true
        end
        if affix.hasteAura then
            flags.hasteAura = true
        end
        if affix.deathSplit then
            flags.deathSplit = true
        end
    end

    if hpMul ~= 1.0 then
        Bridge.Unit.setMaxHp(u, Bridge.Unit.getMaxHp(u) * hpMul, true)
    end
    if damage ~= item.damage then
        Bridge.Unit.setBaseDamage(u, damage)
    end
    if armorBonus > 0 then
        Bridge.Unit.addArmor(u, armorBonus)
    end
    if spdMul ~= 1.0 then
        local spd = Bridge.Unit.getMoveSpeed(u) or 270
        Bridge.Unit.setMoveSpeed(u, math.min(522, spd * spdMul))
    end
    local names = {}
    for i = 1, #_waveAffixes do
        names[i] = _waveAffixes[i].name
    end
    local affixLabel = "【精英·" .. table.concat(names, "+") .. "】"
    -- 词缀光环在精英身上常驻可见（元素护盾/荆棘/回复光环/加速光环各一种）
    local extraFx = {}
    for key, model in Bridge.Util.safePairs(ELITE_AURA_FX) do
        if flags[key] then
            extraFx[#extraFx + 1] = { model = model, point = "origin" }
        end
    end
    UnitMarker.attach(u, {
        overheadFx = [[Abilities\Spells\NightElf\BattleRoar\RoarTarget.mdl]],
        originFx = [[Abilities\Spells\Orc\CommandAura\CommandAura.mdl]],
        extraFx = extraFx,
        tint = { 255, 145, 130, 255 },
        scale = item.scale * 1.28,
        label = affixLabel,
        color = { 255, 180, 70 },
    })

    _eliteUnits[u] = {
        damage = damage,
        flags = flags,
        tick = math.random(0, 5),
    }
end

---亡语分裂：死亡时分裂为 2 只食尸鬼（各继承 40% 生命）
---@param elite unit
local function deathSplitSpawn(elite)
    local owner = Bridge.Player.owner(elite)
    local ex, ey = Bridge.Unit.getXY(elite)
    local wave = Defense.state.currentWave
    local sm = EnemyScaling.getSpawnMult()
    local hp = (300 + wave * 60) * sm.hp
    local dmg = (12 + wave * 3) * sm.dmg
    for i = 1, 2 do
        local px, py = Bridge.Util.polarOffset(ex, ey, 80, i * 180)
        local u = Bridge.Unit.create(owner, "ugho", px, py, 270)
        if u ~= nil then
            Bridge.Unit.setStats(u, { maxHp = hp, damage = dmg, armor = 1 + sm.armor, scale = 0.9 })
            _activeMonsters[u] = { bounty = 6, wave = wave }
            Defense.state.aliveMonsters = Defense.state.aliveMonsters + 1
            Equipment.watchUnit(u)
            Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
        end
    end
    Bridge.Effect.burst([[Abilities\Spells\Undead\RaiseSkeletonWarrior\RaiseSkeletonWarrior.mdx]], ex, ey, { core = true })
end

---精英共享行为循环（1s）：狂暴震荡 / 回复光环 / 加速光环
local function eliteTick()
    if Defense.state.isGameOver then
        return false
    end
    -- 波次随机事件是否占用窗口是共享状态，不能由某个客户端刷新 HUD 来清理。
    if _activeEvent ~= nil then
        _activeEvent.secondsLeft = math.max(0, _activeEvent.secondsLeft - 1)
        if _activeEvent.secondsLeft == 0 then _activeEvent = nil end
    end
    -- 突袭事件期间追踪存活突袭兵实时坐标并周期闪烁小地图信号
    if _activeEvent ~= nil and _activeEvent.key == "raid" then
        local firstAlive = nil
        for i = #_raidList, 1, -1 do
            local ru = _raidList[i]
            if not Bridge.Unit.isAlive(ru) or _raidUnits[ru] == nil then
                table.remove(_raidList, i)
            else
                firstAlive = ru
            end
        end
        if firstAlive ~= nil then
            local rx, ry = Bridge.Unit.getXY(firstAlive)
            _activeEvent.x = rx
            _activeEvent.y = ry
            _raidPingTick = _raidPingTick + 1
            if _raidPingTick % 5 == 0 then
                Bridge.Player.pingMinimap(rx, ry, 2.5, 255, 90, 70)
            end
        end
    end
    for u, st in Bridge.Util.safePairs(_eliteUnits) do
        if not Bridge.Unit.isAlive(u) then
            _eliteUnits[u] = nil
        else
            st.tick = st.tick + 1
            local flags = st.flags
            local owner = Bridge.Player.owner(u)
            local ux, uy = Bridge.Unit.getXY(u)

            -- 狂暴：每 6 秒释放一次震荡波
            if flags.aoe and st.tick % 6 == 0 then
                local targets = Bridge.Unit.enumInRange(ux, uy, 320, function(t)
                    return Bridge.Unit.isAlive(t)
                        and Bridge.Unit.isEnemy(t, owner)
                        and not Bridge.Unit.isStructure(t)
                end)
                if #targets > 0 then
                    Bridge.Effect.timed(BOSS_VFX_STOMP, ux, uy, 1.0, 1.3)
                    Bridge.Effect.timed(ELITE_VFX_WAVE, ux, uy, 0.9, 1.2)
                    Bridge.Effect.floatText("精英震荡!", ux, uy, { r = 255, g = 90, b = 60, size = 0.022 })
                    for i = 1, #targets do
                        Damage.fire { source = u, target = targets[i], amount = st.damage * 1.6, type = Damage.TYPE_MAGIC }
                    end
                end
            end

            -- 回复光环：每 2 秒治疗 450 码内友军 3% 最大生命
            if flags.regenAura and st.tick % 2 == 0 then
                local allies = Bridge.Unit.enumInRange(ux, uy, 450, function(t)
                    return Bridge.Unit.isAlive(t)
                        and Bridge.Unit.isEnemy(t, owner) == false
                        and not Bridge.Unit.isStructure(t)
                        and Bridge.Unit.getMaxHp(t) > 0
                end)
                for i = 1, #allies do
                    local a = allies[i]
                    local heal = Bridge.Unit.getMaxHp(a) * 0.03
                    if Bridge.Unit.getHp(a) < Bridge.Unit.getMaxHp(a) then
                        Bridge.Unit.heal(a, heal)
                        Bridge.Effect.onUnit([[Abilities\Spells\Human\HealingSpray\HealingSprayTarget.mdx]], a, "origin", 0.9)
                    end
                end
            end

            -- 加速光环：抬升 450 码内友军移速至基准 ×1.3（首见记录基准，防叠加，限敌方阵营）
            if flags.hasteAura then
                local allies = Bridge.Unit.enumInRange(ux, uy, 450, function(t)
                    return Bridge.Unit.isAlive(t)
                        and not Bridge.Unit.isStructure(t)
                        and not Bridge.Unit.isEnemy(t, owner)
                end)
                for i = 1, #allies do
                    local a = allies[i]
                    if _auraBoosted[a] == nil then
                        _auraBoosted[a] = Bridge.Unit.getMoveSpeed(a) or 270
                    end
                    Bridge.Unit.setMoveSpeed(a, math.min(522, _auraBoosted[a] * 1.3))
                    -- 光环影响标记：受影响单位身上常驻光环特效（纯表现，不参与数值）
                    BuffManager.apply(a, { key = "affix_haste_mark", duration = HASTE_MARK_DURATION })
                end
            end
        end
    end
    -- 清理已死亡单位的加速抬升记录
    for u, base in Bridge.Util.safePairs(_auraBoosted) do
        if not Bridge.Unit.isAlive(u) then
            _auraBoosted[u] = nil
        end
    end
end

---词缀钩子：元素护盾（ON_DAMAGE_PRE 减元素伤害）与 荆棘（ON_DAMAGE_POST 反弹）
local function registerAffixHooks()
    EventBus.on("ON_DAMAGE_PRE", function(ctx)
        local st = _eliteUnits[ctx.target]
        if st ~= nil and st.flags.elementShield and ctx.element ~= nil then
            ctx.amount = ctx.amount * 0.4
        end
    end)
    EventBus.on("ON_DAMAGE_POST", function(ctx)
        local st = _eliteUnits[ctx.target]
        if st ~= nil and st.flags.thorns and not ctx.isSecondary and (ctx.finalAmount or 0) >= 1 then
            Damage.fire {
                source = ctx.target, target = ctx.source,
                amount = ctx.finalAmount * 0.12,
                type = Damage.TYPE_MAGIC, silent = true, isSecondary = true,
            }
        end
    end)
end

------------------------------------------------------------------
-- 波次刷怪主流程
------------------------------------------------------------------

---构建单波展平后的出怪队列（按三路轮流分配出生点）
---@param waveCfg table
---@param waveIdx integer
---@return table[]
local function buildSpawnQueue(waveCfg, waveIdx)
    local queue = {}
    local laneCount = #Config.spawnPoints
    local idx = 0
    for g = 1, #waveCfg.groups do
        local grp = waveCfg.groups[g]
        for _ = 1, grp.count do
            idx = idx + 1
            local laneIndex = grp.breacher and waveCfg.mainLane or ((idx - 1) % laneCount) + 1
            local lane = Config.spawnPoints[laneIndex]
            queue[idx] = {
                breacher = grp.breacher,
                shockWindup = grp.shockWindup or 0,
                typeId = grp.typeId,
                hp = grp.hp,
                damage = grp.damage,
                armor = grp.armor,
                bounty = grp.bounty,
                scale = grp.scale,
                isBoss = grp.isBoss,
                elite = grp.elite,
                bossCfg = grp.bossCfg,
                wave = waveIdx,
                x = lane.x,
                y = lane.y,
            }
        end
    end
    return queue
end

---BOSS 召唤援军并计入本波清场统计
---@param boss unit
---@param summon table { typeId, count, hp, damage }
local function summonBossMinions(boss, summon)
    local owner = Bridge.Player.owner(boss)
    local bx, by = Bridge.Unit.getXY(boss)
    local waveIdx = Defense.state.currentWave
    local sm = EnemyScaling.getSpawnMult()
    for i = 1, summon.count do
        local deg = ((i - 1) / summon.count) * 360
        local px, py = Bridge.Util.polarOffset(bx, by, 200, deg)
        local u = Bridge.Unit.create(owner, summon.typeId, px, py, 270)
        if u ~= nil then
            Bridge.Unit.setStats(u, { maxHp = summon.hp * sm.hp, damage = summon.damage * sm.dmg, armor = 4 + sm.armor })
            _activeMonsters[u] = { bounty = 15, wave = waveIdx }
            Defense.state.aliveMonsters = Defense.state.aliveMonsters + 1
            Equipment.watchUnit(u)
            Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
        end
    end
    Bridge.Effect.timed(BOSS_VFX_DOOM, bx, by, 1.2, 1.5, { core = true })
end

---BOSS 周期技能循环：范围震荡 + 70%/40% 召唤援军 + 半血狂暴（参数由波次配置驱动）
---@param boss unit
---@param cfg table bossCfg 或 Config.bossSkill
---@param windup number 锁地前摇秒数，0 保留即发震荡
local function startBossSkillLoop(boss, cfg, windup)
    local fountainType = Bridge.Util.s2id(Config.fountain.typeId)
    local interval = cfg.interval or 7.0
    local radius = cfg.radius or 280
    local baseDamage = cfg.damage or 90
    local summon1 = cfg.summon1
    local summon2 = cfg.summon2
    local enrageRatio = cfg.enrageRatio or 0.5
    local enrageMul = cfg.enrageMul or 1.6
    local summoned70 = false
    local summoned40 = false
    local enraged = false

    Bridge.Timer.every(interval, function()
        if Defense.state.isGameOver or _bossUnit ~= boss or not Bridge.Unit.isAlive(boss) then
            return false
        end

        local bx, by = Bridge.Unit.getXY(boss)
        local hp = Bridge.Unit.getHp(boss)
        local maxHp = Bridge.Unit.getMaxHp(boss)
        local ratio = maxHp > 0 and (hp / maxHp) or 1

        -- 70% / 40% 血量召唤援军
        if not summoned70 and summon1 ~= nil and ratio <= 0.7 then
            summoned70 = true
            summonBossMinions(boss, summon1)
            Bridge.Player.broadcast(Bridge.Util.colorText("ff9933",
                string.format("【BOSS召唤】%s 召唤了 %d 只 %s援军！", Bridge.Unit.name(boss), summon1.count, "亡灵")), 6)
        end
        if not summoned40 and summon2 ~= nil and ratio <= 0.4 then
            summoned40 = true
            summonBossMinions(boss, summon2)
            Bridge.Player.broadcast(Bridge.Util.colorText("ff9933",
                string.format("【BOSS召唤】%s 召唤了 %d 只 %s援军！", Bridge.Unit.name(boss), summon2.count, "恶魔")), 6)
        end

        -- 半血狂暴，震荡伤害提升
        if not enraged and ratio <= enrageRatio then
            enraged = true
            Bridge.Effect.timed(BOSS_VFX_STOMP, bx, by, 1.2, 2.0, { core = true })
            Bridge.Player.broadcast(Bridge.Util.colorText("ff33cc",
                string.format("【BOSS狂暴】%s 陷入狂暴，暗影震荡伤害大幅提升！", Bridge.Unit.name(boss))), 8)
        end

        GroundShock.cast(boss, {
            x = bx, y = by, radius = radius, windup = windup, fountainType = fountainType,
            damage = baseDamage * (enraged and enrageMul or 1.0),
            isCurrent = function()
                return not Defense.state.isGameOver and _bossUnit == boss and Bridge.Unit.isAlive(boss)
            end,
        })
    end)
end

local _skippingNow = false

---获取指定波次配置（第 1..10 波读 Config.waves；第 11+ 波按无尽波次缩放生成）
---@param waveIdx integer
---@return table|nil
local function getWaveConfig(waveIdx)
    local base = Config.waves[waveIdx]
    if base ~= nil then
        return base
    end
    local normalTotal = #Config.waves
    if not Defense.state.endlessMode or waveIdx <= normalTotal or normalTotal <= 0 then
        return nil
    end
    local endlessIdx = waveIdx - normalTotal
    local tplIdx = math.min(normalTotal, math.max(1, normalTotal - 2 + ((endlessIdx - 1) % 3)))
    local tpl = Config.waves[tplIdx]
    if tpl == nil then
        return nil
    end
    local mult = 1 + 0.22 * endlessIdx
    local groups = {}
    for i = 1, #tpl.groups do
        local g = tpl.groups[i]
        groups[i] = {
            typeId = g.typeId,
            count = g.count,
            hp = math.floor((g.hp or 1000) * mult + 0.5),
            damage = math.floor((g.damage or 30) * mult + 0.5),
            armor = (g.armor or 2) + endlessIdx * 2,
            bounty = (g.bounty or 20) + endlessIdx * 6,
            scale = g.scale,
            isBoss = g.isBoss or (i == #tpl.groups and endlessIdx % 2 == 0),
            elite = g.elite or (i == 1),
            breacher = false,
            bossCfg = g.bossCfg,
            shockWindup = g.shockWindup,
        }
    end
    return {
        name = string.format("无尽第 %d 波", endlessIdx),
        clearBonus = (tpl.clearBonus or 500) + endlessIdx * 120,
        mainLane = tpl.mainLane or 2,
        groups = groups,
    }
end

---检查当前波次是否全部清空
local function checkWaveClear()
    local st = Defense.state
    if st.isGameOver or not _spawningFinished or st.aliveMonsters > 0 then
        return
    end

    local waveIdx = st.currentWave
    local waveCfg = getWaveConfig(waveIdx)
    local bonus = waveCfg and waveCfg.clearBonus or 0

    EventBus.emitWaveState(waveIdx, "clear", Waves.getCurrentAffixKeys())
    if bonus > 0 then
        Bridge.Player.forEachUser(function(p)
            Bridge.Player.addGold(p, bonus)
        end)
    end

    -- 无尽波次额外清波资源与局外记录
    local normalTotal = #Config.waves
    if st.endlessMode and waveIdx > normalTotal then
        local endlessIdx = waveIdx - normalTotal
        Equipment.addForgeStones(endlessIdx + 1)
        local okMeta, MetaProgression = pcall(require, "systems.meta_progression")
        if okMeta and type(MetaProgression) == "table" and type(MetaProgression.recordMaxField) == "function" then
            Bridge.Player.forEachUser(function(_, pid)
                MetaProgression.recordMaxField(pid, "bestEndless", endlessIdx)
            end)
        end
        if endlessIdx % 2 == 0 then
            Talent.grantGoldToAll()
        end
    end

    Bridge.Player.broadcast(
        Bridge.Util.colorText("33ccff", string.format("【清波奖励】已击退第 %d 波，全员获得 %d 金币！", waveIdx, bonus)),
        6
    )
    EventBus.emitWaveState(waveIdx, "reward", Waves.getCurrentAffixKeys())

    -- 清波三选一：全员额外获得一次天赋选择（15% 紫卡）
    Talent.grantWavePicks()

    if waveIdx >= normalTotal and not st.endlessMode then
        st.wavePhase = "波次结束"
        st.canStartEndless = true
        Defense.refreshBoard()
        Bridge.Player.broadcast(
            Bridge.Util.colorText("ffcc00",
                string.format("【波次结束】%d 波进攻已全部击退！摧毁北方亡灵主城即可获胜，或点击「开启无尽」/ 输入 -endless 挑战无尽试炼！", normalTotal)),
            12
        )
    elseif st.endlessMode then
        startCountdown(waveIdx + 1, 20)
    else
        startCountdown(waveIdx + 1, Config.prepareNextWave)
    end
end

---开始指定波次的刷怪流程
---@param waveIdx integer
local function spawnWave(waveIdx)
    if Defense.state.isGameOver then
        return
    end

    local waveCfg = getWaveConfig(waveIdx)
    if waveCfg == nil then
        return
    end

    Defense.state.currentWave = waveIdx
    Defense.state.wavePhase = "进攻中"
    _spawningFinished = false
    _waveAffixes = {}
    Defense.refreshBoard()

    Bridge.Player.broadcast(
        Bridge.Util.colorText("ffaa00", string.format("【进攻开始】%s 来袭！", waveCfg.name)),
        6
    )
    for i = 1, #Config.spawnPoints do
        local pt = Config.spawnPoints[i]
        Bridge.Player.pingMinimap(pt.x, pt.y, 4, 255, 160, 40)
    end

    -- 第 3 波起抽取本波词缀（高难度第 2 波起；若该波无精英标记，自动赋能 BOSS 或前 2 名先锋）
    _waveAffixes = pickWaveAffixes(waveIdx)
    for i = 1, #_waveAffixes do
        local affix = _waveAffixes[i]
        Bridge.Player.broadcast(Bridge.Util.colorText(affix.color,
            string.format("【精英词缀】本波出现「%s」强化部队！%s", affix.name, affix.counter or "")), 7)
    end
    EventBus.emitWaveState(waveIdx, "spawn", Waves.getCurrentAffixKeys())

    local queue = buildSpawnQueue(waveCfg, waveIdx)
    if #_waveAffixes > 0 and #queue > 0 then
        local hasElite = false
        for i = 1, #queue do
            if queue[i].elite then
                hasElite = true
                break
            end
        end
        if not hasElite then
            local markedBoss = false
            for i = 1, #queue do
                if queue[i].isBoss then
                    queue[i].elite = true
                    markedBoss = true
                end
            end
            if not markedBoss then
                for i = 1, math.min(2, #queue) do
                    queue[i].elite = true
                end
            end
        end
    end
    local total = #queue
    local cursor = 0
    local enemy = Bridge.Player.get(Config.enemyPlayerIndex)
    local sm = EnemyScaling.getSpawnMult()

    local affixNames = {}
    for i = 1, #_waveAffixes do
        affixNames[i] = _waveAffixes[i].key
    end
    Bridge.Log.info("[Waves] 开始刷出第", waveIdx, "波, 数量=", total, "词缀=", #affixNames > 0 and table.concat(affixNames, "+") or "无")

    if total == 0 then
        _spawningFinished = true
        checkWaveClear()
        return
    end

    _spawnTimer = Bridge.Timer.every(Config.spawnInterval, function()
        if Defense.state.isGameOver then
            _spawnTimer = nil
            return false
        end

        cursor = cursor + 1
        local item = queue[cursor]
        if item ~= nil then
            local u = Bridge.Unit.create(enemy, item.typeId, item.x, item.y, 270)
            if u ~= nil then
                Bridge.Unit.setStats(u, {
                    maxHp = item.hp * sm.hp,
                    damage = item.damage * sm.dmg,
                    armor = item.armor + sm.armor,
                    scale = item.scale,
                })
                _activeMonsters[u] = {
                    bounty = item.bounty,
                    isBoss = item.isBoss,
                    elite = item.elite,
                    wave = item.wave,
                }
                Defense.state.aliveMonsters = Defense.state.aliveMonsters + 1
                Equipment.watchUnit(u)
                if item.elite and #_waveAffixes > 0 then
                    applyElite(u, item)
                end
                if item.breacher then Frontline.watchBreacher(u) end
                Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
                if item.isBoss then
                    _bossUnit = u
                    UnitMarker.attach(u, {
                        overheadFx = [[Abilities\Spells\Other\Doom\DoomTarget.mdl]],
                        originFx = [[Abilities\Spells\Human\MarkOfChaos\MarkOfChaosTarget.mdl]],
                        label = "【波次BOSS】",
                        color = { 255, 90, 240 },
                        size = 0.026,
                        z = 80,
                    })
                    startBossSkillLoop(u, item.bossCfg or Config.bossSkill, item.shockWindup)
                    Bridge.Log.info(
                        "[Waves] BOSS属性生效校验 HP=",
                        Bridge.Unit.getHp(u),
                        "/",
                        Bridge.Unit.getMaxHp(u),
                        "Armor=",
                        Bridge.Unit.getArmor(u)
                    )
                    Bridge.Player.broadcast(
                        Bridge.Util.colorText("ff33cc",
                            string.format("【BOSS登场】%s 现身！注意走位躲避暗影震荡！", Bridge.Unit.name(u))),
                        7
                    )
                end
            end
        end

        if cursor >= total then
            _spawningFinished = true
            _spawnTimer = nil
            checkWaveClear()
            return false
        end
    end)
end

---开启波次倒计时
---@param waveIdx integer 下一波编号
---@param seconds number 倒计时秒数
startCountdown = function(waveIdx, seconds)
    if Defense.state.isGameOver then
        return
    end
    Defense.state.wavePhase = "准备中"
    Defense.refreshBoard()

    local title = string.format("第 %d 波倒计时", waveIdx)
    local waveCfg = getWaveConfig(waveIdx)
    local mainLane = waveCfg and Config.spawnPoints[waveCfg.mainLane]
    if mainLane then
        local count = 0
        for i = 1, #waveCfg.groups do
            local group = waveCfg.groups[i]
            if group.breacher then count = count + group.count end
        end
        if count > 0 then
            Bridge.Player.broadcast(Bridge.Util.colorText("ffad54", string.format(
                "【主攻预警】%s：%d 名破阵精英将沿此路进攻。主英雄回防标记建筑可中断破阵！", mainLane.name, count)), seconds)
            Bridge.Player.pingMinimap(mainLane.x, mainLane.y, 4, 255, 100, 30)
        end
    end
    Bridge.Log.info("[Waves] 开始第", waveIdx, "波倒计时, 秒数=", seconds)

    _countdownHandle = Bridge.Timer.countdown(seconds, title, function()
        _countdownHandle = nil
        if not _skippingNow then
            Defense.state.skipStreak = 0
        end
        spawnWave(waveIdx)
    end)

    -- ON_WAVE_STATE(prepare) 派发（旧通道 wave.countdown 同步保留）+ 波次间隙随机事件判定
    EventBus.emitWaveState(waveIdx, "prepare", Waves.getCurrentAffixKeys(), seconds)
    tryTriggerWaveEvent(waveIdx)
end

---处理波次/突袭怪物死亡：发放赏金、装备掉落、亡语分裂并检测清波
---@param dyingUnit unit
---@param killingUnit unit
local function onUnitDeath(dyingUnit, killingUnit)
    if Defense.state.isGameOver then return end
    -- 突袭单位（随机事件）：独立结算，不计清波
    local raidBounty = _raidUnits[dyingUnit]
    if raidBounty ~= nil then
        _raidUnits[dyingUnit] = nil
        for i = #_raidList, 1, -1 do
            if _raidList[i] == dyingUnit then
                table.remove(_raidList, i)
                break
            end
        end
        _raidRemain = math.max(0, _raidRemain - 1)
        if _activeEvent ~= nil and _activeEvent.key == "raid" then
            _activeEvent.remain = _raidRemain
            if _raidRemain <= 0 then
                _activeEvent = nil
                Bridge.Player.broadcast(Bridge.Util.colorText("66ff66", "【随机事件 · 敌方突袭】突袭部队已全歼！"), 5)
            end
        end
        if killingUnit ~= nil and not Defense.state.isGameOver then
            local owner = Bridge.Player.owner(killingUnit)
            if owner ~= nil and Bridge.Player.isUser(owner) then
                Bridge.Player.addGold(owner, raidBounty)
                local dx, dy = Bridge.Unit.getXY(dyingUnit)
                Bridge.Effect.floatText("+" .. raidBounty .. "G", dx, dy, { r = 255, g = 215, b = 40 })
            end
        end
        EventBus.emitUnitKill({ killer = killingUnit, victim = dyingUnit, kind = "normal", wave = Defense.state.currentWave })
        return
    end

    local info = _activeMonsters[dyingUnit]
    if info == nil then
        return
    end

    local eliteState = _eliteUnits[dyingUnit]
    _activeMonsters[dyingUnit] = nil
    _eliteUnits[dyingUnit] = nil
    if _bossUnit == dyingUnit then
        _bossUnit = nil
    end

    Defense.state.aliveMonsters = math.max(0, Defense.state.aliveMonsters - 1)
    Defense.state.totalKills = Defense.state.totalKills + 1

    if killingUnit ~= nil and not Defense.state.isGameOver then
        local killerOwner = Bridge.Player.owner(killingUnit)
        if killerOwner ~= nil and Bridge.Player.isUser(killerOwner) then
            Bridge.Player.addGold(killerOwner, info.bounty)
            local dx, dy = Bridge.Unit.getXY(dyingUnit)
            Bridge.Effect.floatText("+" .. info.bounty .. "G", dx, dy, { r = 255, g = 215, b = 40 })
        end
    end

    -- 亡语分裂词缀：死亡时分裂小怪（使用清理前保存的 eliteState）
    if info.elite and eliteState ~= nil and eliteState.flags.deathSplit then
        deathSplitSpawn(dyingUnit)
    end

    -- 装备掉落：BOSS/精英/普通分层概率
    local dropKind = "normal"
    if info.isBoss then
        dropKind = (info.wave ~= nil and info.wave >= Defense.state.totalWaves) and "finalboss" or "boss"
    elseif info.elite then
        dropKind = "elite"
    end
    Equipment.dropFromKill(killingUnit, dyingUnit, dropKind)

    -- 击杀 BOSS：全员获得金卡三选一
    if info.isBoss then
        Talent.grantGoldToAll()
    end

    -- ON_UNIT_KILL（旧通道 enemy.killed 同步保留）
    EventBus.emitUnitKill({
        killer = killingUnit, victim = dyingUnit,
        kind = dropKind, wave = info.wave,
        isBoss = info.isBoss, isElite = info.elite,
    })

    checkWaveClear()
end

---定期向未推进的存活怪物重发进攻基地指令
local function reissueMonsterOrders()
    if Defense.state.isGameOver then
        return false
    end
    for u in Bridge.Util.safePairs(_activeMonsters) do
        if Bridge.Unit.isAlive(u) then
            Bridge.Unit.issueAttackMove(u, Config.base.x, Config.base.y)
        else
            if _bossUnit == u then
                _bossUnit = nil
            end
            _activeMonsters[u] = nil
        end
    end
end

---查询当前是否处于波次准备倒计时阶段
---@return boolean
function Waves.isCountingDown()
    return not Defense.state.isGameOver and _countdownHandle ~= nil
end

---跳过当前倒计时立即出怪（递增 skipStreak 勇敢连击）
---@return boolean 是否成功跳过
function Waves.skipCountdown()
    if Defense.state.isGameOver or _countdownHandle == nil then
        return false
    end
    local handle = _countdownHandle
    _countdownHandle = nil
    Defense.state.skipStreak = (Defense.state.skipStreak or 0) + 1
    _skippingNow = true
    handle.finishNow()
    _skippingNow = false
    return true
end

---第 10 波清波后手动开启无尽试炼波次（不影响摧毁亡灵主城触发一次性胜利）
---@param p player|nil
---@return boolean
function Waves.startEndless(p)
    local st = Defense.state
    if st.isGameOver then
        return false
    end
    if not st.canStartEndless then
        if p ~= nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("ff9933", "需先击退第 10 波常规进攻后才能开启无尽试炼！"), 4)
        end
        return false
    end
    if st.endlessMode then
        if p ~= nil then
            Bridge.Player.msg(p, Bridge.Util.colorText("cccccc", "无尽试炼已在进行中。"), 4)
        end
        return false
    end
    st.endlessMode = true
    st.canStartEndless = false
    st.totalWaves = math.max(st.totalWaves or 10, (st.currentWave or 10) + 1)
    Bridge.Player.broadcast(Bridge.Util.colorText("c084fc",
        "【无尽试炼开启】虚空裂隙涌出无尽大军！每波掉落大量金币与强化石，摧毁亡灵主城仍可随时凯旋！"), 8)
    startCountdown((st.currentWave or #Config.waves) + 1, 15)
    return true
end

---读取本波词缀 key 列表（有序；HUD 词缀条数据源）
---@return string[]
function Waves.getCurrentAffixKeys()
    local keys = {}
    for i = 1, #_waveAffixes do
        keys[i] = _waveAffixes[i].key
    end
    return keys
end

---读取本波词缀完整定义列表（HUD Tooltip 用）
---@return table[]
function Waves.getCurrentAffixes()
    local list = {}
    for i = 1, #_waveAffixes do
        list[i] = _waveAffixes[i]
    end
    return list
end

---[测试钩子] 抽取指定波次词缀（冒烟测试用；会覆盖当前波词缀状态）
---@param waveIdx integer
---@return string[] 词缀 key 列表
function Waves.debugPickWaveAffixes(waveIdx)
    _waveAffixes = pickWaveAffixes(waveIdx)
    return Waves.getCurrentAffixKeys()
end

---[测试钩子] 触发一次波次间隙事件判定（冒烟测试用；返回本次产生的横幅数据）
---@param waveIdx integer
---@return table|nil
function Waves.debugTryWaveEvent(waveIdx)
    _activeEvent = nil
    tryTriggerWaveEvent(waveIdx)
    local ev = Waves.getActiveEvent()
    _activeEvent = nil
    return ev
end

---启动波次系统（已合并波次间隙随机事件）
function Waves.start()
    Bridge.Event.onUnitDeath(onUnitDeath)
    if Defense.state.endlessMode and (Defense.state.currentWave or 0) >= (Defense.state.totalWaves or 10) then
        Defense.state.totalWaves = (Defense.state.currentWave or 10) + 1
    end
    Bridge.Timer.every(Config.reissueInterval, reissueMonsterOrders)
    Bridge.Timer.every(1.0, eliteTick)
    registerAffixHooks()
    if Bridge.Sync ~= nil and type(Bridge.Sync.on) == "function" then
        local okSync, UiSync = pcall(require, "core.ui_sync")
        if okSync and type(UiSync) == "table" and type(UiSync.register) == "function" then
            UiSync.register("startEndless", function(p)
                Waves.startEndless(p)
            end)
        end
    end
    startCountdown(1, Config.prepareFirstWave)

    Bridge.Log.info("[Waves] 波次系统启动（8 词缀 / 每 4 波保底随机事件 / ON_WAVE_STATE 四态）")
end

return Waves
