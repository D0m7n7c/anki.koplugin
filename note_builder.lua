-- SPDX-License-Identifier: AGPL-3.0-or-later
--[[
note_builder — turn a dictionary look-up into a complete, offline note.

Two steps, because a dialog may come between them:
  * capture(ui, dict_popup) — runs the moment "Add to Anki" is tapped. It copies
    everything that disappears when the pop-up closes: the word, the text around
    the selection, the dictionary results, plus the book's title and language.
  * build(capture, profile) — turns a capture into a note for the chosen profile.

The Front/Back dictionary entries are taken from the results BY NAME (the roles
set in the profile), so it doesn't matter which dictionary was on screen when
the word was tapped. Missing entries become placeholders and add a
"no-dict-entry" tag (handled by the card type's populate()).
]]

local compat = require("koreader_compat")
local text_util = require("text_util")
local cardtypes = require("cardtypes/init")
local defaults = require("config_defaults")

local NoteBuilder = {}

--- Copy everything needed to build the note later. Call it right away.
function NoteBuilder.capture(ui, dict_popup)
    local prev_c, next_c = compat.doc.selected_word_context(ui, defaults.context_size)
    return {
        word = dict_popup.word,
        prev_context = prev_c,
        next_context = next_c,
        results = compat.dict.results(dict_popup),
        title = compat.doc.title(ui),
        language = compat.doc.language(ui),
        created = os.time(),
    }
end

-- returns def_html(string|nil), found(bool)
local function role_entry(results, dict_name)
    if not dict_name or dict_name == "" then return nil, false end
    for _i, r in ipairs(results) do
        if r.dict == dict_name then
            return text_util.definition_html(r.definition, r.is_html), true
        end
    end
    return nil, false
end

--- Build the note for `profile` from a capture.
function NoteBuilder.build(capture, profile)
    local word = capture.word
    local sentence = text_util.core_sentence(capture.prev_context, capture.next_context, word)

    local front_def, front_found = role_entry(capture.results, profile.front_dict)
    local back_def, back_found = role_entry(capture.results, profile.back_dict)

    local cardtype = cardtypes.get(profile.card_type)
    local fields, extra_tags = cardtype.populate({
        word = word,
        sentence = sentence,
        front_def = front_def,
        back_def = back_def,
        front_dict = profile.front_dict,
        back_dict = profile.back_dict,
        front_assigned = profile.front_dict ~= nil and profile.front_dict ~= "",
        back_assigned = profile.back_dict ~= nil and profile.back_dict ~= "",
        front_found = front_found,
        back_found = back_found,
    })

    return {
        fields = fields,             -- Anki field name -> value (ready to send)
        note_type = cardtype.note_type,
        deck = profile.deck,
        tags = {},                   -- filled in after the tag dialog
        extra_tags = extra_tags,     -- e.g. { "no-dict-entry" }
        meta = { word = word, doc_language = capture.language, created = capture.created },
    }
end

return NoteBuilder
