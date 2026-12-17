--[[
	ForeverUI - profiles: saved copies of the options, export and import

	A profile holds only the options that differ from the defaults, by part and key
	({hub = {["bags.columns"] = 14}, map = {...}}): never the data (other characters' bags,
	gold, positions, markers, whispers). Applying one makes every option exactly what it was
	when saved (what it does not list goes back to the default).

	Export: that table as a code, "FOUI1:" + Base64(Deflate(CBOR)) with the game's own
	encoder. Import: the code becomes a saved profile (not applied until the player says so);
	only the options this version knows are written, each checked against its kind and range.

	The options are the account's, as before; profiles are named copies to switch between or
	to take to another computer.
--]]

local _, F = ...
local T = F.Theme
local UI = F.UI
local S = F.Settings
local L = F.L

local PREFIX = "FOUI1:"
local MAX_CODE = 60000 -- characters accepted in an import
local LIST_ROWS = 5
local OWNER = "settings" -- the options window's questions (UI.Confirm's owner, as Settings/Panel.lua's)

local list -- the saved profiles' list on the page
local chars -- the other characters' list on the page

F.AddStrings({
	SEC_CHARACTERS = "Characters",
	CHARS_NOTE = "The other characters this account has played with ForeverUI. A deleted or renamed one stays in the bags, gold, chat history and lists until forgotten here.",
	CHARS_EMPTY = "No other character yet.",
	CHARS_INFO = "%s · level %s · last seen %s",
	CHARS_FORGET = "Forget",
	CHARS_FORGET_Q = "Forget %s? Their bags, bank, gold, chat history and everything else kept for them is erased.",
	CHARS_FORGOTTEN = "%s forgotten (%d entries erased).",
	CHARS_KEYWORDS = "character alt forget delete",
}, {
	SEC_CHARACTERS = "Personagens",
	CHARS_NOTE = "Os outros personagens desta conta que jogaram com o ForeverUI. Um personagem apagado ou renomeado continua nas bolsas, no ouro, no histórico do chat e nas listas até ser esquecido aqui.",
	CHARS_EMPTY = "Nenhum outro personagem ainda.",
	CHARS_INFO = "%s · nível %s · visto em %s",
	CHARS_FORGET = "Esquecer",
	CHARS_FORGET_Q = "Esquecer %s? As bolsas, o banco, o ouro, o histórico do chat e tudo o que é guardado dele é apagado.",
	CHARS_FORGOTTEN = "%s esquecido (%d itens apagados).",
	CHARS_KEYWORDS = "personagem alt esquecer apagar",
})


--[[ Encoding ]]--

local Codec = C_EncodingUtil

local function CanEncode()
	return Codec and Codec.SerializeCBOR and Codec.DeserializeCBOR and Codec.CompressString
		and Codec.DecompressString and Codec.EncodeBase64 and Codec.DecodeBase64 and true or false
end

local function Deflate()
	return Enum and Enum.CompressionMethod and Enum.CompressionMethod.Deflate
end

local function Encode(values)
	if not CanEncode() then return end
	local ok, code = pcall(function()
		local packed = Codec.SerializeCBOR({v = 1, values = values})
		local method = Deflate()
		local compressed = method and Codec.CompressString(packed, method) or Codec.CompressString(packed)
		return PREFIX .. Codec.EncodeBase64(compressed)
	end)
	return ok and code or nil
end

local function Count(values)
	local count = 0
	for _, list_ in pairs(values) do
		if type(list_) == "table" then
			for _ in pairs(list_) do count = count + 1 end
		end
	end
	return count
end

