local CJ = require "jass.common"
local japi = require "jass.japi"

local CheckSync = {}

local _bbb = false
local _timer
local _last
local _player_data = {}

local function _sync_msg(player, data)
    local player = japi.DzGetTriggerSyncPlayer()
    local cmd = japi.DzGetTriggerSyncData()
    _player_data[CJ.GetPlayerId(player)] = cmd
end

local function _timer_check()
    CJ.DestroyTimer(CJ.GetExpiredTimer())
    local player
    local now
    local player_count = 0
    local n = 0
    local playing_count = 0
    local is_a = false
    for i = 0, 11 do
        player = CJ.Player(i)
        if CJ.GetPlayerSlotState(player) ~= CJ.PLAYER_SLOT_STATE_EMPTY and CJ.GetPlayerController(player) == CJ.MAP_CONTROL_USER then
            player_count = player_count + 1
            now = _player_data[i]
            if now ~= _last then
                n = n + 1
            end
            if CJ.GetPlayerSlotState(player) == CJ.PLAYER_SLOT_STATE_PLAYING then
                playing_count = playing_count + 1
            end
        end
    end
    if player_count > 1 and playing_count > 1 then
        for i = 0, 11 do
            player = CJ.Player(i)
            now = _player_data[i]
            if CJ.GetPlayerSlotState(player) == CJ.PLAYER_SLOT_STATE_PLAYING and CJ.GetPlayerController(player) == CJ.MAP_CONTROL_USER then
                if n >= player_count - 1 then
					_bbb = true
                    is_a = true
                    japi.XMAsynCheckLog()
                    -- 异次元玩家的视角
                    n = n + 1
                    CJ.DisplayTextToPlayer(CJ.GetLocalPlayer(), 0, 0, "|cff00ff00游戏数据不同步,有可能卡了,如果一直提示说明您已进入异次元！|r")
                else
                    -- 其他玩家的视角
                    if now ~= _last then
						_bbb = true
                        is_a = true
                        japi.XMAsynCheckLog()
                        CJ.DisplayTextToPlayer(CJ.GetLocalPlayer(), 0, 0,
                            CJ.GetPlayerName(player) .. "|cff00ff00由于游戏数据不同步,有可能卡了,如果一直提示说明已进入异次元！|r")
                    end
                end
            end
        end
    end
    if _bbb and (not is_a) then
        _bbb = false
        japi.XMAsynCheckResetLog()
    end
end

local function _timer_checksync()
    local timer = CJ.CreateTimer()
    local item = CJ.CreateItem(0x776F6C67, 0,0)
    local id1 = japi.XMGetWidgetHashId1(item)
    local id2 = japi.XMGetWidgetHashId2(item)
    CJ.RemoveItem(item)
    _last = string.format('%x-%x',id1,id2)
    if CJ.GetPlayerId(CJ.GetLocalPlayer()) < 12 then
        japi.DzSyncData("_CheckSync", _last)
    end
    CJ.TimerStart(timer, 2.90, false, _timer_check)
end

function CheckSync.Start(mode)
    if _timer == nil then
        if mode==0 then
            japi.XMAsynCheck("debug")
		elseif mode==2 then
            japi.XMAsynCheck("hash")
		elseif mode==3 then
            japi.XMAsynCheck("string")
        else 
            japi.XMAsynCheck("debug_full")
        end
        local trig = CJ.CreateTrigger()
        japi.DzTriggerRegisterSyncData(trig,"_CheckSync",false)
        CJ.TriggerAddAction(trig, _sync_msg)
        _timer = CJ.CreateTimer()
        CJ.TimerStart(_timer, 3, true, _timer_checksync)
    end
end

return CheckSync
