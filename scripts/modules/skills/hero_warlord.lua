---[L3] 斗神·破军（H001 Ogrh）专属重做模块（方案 A：血燃巨斧·断岳狂战）
---WL1 破军血铠（A022）：损失生命每 10% 叠 1 层（上限 8 层），每层 +4% 全伤减免、+6 攻/+3% 物理暴击、+6% 主动增伤，击杀回血 4%
---WL2 Q 断岳蓄力斩（A005）：点方向可打断三档蓄力（最长 1.8s，E 态加速 35%）；举斧顶点放缓蓄势，打断/蓄满高速暴劈
---WL3 W 破阵跃击（A006）：Amrf 抛物线腾空砸地，280 码物理震地 + 轻微外推普通怪 + 5s「碎甲裂痕」供 Q/R 引爆
---WL4 E 燃血战体（A007）：消耗 15% 当前生命（至少留 1 HP）换高额护盾 + 护甲/吸血/移速 + 体型放大 1.18x + Q 蓄力提速 35%
---WL5 R 斗神灭阵·天崩斩（A008）：贴身三段近战推进劈斩，终段爆裂停步、引爆碎甲裂痕并按损血附带最高 +60% 绝境斩杀增伤

local Bridge = require "bridge.engine_bridge"
local EventBus = require "core.event_bus"
local Match = require "core.match_state"
local Entity = require "core.entity"
local Damage = require "core.damage_pipeline"
local BuffManager = require "core.buff_manager"
local AttrManager = require "core.attr_manager"

---@class HeroWarlord
local Warlord = {}

local WARLORD_TYPE = Bridge.Util.s2id("H001")
local ABIL_Q = Bridge.Util.s2id("A005")
local ABIL_W = Bridge.Util.s2id("A006")
local ABIL_E = Bridge.Util.s2id("A007")
local ABIL_R = Bridge.Util.s2id("A008")

local KEY_BLOOD_ARMOR  = "warlord_blood_armor"
local KEY_BLOOD_STANCE = "warlord_blood_stance"
local KEY_BLOOD_SHIELD = "warlord_blood_shield"
local KEY_SUNDER       = "warlord_sunder"
local KEY_STAGGER      = "warlord_stagger"
local ATTR_BLOOD       = "warlord_blood"
local ATTR_STANCE      = "warlord_stance"

local VFX = {
    chargeAura    = [[warlord\models\WarlordChargeAura.mdx]],
    chargePreview = [[warlord\models\WarlordChargePreview.mdx]],
    cleaveArc     = [[warlord\models\WarlordCleaveArc.mdx]],
    quakeRing     = [[warlord\models\WarlordQuakeRing.mdx]],
    cataclysm     = [[warlord\models\WarlordCataclysm.mdx]],
    bloodAura     = [[warlord\models\WarlordBloodAura.mdx]],
    warStomp      = [[Abilities\Spells\Orc\WarStomp\WarStompCaster.mdx]],
    fireExplode   = [[Abilities\Spells\Other\Incinerate\FireLordDeathExplode.mdx]],
    faerie        = [[Abilities\Spells\NightElf\FaerieFire\FaerieFireTarget.mdl]],
    innerFire     = [[Abilities\Spells\Human\InnerFire\InnerFireTarget.mdl]],
    holyHeal      = [[Abilities\Spells\Human\HolyBolt\HolyBoltSpecialArt.mdx]],
}

local SFX = {
    charge      = [[Abilities\Spells\NightElf\Immolation\ImmolationTarget1.wav]],
    chargeTier  = [[Units\Orc\HeroBladeMaster\CriticalStrike.wav]],
    cleave      = [[Sound\Units\Combat\MetalHeavyChopFlesh1.wav]],
    cleaveSteel = [[Sound\Units\Combat\MetalHeavySliceMetal1.wav]],
    shockwave   = [[Abilities\Spells\Orc\Shockwave\Shockwave.wav]],
    leap        = [[Abilities\Spells\Orc\WindWalk\WindWalk.wav]],
    slam        = [[Units\Orc\HeroTaurenChieftain\WarStompBirth1.wav]],
    quake       = [[Abilities\Spells\Orc\EarthQuake\EarthquakeRock.wav]],
    berserk     = [[Units\Orc\Grunt\BerserkerCaster.wav]],
    roar        = [[Abilities\Spells\NightElf\BattleRoar\BattleRoar.wav]],
    cataclysm   = [[Abilities\Spells\Human\FlameStrike\FlameStrikeTargetWaveNonLoop1.wav]],
    flameImpact = [[Abilities\Weapons\LordofFlameMissile\HeroFlameLordMissileImpact.wav]],
    sunderPop   = [[Sound\Units\Combat\MetalHeavyBashStone1.wav]],
}

local function preloadWarlordSounds()
    if type(Bridge.PreloadSound) ~= "function" then
        return
    end
    for _, path in Bridge.Util.safePairs(SFX) do
        Bridge.PreloadSound(path)
    end
end

local function playSfxLayers(layers, x, y, z)
    if type(Bridge.PlaySoundLayer) == "function" then
        Bridge.PlaySoundLayer(layers, x, y, z or 70)
        return
    end
    if type(Bridge.PlaySoundAt) ~= "function" then
        return
    end
    for i = 1, #layers do
        local item = layers[i]
        if item ~= nil and item.path ~= nil then
            local delay = item.delay or 0
            local opts = { volume = item.volume or 122, pitch = item.pitch or 1.0, channel = item.channel or 0 }
            if delay <= 0 then
                Bridge.PlaySoundAt(item.path, x, y, z or 70, item.cd or 0.06, opts)
            else
                Bridge.Timer.after(delay, function()
                    if not Match.isOver() then
                        Bridge.PlaySoundAt(item.path, x, y, z or 70, item.cd or 0.06, opts)
                    end
                end)
            end
        end
    end
end

local _inited = false
local _chargeSeq = 0
local _leapSeq = 0
local _rampageSeq = 0
local _chargeState = {}   -- unit -> charge session
local _leapState = {}     -- unit -> leap session
local _rampageState = {}  -- unit -> rampage session
local _scaleSeq = {}      -- unit -> integer token for timeScale reset
local _lastTiersByPid = {} -- pid -> integer

---@return table
local function cfg()
    return require("config.balance_cfg").warlord
end

local function isWarlordUnit(u)
    return u ~= nil and u ~= 0 and Bridge.Unit.typeId(u) == WARLORD_TYPE
end

local function heroPidOf(u)
    if u == nil or u == 0 then
        return nil
    end
    local pid = Entity.getHeroPid(u)
    if pid ~= nil then
        return pid
    end
    local owner = Bridge.Player.owner(u)
    if owner == nil then
        return nil
    end
    return Bridge.Player.idOf(owner)
end

local function isGameEnded()
    return Match.isOver()
end

