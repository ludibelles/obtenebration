-- server/dice.lua
-- World of Darkness d10 dice system.
-- Roll a pool of d10s against a difficulty.
-- Each die >= difficulty = 1 success.
-- Each die == 1 cancels one success.
-- Zero successes + at least one 1 = botch.
-- Pool is clamped to a minimum of 1 (never zero dice).

---@param pool       integer  Number of dice to roll
---@param difficulty integer  Target number (dice >= this succeed)
---@return table { successes:int, botch:bool, rolls:table, ones:int }
function RollPool(pool, difficulty)
    pool       = math.max(1, math.floor(pool))
    difficulty = math.max(2, math.min(10, math.floor(difficulty)))

    local rolls     = {}
    local successes = 0
    local ones      = 0

    for i = 1, pool do
        local die = math.random(1, 10)
        rolls[i]  = die
        if die >= difficulty then
            successes = successes + 1
        elseif die == 1 then
            ones = ones + 1
        end
    end

    -- 1s cancel successes (net cannot go below 0)
    successes = math.max(0, successes - ones)
    local botch = (successes == 0 and ones > 0)

    return {
        successes = successes,
        botch     = botch,
        rolls     = rolls,
        ones      = ones,
        pool      = pool,
        difficulty = difficulty,
    }
end
