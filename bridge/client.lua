-- Client framework bridge. The game needs only one thing from the framework: is the player down (dead or in last stand)?
-- It listens to all frameworks, so this script may start before or after yours. Edit freely.
Bridge = {}

local down = false

local function read(meta)
    if type(meta) == 'table' then down = (meta.isdead or meta.inlaststand) and true or false end
end
-- Qbox and QBCore
RegisterNetEvent('QBCore:Player:SetPlayerData', function(data) read(type(data) == 'table' and data.metadata) end)
RegisterNetEvent('QBCore:Client:OnPlayerUpdated', function(key, value) if key == 'metadata' then read(value) end end)
RegisterNetEvent('QBCore:Client:OnPlayerUnload', function() down = false end)
-- ESX
AddEventHandler('esx:onPlayerDeath', function() down = true end)
AddEventHandler('esx:onPlayerSpawn', function() down = false end)
AddEventHandler('playerSpawned', function() down = false end)

--- Ambulance scripts often keep the ped alive while the character is down, so IsEntityDead is not enough.
function Bridge.IsDown() return down or IsEntityDead(cache.ped) end
