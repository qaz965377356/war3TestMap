---技能配置：技能槽位映射、基础冷却与元素标签（纯数据，支持热重载）

local SkillsCfg = {}

-- 技能槽位：默认映射（英雄未指定 skills 时使用）
SkillsCfg.skills = {
    q = "A001", -- 炽焰陨星
    w = "A002", -- 极寒星阵
    e = "A003", -- 圣炎灵盾
    r = "A004", -- 星辰天罚
}

-- 山丘之王复用 A001 的点选与冷却；结算范围以地图距离计，停步时长以秒计。
SkillsCfg.mountainQ = {
    name = "截阵飞锤", icon = [[ReplaceableTextures\CommandButtons\BTNStormBolt.blp]],
    length = 640, halfWidth = 90, stopSeconds = 0.4,
    baseDamage = 90, perLevel = 16, perStr = 2.0,
}

-- 自定义技能基础冷却（与物编 Cool1 一致），冷却缩减按此基数缩放
-- 覆盖全部 12 个自定义英雄技能（三套 Q/W/E/R），对未习得技能安全跳过
SkillsCfg.skillCooldowns = {
    A001 = 6,
    A002 = 8,
    A003 = 11,
    A004 = 22,
    A005 = 8,
    A006 = 10,
    A007 = 12,
    A008 = 24,
    A009 = 8,
    A010 = 16,
    A011 = 14,
    A012 = 24,
    -- 维拉（A013~A016）/ 霍克（A017~A020）
    A013 = 7,
    A014 = 5,
    A015 = 12,
    A016 = 30,
    A017 = 7,
    A018 = 14,
    A019 = 12,
    A020 = 28, -- 全军总攻：2026-12 削弱 24 -> 28（物编 Cool1 同步）
}

-- 技能元素标签（元素反应系统；nil = 无属性，命中已附着元素的目标可触发 灵息 +15%）
-- 火附着 + 冰伤害（或反向）→ 融化 x2；元素附着持续 6 秒，反应内部冷却 6 秒
SkillsCfg.skillElements = {
    A001 = "fire",  -- 炽焰陨星
    A002 = "frost", -- 极寒星阵
    A003 = nil,     -- 圣炎灵盾（自我增益）
    A004 = "fire",  -- 星辰天罚
    A005 = nil,     -- 断岳蓄力斩（主斩物理，满蓄余震在 Lua 内动态带 fire）
    A006 = nil,     -- 破阵跃击（物理震地+碎甲）
    A007 = nil,     -- 燃血战体（自我控血增幅）
    A008 = "fire",  -- 斗神灭阵·天崩斩
    A009 = "light", -- 影刃三连斩（光刃）
    A010 = nil,     -- 疾风之势（自我增益）
    A011 = "frost", -- 剑刃风暴（寒刃）
    A012 = "fire",  -- 无双乱舞
    -- 维拉：Q/E 元素跟随 W 切换（Lua 内动态传元素）；霍克 W=雷、R=光
    A013 = nil,
    A014 = nil,
    A015 = nil,
    A016 = nil,
    A017 = nil,
    A018 = "thunder",
    A019 = nil,
    A020 = "light",
}

return SkillsCfg
