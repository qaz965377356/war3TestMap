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

return BalanceCfg
