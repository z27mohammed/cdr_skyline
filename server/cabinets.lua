-- Cabinets: loaded from the database, sent to clients, one player per cabinet.
Cabinets = { list = {} }

local users = {}                     -- cabinet id -> src
local at = {}                        -- src -> cabinet id

local function public(c)
    return { id = c.id, model = c.model, x = c.x, y = c.y, z = c.z, h = c.h, label = c.label }
end

function Cabinets.Public()
    local out = {}
    for _, c in pairs(Cabinets.list) do out[#out + 1] = public(c) end
    return out
end

function Cabinets.Price(c)
    if not Bridge.hasMoney then return 0 end
    return math.max(Config.Price.min, math.min(Config.Price.max, c.price))
end

function Cabinets.Near(src, c, extra)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return false end
    return #(GetEntityCoords(ped) - vector3(c.x, c.y, c.z)) <= Config.ServerDistance + (extra or 0)
end

--- @return boolean ok, string? reason
function Cabinets.Enter(src, id)
    local c = Cabinets.list[id]
    if not c then return false, 'gone' end
    if not Cabinets.Near(src, c) then return false, 'too_far' end
    local u = users[id]
    if u and u ~= src then
        if GetPlayerName(tostring(u)) and Cabinets.Near(u, c, 2.0) then return false, 'in_use' end
        Plays.Drop(u)                              -- gone without saying so: the place is free again
        Cabinets.Leave(u)
    end
    Cabinets.Leave(src)
    users[id], at[src] = src, id
    return true
end

function Cabinets.Leave(src)
    local id = at[src]
    at[src] = nil
    if id and users[id] == src then users[id] = nil end
end

--- The cabinet a player is standing at, checked for distance on every request.
function Cabinets.Of(src)
    local c = at[src] and Cabinets.list[at[src]]
    if c and Cabinets.Near(src, c, 2.0) then return c end
end

function Cabinets.User(id) return users[id] end

--- c = checked fields (server/admin.lua). Creates or updates and tells every client.
function Cabinets.Save(c)
    local v = { c.model, c.x, c.y, c.z, c.h, c.label, c.price, c.id }
    if c.id then
        MySQL.update.await('UPDATE cdr_skyline_cabinets SET model = ?, x = ?, y = ?, z = ?, h = ?, label = ?, price = ? WHERE id = ?', v)
    else
        c.id = MySQL.insert.await('INSERT INTO cdr_skyline_cabinets (model, x, y, z, h, label, price) VALUES (?, ?, ?, ?, ?, ?, ?)', v)
    end
    Cabinets.list[c.id] = c
    TriggerClientEvent('cdr_skyline:cabinet', -1, public(c))
    return c.id
end

function Cabinets.Delete(id)
    if not Cabinets.list[id] then return false end
    Cabinets.list[id] = nil
    MySQL.update.await('DELETE FROM cdr_skyline_cabinets WHERE id = ?', { id })
    local u = users[id]
    if u then Plays.Drop(u); Cabinets.Leave(u); TriggerClientEvent('cdr_skyline:kicked', u) end
    TriggerClientEvent('cdr_skyline:cabinetGone', -1, id)
    return true
end

DB.OnReady(function()
    for _, r in ipairs(MySQL.query.await('SELECT * FROM cdr_skyline_cabinets') or {}) do
        Cabinets.list[r.id] = { id = r.id, model = r.model, x = r.x + 0.0, y = r.y + 0.0, z = r.z + 0.0, h = r.h + 0.0, label = r.label, price = r.price }
    end
    Cabinets.loaded = true
end)

-- false until the table is read: the client asks again
lib.callback.register('cdr_skyline:cabinets', function() return Cabinets.loaded and Cabinets.Public() or false end)
