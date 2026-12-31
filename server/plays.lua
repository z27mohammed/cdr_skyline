-- One run, from the coin to the leaderboard. The only score this file ever uses is the one the server worked out itself.
Plays, Boards = {}, {}

local RES = GetCurrentResourceName()
local active = {}                    -- src -> { token, cab, identifier, name, state }
local waiting = {}                   -- token -> promise
local shown = {}                     -- src -> price on his button. An admin may change it meanwhile: he pays what he was shown
local lastTry = {}                   -- src -> game timer, one start every 1.5 s
local boardCache = {}

local function verifier() return exports[RES] end

--- Ends a run that is not handed in. Gone before the countdown was over (he left while the answer was on its way, or the
--- cabinet was deleted): the money goes back.
function Plays.Drop(src)
    local run = active[src]
    active[src] = nil
    if not run or run.state ~= 'playing' then return end
    verifier():vCancel(src)
    if run.price > 0 and GetGameTimer() - run.at < 2000 and Bridge.GetIdentifier(src) == run.identifier then
        Bridge.Refund(src, run.price, 'skyline-crew-refund', run.account)
    end
end

function Plays.Active(src) return active[src] ~= nil end

--- For the leaderboard: one line, 40 letters at most.
local function shortName(name)
    name = tostring(name):gsub('%c', ' ')
    if not utf8.len(name) then return '?' end
    return utf8.len(name) > 40 and name:sub(1, utf8.offset(name, 41) - 1) or name
end

-- ---------- start ----------
function Plays.Start(src)
    local identifier, c = Bridge.GetIdentifier(src), Cabinets.Of(src)
    if not identifier then return false, 'error' end
    if not c then return false, 'too_far' end
    local t = GetGameTimer()
    if t - (lastTry[src] or -5000) < 1500 or (active[src] and active[src].state == 'starting') then return false, 'too_quick' end
    lastTry[src] = t
    Plays.Drop(src)

    local run = { cab = c.id, identifier = identifier, name = shortName(Bridge.GetName(src)), state = 'starting' }
    active[src] = run
    local price = shown[src] or Cabinets.Price(c)
    local account = Bridge.Pay(src, price, 'skyline-crew-play')
    if not account then active[src] = nil; return false, 'no_money' end
    if active[src] ~= run then                         -- he left the cabinet while he paid: never keep money for a run that did not start
        if Bridge.GetIdentifier(src) == identifier then Bridge.Refund(src, price, 'skyline-crew-refund', account) end
        return false, 'error'
    end
    local s = verifier():vStart(src)
    run.token, run.state, run.price, run.account, run.at = s.token, 'playing', price, account, GetGameTimer()
    return { token = s.token, seed = s.seed, price = price }
end
lib.callback.register('cdr_skyline:play', Plays.Start)

RegisterNetEvent('cdr_skyline:abandon', function() Plays.Drop(source) end)

RegisterNetEvent('cdr_skyline:pause', function(on)
    local run = active[source]
    if run and run.state == 'playing' then verifier():vPause(source, on == true) end
end)

-- ---------- finish ----------
-- Local event from server/glue.js. It is not a net event, so clients cannot send it.
AddEventHandler('cdr_skyline:int:verified', function(token, r)
    local p = waiting[token]
    waiting[token] = nil
    if p then p:resolve(r) end
end)

--- 'far' = more than five times the second best of all other players. A hint that finds programs which play perfectly.
local function farAhead(identifier, score)
    local other = MySQL.scalar.await('SELECT score FROM cdr_skyline_best WHERE identifier <> ? ORDER BY score DESC LIMIT 1 OFFSET 1', { identifier })
    return other ~= nil and score > other * 5
end

local function rankOf(score)
    return (MySQL.scalar.await('SELECT COUNT(*) FROM cdr_skyline_best WHERE score > ?', { score }) or 0) + 1
end

local function best(identifier) return MySQL.scalar.await('SELECT score FROM cdr_skyline_best WHERE identifier = ?', { identifier }) or 0 end

function Plays.Submit(src, token, log)
    local run = active[src]
    if not run or run.state ~= 'playing' or token ~= run.token or type(log) ~= 'string' then return false, 'no_session' end
    active[src] = nil                                  -- spent now, whatever happens next
    local now, p = os.time(), promise.new()
    waiting[token] = p
    local why = verifier():vSubmit(src, token, log)
    local r = not why and Citizen.Await(p)
    if why or not r.ok then
        waiting[token] = nil
        print(('^3[cdr_skyline] run refused (%s): %s^7'):format(why or r.reason, run.name))
        return false, why or 'refused'
    end
    -- from here on only the stored identity is used: the player may have left, and the next one may have his id
    if farAhead(run.identifier, r.score) then r.flags = r.flags == '' and 'far' or r.flags .. ',far' end
    local id = MySQL.insert.await('INSERT INTO cdr_skyline_scores (identifier, name, score, floors, at, flags) VALUES (?, ?, ?, ?, ?, ?)', { run.identifier, run.name, r.score, r.floors, now, r.flags })
    local isBest = r.score > best(run.identifier)
    if isBest then
        MySQL.prepare.await('INSERT INTO cdr_skyline_best (identifier, name, score, at, score_id) VALUES (?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name), score = VALUES(score), at = VALUES(at), score_id = VALUES(score_id)',
            { run.identifier, run.name, r.score, now, id })
    end
    Boards.Clear()
    local rank = rankOf(r.score)
    if Config.Debug then print(('[cdr_skyline] %s: %d points, %d floors, %d s %s'):format(run.name, r.score, r.floors, r.active, r.flags)) end
    if Bridge.GetIdentifier(src) == run.identifier then
        TriggerEvent('cdr_skyline:server:runVerified', src, r.score, r.floors, { identifier = run.identifier, name = run.name, best = isBest, seconds = r.active, cabinet = run.cab, flags = r.flags })
    end
    return { score = r.score, floors = r.floors, best = isBest, rank = rank }
