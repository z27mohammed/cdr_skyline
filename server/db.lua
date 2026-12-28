-- Tables and small database helpers. Every query is parameterised. The collation is written out, so the tables are the same
-- on MySQL 8, MariaDB 10 and MariaDB 11, whatever the server default is.
DB = { ready = false }

local tables = {
    [[CREATE TABLE IF NOT EXISTS `cdr_skyline_cabinets` (
        `id` INT NOT NULL AUTO_INCREMENT, `model` VARCHAR(64) NOT NULL,
        `x` DOUBLE NOT NULL, `y` DOUBLE NOT NULL, `z` DOUBLE NOT NULL, `h` DOUBLE NOT NULL,
        `label` VARCHAR(80) NOT NULL DEFAULT '', `price` INT NOT NULL DEFAULT 0,
        PRIMARY KEY (`id`)) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
    [[CREATE TABLE IF NOT EXISTS `cdr_skyline_scores` (
        `id` INT NOT NULL AUTO_INCREMENT, `identifier` VARCHAR(80) NOT NULL, `name` VARCHAR(80) NOT NULL,
        `score` INT NOT NULL, `floors` INT NOT NULL, `at` INT NOT NULL, `flags` VARCHAR(40) NOT NULL DEFAULT '',
        PRIMARY KEY (`id`), KEY `board` (`at`), KEY `person` (`identifier`, `score`), KEY `flagged` (`flags`)) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
    -- the best run of each player. Stays when the single run is deleted after Config.Boards.keepDays
    [[CREATE TABLE IF NOT EXISTS `cdr_skyline_best` (
        `identifier` VARCHAR(80) NOT NULL, `name` VARCHAR(80) NOT NULL, `score` INT NOT NULL, `at` INT NOT NULL, `score_id` INT NOT NULL,
        PRIMARY KEY (`identifier`), KEY `board` (`score`)) DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]],
}

local waiting = {}
--- Runs fn once the tables exist (at once if they already do).
function DB.OnReady(fn)
    if DB.ready then return fn() end
    waiting[#waiting + 1] = fn
end

MySQL.ready(function()
    for i = 1, #tables do MySQL.query.await(tables[i]) end
    if Config.Boards.keepDays > 0 then
        MySQL.update.await('DELETE FROM cdr_skyline_scores WHERE at < ?', { os.time() - Config.Boards.keepDays * 86400 })
    end
    DB.ready = true
    for i = 1, #waiting do CreateThread(waiting[i]) end
end)

--- Unix time of the last midnight / the last Monday, server time.
function DB.Since(period)
    local d = os.date('*t')
    local back = period == 'week' and (d.wday + 5) % 7 or 0
    return os.time({ year = d.year, month = d.month, day = d.day - back, hour = 0 })
end
