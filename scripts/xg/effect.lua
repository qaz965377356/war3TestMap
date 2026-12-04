---特效与漂浮文字模块
---提供自动回收的坐标/绑定特效、持久可移动特效与非永久漂浮字，防止句柄泄露

local jass = require "jass.common"
local japi = require "jass.japi"
local Timer = require "xg.timer"

---@class CoreEffect
local Effect = {}

---方向特效模型基准朝向修正（度）。
---War3 原版方向模型与本项目全部自定义定向模型（DragonLanceThrust/DragonBreathCone/
---WarlordChargePreview/WarlordCleaveArc/VfxShockwaveCone/VfxSlash* 等）均沿 +X 轴建模，
---KKWE/YDWE 的 AddSpecialEffect 初始变换矩阵与 EXEffectMatReset 一致（0°=+X 正东），
---与世界角（0°=正东、逆时针增大）对齐，默认偏移为 0°。
Effect.YAW_OFFSET_DEG = 0

---应用 yd_jass_api 特效变换参数（不支持时安全跳过）
---@param e effect 特效句柄
---@param opts { scale:number|nil, z:number|nil, speed:number|nil, yawDeg:number|nil }|nil
local function applyEffectOpts(e, opts)
    if e == nil or opts == nil or japi == nil then
        return
    end
    if opts.scale ~= nil and type(japi.EXSetEffectSize) == "function" then
        pcall(japi.EXSetEffectSize, e, opts.scale)
    end
    if opts.z ~= nil and type(japi.EXSetEffectZ) == "function" then
        pcall(japi.EXSetEffectZ, e, opts.z)
    end
    if opts.speed ~= nil and type(japi.EXSetEffectSpeed) == "function" then
        pcall(japi.EXSetEffectSpeed, e, opts.speed)
    end
    if opts.yawDeg ~= nil and type(japi.EXEffectMatRotateZ) == "function" then
        -- YDWE/KKWE EXEffectMatRotateZ 接收角度制（度，0..360，非弧度）
        local deg = (opts.yawDeg + Effect.YAW_OFFSET_DEG) % 360
        pcall(japi.EXEffectMatRotateZ, e, deg)
    end
end

---创建持久可移动特效（调用方需负责适时调用 Effect.destroy 销毁）
---@param modelPath string 模型路径
---@param x number X坐标
---@param y number Y坐标
---@param opts { scale:number|nil, z:number|nil, speed:number|nil, yawDeg:number|nil }|nil
---@return effect|nil 特效句柄
function Effect.create(modelPath, x, y, opts)
    local e = jass.AddSpecialEffect(modelPath, x, y)
    if e ~= nil then
        applyEffectOpts(e, opts)
    end
    return e
end

---移动已有特效位置与高度（依赖 yd_jass_api EXSetEffectXY / EXSetEffectZ）
---@param e effect|nil 特效句柄
---@param x number 目标X坐标
---@param y number 目标Y坐标
---@param z number|nil 目标Z高度（可选）
function Effect.move(e, x, y, z)
    if e == nil or japi == nil then
        return
    end
    if type(japi.EXSetEffectXY) == "function" then
        pcall(japi.EXSetEffectXY, e, x, y)
    end
    if z ~= nil and type(japi.EXSetEffectZ) == "function" then
        pcall(japi.EXSetEffectZ, e, z)
    end
end

---销毁持久特效句柄
---@param e effect|nil 特效句柄
function Effect.destroy(e)
    if e ~= nil then
        pcall(jass.DestroyEffect, e)
    end
end

---在指定坐标播放一次性特效（创建后立即销毁，播放出生/死亡动画）
---@param modelPath string 模型路径
---@param x number X坐标
---@param y number Y坐标
function Effect.burst(modelPath, x, y)
    local e = jass.AddSpecialEffect(modelPath, x, y)
    if e ~= nil then
        jass.DestroyEffect(e)
    end
end

---在指定坐标播放限时特效（到期自动销毁）
---@param modelPath string 模型路径
---@param x number X坐标
---@param y number Y坐标
---@param duration number 持续秒数
---@param optsScale number|table|nil 缩放倍数（number，兼容旧调用）或变换表
---   { scale:number|nil, z:number|nil, speed:number|nil, yawDeg:number|nil }
---   yawDeg 为世界朝向角（度，0=东、逆时针增大，与 polarOffset/angleBetween 一致）
function Effect.timed(modelPath, x, y, duration, optsScale)
    local opts
    if type(optsScale) == "table" then
        opts = optsScale
    elseif optsScale ~= nil then
        opts = { scale = optsScale }
    end
    local e = Effect.create(modelPath, x, y, opts)
    if e == nil then
        return
    end
    Timer.after(duration or 1.0, function()
        Effect.destroy(e)
    end)
end

---在单位附加点播放限时或一次性特效
---@param modelPath string 模型路径
---@param unit unit 目标单位
---@param attachPoint string|nil 附加点（如 "overhead"、"origin"，默认 "origin"）
---@param duration number|nil 持续秒数（nil 或 <= 0 时立即销毁播一次性动画）
function Effect.onUnit(modelPath, unit, attachPoint, duration)
    if unit == nil then
        return
    end
    local e = jass.AddSpecialEffectTarget(modelPath, unit, attachPoint or "origin")
    if e == nil then
        return
    end
    if duration == nil or duration <= 0 then
        jass.DestroyEffect(e)
    else
        Timer.after(duration, function()
            jass.DestroyEffect(e)
        end)
    end
end

---在单位附加点创建持久绑定特效（调用方需通过 Effect.destroy 回收）
---@param modelPath string 模型路径
---@param unit unit 目标单位
---@param attachPoint string|nil 附加点（默认 "origin"）
---@return effect|nil
function Effect.attach(modelPath, unit, attachPoint)
    if unit == nil or unit == 0 or modelPath == nil or modelPath == "" then
        return nil
    end
    return jass.AddSpecialEffectTarget(modelPath, unit, attachPoint or "origin")
end

---在指定坐标显示自动消逝的漂浮文字
---@param text string 文本内容
---@param x number X坐标
---@param y number Y坐标
---@param opts { r:integer|nil, g:integer|nil, b:integer|nil, a:integer|nil, z:number|nil, size:number|nil, lifespan:number|nil, fadepoint:number|nil, speedY:number|nil, vx:number|nil, vy:number|nil }|nil
function Effect.floatText(text, x, y, opts)
    local tt = jass.CreateTextTag()
    if tt == nil then
        return
    end
    local cfg = opts or {}
    local size = cfg.size or 0.023
    jass.SetTextTagText(tt, tostring(text), size)
    jass.SetTextTagPos(tt, x, y, cfg.z or 25)
    jass.SetTextTagColor(tt, cfg.r or 255, cfg.g or 220, cfg.b or 80, cfg.a or 255)
    -- 漂移速度：vx/vy 为完整二维速度；仅传 speedY 时保持旧版竖直上浮行为
    if cfg.vx ~= nil or cfg.vy ~= nil then
        jass.SetTextTagVelocity(tt, cfg.vx or 0, cfg.vy or 0)
    else
        jass.SetTextTagVelocity(tt, 0, cfg.speedY or 0.03)
    end
    jass.SetTextTagPermanent(tt, false)
    jass.SetTextTagLifespan(tt, cfg.lifespan or 1.6)
    jass.SetTextTagFadepoint(tt, cfg.fadepoint or 0.9)
end

return Effect