local function isWarlordActiveForPid(pid)
    if pid == nil then
        return false
    end
    if Entity.getHeroSpecWidget(pid) == "warlord" then
        return true
    end
    return Entity.getHeroPassiveKey(pid) == "warlord"
end

---读取破军状态栏数据（HUD 微件数据源）
---@param pid integer
---@return table
function Warlord.getState(pid)
    return Entity.ensureHeroSpec(pid, "warlord", {
        tiers = 0,
        drPct = 0,
        ampPct = 0,
        shieldRemain = 0,
        shieldMax = 0,
        stanceActive = false,
        charging = false,
        chargeRatio = 0,
        chargeTier = 1,
    })
end

local function getHeroPower(caster)
    local lv = math.max(1, Bridge.Hero.getLevel(caster) or 1)
    local strVal = math.max(0, Bridge.Hero.getStr(caster, true) or 0)
    local ap = math.max(0, (Bridge.Unit.getBaseDamage(caster) or 0) + 5)
    return lv, strVal, ap
end

local function applySlowSafe(target, ratio, duration)
    local ok, Skills = pcall(require, "modules.skills")
    if ok and type(Skills) == "table" and type(Skills.applySlow) == "function" then
        Skills.applySlow(target, ratio, duration)
    end
end

local function destroyFxList(list)
    if list == nil then
        return
    end
    for i = 1, #list do
        if list[i] ~= nil then
            Bridge.Effect.destroy(list[i])
            list[i] = nil
        end
    end
end

local function enumEnemiesSorted(owner, x, y, radius, extraFilter)
    local list = Bridge.Unit.enumInRange(x, y, radius, function(u)
        if not Bridge.Unit.isAlive(u) or Bridge.Unit.isStructure(u) or not Bridge.Unit.isEnemy(u, owner) then
            return false
        end
        if extraFilter ~= nil and not extraFilter(u) then
            return false
        end
        return true
    end)
    table.sort(list, function(a, b)
        return Bridge.Unit.handleId(a) < Bridge.Unit.handleId(b)
    end)
    return list
end

local function enumCorridorEnemies(owner, ox, oy, dx, dy, length, halfWidth)
    local half = length * 0.5
    local midX, midY = ox + dx * half, oy + dy * half
    local searchR = math.sqrt(half * half + halfWidth * halfWidth) + 1
    return enumEnemiesSorted(owner, midX, midY, searchR, function(u)
        local ux, uy = Bridge.Unit.getXY(u)
        local along, across = Bridge.Util.corridorProjection(ox, oy, dx, dy, ux, uy)
        return along >= -1e-6 and along <= length + 1e-6 and math.abs(across) <= halfWidth + 1e-6
    end)
end

local function safeSetTimeScale(hero, scale)
    if type(Bridge.Unit.setTimeScale) == "function" then
        Bridge.Unit.setTimeScale(hero, scale)
    end
end

local function safeSetScale(hero, scale)
    if type(Bridge.Unit.setScale) == "function" then
        Bridge.Unit.setScale(hero, scale, scale, scale)
    end
end

local function safeSetFlyHeight(hero, height, speed)
    if type(Bridge.Unit.setFlyHeight) == "function" then
        Bridge.Unit.setFlyHeight(hero, height, speed or 0)
    end
end

local function safeSetFacing(hero, deg)
    if type(Bridge.Unit.setFacing) == "function" then
        Bridge.Unit.setFacing(hero, deg)
    end
end

---计算破军当前血铠层数 (0..8)
local function calcBloodTiers(hero)
    if hero == nil or hero == 0 or not Bridge.Unit.isAlive(hero) then
        return 0
    end
    local p = cfg().passive
    local hp = math.max(0, Bridge.Unit.getHp(hero) or 0)
    local maxHp = math.max(1, Bridge.Unit.getMaxHp(hero) or 1)
    local missingPct = math.max(0, math.floor((1 - hp / maxHp) * 100 + 1e-6))
    return math.min(p.maxTiers, math.floor(missingPct / p.stepPct))
end

---同步破军血铠属性池、常驻微光与状态栏数值
local function syncBloodState(pid, hero)
    if pid == nil then
        return 0
    end
    local p = cfg().passive
    local st = Warlord.getState(pid)
    local tiers = (hero ~= nil and hero ~= 0 and Bridge.Unit.isAlive(hero)) and calcBloodTiers(hero) or 0

    if _lastTiersByPid[pid] ~= tiers then
        _lastTiersByPid[pid] = tiers
        if tiers > 0 then
            AttrManager.setSource(pid, ATTR_BLOOD, {
                dmg = tiers * p.atkPerTier,
                crit = tiers * p.critPerTier,
            })
        else
            AttrManager.removeSource(pid, ATTR_BLOOD)
        end
        AttrManager.recalc(pid)
    end

    if hero ~= nil and hero ~= 0 and Bridge.Unit.isAlive(hero) then
        if tiers >= p.glowMinTier then
            BuffManager.apply(hero, { key = KEY_BLOOD_ARMOR, duration = 1.2 })
        elseif BuffManager.get(hero, KEY_BLOOD_ARMOR) ~= nil then
            BuffManager.remove(hero, KEY_BLOOD_ARMOR)
        end
        local shield = BuffManager.get(hero, KEY_BLOOD_SHIELD)
        local remain = shield ~= nil and math.max(0, math.floor(shield.data.remain or 0)) or 0
        st.shieldRemain = remain
        if remain <= 0 then
            st.shieldMax = 0
        end
        st.stanceActive = BuffManager.get(hero, KEY_BLOOD_STANCE) ~= nil
    else
        st.shieldRemain = 0
        st.shieldMax = 0
        st.stanceActive = false
    end

    st.tiers = tiers
    st.drPct = math.floor(tiers * p.drPerTier * 100 + 0.5)
    st.ampPct = math.floor(tiers * p.dmgAmpPerTier * 100 + 0.5)
    return tiers
end

