-- Placement: a see-through copy of the model follows the crosshair until it is confirmed.
Placement = {}
Placing = false                      -- false, true, or the id of the cabinet that is being moved

local FLAGS = 1 | 16                 -- world and objects
local ghost

function Placement.Clear()
    if ghost and DoesEntityExist(ghost) then DeleteEntity(ghost) end
    ghost = nil
end

--- Where the cabinet stands when the crosshair is on nothing in reach (sky, far away): on the floor in front of the player.
local function inFront()
    local p = GetOffsetFromEntityInWorldCoords(cache.ped, 0.0, 1.8, 0.0)
    local found, z = GetGroundZFor_3dCoord(p.x, p.y, p.z + 0.5, false)
    if not (found == 1 or found == true) or math.abs(z - p.z) > 3.0 then z = p.z - 1.0 end
    return vector3(p.x, p.y, z)
end

--- @param from table? the cabinet that is being moved
--- @return { x, y, z, h }? nil when cancelled or the model is missing
function Placement.Run(model, from)
    if Placing then return nil end
    Placing = from and from.id or true
    local hash = World.Model(model)
    if not hash then
        Placing = false
        lib.notify({ title = locale('title'), description = locale('no_model', Plain(model)), type = 'error' })
        return nil
    end
    if from then World.Hide(from.id) end
    local start = GetEntityCoords(cache.ped)
    ghost = CreateObjectNoOffset(hash, start.x, start.y, start.z - 1.0, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityAlpha(ghost, 190, false)
    SetEntityCollision(ghost, false, false)
    FreezeEntityPosition(ghost, true)

    local low = GetModelDimensions(hash)         -- the lowest point of the model, so it stands on the floor
    local heading = from and from.h or (GetEntityHeading(cache.ped) + 180.0) % 360.0
    local lift, pos, result = 0.0, inFront(), nil
    local ready = GetGameTimer() + 500           -- the Enter that closed the dialog may still be down
    lib.showTextUI(locale('place_help'), { position = 'left-center' })

    -- The ray has its own loop because it can take more than one frame. The keys below are read in every frame.
    CreateThread(function()
        while Placing do
            local hit, _, coords = (lib.raycast.fromCamera or lib.raycast.cam)(FLAGS, 4, 12.0)
            -- the game answers with 1 or 0, and 0 is true in Lua: a ray that hits nothing says 0 and the middle of the map
            if (hit == 1 or hit == true) and coords and #(coords - GetEntityCoords(cache.ped)) < 15.0 then pos = coords else pos = inFront() end
            Wait(0)
        end
    end)

    while true do
        -- the wheel turns, so weapon and camera controls on the same buttons are off while placing
        for _, c in ipairs({ 14, 15, 16, 17, 24, 25, 44, 37 }) do DisableControlAction(0, c, true) end
        if IsDisabledControlJustPressed(0, 15) then heading = (heading + (IsControlPressed(0, 21) and 1.0 or 7.5)) % 360.0 end   -- wheel up
        if IsDisabledControlJustPressed(0, 14) then heading = (heading - (IsControlPressed(0, 21) and 1.0 or 7.5)) % 360.0 end   -- wheel down
        if IsControlPressed(0, 172) then lift = math.min(1.5, lift + 0.01) end                                                 -- arrow up
        if IsControlPressed(0, 173) then lift = math.max(-0.5, lift - 0.01) end                                                -- arrow down
        SetEntityCoordsNoOffset(ghost, pos.x, pos.y, pos.z - low.z + lift, false, false, false)
        SetEntityHeading(ghost, heading)
        if IsControlJustPressed(0, 191) and GetGameTimer() > ready then                                                -- Enter
            result = { x = pos.x, y = pos.y, z = pos.z - low.z + lift, h = heading }
            break
        end
        if (IsControlJustPressed(0, 194) and GetGameTimer() > ready) or Bridge.IsDown() then break end                 -- Backspace (177 would be Esc and the right mouse button too)
        Wait(0)
    end

    lib.hideTextUI()
    Placement.Clear()
    Placing = false
    return result
end
