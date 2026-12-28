-- Framework bridge: who is the player, what is he called, can he pay. Edit freely.
Bridge = {}

local function started(name) return GetResourceState(name) == 'started' end

local fw, QBCore, ESX
if started('qbx_core') then
    fw = 'qbx'
elseif started('qb-core') then
    fw = 'qb'; QBCore = exports['qb-core']:GetCoreObject()
elseif started('es_extended') then
    fw = 'esx'; ESX = exports.es_extended:getSharedObject()
end

Bridge.framework = fw or 'standalone'
Bridge.hasMoney = fw ~= nil           -- standalone: every play is free

local function qbPlayer(src)
    if fw == 'qbx' then return exports.qbx_core:GetPlayer(src) end
    if fw == 'qb' then return QBCore.Functions.GetPlayer(src) end
end

function Bridge.GetIdentifier(src)
    if fw == 'esx' then
        local x = ESX.GetPlayerFromId(src)
        return x and x.identifier
    elseif fw then
        local p = qbPlayer(src)
        return p and p.PlayerData.citizenid
    end
    return GetPlayerIdentifierByType(tostring(src), 'license')
end

function Bridge.GetName(src)
    local mode, first, last = Config.Names, nil, nil
    if mode ~= 'player' then
        if fw == 'esx' then
            local x = ESX.GetPlayerFromId(src)
            first, last = (x and x.getName() or ''):match('^(%S+)%s*(.*)$')
        elseif fw then
            local p = qbPlayer(src)
            local c = p and p.PlayerData.charinfo
            if c then first, last = c.firstname, c.lastname end
        end
    end
    if first and first ~= '' then
        if mode == 'initials' then
            local function initial(s) return s and s ~= '' and utf8.len(s) and utf8.char(utf8.codepoint(s, 1)) .. '.' or nil end
            local a, b = initial(first), initial(last)
            return a and b and ('%s %s'):format(a, b) or a or '?'
        end
        return ((('%s %s'):format(first, last or '')):gsub('%s+$', ''))
    end
    return GetPlayerName(tostring(src)) or ('#' .. tostring(src))
end

function Bridge.GetMoney(src, account)
    if fw == 'esx' then
        local x = ESX.GetPlayerFromId(src)
        local a = x and x.getAccount(account == 'cash' and 'money' or 'bank')
        return a and a.money or 0
    end
    local p = fw and qbPlayer(src)
    return p and p.PlayerData.money[account] or 0
end

--- Takes the amount from the first account in Config.PayFrom that can pay it.
--- @return string|boolean account the account that paid (so a refund can go back to it), true when nothing had to be paid, false when he cannot pay
function Bridge.Pay(src, amount, reason)
    if amount <= 0 or not fw then return true end
    for _, acc in ipairs(Config.PayFrom) do
        if Bridge.GetMoney(src, acc) >= amount then
            if fw == 'qbx' then return exports.qbx_core:RemoveMoney(src, acc, amount, reason) and acc or false end
            if fw == 'qb' then return qbPlayer(src).Functions.RemoveMoney(acc, amount, reason) and acc or false end
            ESX.GetPlayerFromId(src).removeAccountMoney(acc == 'cash' and 'money' or 'bank', amount, reason)
            return acc
        end
    end
    return false
end

--- account = what Bridge.Pay returned
function Bridge.Refund(src, amount, reason, account)
    if amount <= 0 or type(account) ~= 'string' then return end
    if fw == 'qbx' then exports.qbx_core:AddMoney(src, account, amount, reason)
    elseif fw == 'qb' then qbPlayer(src).Functions.AddMoney(account, amount, reason)
    else ESX.GetPlayerFromId(src).addAccountMoney(account == 'cash' and 'money' or 'bank', amount, reason) end
end