---动态更新破军命令卡技能标题与说明
local function labelHero(hero)
    if hero == nil or hero == 0 or not isWarlordUnit(hero) then
        return
    end
    if Bridge.Unit.getAbilityLevel(hero, ABIL_Q) > 0 then
        Bridge.setAbilityTip(hero, ABIL_Q, "断岳蓄力斩 [Q]")
        Bridge.setAbilityUberTip(hero, ABIL_Q,
            "锁定方向举斧蓄力（最长 1.8 秒，燃血战体缩短至 1.33 秒），期间移动、按 S 或施放其他技能可随时提前斩出。"
            .. "|n蓄力越久伤害、斩距（340~640 码）与宽度越高；满蓄附带 0.6 秒震慑停步与熔岩余震，命中【碎甲裂痕】额外 +35% 伤害。")
    end
    if Bridge.Unit.getAbilityLevel(hero, ABIL_W) > 0 then
        Bridge.setAbilityTip(hero, ABIL_W, "破阵跃击 [W]")
        Bridge.setAbilityUberTip(hero, ABIL_W,
            "抛物线腾空跃向目标点，重砸 280 码敌人造成物理伤害、外推小兵并刻下 5 秒【碎甲裂痕】，供 Q 与 R 终段引爆增伤 35%。")
    end
    if Bridge.Unit.getAbilityLevel(hero, ABIL_E) > 0 then
        Bridge.setAbilityTip(hero, ABIL_E, "燃血战体 [E]")
        Bridge.setAbilityUberTip(hero, ABIL_E,
            "主动消耗 15% 当前生命（至少保留 1 血）化为 6 秒高额血燃护盾，获 +8 护甲、+14% 吸血、+45 移速，体型增大且 Q 蓄力速度加快 35%。")
    end
    if Bridge.Unit.getAbilityLevel(hero, ABIL_R) > 0 then
        Bridge.setAbilityTip(hero, ABIL_R, "斗神灭阵·天崩斩 [R]")
        Bridge.setAbilityUberTip(hero, ABIL_R,
            "【终极技能】沿前方连续推进三记巨斧重劈，终段引爆 360 码烈焰天崩、停步 0.7 秒并引爆碎甲裂痕；自身损血越多终段斩杀伤害越高（最高 +60%）。")
    end
end

---对破军状态与视觉做安全清理（死亡/局终/复活统一入口）
local function cleanupSessions(hero)
    if hero == nil or hero == 0 then
        return
    end
    local cst = _chargeState[hero]
    if cst ~= nil then
        _chargeState[hero] = nil
        destroyFxList(cst.fx)
        safeSetTimeScale(hero, 1.0)
        local pid = heroPidOf(hero)
        if pid ~= nil then
            local st = Warlord.getState(pid)
            st.charging = false
            st.chargeRatio = 0
            st.chargeTier = 1
        end
    end
    local lst = _leapState[hero]
    if lst ~= nil then
        _leapState[hero] = nil
        safeSetFlyHeight(hero, 0, 0)
    end
    if _rampageState[hero] ~= nil then
        _rampageState[hero] = nil
    end
    safeSetScale(hero, 1.0)
end

---检查目标是否带碎甲裂痕，若命中则消耗并返回增伤倍率
local function consumeSunderBonus(target, bonusRatio)
    local b = BuffManager.get(target, KEY_SUNDER)
    if b == nil then
        return 1.0, false
    end
    BuffManager.remove(target, KEY_SUNDER)
    return 1.0 + (bonusRatio or 0.35), true
end

------------------------------------------------------------------
-- WL2: Q 断岳蓄力斩（可随时打断的三档蓄力）
------------------------------------------------------------------
local function updateChargeVisuals(cst, tier, ratio)
    local pid = heroPidOf(cst.caster)
    if pid ~= nil then
        local st = Warlord.getState(pid)
        st.charging = true
        st.chargeRatio = ratio
        st.chargeTier = tier
    end
    if cst.previewFx ~= nil then
        local q = cfg().q
        local curLen = q.minLen + (q.maxLen - q.minLen) * ratio
        local scale = curLen / 420.0
        if type(Bridge.Effect.setScale) == "function" then
            Bridge.Effect.setScale(cst.previewFx, scale)
        end
    end
end

local function abortCharge(caster)
    local cst = _chargeState[caster]
    if cst == nil then
        return
    end
    _chargeState[caster] = nil
    destroyFxList(cst.fx)
    safeSetTimeScale(caster, 1.0)
    local pid = heroPidOf(caster)
    if pid ~= nil then
        local st = Warlord.getState(pid)
        st.charging = false
        st.chargeRatio = 0
        st.chargeTier = 1
    end
end

