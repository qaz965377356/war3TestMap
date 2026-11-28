local japi = require "jass.japi"
local w3api = require "w3api"

local type_list = {
    ['+loc'] = '点',
    ['+EIP'] = '特效I',
    ['+EIm'] = '特效II',
    ['+EIf'] = '特效III',
    ['+tmr'] = '计时器',
    ['item'] = '物品',
    ['+w3u'] = '单位',
    ['+grp'] = '单位组',
    ['+dlb'] = '按钮',
    ['+dlg'] = '对话框',
    ['+w3d'] = '可破坏物',
    ['+rev'] = '事件',
    ['alvt'] = '事件',
    ['bevt'] = '事件',
    ['devt'] = '事件',
    ['gevt'] = '事件',
    ['gfvt'] = '事件',
    ['pcvt'] = '事件',
    ['pevt'] = '事件',
    ['psvt'] = '事件',
    ['tmet'] = '事件',
    ['tmvt'] = '事件',
    ['uevt'] = '事件',
    ['wdvt'] = '事件',
    ['+flt'] = '过滤器',
    ['+fgm'] = '可见度修正器',
    ['+frc'] = '玩家组',
    ['ghth'] = '哈希表',
    ['+mdb'] = '多面板',
    --['+ply'] = '玩家',
    ['+rct'] = '矩形区域',
    ['+agr'] = '范围',
    ['+snd'] = '声音',
    ['+tid'] = '计时器窗口',
    ['+trg'] = '触发器',
    ['+tac'] = '触发器动作',
    ['tcnd'] = '触发器条件',
    ['ipol'] = '物品池',
    ['+mbi'] = '多面板项目',
    ['gcch'] = '缓存',
    ['+mdl'] = '模型',
    ['+str'] = '字符串',
    ['tram'] = '闭合函数',
    ['+doo'] = '装饰物',
    ['ltim'] = '计时器缓存',
    ['stim'] = '同步计时器',
    ['atim'] = '异步计时器',
    ['path'] = 'xm路径',
    ['bnum'] = '大数',
    ['+frm'] = '界面',
}

local filter_sum = {
    ['+mdl'] = true,
    ['+str'] = true,
    ['tram'] = true,
    ['+doo'] = true,
    ['ltim'] = true,
    ['stim'] = true,
    ['atim'] = true,
    ['path'] = true,
    ['bnum'] = true,
    ['+frm'] = true,
}

local mt = {}

local saved = nil
local delta = {}

local green = { r = 40, g = 255, b = 10 }
local yellow = { r = 255, g = 220, b = 20 }
local red = { r = 255, g = 30, b = 25 }
local function getColor(v, count, mode)
    local color = {}
    -- 颜色进度, 数值越接近X越红, 反之则越绿
    local p = math.min(v / count, 1)
    if p < 0.5 then
        p = p / 0.5
        color.r = math.ceil(green.r + (yellow.r - green.r) * p)
        color.g = math.ceil(green.g + (yellow.g - green.g) * p)
        color.b = math.ceil(green.b + (yellow.b - green.b) * p)
    else
        p = p / 0.5 - 1
        color.r = math.ceil(yellow.r + (red.r - yellow.r) * p)
        color.g = math.ceil(yellow.g + (red.g - yellow.g) * p)
        color.b = math.ceil(yellow.b + (red.b - yellow.b) * p)
    end
    if mode ~= nil then
        return string.format('|cff%02x%02x%02x%.2f', color.r, color.g, color.b, v)
    end
    return string.format('|cff%02x%02x%02x%d', color.r, color.g, color.b, v)
end

local function display_jass_object(refMinCount, sysMinCount, unkMinCount)
    --统计句柄数量
    local leak_info = w3api.Leak()
    local ret = {}
    local count = {}
    local sum = 0
    local name
    refMinCount = refMinCount or 0
    sysMinCount = sysMinCount or 0

    table.insert(ret, string.format('帧率: |cFF00FF00%.0f|r', japi.XMGetFPS()))

    for index, value in SafePairs(leak_info.refs) do
        if value > 0 then
            name = type_list[index]
            if name == nil then
                name = index
            end
            count[name] = (count[name] or 0) + value
            if not filter_sum[index] then
                sum = sum + value
            end
        end
    end

    table.sort(count)

    -- 计算计数偏移
    if saved then
        for k, v in SafePairs(count) do
            delta[k] = v - (saved[k] or 0)
            saved[k] = v
        end
    else
        saved = {}
        for k, v in SafePairs(count) do
            delta[k] = 0
            saved[k] = v
        end
    end

    local msg = ''

    for k, v in SafePairs(count) do
        v = v or 0
        msg = string.format('%s: %s|r', k, getColor(v, 10000))
        -- 展示计数偏移
        if delta[k] ~= 0 then
            local prefix = ''
            if delta[k] > 0 then
                prefix = 'ff0000+'
            else
                prefix = '00ff00-'
            end
            msg = msg .. string.format('(|cff%s%d|r)', prefix, math.abs(delta[k]))
        end
        if v > refMinCount then
            table.insert(ret, msg)
        end
        msg = ''
    end
    table.insert(ret, '统计数量: |cFF00FF00' .. sum .. '|r')
    table.insert(ret, '底层获取数量: |cFF00FF00' .. leak_info.total .. '|r')
    do --魔兽总占用内存
        sum = japi.XMGetMemoryUsedSize() / 1024
        msg = string.format('内存: %s|r', getColor(sum, 1024, true))
        table.insert(ret, msg)
    end

    do -- lua 占用内存
        sum = collectgarbage('count') / 1024
        msg = string.format('lua内存: %s|r', getColor(sum, 600, true))
        table.insert(ret, msg)
    end

    count = {}
    for index, value in SafePairs(leak_info.free) do
        if value > 0 then
            name = type_list[index]
            if name == nil then
                name = index
            end
            count['系统:' .. name] = (count[name] or 0) + value
        end
    end
    for k, v in SafePairs(count) do
        if v > sysMinCount then
            table.insert(ret, string.format('|cFF00FFFF%s:|r %s|r', k, getColor(v, 10000)))
        end
    end

    count = {}
    for index, value in SafePairs(leak_info.unknown) do
        if value > 0 then
            name = index
            count[name] = (count[name] or 0) + value
        end
    end
    if unkMinCount >= 0 then
        for k, v in SafePairs(count) do
            if v > unkMinCount then
                table.insert(ret, string.format('|cFFFFFF00%s:|r %s|r', k, getColor(v, 10000)))
            end
        end
    end

    --- 单位总数量
    --local all_unit = (leak_info.refs['+w3u'] or 0) + (leak_info.free['+w3u'] or 0)
    --table.insert(ret, string.format('|cFF00FFFF单位总数:|cFF00FF00%d|r', all_unit))
    -- table.insert(ret, string.format('|cFF00FFFF单位表:|cFF00FF00%d|r', __UNIT['count']))


    return table.concat(ret, '|n')
end

local code = _G
code["XMLeakState"] = function(refMinCount, sysMinCount, unkMinCount)
    local refMinCount, sysMinCount, unkMinCount = XMGetLuaParams()
    local ret = display_jass_object(refMinCount, sysMinCount, unkMinCount)

    w3api.LuaParam_string(ret)
    XMGetLuaConvRet()
end

mt.display = display_jass_object
return mt
