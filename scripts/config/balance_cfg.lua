---平衡性数值配置（L2 纯数据，支持 -reload 热重载）
---需要反复微调的英雄/敌方数值集中于此；业务代码在调用时 require（勿在模块顶层缓存），
---这样 -reload 后新数值立即生效。

local BalanceCfg = {}

-- 铁幕统帅·霍克（H004）：2026-12 中度削弱（整体约 -20%，保留"肉盾统帅"定位）
-- 基础属性见 heroes_cfg.H004；R 冷却见 skills_cfg.skillCooldowns.A020
BalanceCfg.hawke = {
    -- 被动 A028 钢铁阵线
    passive = {
        allyRadius = 900,          -- 周边友军计数半径
        allyCountCap = 12,         -- 计入加成的友军上限
        allyArmorPer = 2,          -- 每名周边友军：自身 +护甲
        allyArmorCap = 24,
        allyDmgPer = 4,            -- 每名周边友军：自身 +攻击
        allyDmgCap = 48,
        armyAtkMult = 1.15,        -- 霍克存活：全军 AI 攻击倍率
        armyHpMult = 1.12,         -- 霍克存活：全军 AI 生命倍率
        armyArmor = 2,             -- 霍克存活：全军 AI 额外护甲
        regenPct = 0.015,          -- 每秒为半径内友军回复最大生命比例
        heroAuraArmor = 3,         -- 半径内友军玩家英雄：+护甲
        heroAuraDmgBase = 10,      -- 半径内友军玩家英雄：+攻击（基础 + 每级）
        heroAuraDmgPerLv = 2,
    },
    -- Q 裂阵盾击
    q = {
        dmgBase = 110, dmgPerLv = 22, dmgPerStr = 2.2, dmgPerAp = 1.2, dmgPerArmor = 3,
        radius = 260, dashRange = 260,
        slowRatio = 0.35, slowDur = 2.5,
        shieldBase = 220, shieldPerLv = 40, shieldPerStr = 4, shieldDur = 4.0,
        healPct = 0.06, healRadius = 450,
    },
    -- W 震荡壁垒
    w = {
        dmgBase = 100, dmgPerLv = 18, dmgPerStr = 2.0, dmgPerArmor = 3,
        radius = 340,
        shieldBase = 260, shieldPerLv = 80, shieldPerStr = 6, shieldDur = 8.0,
        healPct = 0.10, healRadius = 600,
        thornsDur = 8.0, thornsReflect = 0.40, thornsIcd = 0.5, thornsRadius = 280,
        thornsFlatPerStr = 1.2, thornsFlatPerLv = 10,
    },
    -- E 威慑破甲
    e = {
        dmgBase = 110, dmgPerLv = 20, dmgPerStr = 2.2,
        radius = 480,
        slowRatio = 0.35, slowDur = 3.5,
        vulnMult = 1.20, vulnDur = 4.0,
        healPerTarget = 0.02, healCap = 0.20,
    },
    -- R 全军总攻（冷却 28s 见 skills_cfg）
    r = {
        dmgBase = 220, dmgPerLv = 38, dmgPerStr = 4.5,
        radius = 520,
        slowRatio = 0.50, slowDur = 2.5,
        healPct = 0.22, healRadius = 1400,
        rallyTicks = 10,           -- 总攻持续秒数（1s 心跳递减）
        teamMult = 1.30,           -- 总攻期间全队伤害倍率（Damage.fire 路径）
        aiDmgMult = 1.45,          -- 总攻期间 AI 部队攻击倍率（与常驻光环相乘）
        aiSpeedMult = 1.25,        -- 总攻期间 AI 部队移速倍率
        selfDr = 0.30,             -- 自身减伤比例
        pulseBase = 60, pulsePerLv = 12, pulsePerStr = 1.5, pulseRadius = 350,
    },
}