---结算并挥出断岳斩（提前打断或蓄满共用统一出口）
local function releaseCharge(caster, reason)
    local cst = _chargeState[caster]
    if cst == nil then
        return false
    end
    _chargeState[caster] = nil
    destroyFxList(cst.fx)

    local pid = heroPidOf(caster)
    if pid ~= nil then
        local st = Warlord.getState(pid)
        st.charging = false
        st.chargeRatio = 0
        st.chargeTier = 1
    end

    -- 死亡、局终或硬控期间绝不挥空
    if isGameEnded() or not Bridge.Unit.isAlive(caster) or BuffManager.isPaused(caster) then
        safeSetTimeScale(caster, 1.0)
        return false
    end

    local q = cfg().q
    local ratio = math.max(0, math.min(1, cst.progress or 0))
    local tier = 1
    if ratio >= q.tier2Ratio then
        tier = 3
    elseif ratio >= q.tier1Ratio then
        tier = 2
    end

    local length = q.minLen + (q.maxLen - q.minLen) * ratio
    local halfWidth = q.halfWidths[tier] or q.halfWidths[1]
    local mult = q.minMult + (q.maxMult - q.minMult) * ratio
    local lv, strVal = getHeroPower(caster)
    local baseDmg = (q.dmgBase + lv * q.dmgPerLv + strVal * q.dmgPerStr) * mult
    local exFlags = pid ~= nil and Entity.ensureHeroSpec(pid, "exclusive_flags", {}) or {}
    local fullQCrit = (tier == 3 and exFlags.warlord_full_q_crit == true)
    if fullQCrit then
        baseDmg = baseDmg * 1.50
    end
    local owner = Bridge.Player.owner(caster)
    local ox, oy = Bridge.Unit.getXY(caster)
    local dx, dy, yawDeg = cst.dx, cst.dy, cst.yawDeg

    -- 动作匹配：迅速切回高速劈砍把举起的斧子狠狠砸下，0.28s 后复位 1.0
    safeSetFacing(caster, yawDeg)
    pcall(Bridge.Unit.setAnimation, caster, "attack slam")
    safeSetTimeScale(caster, q.releaseTimeScale)
    local sToken = (_scaleSeq[caster] or 0) + 1
    _scaleSeq[caster] = sToken
    Bridge.Timer.after(q.releaseRecoverDelay, function()
        if _scaleSeq[caster] == sToken and _chargeState[caster] == nil and Bridge.Unit.typeId(caster) ~= 0 then
            safeSetTimeScale(caster, 1.0)
        end
    end)

    -- 表现随档位显著强化（缩放、沿锁定方向推进、2/3 档追加走廊裂地连爆）
    local arcScale = 0.88 + ratio * 0.54
    local fxDist = length * 0.40
    local ax, ay = ox + dx * fxDist, oy + dy * fxDist
    Bridge.Effect.timed(VFX.cleaveArc, ax, ay, 0.72, { scale = arcScale, yawDeg = yawDeg }, { core = true })
    if tier >= 2 then
        Bridge.Effect.timed(VFX.warStomp, ox + dx * (length * 0.52), oy + dy * (length * 0.52),
            0.85, 0.98 + ratio * 0.38, { core = true })
        Bridge.Effect.timed(VFX.fireExplode, ox + dx * (length * 0.34), oy + dy * (length * 0.34),
            0.60, 0.78 + ratio * 0.26, { core = true })
    end
    if tier >= 3 then
        local ex, ey = ox + dx * (length * 0.66), oy + dy * (length * 0.66)
        Bridge.Effect.timed(VFX.cataclysm, ex, ey, 1.20, { scale = 1.20, yawDeg = yawDeg }, { core = true })
        Bridge.Effect.timed(VFX.quakeRing, ex, ey, 0.92, 1.24, { core = true })
        Bridge.Timer.after(0.08, function()
            if not isGameEnded() then
                Bridge.Effect.timed(VFX.fireExplode, ox + dx * (length * 0.84), oy + dy * (length * 0.84), 0.75, 1.02, { core = true })
            end
        end)
        playSfxLayers({
            { path = SFX.shockwave,   volume = 110, pitch = 0.88, cd = 0.06 },
            { path = SFX.slam,        volume = 112, pitch = 0.94, cd = 0.06 },
            { path = SFX.cleave,      volume = 96,  pitch = 0.88, cd = 0.06 },
            { path = SFX.cataclysm,   volume = 98,  pitch = 0.96, delay = 0.06, cd = 0.06 },
        }, ax, ay, 75)
    elseif tier == 2 then
        playSfxLayers({
            { path = SFX.cleave,      volume = 110, pitch = 0.95, cd = 0.06 },
            { path = SFX.shockwave,   volume = 98,  pitch = 1.00, cd = 0.06 },
            { path = SFX.cleaveSteel, volume = 86,  pitch = 0.94, cd = 0.06 },
        }, ax, ay, 70)
    else
        playSfxLayers({
            { path = SFX.cleave,      volume = 108, pitch = 1.04, cd = 0.06 },
            { path = SFX.cleaveSteel, volume = 88,  pitch = 1.06, cd = 0.06 },
        }, ax, ay, 65)
    end

    local tagLabel = fullQCrit and "极意必暴!" or (tier == 3 and "满蓄断岳!" or (tier == 2 and "重劈!" or (reason == "early" and "瞬斩!" or "斩!")))
    Bridge.Effect.floatText(string.format("%s %d", tagLabel, math.floor(baseDmg)), ax, ay, {
        r = 255, g = tier == 3 and 210 or 150, b = tier == 3 and 80 or 70,
        size = 0.023 + tier * 0.002, z = 62,
    })

    local targets = enumCorridorEnemies(owner, ox, oy, dx, dy, length, halfWidth)
    for i = 1, #targets do
        local u = targets[i]
        local sunderMult, sunderHit = consumeSunderBonus(u, q.sunderBonus)
        local dealt = Damage.fire {
            source = caster, target = u,
            amount = baseDmg * sunderMult, type = Damage.TYPE_PHYSICAL,
        }
        if sunderHit and dealt > 0 then
            local ux, uy = Bridge.Unit.getXY(u)
            Bridge.Effect.timed(VFX.fireExplode, ux, uy, 0.60, 1.05)
            playSfxLayers({
                { path = SFX.sunderPop, volume = 96, pitch = 1.04, cd = 0.14 },
            }, ux, uy, 60)
            Bridge.Effect.floatText("碎甲破击!", ux, uy, { r = 255, g = 110, b = 60, size = 0.021, z = 58 })
        end
        if Bridge.Unit.isAlive(u) then
            if tier == 3 then
                BuffManager.apply(u, { key = KEY_STAGGER, duration = q.tier2StaggerDur, pausesUnit = true })
                applySlowSafe(u, 0.35, 2.2)
            elseif tier == 2 then
                applySlowSafe(u, q.tier1SlowRatio, q.tier1SlowDur)
            end
        end
    end

    -- 3 档满蓄额外延迟 0.35s 熔岩余震（沿同锁定走廊）
    if tier == 3 then
        local afterDmg = baseDmg * q.aftershockRatio
        Bridge.Timer.after(q.aftershockDelay, function()
            if isGameEnded() then
                return
            end
            local cx, cy = ox + dx * (length * 0.65), oy + dy * (length * 0.65)
            Bridge.Effect.timed(VFX.quakeRing, cx, cy, 0.85, 1.08, { core = true })
            Bridge.Effect.timed(VFX.fireExplode, cx, cy, 0.85, 1.08, { core = true })
            playSfxLayers({
                { path = SFX.quake,       volume = 104, pitch = 0.94, cd = 0.08 },
                { path = SFX.flameImpact, volume = 96,  pitch = 0.98, cd = 0.08 },
            }, cx, cy, 70)
            local afterHits = enumCorridorEnemies(owner, ox, oy, dx, dy, length, halfWidth)
            for i = 1, #afterHits do
                Damage.fire {
                    source = caster, target = afterHits[i],
                    amount = afterDmg, type = Damage.TYPE_MAGIC,
                    element = "fire", isSecondary = true, isSkill = true,
                }
            end
        end)
    end
    return true
end

