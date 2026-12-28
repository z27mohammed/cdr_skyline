-- Admin menu (ox_lib): place, change, move and delete cabinets, look at flagged runs. The server checks the ace on every request.
local MENU, open = 'cdr_skyline_admin', nil
local FLAG = { taps = 'flag_taps', regular = 'flag_regular', slow = 'flag_slow', far = 'flag_far' }
local text = locale                  -- for keys that arrive in a variable

local function menu(id, title, options, parent)
    lib.registerContext({ id = id, title = title, menu = parent, options = options })
    lib.showContext(id)
end

local function name(c) return ('#%d %s'):format(c.id, c.label ~= '' and c.label or locale('title')) end

local function sure(what)
    return lib.alertDialog({ header = Plain(what), content = locale('sure_delete'), centered = true, cancel = true, labels = { confirm = locale('delete'), cancel = locale('cancel') } }) == 'confirm'
end

--- Says what the server answered, then shows the menu again.
local function answer(done, ok, why)
    if ok then Notify(done, 'success') else Notify(why, 'error') end
    open()
end

--- Model, name and price. c = the cabinet as it is now
local function form(title, c, money)
    local models = {}
    for i, m in ipairs(Config.Models) do models[i] = { value = m, label = m } end
    local rows = {
        { type = 'select', label = locale('ad_model'), options = models, default = c.model, required = true },
        { type = 'input', label = locale('ad_label'), placeholder = locale('title'), default = c.label },
    }
    if money then rows[3] = { type = 'number', label = locale('ad_price'), default = c.price, min = Config.Price.min, max = Config.Price.max, required = true } end
    local r = lib.inputDialog(title, rows)
    return r and { id = c.id, model = r[1], label = r[2] or '', price = money and math.floor(tonumber(r[3]) or 0) or c.price, x = c.x, y = c.y, z = c.z, h = c.h }
end

local function place(d, from)
    local pos = Placement.Run(d.model, from)
    if not pos then return open() end
    d.x, d.y, d.z, d.h = pos.x, pos.y, pos.z, pos.h
    answer('saved', Ask('cdr_skyline:adminSave', d))
end

local function cabinet(c, money)
    menu(MENU .. '_one', Plain(name(c)), {
        { title = locale('ad_edit'), icon = 'pen', onSelect = function()
            local d = form(name(c), c, money)
            if d then answer('saved', Ask('cdr_skyline:adminSave', d)) else open() end
        end },
        { title = locale('ad_move'), icon = 'arrows-up-down-left-right', onSelect = function() place(c, c) end },
        { title = locale('ad_waypoint'), icon = 'location-dot', onSelect = function() SetNewWaypoint(c.x, c.y) end },
        { title = locale('delete'), icon = 'trash', iconColor = '#e2492f', onSelect = function()
            if sure(name(c)) then answer('deleted', Ask('cdr_skyline:adminDelete', c.id)) else open() end
        end },
    }, MENU)
end

local function flagged(list)
    local options = { { title = locale('flag_info'), readOnly = true } }
    for _, r in ipairs(list) do
        local why = {}
        for f in r.flags:gmatch('%a+') do why[#why + 1] = FLAG[f] and text(FLAG[f]) or f end
        options[#options + 1] = {
            title = Plain(('%s: %d'):format(r.name, r.score)), description = table.concat(why, ', '), icon = 'flag',
            onSelect = function() if sure(('%s: %d'):format(r.name, r.score)) then answer('removed', Ask('cdr_skyline:adminRemoveRun', r.id)) else open() end end,
        }
    end
    menu(MENU .. '_flags', locale('ad_flagged', #list), options, MENU)
end

function open()
    if Game.open or Placing then return end
    local data, why = Ask('cdr_skyline:admin')
    if not data then return Notify(why, 'error') end
    local pos = GetEntityCoords(cache.ped)
    local options = { { title = locale('ad_place'), description = locale('ad_place_hint'), icon = 'plus', onSelect = function()
        local d = form(locale('ad_place'), { model = Config.Models[1], label = '', price = Config.Price.default }, data.money)
        if d then place(d) else open() end
    end } }
    if #data.flagged > 0 then options[2] = { title = locale('ad_flagged', #data.flagged), icon = 'flag', arrow = true, onSelect = function() flagged(data.flagged) end } end
    for _, c in ipairs(data.cabinets) do
        local info = { ('%d m'):format(math.floor(#(pos - vector3(c.x, c.y, c.z)))) }
        if data.money then info[2] = c.price > 0 and ('$%d'):format(c.price) or locale('free') end
        if c.user then info[#info + 1] = locale('ad_used', Plain(c.user)) end
        options[#options + 1] = { title = Plain(name(c)), description = table.concat(info, ', '), icon = 'gamepad', arrow = true, onSelect = function() cabinet(c, data.money) end }
    end
    menu(MENU, locale('ad_title'), options)
end
RegisterNetEvent('cdr_skyline:openAdmin', function() open() end)
