--
-- Copyright (c) 2026, The NomadBSD Project
-- All rights reserved.
--
-- Redistribution and use in source and binary forms, with or without
-- modification, are permitted provided that the following conditions are met:
--
-- * Redistributions of source code must retain the above copyright notice, this
--   list of conditions and the following disclaimer.
--
-- * Redistributions in binary form must reproduce the above copyright notice,
--   this list of conditions and the following disclaimer in the documentation
--   and/or other materials provided with the distribution.
--
-- THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
-- AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
-- IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
-- DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
-- FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
-- DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
-- SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
-- CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
-- OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
-- OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

-- Loaded by the stock loader.lua (try_include("local")) before the menu.
-- Adds "Disable automatic Graphics detection" to the Boot Options menu.
-- rc.d/initgfx skips the driver detection if initgfx.detect.disable=1.

local color = require("color")
local core = require("core")

local default_disable_gfxdetect =
    (loader.getenv("initgfx.detect.disable") or "0") ~= "0"

function core.disableGfxDetect(disable_gfxdetect)
	if disable_gfxdetect == nil then
		disable_gfxdetect = not core.disable_gfxdetect
	end
	if disable_gfxdetect then
		loader.setenv("initgfx.detect.disable", "1")
	else
		loader.setenv("initgfx.detect.disable", "0")
	end
	core.disable_gfxdetect = disable_gfxdetect
end

-- Must be wrapped before menu.lua is loaded; its entries keep a
-- reference to core.setDefaults.
local setDefaults = core.setDefaults
function core.setDefaults()
	setDefaults()
	core.disableGfxDetect(default_disable_gfxdetect)
end

core.disableGfxDetect(default_disable_gfxdetect)

local menu = require("menu")

local gfxdetect_entry = {
	entry_type = core.MENU_ENTRY,
	name = function()
		local str = "Disable automatic " .. color.highlight("G") ..
		    "raphics detection: "
		if core.disable_gfxdetect then
			return str .. color.escapefg(color.GREEN) .. "On" ..
			    color.resetfg()
		end
		return str .. color.escapefg(color.RED) .. "off" ..
		    color.resetfg()
	end,
	func = core.disableGfxDetect,
	alias = {"g", "G"},
}

-- Insert the entry before "Verbose", or append it.
local entries = menu.boot_options.entries
local pos = #entries + 1
for i, e in ipairs(entries) do
	if e.func == core.setVerbose then
		pos = i
		break
	end
end
for i = #entries, pos, -1 do
	entries[i + 1] = entries[i]
end
entries[pos] = gfxdetect_entry
