-- SPDX-License-Identifier: AGPL-3.0-or-later
--[[
sync — upload the offline queue to Anki.

For the offline (Stufe 1) card, notes are fully built at capture time, so sync
only sends them.

Duplicates are always added: a word that is already in Anki becomes a new card
too. There is no check and no count (desktop Anki shows duplicates itself, in its
editor and under Browse ▸ Notes ▸ Find Duplicates). Any error keeps the note queued.

A note whose deck or note type is missing ("not found") stays queued and is
reported back as `setup`, so the caller can offer to create exactly that note's
deck/note type. Every other note is still sent, so one missing deck never blocks
the rest of the queue.
Later stages (translation/audio) will enrich here before sending.
]]

local AnkiConnect = require("ankiconnect")
local Queue = require("queue")

local Sync = {}

-- duplicates are allowed; duplicateScope is sent too, as AnkiConnect Android
-- reads both fields of `options`
local OPTIONS = { allowDuplicate = true, duplicateScope = "deck" }

local function to_anki_note(note)
    local tags = {}
    for _i, t in ipairs(note.tags or {}) do tags[#tags + 1] = t end
    return {
        deckName = note.deck,
        modelName = note.note_type,
        fields = note.fields,
        tags = AnkiConnect.array(tags), -- an empty list must be sent as []
        options = OPTIONS,
    }
end

--- Run a sync. Returns a table:
---   synced      notes added to Anki
---   pending     notes still in the queue
---   err         first error that is not a missing deck/note type (or nil)
---   setup       { note = <first note whose deck/note type is missing>, err } or nil
---   unreachable true when AnkiConnect did not answer (nothing was sent)
function Sync.run(profile)
    local result = { synced = 0, pending = 0, unreachable = false }
    local notes = Queue.list()
    if #notes == 0 then return result end

    local ok, err = AnkiConnect.is_running(profile.url, profile.api_key)
    if not ok then
        result.pending, result.err, result.unreachable = #notes, err, true
        return result
    end

    local remaining = {}
    for _i, note in ipairs(notes) do
        local _, aerr = AnkiConnect.add_note(profile.url, profile.api_key, to_anki_note(note))
        if not aerr then
            result.synced = result.synced + 1
        else
            remaining[#remaining + 1] = note
            if aerr:lower():find("not found") then
                result.setup = result.setup or { note = note, err = aerr }
            else
                result.err = result.err or aerr
            end
        end
    end

    Queue.clear()
    for _i, n in ipairs(remaining) do Queue.add(n) end
    result.pending = #remaining
    return result
end

return Sync
