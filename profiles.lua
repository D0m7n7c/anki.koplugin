-- SPDX-License-Identifier: AGPL-3.0-or-later
--[[
profiles — global connection + named profiles + per-book selection.

Model:
  * connection (global): { url, api_key } — one for the whole plugin.
  * profiles (named): name -> per-profile data (deck, note type, languages,
    dictionary, definition/audio, tags). Created by the "New profile" wizard.
  * book_overrides: book path -> profile name (manual per-book choice).
  * book_tags: book path -> the user's own book tag (else it is made from the title).

The active profile for the current book is the manual override, else the ONE
profile whose target language matches the document language. If several match,
none is picked automatically: the user chooses (see resolve()).
`effective(ui)` returns defaults + the chosen profile + the global connection.

Robust: never errors on load; a missing store falls back to empty structures.
]]

local DataStorage = require("datastorage")
local LuaSettings = require("luasettings")
local logger = require("logger")
local defaults = require("config_defaults")

local Profiles = {}

local function store_path()
    return DataStorage:getSettingsDir() .. "/anki_koplugin.lua"
end

local function merge(base, over)
    local out = {}
    for k, v in pairs(base) do out[k] = v end
    for k, v in pairs(over or {}) do out[k] = v end
    return out
end

local function book_key(ui)
    return ui and ui.document and ui.document.file or nil
end

function Profiles:init()
    local ok, s = pcall(function() return LuaSettings:open(store_path()) end)
    if ok then
        self.settings = s
    else
        logger.warn("anki.koplugin: could not open settings, using memory only")
        self.settings = nil
    end
    local function read(key, fallback)
        return (self.settings and self.settings:readSetting(key)) or fallback
    end
    self._connection = read("connection", { url = "", api_key = "" })
    self.profiles = read("profiles", {})
    self.book_overrides = read("book_overrides", {})
    self._book_notified = read("book_notified", {}) -- book -> profile hint shown
    self._book_tags = read("book_tags", {})          -- book -> custom book tag
    self.last_profile = read("last_profile", nil)
    return self
end

function Profiles:_flush()
    if not self.settings then return end
    self.settings:saveSetting("connection", self._connection)
    self.settings:saveSetting("profiles", self.profiles)
    self.settings:saveSetting("book_overrides", self.book_overrides)
    self.settings:saveSetting("book_notified", self._book_notified)
    self.settings:saveSetting("book_tags", self._book_tags)
    self.settings:saveSetting("last_profile", self.last_profile)
    self.settings:flush()
end

----------------------------------------------------------- connection --------

function Profiles:connection() return self._connection end

function Profiles:has_connection()
    return self._connection.url ~= nil and self._connection.url ~= ""
end

function Profiles:set_connection(url, api_key)
    self._connection = { url = url or "", api_key = api_key or "" }
    self:_flush()
end

-------------------------------------------------------- named profiles -------

function Profiles:names()
    local out = {}
    for name in pairs(self.profiles) do out[#out + 1] = name end
    table.sort(out)
    return out
end

function Profiles:exists(name) return self.profiles[name] ~= nil end

function Profiles:get_profile(name) return self.profiles[name] end

function Profiles:save_profile(name, data)
    self.profiles[name] = data
    self.last_profile = name
    self:_flush()
end

--- Delete a profile; drop book overrides AND notified marks pointing to it, so
--- affected books are treated as fresh again (their assignment is gone).
function Profiles:delete_profile(name)
    self.profiles[name] = nil
    for k, v in pairs(self.book_overrides) do
        if v == name then self.book_overrides[k] = nil end
    end
    for k, v in pairs(self._book_notified) do
        if v == name then self._book_notified[k] = nil end
    end
    if self.last_profile == name then self.last_profile = nil end
    self:_flush()
end

--- Rename a profile; move its book overrides and notified marks too.
function Profiles:rename_profile(old, new)
    if not self.profiles[old] or self.profiles[new] then return false end
    self.profiles[new] = self.profiles[old]
    self.profiles[old] = nil
    for k, v in pairs(self.book_overrides) do
        if v == old then self.book_overrides[k] = new end
    end
    for k, v in pairs(self._book_notified) do
        if v == old then self._book_notified[k] = new end
    end
    if self.last_profile == old then self.last_profile = new end
    self:_flush()
    return true
end

------------------------------------------------------- book selection --------

function Profiles:set_book_profile(ui, name)
    local k = book_key(ui)
    if k then
        self.book_overrides[k] = name
        self._book_notified[k] = name -- an explicit choice needs no confirmation
        self.last_profile = name
        self:_flush()
    end
end

--- Has the "profile X will be used" hint already been confirmed for this book
--- and this exact profile? (A different resolved profile re-triggers the hint.)
function Profiles:book_notified(ui, name)
    local k = book_key(ui)
    return k ~= nil and self._book_notified[k] == name
end

function Profiles:set_book_notified(ui, name)
    local k = book_key(ui)
    if k then self._book_notified[k] = name; self:_flush() end
end

--- The user's own book tag for this book, or nil (then it is made from the title).
function Profiles:custom_book_tag(ui)
    local k = book_key(ui)
    return k and self._book_tags[k] or nil
end

--- Set (or with nil/"" clear) the user's own book tag for this book.
function Profiles:set_custom_book_tag(ui, tag)
    local k = book_key(ui)
    if k then
        self._book_tags[k] = (tag and tag ~= "") and tag or nil
        self:_flush()
    end
end

--- Resolve the profile for the current book. Returns name, source, matches:
---   name, "override"          manual choice for this book
---   name, "language"          the one profile matching the book's language
---   nil, "ambiguous", names   several profiles match: the user must choose
---   nil                       no match (or no language)
--- There is deliberately NO silent fallback to a language-mismatched profile,
--- and no arbitrary pick among several matches.
function Profiles:resolve(ui)
    local k = book_key(ui)
    if k and self.book_overrides[k] and self.profiles[self.book_overrides[k]] then
        return self.book_overrides[k], "override"
    end
    local doc_lang = require("koreader_compat").doc.language(ui)
    if doc_lang and doc_lang ~= "" then
        local matches = {}
        for name, data in pairs(self.profiles) do
            local tl = data.target_lang
            if tl and tl ~= "" and doc_lang:lower():find(tl:lower(), 1, true) then
                matches[#matches + 1] = name
            end
        end
        if #matches == 1 then return matches[1], "language" end
        if #matches > 1 then
            table.sort(matches)
            return nil, "ambiguous", matches
        end
    end
    return nil
end

--- Name of the active profile for the current book (nil if none matches).
function Profiles:active_name(ui)
    return (self:resolve(ui))
end

local function stamp(self, name, source)
    local eff = merge(defaults, self.profiles[name])
    eff.url = self._connection.url
    eff.api_key = self._connection.api_key
    eff._name = name
    eff._source = source
    return eff
end

--- Effective profile for the current book: defaults + profile + connection.
--- Returns nil if no single profile applies (strict — used for capture and the menu).
function Profiles:effective(ui)
    local name, source = self:resolve(ui)
    if not name then return nil end
    return stamp(self, name, source)
end

--- A profile to use for SYNCING only (flushing the global queue), even when no
--- profile matches the current book. Falls back to the last-used / first profile.
--- Queued notes carry their own deck/note type, so this only supplies the
--- connection and a card type for the reactive "create structures" step.
function Profiles:sync_fallback(ui)
    local eff = self:effective(ui)
    if eff then return eff end
    local name = (self.last_profile and self.profiles[self.last_profile] and self.last_profile)
        or self:names()[1]
    if not name then return nil end
    return stamp(self, name, "fallback")
end

return Profiles
