-- SPDX-License-Identifier: AGPL-3.0-or-later
--[[
Anki — create Anki cards from KOReader dictionary look-ups.

Fork of Ajatt-Tools/anki.koplugin, largely rewritten (see README).

Tap "Add to Anki" in the dictionary pop-up → tag dialog (if there is a choice) → offline queue.
The active profile is chosen per book (auto by document language, with a manual
"Profile for this book" override). The AnkiConnect connection is global.
Sync sends queued notes to Anki; duplicates are added like any other note.
]]

local WidgetContainer = require("ui/widget/container/widgetcontainer")
local ButtonDialog = require("ui/widget/buttondialog")
local ConfirmBox = require("ui/widget/confirmbox")
local UIManager = require("ui/uimanager")
local _ = require("gettext")

local compat = require("koreader_compat")
local Profiles = require("profiles")
local NoteBuilder = require("note_builder")
local NoteType = require("note_type")
local AnkiConnect = require("ankiconnect")
local cardtypes = require("cardtypes/init")
local TagDialog = require("ui/tag_dialog")
local Queue = require("queue")
local Sync = require("sync")
local Setup = require("ui/setup")
local Wizard = require("ui/wizard")
local Manage = require("ui/manage")
local E = require("ui/editors")
local text_util = require("text_util")

local BUTTON = {
    id = "anki_add",
    text = _("Add to Anki"),
    menu_text = _("Add to Anki"),
}

local Anki = WidgetContainer:extend{
    name = "anki",
    is_doc_only = true,
}

--- Handle a press of the "Add to Anki" button in the dictionary pop-up.
function Anki:on_add(dict_popup)
    -- Capture the word, the text around it and the dictionary results NOW: the
    -- pop-up closes right after this, the selection with it, and the dialogs
    -- below may wait for the user.
    local capture = NoteBuilder.capture(self.ui, dict_popup)

    local source, matches = select(2, self.profiles:resolve(self.ui))
    if source == "ambiguous" then
        return self:choose_profile(capture, matches)
    end
    local profile = self.profiles:effective(self.ui)
    if not profile then
        -- shown from the dictionary pop-up, outside the menu: name the full path
        local lang = compat.doc.language(self.ui)
        local msg
        if #self.profiles:names() == 0 then
            msg = _("No profile yet. To create one, open the search menu (magnifying glass) " ..
                "→ Settings → Anki settings → New profile.")
        elseif not lang then
            msg = _("This book has no language set. Choose a profile in the search menu " ..
                "(magnifying glass) → Settings → Anki settings → Profile for this book.")
        else
            msg = string.format(_("No profile matches this book's language (%s). Choose one in the " ..
                "search menu (magnifying glass) → Settings → Anki settings → Profile for this book."), lang)
        end
        return compat.ui.toast(msg, 6)
    end
    -- first mine per book for this profile: confirm which profile is being used
    -- (a manual override is already marked confirmed, so it shows no dialog)
    if not self.profiles:book_notified(self.ui, profile._name) then
        return self:confirm_profile(capture, profile)
    end
    self:build_and_tag(capture, profile)
end

--- Several profiles match this book's language: the user chooses one for the
--- book (saved like "Profile for this book"), then mining continues.
function Anki:choose_profile(capture, names)
    E.choose_one(string.format(_("Several profiles match this book's language (%s). " ..
        "Choose the profile for this book:"), tostring(capture.language)), names, {
        on_done = function(name)
            self.profiles:set_book_profile(self.ui, name) -- also marks the choice as confirmed
            self:build_and_tag(capture, self.profiles:effective(self.ui))
        end,
    })
end

--- One-time-per-book confirmation of the auto-chosen profile (Cancel | OK).
function Anki:confirm_profile(capture, profile)
    local dialog
    dialog = ButtonDialog:new{
        title = string.format(_("Profile “%s” will be used for this book."), profile._name),
        title_align = "left",
        buttons = { {
            { text = _("Cancel"), callback = function() UIManager:close(dialog) end },
            { text = _("OK"), callback = function()
                UIManager:close(dialog)
                self.profiles:set_book_notified(self.ui, profile._name)
                self:build_and_tag(capture, profile)
            end },
        } },
    }
    UIManager:show(dialog)
