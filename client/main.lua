-- The page: open and close, NUI callbacks, messages from the server.
lib.locale()

local RES = GetCurrentResourceName()
local ready, asking = false, false

local text = locale                  -- for keys that arrive in a variable
--- key from locales/, values are made safe for ox_lib
function Notify(key, kind, ...)
    local args = table.pack(...)
    for i = 1, args.n do args[i] = Plain(args[i]) end
    lib.notify({ title = locale('title'), description = text(key, table.unpack(args, 1, args.n)), type = kind or 'inform' })
end
RegisterNetEvent('cdr_skyline:notify', function(key) Notify(key, 'error') end)

--- Asks the server. A question that fails or is never answered counts as "no", so it cannot lock the player.
function Ask(name, ...)
    local ok, data, why = pcall(lib.callback.await, name, false, ...)
    if ok and data then return data end
    return false, ok and why or 'error'
end

-- ---------- language ----------
local function words()
    local ok, key = pcall(lib.getLocaleKey)
    key = ok and key or GetConvar('ox:locale', 'en')
    return { lang = LoadResourceFile(RES, ('locales/%s.json'):format(key)) and key or 'en', strings = lib.getLocales() }
end
AddEventHandler('ox_lib:setLocale', function() SendNUIMessage({ action = 'words', data = words() }) end)

-- ---------- open and close ----------
local function show()
    Game.open = true
    SetNuiFocus(true, true)
    CreateThread(function()
        while Game.open do                              -- the gamepad plays, so it must not move or shoot at the same time
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true)           -- push to talk
            Wait(0)
        end
        local stop = GetGameTimer() + 400
        while GetGameTimer() < stop do                  -- the Esc that closed the page must not open the pause menu
            DisableControlAction(0, 199, true)
            DisableControlAction(0, 200, true)
            Wait(0)
        end
    end)
end

local function hide()
    if not Game.open then return end
    Game.open = false
    SetNuiFocus(false, false)
    World.EndPose()
    TriggerServerEvent('cdr_skyline:leave')
end

--- Closes the page from the game side (cabinet deleted, player down).
local function kick(key)
    if not Game.open then return end
    SendNUIMessage({ action = 'shut' })
    hide()
    if key then Notify(key, 'error') end
end
RegisterNetEvent('cdr_skyline:kicked', function() kick('gone') end)

local function mayPlay() return not Game.open and not Placing and not Bridge.IsDown() and not IsPedInAnyVehicle(cache.ped, false) end

function Game.Use(id)
    if asking or not mayPlay() then return end
    asking = true
    local stop = GetGameTimer() + 5000
    while not ready and GetGameTimer() < stop do Wait(50) end
    local data, why = Ask('cdr_skyline:enter', id)
    asking = false
    if data and not ready then TriggerServerEvent('cdr_skyline:leave') end      -- the page never came: the place is free again
    if not data or not ready then return Notify(why or 'error', 'error') end
    if not mayPlay() then return TriggerServerEvent('cdr_skyline:leave') end
    show()
    SendNUIMessage({ action = 'open', data = data })
    if World.cabinets[id] then World.Pose(World.cabinets[id]) end
end

-- ---------- NUI callbacks: every one is answered ----------
RegisterNUICallback('ready', function(_, cb)
    hide()                                              -- the page was loaded again while it was open: give the player back his controls
    ready = true
    local saved, w = GetResourceKvpString('cdr_skyline_settings'), words()
    cb({ lang = w.lang, strings = w.strings, settings = saved and json.decode(saved) or {}, defaults = Config.Interface })
end)

RegisterNUICallback('saveSettings', function(d, cb)
    cb(1)
    if type(d) == 'table' then SetResourceKvp('cdr_skyline_settings', json.encode(d)) end
end)

RegisterNUICallback('close', function(_, cb)
    cb(1)
    hide()
end)

-- questions for the server. The page gets { ok, data, why }
local function relay(cb, name, ...)
    local data, why = Ask(name, ...)
    cb({ ok = data and true or false, data = data, why = why })
end
RegisterNUICallback('play', function(_, cb) relay(cb, 'cdr_skyline:play') end)
RegisterNUICallback('submit', function(d, cb) relay(cb, 'cdr_skyline:submit', d.token, d.log) end)
RegisterNUICallback('board', function(d, cb) relay(cb, 'cdr_skyline:board', d.period) end)
RegisterNUICallback('removeRun', function(d, cb) relay(cb, 'cdr_skyline:adminRemoveRun', d.id) end)
RegisterNUICallback('pause', function(d, cb) cb(1); TriggerServerEvent('cdr_skyline:pause', d.on == true) end)
RegisterNUICallback('abandon', function(_, cb) cb(1); TriggerServerEvent('cdr_skyline:abandon') end)

-- ---------- cabinets from the server ----------
RegisterNetEvent('cdr_skyline:cabinet', function(c) World.Set(c) end)
RegisterNetEvent('cdr_skyline:cabinetGone', function(id) World.Remove(id) end)

CreateThread(function()
    local list
    repeat
        list = Ask('cdr_skyline:cabinets')
        if not list then Wait(3000) end
    until list
    for _, c in ipairs(list) do World.Set(c) end
end)

-- a player who goes down leaves the cabinet; checked twice a second and only while the page is open
CreateThread(function()
    while true do
        if Game.open and Bridge.IsDown() then kick() end
        Wait(Game.open and 500 or 1500)
    end
end)
