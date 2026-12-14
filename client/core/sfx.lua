-- client/core/sfx.lua
-- Native game sounds (configured in Config.Sounds) plus NUI synth cues.

Sfx = {}

local loops = {}  -- owner -> { soundId, ... }

local function pair(key)
    local s = Config.Sounds[key]
    if not s then return nil end
    return s[1], s[2]
end

---Play a 2D (frontend) sound by config key.
function Sfx.Play(key)
    local name, set = pair(key)
    if name then PlaySoundFrontend(-1, name, set, true) end
end

---Play a positional sound on an entity.
function Sfx.OnEntity(key, ent)
    local name, set = pair(key)
    if name and ent and DoesEntityExist(ent) then
        PlaySoundFromEntity(-1, name, ent, set, false, 0)
    end
end

---Play a positional sound at coords.
function Sfx.AtCoord(key, c)
    local name, set = pair(key)
    if name and c then
        PlaySoundFromCoord(-1, name, c.x, c.y, c.z, set, false, 0, false)
    end
end

---Start a tracked sound that can be stopped later (for looping sounds).
function Sfx.Loop(owner, key, ent)
    local name, set = pair(key)
    if not name then return end
    local id = GetSoundId()
    if ent then
        PlaySoundFromEntity(id, name, ent, set, false, 0)
    else
        PlaySoundFrontend(id, name, set, true)
    end
    loops[owner] = loops[owner] or {}
    table.insert(loops[owner], id)
end

function Sfx.StopOwner(owner)
    local list = loops[owner]
    if not list then return end
    for _, id in ipairs(list) do
        StopSound(id)
        ReleaseSoundId(id)
    end
    loops[owner] = nil
end

function Sfx.StopAll()
    for owner in pairs(loops) do Sfx.StopOwner(owner) end
end

---NUI-side synthesized cue (always available, no assets).
---cues: 'activate','deactivate','deny','hover','select','teleport','impact','channel','drone_on','drone_off','heartbeat'
function Sfx.Cue(cue, opts) UI.Audio(cue, opts) end
