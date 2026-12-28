-- Admins: every callback checks the ace again, whatever the client shows.
Admin = {}

function Admin.Allowed(src) return src > 0 and IsPlayerAceAllowed(tostring(src), Config.AdminAce) and true or false end

local function num(v, lo, hi) return type(v) == 'number' and v == v and v >= lo and v <= hi end
local function int(v, lo, hi) return math.type(v) == 'integer' and v >= lo and v <= hi end

local function cleanLabel(v)
    v = type(v) == 'string' and utf8.len(v) and v:gsub('%c', ' '):gsub('[<>&]', ''):match('^%s*(.-)%s*$') or ''     -- ox_target shows labels as HTML
    return utf8.len(v) > 40 and v:sub(1, utf8.offset(v, 41) - 1) or v
end

--- Turns whatever a client sent into a clean cabinet, or nil.
function Admin.CleanCabinet(d)
    if type(d) ~= 'table' or type(d.model) ~= 'string' or not lib.table.contains(Config.Models, d.model) then return end
    if not (num(d.x, -10000, 10000) and num(d.y, -10000, 10000) and num(d.z, -300, 3000) and num(d.h, -360, 720)) then return end
    if math.abs(d.x) < 0.01 and math.abs(d.y) < 0.01 then return end      -- 0, 0 is never a chosen place
    if not int(d.price, Config.Price.min, Config.Price.max) or (d.id ~= nil and not int(d.id, 1, 2147483647)) then return end
    return { id = d.id, model = d.model, x = d.x + 0.0, y = d.y + 0.0, z = d.z + 0.0, h = d.h % 360 + 0.0, label = cleanLabel(d.label), price = d.price }
end

lib.callback.register('cdr_skyline:admin', function(src)
    if not Admin.Allowed(src) then return false, 'no_access' end
    if not Cabinets.loaded then return false, 'error' end
    local flagged = MySQL.query.await('SELECT id, name, score, floors, flags FROM cdr_skyline_scores WHERE flags <> \'\' ORDER BY id DESC LIMIT 30') or {}
    local cabs = {}
    for _, c in pairs(Cabinets.list) do
        local u = Cabinets.User(c.id)
        cabs[#cabs + 1] = { id = c.id, model = c.model, label = c.label, price = math.max(Config.Price.min, math.min(Config.Price.max, c.price)), x = c.x, y = c.y, z = c.z, h = c.h, user = u and GetPlayerName(tostring(u)) or false }
    end
    table.sort(cabs, function(a, b) return a.id < b.id end)
    return { cabinets = cabs, flagged = flagged, money = Bridge.hasMoney }
end)

lib.callback.register('cdr_skyline:adminSave', function(src, d)
    if not Admin.Allowed(src) then return false, 'no_access' end
    local c = Admin.CleanCabinet(d)
    if not c or not Cabinets.loaded then return false, 'bad_input' end
    if c.id and not Cabinets.list[c.id] then return false, 'gone' end
    return Cabinets.Save(c)
end)

lib.callback.register('cdr_skyline:adminDelete', function(src, id)
    if not Admin.Allowed(src) then return false, 'no_access' end
    if not Cabinets.Delete(id) then return false, 'gone' end
    return true
end)

--- Deletes one run. Was it the player's best, his next best run takes its place. Works for old bests too, whose run was
--- deleted after Config.Boards.keepDays.
function Admin.RemoveRun(id)
    local who = MySQL.scalar.await('SELECT identifier FROM cdr_skyline_scores WHERE id = ?', { id })
        or MySQL.scalar.await('SELECT identifier FROM cdr_skyline_best WHERE score_id = ?', { id })
    if not who then return false end
    MySQL.update.await('DELETE FROM cdr_skyline_scores WHERE id = ?', { id })
    if MySQL.update.await('DELETE FROM cdr_skyline_best WHERE identifier = ? AND score_id = ?', { who, id }) == 1 then
        MySQL.update.await('INSERT IGNORE INTO cdr_skyline_best (identifier, name, score, at, score_id) SELECT identifier, name, score, at, id FROM cdr_skyline_scores WHERE identifier = ? AND score > 0 ORDER BY score DESC, id ASC LIMIT 1', { who })
    end
    Boards.Clear()
    return true
end

lib.callback.register('cdr_skyline:adminRemoveRun', function(src, id)
    if not Admin.Allowed(src) then return false, 'no_access' end
    if not int(id, 1, 2147483647) or not Admin.RemoveRun(id) then return false, 'gone' end
    return true
end)

RegisterCommand(Config.AdminCommand, function(src)
    if src == 0 then return print('[cdr_skyline] use this command in the game') end
    if not Admin.Allowed(src) then return TriggerClientEvent('cdr_skyline:notify', src, 'no_access') end
    TriggerClientEvent('cdr_skyline:openAdmin', src)
end, false)
