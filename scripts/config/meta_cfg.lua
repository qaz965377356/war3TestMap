---烈阳守望（防守反攻图）局外成长与存档配置
return {
    mapKey = "sunwatch_def",
    version = 1,
    maxClears = 50,
    allStatsPerClear = 2,
    attrSourceKey = "meta_progression",
    winResult = "victory",
    schema = {
        clears = { type = "int", default = 0, min = 0, max = 50 },
        highestDiff = { type = "int", default = 0, min = 0, max = 4 },
        heroMask = { type = "int", default = 0, min = 0, max = 1023 },
        bestEndless = { type = "int", default = 0, min = 0, max = 999 },
    },
    milestones = {
        { clears = 1,  key = "reroll1",    label = "开局赠送 1 颗洗炼石",             startRerollStones = 1 },
        { clears = 3,  key = "gold200",    label = "开局额外 +200 金币",              startGold = 200 },
        { clears = 5,  key = "freeReroll", label = "每局首次天赋刷新免费",            freeTalentRerolls = 1 },
        { clears = 10, key = "autoLoot",   label = "开局自动吸装开启 + 额外 +1 洗炼石", autoLoot = true, startRerollStones = 1 },
    },
}
