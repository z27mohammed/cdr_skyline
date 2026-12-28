-- Everything that touches the game world lives in this file (and placement.lua): props, targets, the key hint, the animation.
World = { cabinets = {} }
Game = { open = false }              -- is the page open? (client/main.lua)

local entities = {}                  -- cabinet id -> object
local missing = {}                   -- models this client does not have, reported once
local hint, nearest = false, nil

local useTarget = Config.Target == 'ox_target' or (Config.Target == 'auto' and GetResourceState('ox_target') == 'started')

-- ox_lib shows texts as Markdown: a player called ![](https://...) would load that picture on every screen that shows the
-- name. Ordinary names stay as they are. In all others the signs are escaped (it looks the same), and an invisible joiner
-- keeps web addresses from becoming links.
function Plain(v)
    if type(v) ~= 'string' or not v:find("[^%w%s'%-\128-\255]") then return v end
    return (v:gsub('%p', '\\%0'):gsub('\\[:.@]', '\u{2060}%0'))
end

local function label(c) return c.label ~= '' and c.label or locale('title') end

--- Requests a model with a time limit. Returns the hash, or nil if this client cannot load it.
function World.Model(name)
    local hash = joaat(name)
    if not IsModelInCdimage(hash) then
        if not missing[name] then missing[name] = true; print(('^3[cdr_skyline] model %s does not exist in this game build^7'):format(name)) end
        return nil
    end
    RequestModel(hash)
    local stop = GetGameTimer() + 8000
    while not HasModelLoaded(hash) do
        if GetGameTimer() > stop then return nil end
        Wait(25)
    end
    return hash
end

local function despawn(id)
    local e = entities[id]
    entities[id] = nil
    if e and DoesEntityExist(e) then
        if useTarget then exports.ox_target:removeLocalEntity(e, 'cdr_skyline') end
        DeleteEntity(e)
    end
end
World.Hide = despawn

local function spawn(c)
    local hash = World.Model(c.model)
    if not hash or World.cabinets[c.id] ~= c or entities[c.id] then return end
    local e = CreateObjectNoOffset(hash, c.x, c.y, c.z, false, false, false)
    SetEntityHeading(e, c.h)
    FreezeEntityPosition(e, true)
    SetEntityInvincible(e, true)
    SetModelAsNoLongerNeeded(hash)
    entities[c.id] = e
    if useTarget then
        exports.ox_target:addLocalEntity(e, {
            { name = 'cdr_skyline', icon = 'fa-solid fa-gamepad', label = label(c), distance = Config.UseDistance, onSelect = function() Game.Use(c.id) end },
        })
    end
end

function World.Set(c)
    despawn(c.id)
    World.cabinets[c.id] = c
end

function World.Remove(id)
    World.cabinets[id] = nil
    despawn(id)
end

local function showHint(c)
    if c == hint then return end
    hint = c
    if c then lib.showTextUI(('[%s] %s'):format(Config.KeyLabel, Plain(label(c)))) elseif not Placing then lib.hideTextUI() end      -- ox_lib has one text: while placing it is the key help
end

-- One slow loop decides what exists and what is nearest. The key is only read while a cabinet is in reach.
CreateThread(function()
    while true do
        local pos, best, bestDist = GetEntityCoords(cache.ped), nil, Config.UseDistance
        local list = {}
        for _, c in pairs(World.cabinets) do list[#list + 1] = c end      -- spawn waits, and World.cabinets may change meanwhile
        for _, c in ipairs(list) do
            local id = c.id
            local d = #(pos - vector3(c.x, c.y, c.z))
            if d < Config.StreamDistance then
                if not entities[id] and not missing[c.model] and Placing ~= id then spawn(c) end
            elseif entities[id] and d > Config.StreamDistance + 10.0 then
                despawn(id)
            end
            if not useTarget and d < bestDist then best, bestDist = c, d end
        end
        nearest = best
        if not useTarget then showHint(not Game.open and not Placing and best or false) end
        Wait(best and 250 or 1000)
    end
end)

if not useTarget then
    CreateThread(function()
        while true do
            if nearest and not Game.open and not Placing then
                if IsControlJustPressed(0, Config.Key) then CreateThread(function() Game.Use(nearest.id) end) end
                Wait(0)
            else
                Wait(300)
            end
        end
    end)
end

-- ---------- player pose ----------
local posing = false

function World.Pose(c)
    if posing then return end
    posing = true
    local e, ready = entities[c.id], GetGameTimer() + 650
    if e then TaskTurnPedToFaceEntity(cache.ped, e, 600) end
    local a = Config.Anim
    if not a then return end
    local dict = IsPedMale(cache.ped) and a.male or a.female
    if not DoesAnimDictExist(dict) then return end
    RequestAnimDict(dict)
    local stop = GetGameTimer() + 3000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < stop do Wait(25) end
    while posing and GetGameTimer() < ready do Wait(25) end      -- the animation would cut the turn off
    if posing and HasAnimDictLoaded(dict) then
        TaskPlayAnim(cache.ped, dict, a.clip, 4.0, -4.0, -1, 1, 0.0, false, false, false)
        RemoveAnimDict(dict)
    end
end

function World.EndPose()
    if not posing then return end
    posing = false
    local a = Config.Anim
    if a then StopAnimTask(cache.ped, IsPedMale(cache.ped) and a.male or a.female, a.clip, 2.0) end
end

-- ox_target forgets its options when it is restarted: take the cabinets away, the loop above builds them again
AddEventHandler('onClientResourceStart', function(res)
    if useTarget and res == 'ox_target' then for id in pairs(entities) do despawn(id) end end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(entities) do despawn(id) end
    if hint or Placing then lib.hideTextUI() end
    Placement.Clear()
    World.EndPose()
    if Game.open then SetNuiFocus(false, false) end
end)
