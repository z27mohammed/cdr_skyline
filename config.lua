Config = {}

-- Language: `setr ox:locale "en"` in server.cfg, or "it", "ar", "de", "fr", "es", "pt-br", "tr", "pl", "nl".

Config.Debug = false                  -- true: prints every checked run to the server console

------------------------------------------------------------------------------------------------------------------------
-- Admins: place, turn, move and delete cabinets, look at flagged runs, remove runs from the leaderboards
------------------------------------------------------------------------------------------------------------------------
Config.AdminAce = 'cdr_skyline.admin' -- server.cfg: add_ace group.admin cdr_skyline.admin allow
Config.AdminCommand = 'skylineadmin'

------------------------------------------------------------------------------------------------------------------------
-- Interaction
------------------------------------------------------------------------------------------------------------------------
Config.Target = 'auto'                -- 'auto' (ox_target when it runs, else the key) | 'ox_target' | 'key'
Config.Key = 38                       -- control used without ox_target. 38 = E
Config.KeyLabel = 'E'                 -- shown in the hint
Config.UseDistance = 1.8              -- metres from the cabinet
Config.ServerDistance = 5.0           -- the server lets nobody walk up to a cabinet from further away than this
Config.StreamDistance = 60.0          -- cabinets are only created on a client within this range

-- Played while standing at a cabinet. Set to false to switch it off.
Config.Anim = {
    male = 'anim_heist@arcade@shared@male@left@',
    female = 'anim_heist@arcade@shared@female@left@',
    clip = 'idle',
}

------------------------------------------------------------------------------------------------------------------------
-- Price of one play. Each cabinet can have its own price inside these limits. Without a framework every play is free.
------------------------------------------------------------------------------------------------------------------------
Config.Price = { default = 0, min = 0, max = 1000 }
Config.PayFrom = { 'cash', 'bank' }   -- accounts tried in this order

------------------------------------------------------------------------------------------------------------------------
-- Cabinet models an admin can choose from. Only models that ship with the game.
-- ch_ and sum_ models need sv_enforceGameBuild 2060 or later.
-- A model that a client does not have is skipped there and reported in that client's F8 console.
------------------------------------------------------------------------------------------------------------------------
Config.Models = {
    'prop_arcade_01',
    'ch_prop_arcade_street_01a',
    'ch_prop_arcade_street_01b',
    'ch_prop_arcade_street_01c',
    'ch_prop_arcade_street_01d',
    'ch_prop_arcade_degenatron_01a',
    'ch_prop_arcade_monkey_01a',
    'ch_prop_arcade_penetrator_01a',
    'ch_prop_arcade_space_01a',
    'ch_prop_arcade_invade_01a',
    'ch_prop_arcade_wizard_01a',
    'sum_prop_arcade_qub3d_01a',
}

------------------------------------------------------------------------------------------------------------------------
-- Leaderboards
------------------------------------------------------------------------------------------------------------------------
Config.Names = 'character'            -- 'character' | 'player' (FiveM name) | 'initials' (J. D.)
Config.Boards = {
    size = 10,                        -- places shown (5 to 25)
    keepDays = 60,                    -- single runs older than this many days are deleted when the script starts (8 or more, for the weekly list), 0 = never. All-time bests are kept
}

------------------------------------------------------------------------------------------------------------------------
-- Interface defaults (each player can change them; saved on their PC)
------------------------------------------------------------------------------------------------------------------------
Config.Interface = {
    volume = 70,                      -- 0 to 100
    music = 60,
    shake = true,
    reducedMotion = false,
}
