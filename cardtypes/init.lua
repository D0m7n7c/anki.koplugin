-- SPDX-License-Identifier: AGPL-3.0-or-later
-- Card type registry. Ships one type ("offline"); more can be added as modules.
local registry = {
    offline = require("cardtypes/offline"),
}
local M = {}
function M.get(id) return registry[id] or registry.offline end
function M.default() return registry.offline end
--- The card type whose Anki note type has this name, or nil (e.g. a user's own).
function M.by_note_type(name)
    for _id, ct in pairs(registry) do
        if ct.note_type == name then return ct end
    end
    return nil
end
return M