-- The values a code holds, or nil.
local function Decode(code)
	if not CanEncode() or type(code) ~= "string" then return end
	code = code:gsub("%s", "")
	if #code > MAX_CODE or code:sub(1, #PREFIX) ~= PREFIX then return end
	local ok, data = pcall(function()
		local compressed = Codec.DecodeBase64(code:sub(#PREFIX + 1))
		local method = Deflate()
		local packed = method and Codec.DecompressString(compressed, method) or Codec.DecompressString(compressed)
		return Codec.DeserializeCBOR(packed)
	end)
	if not ok or type(data) ~= "table" or type(data.values) ~= "table" then return end
	return data.values
end


--[[ Saved profiles ]]--

local function Saved()
	F.saved.profiles = type(F.saved.profiles) == "table" and F.saved.profiles or {}
	return F.saved.profiles
end

local function Sorted()
	local profiles = {}
	for name, profile in pairs(Saved()) do
		if type(profile) == "table" and type(profile.values) == "table" then
			profiles[#profiles + 1] = {name = name, at = profile.at, values = profile.values}
		end
	end
	table.sort(profiles, function(a, b) return a.name:lower() < b.name:lower() end)
	return profiles
end

local function Refresh()
	if list then list:SetData(Sorted()) end
end

local function Store(name, values)
	Saved()[name] = {at = time(), values = values}
	Refresh()
end

local function Trim(text)
	return ((text or ""):match("^%s*(.-)%s*$"))
end

local function SaveCurrent()
	UI.Confirm({owner = OWNER, title = L.PROFILE_SAVE, text = L.PROFILE_NAME, input = true, maxLetters = 40,
		placeholder = L.PROFILE_NAME_PLACEHOLDER, accept = SAVE or L.PROFILE_SAVE,
		onAccept = function(name)
			name = Trim(name)
			if name == "" then return end
			local values = S:Collect()
			if Saved()[name] then
				UI.Confirm({owner = OWNER, title = name, text = L.PROFILE_EXISTS, accept = L.PROFILE_REPLACE,
					onAccept = function() Store(name, values) end})
			else
				Store(name, values)
				F:Print(L.PROFILE_SAVED:format(name))
			end
		end})
end

local function ShowCode(name, values)
	local code = Encode(values)
	if not code then
		F:Print(L.CODEC_MISSING)
		return
	end
	UI.Confirm({owner = OWNER, title = name, text = L.EXPORT_TEXT, input = true, value = code, select = true,
		maxLetters = 0, accept = CLOSE, cancel = false})
end

local function Import()
	if not CanEncode() then
		F:Print(L.CODEC_MISSING)
		return
	end
	UI.Confirm({owner = OWNER, title = L.IMPORT, text = L.IMPORT_TEXT, input = true, maxLetters = 0,
		placeholder = L.IMPORT_PLACEHOLDER, accept = L.IMPORT_ACCEPT,
		onAccept = function(code)
			local decoded = Decode(code)
			if not decoded then
				UI.Confirm({owner = OWNER, title = L.IMPORT, text = L.IMPORT_BAD, cancel = false})
				return
			end
			-- (only known options with valid values are kept: a code is anyone's text)
			local values, kept, dropped = S:CleanValues(decoded)
			local base = L.IMPORTED_NAME:format(date("%d/%m %H:%M"))
			local name, number = base, 1
			while Saved()[name] do
				number = number + 1
				name = ("%s (%d)"):format(base, number)
			end
			Store(name, values)
			local message = L.IMPORT_DONE:format(name, kept)
			if dropped > 0 then message = message .. " " .. L.PROFILE_SKIPPED:format(dropped) end
			F:Print(message)
		end})
end

local function Apply(profile)
	UI.Confirm({owner = OWNER, title = profile.name, text = L.PROFILE_APPLY_CONFIRM, accept = L.PROFILE_APPLY,
		onAccept = function()
			local applied, skipped = S:ApplyValues(profile.values)
			local message = L.PROFILE_APPLIED:format(profile.name, applied)
			if skipped > 0 then message = message .. " " .. L.PROFILE_SKIPPED:format(skipped) end
			F:Print(message)
		end})
end

local function Delete(profile)
	UI.Confirm({owner = OWNER, title = profile.name, text = L.PROFILE_DELETE_CONFIRM, accept = L.PROFILE_DELETE, danger = true,
		onAccept = function()
			Saved()[profile.name] = nil
			Refresh()
		end})
end

local function ResetAll()
	UI.Confirm({owner = OWNER, title = L.RESET_ALL, text = L.RESET_ALL_CONFIRM, accept = L.RESET_ALL_ACCEPT, danger = true,
		onAccept = function()
			S:Reset((S:AllValueRows()))
			F:Print(L.RESET_ALL_DONE)
		end})
end


--[[ Other characters ]]--

local function ClassColored(name, class)
	local color = class and RAID_CLASS_COLORS[class]
	return color and color:WrapTextInColorCode(name) or name
end

local function RefreshChars()
	if chars then chars:SetData(F:OtherChars()) end
end

local function ForgetChar(char)
	UI.Confirm({owner = OWNER, title = char.name, text = L.CHARS_FORGET_Q:format(char.name), accept = L.CHARS_FORGET, danger = true,
		onAccept = function()
			local count = F:ForgetChar(char.guid)
			F:Print(L.CHARS_FORGOTTEN:format(char.name, count))
			RefreshChars()
		end})
end

local function BuildChars(parent, width)
	chars = UI.List(parent, {rowHeight = 40, empty = L.CHARS_EMPTY,
		build = function(row)
			row.name = UI.Label(row, nil, "Body")
			row.name:SetPoint("TOPLEFT", T.space.md, -5)
			row.info = UI.Label(row, nil, "Small")
			row.info:SetPoint("BOTTOMLEFT", T.space.md, 5)
			row.forget = UI.Button(row, {text = L.CHARS_FORGET, style = "ghost",
				onClick = function() ForgetChar(row.fuiData) end})
			row.forget:SetPoint("RIGHT", -T.space.sm, 0)
			row.name:SetPoint("RIGHT", row.forget, "LEFT", -T.space.md, 0)
			row.name:SetJustifyH("LEFT")
		end,
		update = function(row, char)
			row.name:SetText(ClassColored(char.name, char.class))
			local when = char.seen and date("%d/%m/%Y", char.seen) or "?"
			row.info:SetText(L.CHARS_INFO:format(char.realm or "?", char.level or "?", when))
		end,
	})
	chars:SetSize(math.min(width, 560), LIST_ROWS * 42 + 8)
	chars:HookScript("OnShow", RefreshChars)
	RefreshChars()
	return chars
end


--[[ The page ]]--

local function BuildList(parent, width)
	list = UI.List(parent, {rowHeight = 40, empty = L.PROFILES_EMPTY,
		build = function(row)
			row.name = UI.Label(row, nil, "Body")
			row.name:SetPoint("TOPLEFT", T.space.md, -5)
			row.info = UI.Label(row, nil, "Small")
			row.info:SetPoint("BOTTOMLEFT", T.space.md, 5)
			row.delete = UI.IconButton(row, {icon = "close", tooltip = L.PROFILE_DELETE,
				onClick = function() Delete(row.fuiData) end})
			row.delete:SetPoint("RIGHT", -T.space.sm, 0)
			row.export = UI.Button(row, {text = L.PROFILE_EXPORT, style = "ghost",
				onClick = function() ShowCode(row.fuiData.name, row.fuiData.values) end})
			row.export:SetPoint("RIGHT", row.delete, "LEFT", -T.space.xs, 0)
			row.apply = UI.Button(row, {text = L.PROFILE_APPLY,
				onClick = function() Apply(row.fuiData) end})
			row.apply:SetPoint("RIGHT", row.export, "LEFT", -T.space.xs, 0)
			row.name:SetPoint("RIGHT", row.apply, "LEFT", -T.space.md, 0)
			row.name:SetJustifyH("LEFT")
		end,
		update = function(row, profile)
			row.name:SetText(profile.name)
			local when = profile.at and date("%d/%m/%Y %H:%M", profile.at) or ""
			row.info:SetText(L.PROFILE_INFO:format(Count(profile.values), when))
		end,
	})
	list:SetSize(math.min(width, 560), LIST_ROWS * 42 + 8)
	list:HookScript("OnShow", Refresh)
	Refresh()
	list.Refresh = Refresh
	return list
end

S:AddPage({key = "profiles", title = L.PAGE_PROFILES, icon = "Interface\\Icons\\INV_Misc_Book_09",
	group = "system", order = 10, domain = "core", desc = L.PROFILES_DESC},
	function(P)
		P:Section(L.SEC_PROFILES)
		P:Custom{label = L.SEC_PROFILES, keywords = L.PROFILE_KEYWORDS, build = BuildList}
		-- (the default style: the window's one main button is the reload bar's)
		P:Button{L.PROFILE_SAVE, onClick = SaveCurrent, tip = L.PROFILE_SAVE_TIP}

		P:Section(L.SEC_SHARE)
		P:Note(L.SHARE_NOTE)
		P:Button{L.EXPORT_CURRENT, half = true, onClick = function() ShowCode(L.EXPORT_CURRENT, S:Collect()) end}
		P:Button{L.IMPORT, half = true, onClick = Import}

		P:Section(L.SEC_CHARACTERS)
		P:Note(L.CHARS_NOTE)
		P:Custom{label = L.SEC_CHARACTERS, keywords = L.CHARS_KEYWORDS, build = BuildChars}

		P:Section(L.SEC_RESET_ALL)
		P:Note(L.RESET_ALL_NOTE)
		P:Button{L.RESET_ALL, onClick = ResetAll}
	end)
