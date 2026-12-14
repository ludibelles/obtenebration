-- client/core/ui.lua
-- Thin wrapper around the NUI page. Every message has a `type`; see ui/js/app.js.

UI = {}

local ready = false
local queue = {}

local function send(msg)
    if not ready then
        queue[#queue + 1] = msg
        return
    end
    SendNUIMessage(msg)
end
UI.Send = send

RegisterNUICallback('ready', function(_, cb)
    ready = true
    for _, m in ipairs(queue) do SendNUIMessage(m) end
    queue = {}
    cb({})
    TriggerEvent('obt:uiReady')
end)

-- Fallback: some clients never deliver the first callback if the page loads before
-- the script; flush the queue after a few seconds anyway.
CreateThread(function()
    Wait(5000)
    if not ready then
        ready = true
        for _, m in ipairs(queue) do SendNUIMessage(m) end
        queue = {}
    end
end)

---Toast notification. style: 'info'|'success'|'warn'|'error'
function UI.Toast(text, style)
    send({ type = 'toast', text = tostring(text), style = style or 'info' })
end

---Prompt bar at the top of the screen. Pass nil to hide.
---@param p table|nil { title=, text=, keys = { {key, label}, ... }, tone = 'normal'|'warn' }
function UI.Prompt(p) send({ type = 'prompt', prompt = p }) end

function UI.Reticle(show, tone) send({ type = 'reticle', show = show, tone = tone }) end

---Key hints shown under the active-power tray.
---@param owner string power id
---@param lines table|nil { {key, text}, ... }
function UI.Hints(owner, lines) send({ type = 'hints', owner = owner, lines = lines }) end

function UI.Vignette(strength, color) send({ type = 'vignette', strength = strength, color = color }) end
function UI.Flash(color, ms) send({ type = 'flash', color = color or '#000', ms = ms or 400 }) end
function UI.Audio(cue, opts) send({ type = 'audio', cue = cue, opts = opts }) end

function UI.Struggle(show, progress, text)
    send({ type = 'struggle', show = show, progress = progress, text = text })
end

function UI.Channel(show, progress, label)
    send({ type = 'channel', show = show, progress = progress, label = label })
end

function UI.Blood(cur, max) send({ type = 'blood', cur = cur, max = max }) end

---Full-screen "void" (Shadow Lair: the realm outside existence). HUD stays on top.
function UI.Void(show) send({ type = 'void', show = show == true }) end