end
lib.callback.register('cdr_skyline:submit', Plays.Submit)

-- ---------- leaderboards ----------
local PERIODS = { day = true, week = true, all = true }

function Boards.Clear() boardCache = {} end
AddEventHandler('cdr_pocket:server:runVerified', Boards.Clear)       -- a run on the phone, for the shared list

local function read(period)
    if period == 'all' then
        return MySQL.query.await('SELECT identifier, name, score, at, score_id AS id FROM cdr_skyline_best ORDER BY score DESC, at ASC LIMIT 25') or {}
    else
        local since = DB.Since(period)
        return MySQL.query.await('SELECT s.identifier, MAX(s.name) AS name, s.score, MIN(s.at) AS at, MIN(s.id) AS id FROM cdr_skyline_scores s JOIN (SELECT identifier, MAX(score) AS top FROM cdr_skyline_scores WHERE at >= ? AND score > 0 GROUP BY identifier) b ON b.identifier = s.identifier AND b.top = s.score WHERE s.at >= ? GROUP BY s.identifier, s.score ORDER BY s.score DESC, at ASC LIMIT 25', { since, since }) or {}
    end
end

local asking = {}                    -- period -> the question the database has not answered yet

--- One question per period at a time, whoever comes meanwhile waits for the same answer. After 30 seconds without an answer
--- it counts as failed, so a lost one cannot hold up the list for ever.
local function ask(period)
    local q = { cache = boardCache, answer = promise.new() }
    asking[period] = q
    local function done(ok, rows)
        if asking[period] ~= q then return end
        asking[period] = nil
        if not ok then return q.answer:reject(rows) end
        q.cache[period] = { at = GetGameTimer(), rows = rows }        -- into the cache of the question: cleared meanwhile = not kept
        q.answer:resolve(rows)
    end
    CreateThread(function() done(pcall(read, period)) end)
    SetTimeout(30000, function() done(false, 'the database did not answer') end)
    return q
end

--- The best run of each player. @return { identifier, name, score, at, id }[]
function Boards.Top(period)
    local q = asking[period]
    if q and q.cache ~= boardCache then            -- a run was saved after this question: its answer is too old for whoever asks now
        pcall(Citizen.Await, q.answer)
        q = asking[period]
    end
    local hit = boardCache[period]
    if not q and hit and GetGameTimer() - hit.at < 30000 then return hit.rows end
    return Citizen.Await((q or ask(period)).answer)
end

function Boards.Request(src, period)
    local identifier = DB.ready and Bridge.GetIdentifier(src)
    if not identifier or not PERIODS[period] then return false, 'error' end
    local rows, admin = {}, Admin.Allowed(src)
    for i, r in ipairs(Boards.Top(period)) do
        if i > Config.Boards.size then break end
        rows[i] = { place = i, name = r.name, score = r.score, at = r.at, me = r.identifier == identifier, id = admin and r.id or nil }
    end
    local mine = best(identifier)
    local rank = mine > 0 and rankOf(mine) or 0
    if period == 'all' then for _, x in ipairs(rows) do if x.me then rank = x.place end end end      -- equal scores: the place he sees in the list
    return { rows = rows, admin = admin, mine = mine, rank = rank }
end
lib.callback.register('cdr_skyline:board', Boards.Request)

-- ---------- at the cabinet ----------
function Plays.Enter(src, cabId)
    local identifier = Bridge.GetIdentifier(src)
    if not identifier or not DB.ready or math.type(cabId) ~= 'integer' then return false, 'error' end
    local ok, why = Cabinets.Enter(src, cabId)
    if not ok then return false, why end
    local c = Cabinets.list[cabId]
    local price, top = Cabinets.Price(c), best(identifier)
    shown[src] = price
    return { label = c.label, price = price, best = top }
end
lib.callback.register('cdr_skyline:enter', Plays.Enter)

local function leave(src)
    Plays.Drop(src)
    Cabinets.Leave(src)
    shown[src] = nil
end
RegisterNetEvent('cdr_skyline:leave', function() leave(source) end)

AddEventHandler('playerDropped', function()
    leave(source)
    lastTry[source] = nil
end)

-- ---------- for other scripts ----------
--- All-time best of a player who is online, 0 when he has none.
exports('GetBest', function(src)
    local identifier = DB.ready and Bridge.GetIdentifier(src)
    return identifier and best(identifier) or 0
end)

--- period: 'day' | 'week' | 'all'. @return { place, name, score }[]
exports('GetLeaderboard', function(period)
    local out = {}
    if not DB.ready or not PERIODS[period] then return out end
    for i, r in ipairs(Boards.Top(period)) do out[i] = { place = i, name = r.name, score = r.score } end
    return out
end)
