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

-- 炽焰龙裔·赤龙骑士（H005 人形态剑士 / H006 龙形态红龙）
-- 单位约定：时间=秒，距离/半径=地图距离，比例=0..1+
BalanceCfg.dragonknight = {
    form = {
        minManaPct = 0.50,         -- 变身所需最低当前法力比例（>= 50%）
        toggleCd = 1.5,            -- D 龙裔真身基础冷却（秒）
        drainInterval = 0.20,      -- 龙形态周期耗蓝间隔（秒）
        drainMaxManaPctPerSec = 0.055, -- 每秒消耗最大法力比例
        drainFlatPerSec = 12,      -- 每秒固定消耗法力
        burstRadius = 320,         -- 化龙瞬间烈焰冲击半径
        burstDmgBase = 80, burstDmgPerLv = 14, burstDmgPerInt = 1.5,
        burstPushDist = 110,       -- 化龙冲击外推普通敌兵距离
        dragonMoveSpeed = 315,     -- 龙形态移速基线
        humanMoveSpeed = 305,      -- 人形态移速基线
    },
    passive = {
        attackManaPct = 0.035,     -- 人形态普攻回复最大法力比例
        attackManaFlat = 6,        -- 人形态普攻固定回复法力
        killManaPct = 0.06,        -- 人形态击杀回复最大法力比例
        furnaceMaxStacks = 5,      -- 龙血余烬上限层数
        furnaceDur = 8.0,          -- 龙血余烬刷新时长（秒）
        furnaceAspdPerStack = 3,   -- 每层攻速加成（%）
        furnaceIntPerStack = 4,    -- 每层额外智力法强（经 AttrManager）
        dragonSplashRadius = 180,  -- 龙形态普攻远程龙炎溅射半径
        dragonSplashBase = 24, dragonSplashPerLv = 6, dragonSplashPerInt = 0.75,
        dragonBurnDur = 3.0,       -- 龙炎灼烧持续秒数
        dragonBurnDpsBase = 16, dragonBurnDpsPerLv = 4, dragonBurnDpsPerInt = 0.45,
        dragonManaAmpMax = 0.30,   -- 龙形态满蓝时主动技能最高额外增伤比例
    },
    humanQ = {
        maxRange = 600,            -- 单体突刺有效判定上限距离（含双方碰撞体积与前摇位移容差）
        dmgBase = 110, dmgPerLv = 22, dmgPerInt = 2.4, dmgPerStr = 1.0,
        manaGainPct = 0.10,        -- 命中立即回复最大法力比例
        sunderDur = 4.0,           -- 龙炎破甲持续秒数
        sunderBonus = 0.25,        -- 破甲期间/龙Q引爆额外增伤比例
        staggerDur = 0.50,         -- 命中停步时长（秒）
    },
    dragonQ = {
        length = 680,              -- 炽焰吐息喷吐长度
        halfWidth = 185,           -- 炽焰吐息半宽（总宽 370）
        dmgBase = 125, dmgPerLv = 24, dmgPerInt = 2.6,
        sunderBonus = 0.25,        -- 引爆龙炎破甲额外增伤比例
        burnDur = 4.0,             -- 施加龙炎灼烧时长（秒）
    },
    humanW = {
        radius = 300,              -- 龙焰横扫半径
        dmgBase = 88, dmgPerLv = 16, dmgPerInt = 1.9,
        slowRatio = 0.30, slowDur = 2.5,
        manaPerHitPct = 0.015,     -- 每命中 1 名敌人回复最大法力比例
        manaMaxPct = 0.09,         -- 单次 W 回蓝上限比例
    },
    dragonW = {
        radius = 380,              -- 陨星龙弹落点范围半径
        waveDelays = { 0.0, 0.25, 0.50 }, -- 三波火雨时刻（秒）
        dmgBase = 62, dmgPerLv = 12, dmgPerInt = 1.35, -- 单波伤害
        slowRatio = 0.35, slowDur = 3.0,
        burnDur = 3.0,
    },
    humanE = {
        duration = 6.0,            -- 龙鳞护佑持续秒数
        shieldBase = 140, shieldPerLv = 24, shieldPerInt = 3.6,
        armor = 7,                 -- 额外护甲
        aspd = 30,                 -- 额外攻速（%）
        spd = 35,                  -- 额外移速
        manaRegenPctPerSec = 0.04, -- 每秒额外回复最大法力比例
    },
    dragonE = {
        duration = 6.0,            -- 龙威烈域持续秒数
        shieldBase = 190, shieldPerLv = 30, shieldPerInt = 4.4,
        radius = 520,              -- 龙威烈域光环半径
        tickInterval = 1.0,        -- 灼烧与友军光环刷新间隔（秒）
        allyAspd = 25,             -- 范围内友军攻速加成（%）
        allyArmor = 5,             -- 范围内友军护甲加成
        allyDmgAmp = 0.15,         -- 范围内友军全伤害加成比例
        burnBase = 48, burnPerLv = 10, burnPerInt = 1.1, -- 每秒灼烧敌人
    },
    humanR = {
        windup = 0.22,             -- 斩龙断空蓄势延迟（秒）
        length = 650,              -- 直线裂波长度
        halfWidth = 150,           -- 直线裂波半宽
        dmgBase = 210, dmgPerLv = 36, dmgPerInt = 4.2,
        staggerDur = 0.80,         -- 命中停步时长（秒）
        manaGainPct = 0.25,        -- 斩波成功释放后回复最大法力比例
    },
    dragonR = {
        radius = 460,              -- 烬世龙灾预警与爆裂半径
        warnDelay = 0.45,          -- 预警时长（秒）
        pillarDelays = { 0.45, 0.70, 0.95 }, -- 三连炎柱轰落时刻（秒）
        dmgBase = 155, dmgPerLv = 28, dmgPerInt = 3.2, -- 单道炎柱伤害
        staggerDur = 0.80,         -- 首道/终道停步时长（秒）
        burnDur = 6.0,             -- 施加烈焰灼烧时长（秒）
    },
}

