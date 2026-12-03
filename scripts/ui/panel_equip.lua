---装备面板兼容转发层（路线 A：原 8 部位纸娃娃已下线，统一收敛至装备中心 ui.panel_pet）

local PetUI = require "ui.panel_pet"

---@class GameEquipUI
local EquipUI = {}

function EquipUI.init()
    PetUI.init()
end

function EquipUI.openModal()
    PetUI.openModal()
end

function EquipUI.toggleModal()
    PetUI.toggleModal()
end

function EquipUI.isVisible()
    return PetUI.isVisible()
end

return EquipUI