function Warlord.castQ(caster, tx, ty)
    if isGameEnded() or not Bridge.Unit.isAlive(caster) then
        return
    end
    -- 若已有旧蓄力，先清理保证不残留句柄或速度缩放
    abortCharge(caster)

    local q = cfg().q
    local ox, oy = Bridge.Unit.getXY(caster)
    local dx, dy, rawDist = Bridge.Util.directionTo(ox, oy, tx or ox, ty or oy, 0.001)
    if rawDist < 0.001 then
        dx, dy = 1, 0
    end
    local yawDeg = Bridge.Util.angleBetween(ox, oy, ox + dx * 100, oy + dy * 100)

    _chargeSeq = _chargeSeq + 1
    local token = _chargeSeq
    local fxList = {}
    local auraFx = Bridge.Effect.attach(VFX.chargeAura, caster, "origin")
    if auraFx ~= nil then fxList[#fxList + 1] = auraFx end
    local previewFx = Bridge.Effect.create(VFX.chargePreview, ox, oy, {
        scale = q.minLen / 420.0,
        yawDeg = yawDeg,
    })
    if previewFx ~= nil then fxList[#fxList + 1] = previewFx end

    local cst = {
        token = token,
        caster = caster,
        dx = dx,
        dy = dy,
        yawDeg = yawDeg,
        progress = 0,
        lastTier = 1,
        fx = fxList,
        previewFx = previewFx,
    }
    _chargeState[caster] = cst

    safeSetFacing(caster, yawDeg)
    pcall(Bridge.Unit.setAnimation, caster, "attack slam")
    safeSetTimeScale(caster, 1.0)
    updateChargeVisuals(cst, 1, 0)
    playSfxLayers({
        { path = SFX.charge,      volume = 88, pitch = 0.96, cd = 0.10 },
        { path = SFX.cleaveSteel, volume = 78, pitch = 0.88, cd = 0.10 },
    }, ox, oy, 65)

    -- 举斧到达蓄势顶点后放缓动画时间倍率，呈现沉重蓄力定格感
    Bridge.Timer.after(q.windupFreezeDelay, function()
        local cur = _chargeState[caster]
        if cur ~= nil and cur.token == token then
            if isGameEnded() or not Bridge.Unit.isAlive(caster) or BuffManager.isPaused(caster) then
                abortCharge(caster)
                return
            end
            safeSetTimeScale(caster, q.freezeTimeScale)
        end
    end)

    -- 0.08s 确定性推进蓄力条（不依赖 os.clock）
    local stepDt = 0.08
    Bridge.Timer.every(stepDt, function()
        local cur = _chargeState[caster]
        if cur == nil or cur.token ~= token then
            return false
        end
        if isGameEnded() or not Bridge.Unit.isAlive(caster) or BuffManager.isPaused(caster) then
            abortCharge(caster)
            return false
        end

        local speedMult = BuffManager.get(caster, KEY_BLOOD_STANCE) ~= nil and q.eSpeedMult or 1.0
        cur.progress = math.min(1.0, cur.progress + (stepDt * speedMult) / q.maxCharge)
        local tier = 1
        if cur.progress >= q.tier2Ratio then
            tier = 3
        elseif cur.progress >= q.tier1Ratio then
            tier = 2
        end
        updateChargeVisuals(cur, tier, cur.progress)

        if tier > cur.lastTier then
            cur.lastTier = tier
            local cx, cy = Bridge.Unit.getXY(caster)
            Bridge.Effect.timed(VFX.quakeRing, cx, cy, 0.45, tier == 3 and 0.82 or 0.60, { core = true })
            Bridge.Effect.floatText(tier == 3 and "断岳蓄满!" or "重劈蓄势!", cx, cy, {
                r = 255, g = tier == 3 and 220 or 165, b = 70, size = 0.023, z = 72,
            })
            playSfxLayers({
                { path = SFX.chargeTier, volume = 96, pitch = tier == 3 and 1.18 or 1.02, cd = 0.05 },
                { path = SFX.charge,     volume = 78, pitch = tier == 3 and 1.14 or 1.04, cd = 0.05 },
            }, cx, cy, 65)
        end

        if cur.progress >= 1.0 then
            releaseCharge(caster, "full")
            return false
        end
        return true
    end)
end

------------------------------------------------------------------
-- WL3: W 破阵跃击（抛物线腾空砸地 + 外推 + 碎甲裂痕）
------------------------------------------------------------------
function Warlord.castW(caster, tx, ty)
    if isGameEnded() or not Bridge.Unit.isAlive(caster) then
        return
    end
    local w = cfg().w
    local owner = Bridge.Player.owner(caster)
    local lv, strVal, ap = getHeroPower(caster)
    local sx, sy = Bridge.Unit.getXY(caster)
    local dx, dy, rawDist = Bridge.Util.directionTo(sx, sy, tx or sx, ty or sy, 0.001)
    if rawDist < 0.001 then
        dx, dy = 1, 0
        rawDist = 180
    end
    local dist = math.min(w.maxRange, rawDist)
    local ex, ey = sx + dx * dist, sy + dy * dist
    local yawDeg = Bridge.Util.angleBetween(sx, sy, ex, ey)

    _leapSeq = _leapSeq + 1
    local token = _leapSeq
    _leapState[caster] = { token = token }

    safeSetFacing(caster, yawDeg)
    pcall(Bridge.Unit.setAnimation, caster, "attack")
    Bridge.Effect.timed(VFX.warStomp, sx, sy, 0.55, 0.80, { core = true })
    playSfxLayers({
        { path = SFX.leap, volume = 96, pitch = 0.94, cd = 0.08 },
    }, sx, sy, 65)
    Bridge.Effect.floatText("破阵跃击!", sx, sy, { r = 255, g = 185, b = 80, size = 0.025, z = 62 })

    Bridge.Timer.after(w.startDelay, function()
        local lst = _leapState[caster]
        if lst == nil or lst.token ~= token then
            return
        end
        if isGameEnded() or not Bridge.Unit.isAlive(caster) then
            _leapState[caster] = nil
            safeSetFlyHeight(caster, 0, 0)
            return
        end

        if type(Bridge.Unit.enableFly) == "function" then
            Bridge.Unit.enableFly(caster)
        end

        local stepDt = 0.03
        local totalSteps = math.max(1, math.floor(w.flightDur / stepDt + 0.5))
        local step = 0
        local slamAnimSwitched = false
        local trailCount = 0

        Bridge.Timer.every(stepDt, function()
            local cur = _leapState[caster]
            if cur == nil or cur.token ~= token then
                return false
            end
            if isGameEnded() or not Bridge.Unit.isAlive(caster) then
                _leapState[caster] = nil
                safeSetFlyHeight(caster, 0, 0)
                return false
            end

            step = step + 1
            local t = math.min(1.0, step / totalSteps)
            local nx = sx + (ex - sx) * t
            local ny = sy + (ey - sy) * t
            local height = 4 * w.arcHeight * t * (1 - t)
            Bridge.Unit.setXY(caster, nx, ny)
            safeSetFlyHeight(caster, height, 0)

            if trailCount == 0 and t >= 0.34 then
                trailCount = 1
                Bridge.Effect.timed(VFX.fireExplode, nx, ny, 0.38, 0.68)
            elseif trailCount == 1 and t >= 0.66 then
                trailCount = 2
                Bridge.Effect.timed(VFX.fireExplode, nx, ny, 0.38, 0.78)
            end

            if not slamAnimSwitched and t >= 0.78 then
                slamAnimSwitched = true
                pcall(Bridge.Unit.setAnimation, caster, "attack slam")
            end

            if step < totalSteps then
                return true
            end

            -- 落地归零高度并引爆碎甲震地
            _leapState[caster] = nil
            safeSetFlyHeight(caster, 0, 0)
            Bridge.Effect.timed(VFX.quakeRing, ex, ey, 0.95, 1.18, { core = true })
            Bridge.Effect.timed(VFX.warStomp, ex, ey, 0.90, 1.30, { core = true })
            Bridge.Effect.timed(VFX.fireExplode, ex, ey, 0.70, 0.90, { core = true })
            playSfxLayers({
                { path = SFX.slam,  volume = 112, pitch = 0.94, cd = 0.08 },
                { path = SFX.quake, volume = 92,  pitch = 0.98, cd = 0.08 },
            }, ex, ey, 75)

            local dmg = w.dmgBase + lv * w.dmgPerLv + strVal * w.dmgPerStr + ap * w.dmgPerAp
            local targets = enumEnemiesSorted(owner, ex, ey, w.radius)
            for i = 1, #targets do
                local u = targets[i]
                Damage.fire {
                    source = caster, target = u,
                    amount = dmg, type = Damage.TYPE_PHYSICAL,
                }
                if Bridge.Unit.isAlive(u) then
                    applySlowSafe(u, w.slowRatio, w.slowDur)
                    -- 轻量外推普通单位（不推英雄/Boss，防破坏站位）
                    if not Bridge.Unit.isHero(u) then
                        local ux, uy = Bridge.Unit.getXY(u)
                        local pdx, pdy, pd = Bridge.Util.directionTo(ex, ey, ux, uy, 0.001)
                        if pd < 0.001 then pdx, pdy = dx, dy end
                        Bridge.Unit.setXY(u, ux + pdx * w.pushDist, uy + pdy * w.pushDist)
                    end
                    BuffManager.apply(u, {
                        key = KEY_SUNDER,
                        duration = w.sunderDur,
                        data = { fx = {} },
                        onAttach = function(h)
                            destroyFxList(h.data.fx)
                            local fx = Bridge.Effect.attach(VFX.faerie, h.target, "overhead")
                            if fx ~= nil then h.data.fx[#h.data.fx + 1] = fx end
                        end,
                        onDetach = function(h)
                            destroyFxList(h.data.fx)
                        end,
                    })
                end
            end
            return false
        end)
    end)
end

------------------------------------------------------------------
-- WL4: E 燃血战体（主动控血换盾 + 吸血护甲 + 体型放大 + Q 蓄力加速）
------------------------------------------------------------------
function Warlord.castE(caster)
    if isGameEnded() or not Bridge.Unit.isAlive(caster) then
        return
    end
    local e = cfg().e
    local pid = heroPidOf(caster)
    local lv, strVal = getHeroPower(caster)
    local curHp = math.max(1, Bridge.Unit.getHp(caster) or 1)
    local spend = math.min(math.max(0, curHp - 1), math.floor(curHp * e.hpCostPct))
    if spend > 0 then
        Bridge.Unit.setHp(caster, math.max(1, curHp - spend))
    end

    local shieldVal = math.floor(spend * e.shieldMult + e.shieldBase + lv * e.shieldPerLv + strVal * e.shieldPerStr)
    local hx, hy = Bridge.Unit.getXY(caster)
    pcall(Bridge.Unit.setAnimation, caster, "stand victory")
    Bridge.Effect.timed(VFX.quakeRing, hx, hy, 0.72, 0.86, { core = true })
    Bridge.Effect.timed(VFX.warStomp, hx, hy, 0.75, 1.10, { core = true })
    Bridge.Effect.floatText(string.format("燃血战体 +%d盾!", shieldVal), hx, hy, {
        r = 255, g = 95, b = 80, size = 0.026, z = 66,
    })
    playSfxLayers({
        { path = SFX.berserk, volume = 108, pitch = 0.96, cd = 0.08 },
        { path = SFX.charge,  volume = 88,  pitch = 1.00, cd = 0.08 },
    }, hx, hy, 70)

    -- 护盾 Buff
    BuffManager.apply(caster, {
        key = KEY_BLOOD_SHIELD,
        duration = e.duration,
        data = { remain = shieldVal, maxShield = shieldVal },
        onAttach = function()
            if pid ~= nil then
                Warlord.getState(pid).shieldMax = shieldVal
                syncBloodState(pid, caster)
            end
        end,
        onRefresh = function(h)
            h.data.remain = math.max(h.data.remain or 0, shieldVal)
            h.data.maxShield = math.max(h.data.maxShield or 0, shieldVal)
            if pid ~= nil then
                Warlord.getState(pid).shieldMax = h.data.maxShield
                syncBloodState(pid, caster)
            end
        end,
        onDetach = function()
            if pid ~= nil then
                syncBloodState(pid, caster)
            end
        end,
    })

    -- 战体增益 Buff（经 AttrManager + 体型缩放 + 常驻血燃特效，100% 自动回收）
    BuffManager.apply(caster, {
        key = KEY_BLOOD_STANCE,
        duration = e.duration,
        data = { pid = pid, fx = {} },
        onAttach = function(h)
            destroyFxList(h.data.fx)
            local fx = Bridge.Effect.attach(VFX.bloodAura, h.target, "origin")
            if fx ~= nil then h.data.fx[#h.data.fx + 1] = fx end
            safeSetScale(h.target, e.scale)
            if h.data.pid ~= nil then
                AttrManager.setSource(h.data.pid, ATTR_STANCE, {
                    armor = e.armor, leech = e.leech, spd = e.spd,
                })
                AttrManager.recalc(h.data.pid)
                syncBloodState(h.data.pid, h.target)
            end
        end,
        onRefresh = function(h)
            safeSetScale(h.target, e.scale)
            if h.data.pid ~= nil then
                syncBloodState(h.data.pid, h.target)
            end
        end,
        onDetach = function(h)
            destroyFxList(h.data.fx)
            safeSetScale(h.target, 1.0)
            if h.data.pid ~= nil then
                AttrManager.removeSource(h.data.pid, ATTR_STANCE)
                AttrManager.recalc(h.data.pid)
                syncBloodState(h.data.pid, h.target)
            end
        end,
    })

    if pid ~= nil then
        syncBloodState(pid, caster)
    end
end

------------------------------------------------------------------
-- WL5: R 斗神灭阵·天崩斩（贴身三段近战推进 + 绝境斩杀）
------------------------------------------------------------------
function Warlord.castR(caster, tx, ty)
    if isGameEnded() or not Bridge.Unit.isAlive(caster) then
        return
    end
    local r = cfg().r
    local owner = Bridge.Player.owner(caster)
    local lv, strVal = getHeroPower(caster)
    local sx, sy = Bridge.Unit.getXY(caster)
    local dx, dy, rawDist = Bridge.Util.directionTo(sx, sy, tx or sx, ty or sy, 0.001)
    if rawDist < 0.001 then
        dx, dy = 1, 0
    end
    local yawDeg = Bridge.Util.angleBetween(sx, sy, sx + dx * 100, sy + dy * 100)

    _rampageSeq = _rampageSeq + 1
    local token = _rampageSeq
    _rampageState[caster] = { token = token }

    safeSetFacing(caster, yawDeg)
    pcall(Bridge.Unit.setAnimation, caster, "spell")
    Bridge.Effect.timed(VFX.warStomp, sx, sy, 0.75, 1.38, { core = true })
    Bridge.Effect.floatText("斗神灭阵!", sx, sy, { r = 255, g = 215, b = 75, size = 0.029, z = 70 })
    playSfxLayers({
        { path = SFX.roar, volume = 108, pitch = 0.92, cd = 0.08 },
    }, sx, sy, 75)

    local animNames = { "attack", "attack - 2", "attack slam" }
    for stepIdx = 1, 3 do
        Bridge.Timer.after(r.stepDelays[stepIdx], function()
            local rst = _rampageState[caster]
            if rst == nil or rst.token ~= token then
                return
            end
            if isGameEnded() or not Bridge.Unit.isAlive(caster) then
                _rampageState[caster] = nil
                return
            end

            local cx, cy = Bridge.Unit.getXY(caster)
            local adv = r.stepAdvance[stepIdx] or 120
            local nx, ny = cx + dx * adv, cy + dy * adv
            Bridge.Unit.setXY(caster, nx, ny)
            safeSetFacing(caster, yawDeg)
            pcall(Bridge.Unit.setAnimation, caster, animNames[stepIdx])

            local sd = r.stepDmg[stepIdx]
            local dmg = sd.base + lv * sd.lv + strVal * sd.str
            local len = r.corridorLen[stepIdx]
            local hw = r.corridorHalfW[stepIdx]

            local yawShift = (stepIdx == 1 and -14) or (stepIdx == 2 and 14) or 0
            Bridge.Effect.timed(VFX.cleaveArc, nx + dx * (len * 0.40), ny + dy * (len * 0.40),
                0.78, { scale = 0.94 + stepIdx * 0.24, yawDeg = yawDeg + yawShift }, { core = true })
            if stepIdx == 1 then
                playSfxLayers({
                    { path = SFX.cleave,      volume = 108, pitch = 1.02, cd = 0.05 },
                    { path = SFX.cleaveSteel, volume = 90,  pitch = 1.04, cd = 0.05 },
                }, nx, ny, 75)
            elseif stepIdx == 2 then
                Bridge.Effect.timed(VFX.fireExplode, nx + dx * (len * 0.52), ny + dy * (len * 0.52), 0.70, 0.96, { core = true })
                playSfxLayers({
                    { path = SFX.cleave,      volume = 110, pitch = 0.94, cd = 0.05 },
                    { path = SFX.shockwave,   volume = 96,  pitch = 0.98, cd = 0.05 },
                    { path = SFX.flameImpact, volume = 88,  pitch = 1.04, cd = 0.05 },
                }, nx, ny, 75)
            else
                Bridge.Effect.timed(VFX.cleaveArc, nx + dx * (len * 0.42), ny + dy * (len * 0.42),
                    0.78, { scale = 1.35, yawDeg = yawDeg + 22 }, { core = true })
                playSfxLayers({
                    { path = SFX.slam,        volume = 114, pitch = 0.88, cd = 0.05 },
                    { path = SFX.cataclysm,   volume = 106, pitch = 0.94, delay = 0.04, cd = 0.05 },
                    { path = SFX.quake,       volume = 96,  pitch = 0.92, delay = 0.06, cd = 0.05 },
                }, nx, ny, 80)
            end

            local elem = stepIdx >= 2 and "fire" or nil
            local dtype = stepIdx >= 2 and Damage.TYPE_MAGIC or Damage.TYPE_PHYSICAL
            local seen = {}
            local hits = enumCorridorEnemies(owner, nx, ny, dx, dy, len, hw)
            for i = 1, #hits do
                seen[hits[i]] = true
            end
            if stepIdx == 3 then
                local txEnd, tyEnd = nx + dx * (len * 0.45), ny + dy * (len * 0.45)
                Bridge.Effect.timed(VFX.cataclysm, txEnd, tyEnd, 1.28, { scale = 1.35, yawDeg = yawDeg }, { core = true })
                Bridge.Effect.timed(VFX.quakeRing, txEnd, tyEnd, 1.05, 1.35, { core = true })
                -- 终段三向爆裂火环增强天崩视觉张力
                local perpX, perpY = -dy, dx
                Bridge.Effect.timed(VFX.fireExplode, txEnd + perpX * 135, tyEnd + perpY * 135, 0.72, 0.92)
                Bridge.Effect.timed(VFX.fireExplode, txEnd - perpX * 135, tyEnd - perpY * 135, 0.72, 0.92)
                Bridge.Effect.timed(VFX.fireExplode, txEnd + dx * 155, tyEnd + dy * 155, 0.78, 1.05, { core = true })
                local circleHits = enumEnemiesSorted(owner, txEnd, tyEnd, r.finaleRadius)
                for i = 1, #circleHits do
                    if not seen[circleHits[i]] then
                        seen[circleHits[i]] = true
                        hits[#hits + 1] = circleHits[i]
                    end
                end
                table.sort(hits, function(a, b)
                    return Bridge.Unit.handleId(a) < Bridge.Unit.handleId(b)
                end)
                _rampageState[caster] = nil
            end

            -- 终段按自身已损血量提供最高 +60% 绝境斩杀增伤
            local missingRatio = 1 - math.max(0, Bridge.Unit.getHp(caster) or 0) / math.max(1, Bridge.Unit.getMaxHp(caster) or 1)
            local execMult = (stepIdx == 3) and (1 + r.lowHpExecuteMaxBonus * math.min(1, missingRatio / 0.80)) or 1.0

            for i = 1, #hits do
                local u = hits[i]
                local sunderMult = 1.0
                if stepIdx == 3 then
                    sunderMult = select(1, consumeSunderBonus(u, r.sunderBonus))
                end
                Damage.fire {
                    source = caster, target = u,
                    amount = dmg * execMult * sunderMult,
                    type = dtype,
                    element = elem,
                }
                if stepIdx == 3 and Bridge.Unit.isAlive(u) then
                    BuffManager.apply(u, { key = KEY_STAGGER, duration = r.finaleStaggerDur, pausesUnit = true })
                    applySlowSafe(u, 0.40, 2.5)
                end
            end
        end)
    end
end

---供单元测试和提前释放直接调用（与 onSpellEndCast 等价）
function Warlord.releaseQ(caster)
    return releaseCharge(caster, "early")
end

---为新建或复活的破军初始化状态、血铠属性与命令卡
function Warlord.setupForPlayer(pid, hero)
    if pid == nil then
        return
    end
    _lastTiersByPid[pid] = nil
    Warlord.getState(pid)
    if hero ~= nil and hero ~= 0 then
        cleanupSessions(hero)
        labelHero(hero)
        syncBloodState(pid, hero)
    end
end

function Warlord.init()
    if _inited then
        return
    end
    _inited = true
    preloadWarlordSounds()

    Bridge.Event.onSpellEffect("A005", function(caster, _, tx, ty)
        Warlord.castQ(caster, tx, ty)
    end)
    Bridge.Event.onSpellEndCast("A005", function(caster)
        if _chargeState[caster] ~= nil then
            releaseCharge(caster, "early")
        end
    end)
    Bridge.Event.onSpellEffect("A006", function(caster, _, tx, ty)
        Warlord.castW(caster, tx, ty)
    end)
    Bridge.Event.onSpellEffect("A007", function(caster)
        Warlord.castE(caster)
    end)
    Bridge.Event.onSpellEffect("A008", function(caster, _, tx, ty)
        Warlord.castR(caster, tx, ty)
    end)

    -- WL1: 伤害前乘区（血铠攻击增幅 + 血铠全伤减免 + 血燃护盾吸收）
    EventBus.on("ON_DAMAGE_PRE", function(ctx)
        if ctx == nil or ctx.cancel or ctx.isSecondary then
            return
        end
        local p = cfg().passive
        if isWarlordUnit(ctx.source) then
            local srcPid = heroPidOf(ctx.source)
            if srcPid ~= nil and isWarlordActiveForPid(srcPid) then
                local tiers = calcBloodTiers(ctx.source)
                if tiers > 0 then
                    ctx.amount = (ctx.amount or 0) * (1 + tiers * p.dmgAmpPerTier)
                end
            end
        end

        if isWarlordUnit(ctx.target) and (ctx.amount or 0) > 0 then
            local tgtPid = heroPidOf(ctx.target)
            if tgtPid ~= nil and isWarlordActiveForPid(tgtPid) then
                local tiers = calcBloodTiers(ctx.target)
                if tiers > 0 then
                    ctx.amount = ctx.amount * (1 - tiers * p.drPerTier)
                end
                local shield = BuffManager.get(ctx.target, KEY_BLOOD_SHIELD)
                if shield ~= nil and ctx.amount > 0 then
                    local remain = (shield.data.remain or 0) - ctx.amount
                    if remain >= 0 then
                        shield.data.remain = remain
                        ctx.cancel = true
                        ctx.amount = 0
                    else
                        ctx.amount = -remain
                        shield.data.remain = 0
                        BuffManager.remove(ctx.target, KEY_BLOOD_SHIELD)
                    end
                end
                syncBloodState(tgtPid, ctx.target)
            end
        end
    end)

    -- WL1: 敌方原生普攻受击路径（血铠减免 + 血燃护盾吸收）
    EventBus.on("ON_HERO_ATTACK_DAMAGED", function(ctx)
        local hero = ctx ~= nil and ctx.target or nil
        if hero == nil or not isWarlordUnit(hero) then
            return
        end
        local pid = heroPidOf(hero)
        if pid == nil or not isWarlordActiveForPid(pid) then
            return
        end
        local raw = ctx.amount or 0
        if raw <= 0 then
            return
        end
        local p = cfg().passive
        local tiers = calcBloodTiers(hero)
        local remainDmg = raw
        if tiers > 0 then
            local reduced = raw * (tiers * p.drPerTier)
            ctx.absorbed = (ctx.absorbed or 0) + reduced
            remainDmg = remainDmg - reduced
        end
        local shield = BuffManager.get(hero, KEY_BLOOD_SHIELD)
        if shield ~= nil and remainDmg > 0 then
            local absorb = math.min(shield.data.remain or 0, remainDmg)
            shield.data.remain = (shield.data.remain or 0) - absorb
            ctx.absorbed = (ctx.absorbed or 0) + absorb
            if shield.data.remain <= 0 then
                BuffManager.remove(hero, KEY_BLOOD_SHIELD)
            end
        end
        syncBloodState(pid, hero)
    end)

    -- WL1: 击杀回复 4% 最大生命
    EventBus.on("ON_UNIT_KILL", function(ctx)
        local killer = ctx ~= nil and ctx.killer or nil
        if killer == nil or not isWarlordUnit(killer) or not Bridge.Unit.isAlive(killer) then
            return
        end
        local pid = heroPidOf(killer)
        if pid == nil or not isWarlordActiveForPid(pid) then
            return
        end
        local heal = math.max(1, (Bridge.Unit.getMaxHp(killer) or 0) * cfg().passive.killHealPct)
        local exFlags = Entity.ensureHeroSpec(pid, "exclusive_flags", {})
        if exFlags.warlord_blood_double == true then
            heal = heal * 2
        end
        Bridge.Unit.heal(killer, heal)
        Bridge.Effect.onUnit(VFX.innerFire, killer, "origin", 0.65)
        syncBloodState(pid, killer)
    end)

    Bridge.Event.onUnitDeath(function(dyingUnit)
        if not isWarlordUnit(dyingUnit) then
            return
        end
        cleanupSessions(dyingUnit)
        local pid = heroPidOf(dyingUnit)
        if pid ~= nil then
            syncBloodState(pid, dyingUnit)
        end
    end)

    EventBus.on("ON_WAVE_STATE", function(wave, phase)
        if wave == 1 and phase == "prepare" then
            Bridge.Player.forEachUser(function(_, pid)
                local h = Entity.getHero(pid)
                if isWarlordUnit(h) then
                    labelHero(h)
                end
            end)
        end
    end)
    EventBus.on("ON_HERO_CREATED", function(ctx)
        if ctx ~= nil and isWarlordUnit(ctx.hero) then
            labelHero(ctx.hero)
        end
    end)

    EventBus.on("ON_SPELL_CAST", function(ctx)
        if ctx == nil or not isWarlordUnit(ctx.caster) then
            return
        end
        if ctx.abilityId == ABIL_Q or ctx.abilityId == ABIL_W or ctx.abilityId == ABIL_E or ctx.abilityId == ABIL_R then
            local okCdr, Cdr = pcall(require, "core.cdr_manager")
            local cdr = (okCdr and type(Cdr) == "table" and type(Cdr.getHeroCdr) == "function" and ctx.pid ~= nil)
                and Cdr.getHeroCdr(ctx.pid) or 0
            if cdr > 0 and ctx.baseCd ~= nil then
                Bridge.Timer.after(ctx.baseCd * (1 - cdr / 100) + 0.1, function()
                    labelHero(ctx.caster)
                end)
            end
        end
    end)

    -- 0.5s 心跳：同步血铠层级与状态栏（及时响应回血/天赋/装备变化）
    Bridge.Timer.every(0.5, function()
        if isGameEnded() then
            return false
        end
        local function tickPid(pid)
            if isWarlordActiveForPid(pid) then
                local hero = Entity.getHero(pid)
                if hero ~= nil then
                    syncBloodState(pid, hero)
                end
            end
        end
        if type(Bridge.Player.activeUsers) == "function" then
            local users = Bridge.Player.activeUsers()
            for i = 1, #users do
                tickPid(Bridge.Player.idOf(users[i]))
            end
        elseif type(Bridge.Player.forEachUser) == "function" then
            Bridge.Player.forEachUser(function(_, pid)
                tickPid(pid)
            end)
        end
    end)

    Bridge.Log.info("[HeroWarlord] 斗神·破军（H001）方案 A 技能组 A005~A008 / 被动 A022 注册完成")
end

return Warlord
