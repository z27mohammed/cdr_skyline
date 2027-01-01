# cdr_skyline: free arcade cabinet game for FiveM (Qbox, QBCore, ESX)

Skyline Crew is a stacking game. A crane swings a floor over the tower, one button drops it, and what hangs over is cut off. You place the cabinets in the game, players walk up and play, and the server keeps the leaderboards.

<p><img src=".github/media/game.jpg" width="49%" alt="Skyline Crew: a crane swings a floor over a tower of coloured floors"> <img src=".github/media/game-arabic.jpg" width="49%" alt="Skyline Crew in Arabic, right to left"></p>

*UI renders: English and Arabic.*

![A run: the crane drops one floor after the other](.github/media/clip.gif)

> **v1.0.1, free.** Made by Cedar Scripts. Support, feedback and bug reports: https://discord.gg/N7MJxzhPAS

**[▶ Play it in your browser](https://z27mohammed.github.io/cedar-demos/skyline/)**

- **Frameworks:** Qbox, QBCore, ESX (auto-detected), or none
- **Languages:** English, Italiano, العربية (full RTL layout), Deutsch, Français, Español, Português (Brasil), Türkçe, Polski, Nederlands. Better wording? Tell us on [Discord](https://discord.gg/N7MJxzhPAS)
- **Dependencies:** [ox_lib](https://github.com/overextended/ox_lib), [oxmysql](https://github.com/overextended/oxmysql) · optional [ox_target](https://github.com/overextended/ox_target)
- **License:** MIT, free

## Features
- **The game:** 60 steps a second on every PC, drawn as vectors, so it is sharp from 720p to 4K. Four clean drops in a row make the floor wider again, from floor 12 on the wind can turn the crane. Sound and music are made by the page, there are no audio files
- Instructions with a recorded run beside them, countdown, pause, result
- Keyboard (Space or Enter, Esc for the pause) and gamepad
- **Scores the server works out itself:** the page sends the button presses of a run, never a score. The server plays them again with the same game and refuses runs that are faster than real time, far too slow, used twice or changed
- **Leaderboards:** today, this week, all time, and every player's own best
- **Cabinets:** an admin places them with a see-through preview, turns, moves, changes and deletes them in the game. 12 models that ship with GTA V. One player per cabinet
- **Price per game,** free by default. Each cabinet can have its own
- Admins can remove runs. Runs whose key presses look like a machine are listed for them, never deleted automatically
- A player who is knocked down leaves the cabinet
- Each player sets volume, music, screen shake and less motion, saved on his PC

## Install
**[Download cdr_skyline.zip](https://github.com/z27mohammed/cdr_skyline/releases/latest/download/cdr_skyline.zip)** and unpack it.

1. Drop `cdr_skyline` in your resources and add to server.cfg, **after** your framework, ox_lib, oxmysql and ox_target:
```cfg
ensure cdr_skyline
add_ace group.admin cdr_skyline.admin allow
```
2. Language: `setr ox:locale "en"` (or `it`, `ar`, `de`, `fr`, `es`, `pt-br`, `tr`, `pl`, `nl`) in server.cfg.
3. In the game: `/skylineadmin`, "Place a cabinet".

The three tables (`cdr_skyline_cabinets`, `cdr_skyline_scores`, `cdr_skyline_best`) are created at the first start.

## Placing cabinets
`/skylineadmin` opens a menu with all cabinets. Choose a model, a name (or none) and a price, then aim.

| Key | |
|---|---|
| Mouse wheel | turn, with Shift finer |
| Arrow up / down | height |
| Enter | confirm |
| Backspace | cancel |

If you aim at nothing in reach, the cabinet stands on the floor in front of you. Click a cabinet in the menu to change, move or delete it, or to mark it on the map.

## Removing runs
Admins see a "Remove run" button beside every line of the leaderboards at the cabinet. If it was the player's best, his next best run that is still stored takes its place. Flagged runs are in `/skylineadmin`: presses that are too short or all equal, slow motion, or a score far above everybody else. A flag is a hint, not proof.

## Config
| Setting | What it does |
|---|---|
| `AdminAce`, `AdminCommand` | the right and the name of the admin command |
| `Target`, `Key`, `KeyLabel` | ox_target or a key. `auto` takes ox_target when it runs |
| `UseDistance`, `ServerDistance`, `StreamDistance` | how close a player must be, what the server accepts, from how far cabinets are created |
| `Anim` | animation at the cabinet, `false` = none |
| `Price` | `default`, `min` and `max` of the price per game |
| `PayFrom` | accounts tried in this order |
| `Models` | cabinet models admins can choose from |
| `Names` | name on the leaderboards: character, FiveM name or initials |
| `Boards` | places shown, after how many days single runs are deleted (when the script starts). All-time bests are kept |
| `Interface` | volume, music, shake and less motion before a player changes them |

**Another look:** colours and fonts are at the top of `web/css/tokens.css`, the inks of the game are in `web/js/label.js`, the drawing is in `web/js/scene.js`. Leave `core/` as it is, or change it for players and server at the same time: both play the same files.

## For developers
**Server event** (local, `AddEventHandler`), once for every run the server has checked, while the player is still online:
```lua
-- in a server file of your own script. Not RegisterNetEvent: then no client can send it
AddEventHandler('cdr_skyline:server:runVerified', function(src, score, floors, run)
    -- run: identifier, name, best (is it his new best?), seconds, cabinet (number), flags ('' = nothing unusual)
    if floors >= 30 and run.flags == '' then
        exports.qbx_core:AddMoney(src, 'cash', 50, 'skyline-crew')                                      -- Qbox
        -- exports['qb-core']:GetCoreObject().Functions.GetPlayer(src).Functions.AddMoney('cash', 50)   -- QBCore
        -- exports.es_extended:getSharedObject().GetPlayerFromId(src).addMoney(50)                      -- ESX
    end
end)
```
Players can play as often as they like, so limit what you give per day.

**Server exports**
```lua
exports.cdr_skyline:GetBest(src)              -- all-time best of a player who is online, 0 = none
exports.cdr_skyline:GetLeaderboard('day')     -- 'day' | 'week' | 'all' -> { { place, name, score }, ... }, up to 25
```

## Troubleshooting
- **"You are not allowed to do this":** the `add_ace` line is missing, or your player is not in `group.admin`.
- **A cabinet does not appear:** models with `ch_` and `sum_` need `sv_enforceGameBuild 2060` or later. The F8 console names a model your game does not have.
- **Every game is free although a price is set:** the script found no framework. Start it after your framework.
- **"Today" starts at the wrong hour:** days and weeks follow the clock of the server.

## Support
Discord: https://discord.gg/N7MJxzhPAS (#support, #bug-reports). English, Italiano, العربية.

Changelog: [CHANGELOG.md](CHANGELOG.md)

License: MIT. The fonts Lalezar, Jost and Tajawal are under the SIL Open Font License, see `web/fonts/`.

## More from Cedar Scripts
**Like it?** Skyline Crew is one of the eight games of [Cedar Arcade](https://cedar-scripts.tebex.store/package/7930388), our paid arcade (€24.99 plus VAT) with tickets, prizes and tournaments. **[Play 2 more of its games in your browser](https://z27mohammed.github.io/cedar-demos/arcade/)** · [Docs](https://github.com/z27mohammed/cdr_arcade-docs) · [Film](https://youtu.be/5OnKwcf_hT8)

- **Free:** [cdr_chess](https://github.com/z27mohammed/cdr_chess), chess at a table, others can watch live. **[Play it in your browser](https://z27mohammed.github.io/cedar-demos/chess/)**
- **Free:** [cdr_boombox](https://github.com/z27mohammed/cdr_boombox), a boombox everybody nearby hears, with its own music. **[Hear it in your browser](https://z27mohammed.github.io/cedar-demos/boombox/)**
- **Free:** [cdr_chat](https://github.com/z27mohammed/cdr_chat), a chat theme with three looks and /me /do /ooc. **[Try it in your browser](https://z27mohammed.github.io/cedar-demos/chat/)**
- **Free:** [cdr_pocket](https://github.com/z27mohammed/cdr_pocket), a phone game for LB Phone and sd-phone. **[Play it in your browser](https://z27mohammed.github.io/cedar-demos/pocket/)**
- **Free:** [cdr_fireworks](https://github.com/z27mohammed/cdr_fireworks), firework show designer with a New Year countdown. **[Try it in your browser](https://z27mohammed.github.io/cedar-demos/fireworks/)**
- **Free:** [cdr_loading](https://github.com/z27mohammed/cdr_loading), a loading screen you can play. **[Play it in your browser](https://z27mohammed.github.io/cedar-demos/loading/)**
- **Free:** [cdr_hud](https://github.com/z27mohammed/cdr_hud), a clean HUD. **[Try it in your browser](https://z27mohammed.github.io/cedar-demos/hud/)**
- **Free:** [cdr_deathscreen](https://github.com/z27mohammed/cdr_deathscreen), [cdr_busking](https://github.com/z27mohammed/cdr_busking)

**All demos on one road:** [scroll to drive past every script](https://z27mohammed.github.io/cedar-demos/).