end

--- The book tag of the open book: the user's own one, else made from the title.
function Anki:book_tag(title)
    return self.profiles:custom_book_tag(self.ui) or text_util.book_tag(title)
end

--- Build the note, let the user pick tags if there is a choice, then queue it.
-- The tag dialog only appears when the profile offers optional tags (the tag
-- palette). The auto tag and the book tag are always added, so without a
-- palette the note is saved at once and the message lists its tags.
function Anki:build_and_tag(capture, profile)
    local note = NoteBuilder.build(capture, profile)
    local auto = (profile.auto_tag and profile.auto_tag ~= "") and profile.auto_tag or nil
    local book_tag = profile.source_tag_enabled and self:book_tag(capture.title) or nil

    local function save(chosen)
        -- one clean Anki tag per entry, no duplicates (Anki ignores case)
        local tags, seen = {}, {}
        local function add(t)
            t = text_util.clean_tag(t)
            if t ~= "" and not seen[t:lower()] then
                seen[t:lower()] = true
                tags[#tags + 1] = t
            end
        end
        for _i, t in ipairs(chosen) do add(t) end
        for _i, t in ipairs(note.extra_tags or {}) do add(t) end
        add(book_tag)
        note.tags = tags
        local ok, count = Queue.add(note)
        if not ok then return compat.ui.toast(_("Could not save the note.")) end
        local msg = _("Saved to queue") .. " (" .. count .. ")"
        if #tags > 0 then msg = msg .. "\n" .. _("Tags") .. ": " .. table.concat(tags, ", ") end
        compat.ui.toast(msg, #tags > 0 and 3 or nil)
    end

    -- optional tags: the palette without the auto tag
    local optional = {}
    for _i, t in ipairs(profile.custom_tags or {}) do
        if t ~= auto then optional[#optional + 1] = t end
    end
    if #optional == 0 then
        return save({ auto }) -- nothing to choose
    end

    -- the dialog: auto tag (pre-selected) + optional tags; Cancel queues nothing
    local palette = { auto }
    for _i, t in ipairs(optional) do palette[#palette + 1] = t end
    TagDialog.show({
        palette = palette,
        preselected = auto and { [auto] = true } or {},
        title = book_tag and (_("Add to Anki") .. "\n" .. _("Book tag") .. ": " .. book_tag) or nil,
        on_add = save,
    })
end

function Anki:init()
    self.profiles = Profiles:init()
    if self.ui and self.ui.menu then
        self.ui.menu:registerToMainMenu(self)
    end
    self._has_new_dict_api = compat.dict.has_new_api(self.ui)
    self._registered = false
end

function Anki:onReaderReady()
    if self._has_new_dict_api and not self._registered and self.ui and self.ui.dictionary then
        compat.dict.register(self.ui, {
            id = BUTTON.id,
            text = BUTTON.text,
            menu_text = BUTTON.menu_text,
            on_press = function(dict_popup) self:on_add(dict_popup) end,
        })
        self._registered = true
    end
end

--- Legacy dict-popup hook for KOReader builds without addToDictButtons.
function Anki:onDictButtonsReady(dict_popup, buttons)
    if self._has_new_dict_api then return end
    table.insert(buttons, {
        compat.dict.legacy_button(dict_popup, {
            id = BUTTON.id,
            text = BUTTON.text,
            on_press = function(dp) self:on_add(dp) end,
        }),
    })
end

--- Run a sync of the offline queue and report the outcome.
-- `menu` is the TouchMenu instance (passed to the menu callback); if given, its
-- items are refreshed after the sync so the "Sync now (N)" counter updates.
-- `synced_before` = notes synced by an earlier run of the same sync (before a
-- "Create and sync" prompt), so the final message reports the full count.
function Anki:do_sync(menu, synced_before)
    local profile = self.profiles:sync_fallback(self.ui)
    if not profile then
        return compat.ui.toast(_("No profile yet. Create one with “New profile”."), 4)
    end
    local r = Sync.run(profile)
    if r.unreachable then
        return compat.ui.toast(_("AnkiConnect is not reachable. The notes remain in the queue."), 4)
    end
    local synced = r.synced + (synced_before or 0)
    if r.setup then
        if menu and menu.updateItems then menu:updateItems() end -- other notes may have synced
        return self:prompt_setup(profile, r.setup, menu, synced)
    end
    local msg
    if synced == 0 and r.pending > 0 and r.err then
        msg = _("Sync failed") .. ":\n" .. r.err
    else
        msg = string.format(_("Synced: %d, pending: %d"), synced, r.pending)
        if r.err then msg = msg .. "\n" .. r.err end
    end
    compat.ui.toast(msg, 3)
    if menu and menu.updateItems then menu:updateItems() end -- refresh the counter
end

--- Reactive prompt when a queued note's deck and/or note type don't exist in Anki.
--- Uses the deck and note type of THAT note (setup.note), not the current book's
--- profile: the queue is global and each note carries its own target.
function Anki:prompt_setup(profile, setup, menu, synced)
    local target = {
        url = profile.url, api_key = profile.api_key,
        deck = setup.note.deck, note_type = setup.note.note_type,
        synced = synced,
    }
    local missing_model, missing_deck = Setup.check_missing(target)
    if not missing_model and not missing_deck then
        -- both exist, so the "not found" error means something else: show it as is
        return compat.ui.toast(_("Sync failed") .. ":\n" .. tostring(setup.err), 6)
    end
    target.missing_deck, target.missing_model = missing_deck, missing_model

    local msg
    if missing_deck and missing_model then
        msg = string.format(_("The deck “%s” and the note type “%s” do not exist in Anki yet.\n\n" ..
            "Create both and continue syncing?"), target.deck, target.note_type)
    elseif missing_deck then
        msg = string.format(_("The deck “%s” does not exist in Anki yet.\n\n" ..
            "Create it and continue syncing?"), target.deck)
    else
        msg = string.format(_("The note type “%s” does not exist in Anki yet.\n\n" ..
            "Create it and continue syncing?"), target.note_type)
    end

    UIManager:show(ConfirmBox:new{
        text = msg,
        ok_text = _("Create and sync"),
        cancel_text = _("Not now"),
        ok_callback = function() self:create_and_sync(target, menu) end,
    })
end

--- Create the missing deck / note type of `target`, then sync again.
--- Stops with a message instead of looping when something can't be created
--- (e.g. AnkiConnect Android has no createDeck/createModel), and on a
--- note-type field conflict (the user must rename/delete it in Anki).
function Anki:create_and_sync(target, menu)
    if target.missing_deck then
        local derr = select(2, AnkiConnect.create_deck(target.url, target.api_key, target.deck))
        if derr then
            return compat.ui.toast(string.format(_("Could not create the deck “%s”:\n%s"),
                target.deck, tostring(derr)), 6)
        end
    end

    local cardtype = cardtypes.by_note_type(target.note_type)
    if not cardtype then
        if target.missing_model then
            return compat.ui.toast(string.format(
                _("The note type “%s” is not known to this plugin and cannot be created.\n" ..
                  "Create it in Anki, then sync again."), target.note_type), 6)
        end
        return self:do_sync(menu, target.synced) -- user's own note type that exists: nothing to create
    end

    local status, detail = NoteType.status(target.url, target.api_key, cardtype)
    if status == "missing" then
        local ok, err = NoteType.create(target.url, target.api_key, cardtype)
        if not ok then
            return compat.ui.toast(string.format(_("Could not create the note type “%s”:\n%s"),
                cardtype.note_type, tostring(err)), 6)
        end
    elseif status == "conflict" then
        local dialog
        dialog = ButtonDialog:new{
            title = string.format(_(
                "The note type “%s” already exists in Anki with different fields.\n\n" ..
                "Please rename or delete it in Anki, then sync again."), cardtype.note_type),
            title_align = "left",
            buttons = { { { text = _("Cancel"),
                callback = function() UIManager:close(dialog) end } } },
        }
        return UIManager:show(dialog)
    elseif status == "error" then
        return compat.ui.toast(string.format(_("Could not check the note type “%s”:\n%s"),
            cardtype.note_type, tostring(detail)), 6)
    end

    self:do_sync(menu, target.synced)
end

--- Let the user pick which profile applies to the current book.
function Anki:choose_book_profile(menu)
    compat.ui.safe("choose_book_profile", function()
        local names = self.profiles:names()
        if #names == 0 then
            return compat.ui.toast(_("No profile yet. Create one with “New profile”."), 4)
        end
        local dialog
        local rows = {}
        for _i, name in ipairs(names) do
            rows[#rows + 1] = { { text = name, callback = function()
                compat.ui.safe("set_book_profile", function()
                    UIManager:close(dialog)
                    self.profiles:set_book_profile(self.ui, name)
                    compat.ui.toast(_("Profile for this book") .. ": " .. name)
                    if menu and menu.updateItems then menu:updateItems() end -- refresh label
                end)
            end } }
        end
        rows[#rows + 1] = { { text = _("Cancel"), callback = function() UIManager:close(dialog) end } }
        dialog = ButtonDialog:new{
            title = _("Profile for this book"),
            title_align = "center",
            buttons = rows,
        }
        UIManager:show(dialog)
    end)
end

--- Edit the open book's tag. An empty input restores the automatic tag.
function Anki:edit_book_tag(menu)
    local title = compat.doc.title(self.ui)
    local auto = text_util.book_tag(title)
    E.text_input(_("Book tag for this book (leave blank for automatic)"),
        self:book_tag(title), auto, {
        on_done = function(text)
            local tag = text_util.clean_tag(text)
            if tag == "" or tag == auto then tag = nil end -- back to automatic
            self.profiles:set_custom_book_tag(self.ui, tag)
            if menu and menu.updateItems then menu:updateItems() end
        end,
    })
end

--- Anki menu: global connection, new profile, per-book profile and book tag, sync.
function Anki:addToMainMenu(menu_items)
    local profiles = self.profiles
    menu_items.anki = {
        text = _("Anki settings"),
        sorting_hint = "search_settings",
        sub_item_table = {
            {
                text = _("AnkiConnect settings"),
                keep_menu_open = true,
                callback = function() Setup.edit_connection(profiles) end,
            },
            {
                text = _("New profile"),
                keep_menu_open = true,
                callback = function() Wizard.start(profiles, self.ui) end,
            },
            {
                text = _("Manage profiles"),
                keep_menu_open = true,
                callback = function(touchmenu_instance)
                    Manage.list(profiles, self.ui, touchmenu_instance)
                end,
            },
            {
                text_func = function()
                    local ok, name = pcall(function()
                        return profiles:active_name(self.ui)
                    end)
                    return _("Profile for this book") .. ": " ..
                        (ok and (name or "—") or _("error"))
                end,
                keep_menu_open = true,
                callback = function(touchmenu_instance) self:choose_book_profile(touchmenu_instance) end,
            },
            {
                -- greyed out unless the book's profile has the book tag turned on
                text_func = function()
                    local profile = profiles:effective(self.ui)
                    local value
                    if not profile then
                        value = "—"
                    elseif not profile.source_tag_enabled then
                        -- say where it is switched off, since the item is greyed out
                        value = string.format(_("off in profile “%s”"), profile._name)
                    else
                        value = self:book_tag(compat.doc.title(self.ui)) or "—"
                    end
                    return _("Book tag") .. ": " .. value
                end,
                enabled_func = function()
                    local profile = profiles:effective(self.ui)
                    return profile ~= nil and profile.source_tag_enabled == true
                end,
                keep_menu_open = true,
                callback = function(touchmenu_instance) self:edit_book_tag(touchmenu_instance) end,
            },
            {
                text_func = function()
                    return _("Sync now") .. " (" .. Queue.count() .. ")"
                end,
                keep_menu_open = true,
                callback = function(touchmenu_instance) self:do_sync(touchmenu_instance) end,
            },
        },
    }
end

return Anki