-- 斗神·破军（H001）：方案 A 重做（血燃巨斧·断岳狂战）
-- 单位约定：时间=秒，范围/推开=地图距离，倍率/比例=0..1+
BalanceCfg.warlord = {
    -- 被动 A022 破军血铠
    passive = {
        stepPct = 10,              -- 每损失多少百分比生命叠 1 层（%）
        maxTiers = 8,              -- 最高层数（对应 80% 损血）
        drPerTier = 0.04,          -- 每层全伤减免比例（上限 0.32）
        dmgAmpPerTier = 0.06,      -- 每层主动伤害增幅比例（上限 0.48）
        atkPerTier = 6,            -- 每层经 AttrManager 提供的攻击力
        critPerTier = 3,           -- 每层经 AttrManager 提供的物理暴击率（%）
        killHealPct = 0.04,        -- 击杀回复最大生命比例
        glowMinTier = 4,           -- 达到该层数时挂血燃微光展示状态
    },
    -- Q 断岳蓄力斩（可随时打断三档蓄力）
    q = {
        maxCharge = 1.80,          -- 常态最大蓄力时长（秒）
        eSpeedMult = 1.35,         -- E 燃血战体期间蓄力加速倍率
        tier1Ratio = 0.35,         -- 1->2 档阈值比例
        tier2Ratio = 0.85,         -- 2->3 档（满蓄）阈值比例
        minLen = 340,              -- 瞬斩走廊长度
        maxLen = 640,              -- 满蓄走廊长度
        halfWidths = { 120, 145, 170 }, -- 三档走廊半宽
        dmgBase = 95, dmgPerLv = 20, dmgPerStr = 2.1,
        minMult = 1.00,            -- 0% 蓄力基础倍率
        maxMult = 2.40,            -- 100% 满蓄倍率
        tier1SlowRatio = 0.25,     -- 2 档减速比例
        tier1SlowDur = 2.0,        -- 2 档减速时长（秒）
        tier2StaggerDur = 0.60,    -- 3 档震慑停步时长（秒）
        aftershockDelay = 0.35,    -- 3 档熔岩余震延迟（秒）
        aftershockRatio = 0.45,    -- 3 档余震火属性伤害倍率（相对本次主斩）
        sunderBonus = 0.35,        -- 引爆 W 碎甲裂痕加伤比例
        windupFreezeDelay = 0.22,  -- 起手举斧顶点定格延迟（秒）
        freezeTimeScale = 0.06,    -- 蓄力定格时动作时间倍率
        releaseTimeScale = 1.80,   -- 斩落瞬间加速时间倍率
        releaseRecoverDelay = 0.28,-- 斩落后恢复正常动作速度延迟（秒）
    },
    -- W 破阵跃击
    w = {
        maxRange = 650,            -- 最大跃击距离
        startDelay = 0.06,         -- 起跳延迟（避开同帧改坐标退 CD，秒）
        flightDur = 0.36,          -- 空中飞行时长（秒）
        arcHeight = 210,           -- 抛物线最高腾空高度
        radius = 280,              -- 落地震地半径
        dmgBase = 90, dmgPerLv = 18, dmgPerStr = 1.9, dmgPerAp = 0.9,
        pushDist = 90,             -- 外推普通敌兵距离
        sunderDur = 5.0,           -- 碎甲裂痕持续时间（秒）
        sunderBonus = 0.35,        -- 印记被 Q/R 引爆时额外增伤比例
        slowRatio = 0.30, slowDur = 2.2,
    },
    -- E 燃血战体
    e = {
        hpCostPct = 0.15,          -- 消耗当前生命比例（保留至少 1 点生命）
        shieldMult = 2.20,         -- 消耗生命转护盾倍率
        shieldBase = 120, shieldPerLv = 20, shieldPerStr = 2.5,
        duration = 6.0,            -- 战体持续秒数
        armor = 8,                 -- 额外护甲
        leech = 14,                -- 额外全能吸血（%）
        spd = 45,                  -- 额外移速
        scale = 1.18,              -- 狂战体型缩放
        chargeSpeedMult = 1.35,    -- 与 q.eSpeedMult 对齐
    },
    -- R 斗神灭阵·天崩斩（贴身三段近战推进）
    r = {
        windup = 0.25,             -- 起手踏地延迟（秒）
        stepDelays = { 0.25, 0.65, 1.15 }, -- 三段劈斩时刻（秒）
        stepAdvance = { 120, 140, 140 },   -- 每段向前推进距离
        corridorLen = { 320, 420, 560 },   -- 每段走廊长度
        corridorHalfW = { 130, 150, 175 }, -- 每段走廊半宽
        finaleRadius = 360,        -- 终段圆形震地范围
        stepDmg = {
            { base = 100, lv = 18, str = 1.8 },
            { base = 135, lv = 24, str = 2.3 },
            { base = 210, lv = 36, str = 3.5 },
        },
        finaleStaggerDur = 0.70,   -- 终段停步控制（秒）
        lowHpExecuteMaxBonus = 0.60, -- 自身损血达 80%+ 时终段最高绝境斩杀增伤（比例）
        sunderBonus = 0.35,        -- 终段引爆碎甲裂痕加伤比例
    },
}

return BalanceCfg