-- 逐风游侠·希尔维娅（H007 敏捷远程射手）
-- 单位约定：时间=秒，距离/半径=地图距离，比例=0..1+
BalanceCfg.ranger = {
    passive = {
        maxStacks = 6,             -- 追风箭意上限层数
        stackDur = 6.0,            -- 叠层持续时间（秒）
        agiPerStack = 4,           -- 每层额外敏捷
        critPerStack = 3,          -- 每层额外物理暴击（%）
        spdPerStack = 6,           -- 每层额外移速
        volleyEvery = 3,           -- 每第 N 次普攻射出追风分裂箭
        volleyExtraTargets = 2,    -- 追风额外命中目标数
        volleyRadius = 320,        -- 追风额外箭矢检索半径
        volleyBase = 55, volleyPerLv = 12, volleyPerAgi = 1.4,
        markDur = 5.0,             -- 猎风印记持续时间（秒）
        markBonus = 0.30,          -- 引爆印记基础增伤比例
        markBonusEx = 0.60,        -- 专属金卡后引爆印记增伤比例
        markManaGain = 12,         -- 每次引爆印记回复法力
    },
    q = {
        length = 920,              -- 穿云裂箭直线长度
        halfWidth = 115,           -- 穿云裂箭半宽
        dmgBase = 110, dmgPerLv = 22, dmgPerAgi = 2.4, dmgPerAp = 0.65,
        pushDist = 70,             -- 击退普通敌兵距离
    },
    w = {
        radius = 340,              -- 霜风箭雨半径
        waveDelays = { 0.0, 0.35, 0.70 }, -- 三波箭雨时刻（秒）
        dmgBase = 65, dmgPerLv = 14, dmgPerAgi = 1.45,
        slowRatio = 0.35, slowDur = 2.5,
        markStaggerDur = 0.45,     -- 引爆猎风印记停步时长（秒）
    },
    e = {
        dashDist = 340,            -- 反向后跃距离
        startDelay = 0.05,         -- 延迟位移（避开同帧改坐标退 CD，秒）
        trapRadius = 240,          -- 原点霜风陷阱半径
        dmgBase = 90, dmgPerLv = 16, dmgPerAgi = 1.8,
        slowRatio = 0.40, slowDur = 2.5,
        buffDur = 4.5,             -- 逐风疾步持续秒数
        buffSpd = 75,              -- 额外移速
        buffCrit = 20,             -- 额外物理暴击（%）
        buffSplit = 2,             -- 额外分裂箭支数
    },
    r = {
        radius = 440,              -- 星陨万箭半径
        waveDelays = { 0.25, 0.55, 0.85, 1.15, 1.45 }, -- 5 波光箭时刻（秒）
        finaleDelay = 1.75,        -- 终结巨箭裁决时刻（秒）
        waveDmgBase = 85, waveDmgPerLv = 18, waveDmgPerAgi = 1.9,
        finaleDmgBase = 220, finaleDmgPerLv = 40, finaleDmgPerAgi = 4.4,
        finaleStaggerDur = 0.60,   -- 终结裁决停步时长（秒）
    },
}

return BalanceCfg
