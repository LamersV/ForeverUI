--[[
	Compact loot in the chat: the game's loot lines, shortened.
	  "You receive loot: [Linen Cloth]x3."     ->  + [Linen Cloth] x3
	  "Thrall receives loot: [Linen Cloth]."   ->  Thrall: [Linen Cloth]
	  "You loot 5 Silver, 3 Copper"            ->  + 5 Silver, 3 Copper
	The lines are recognised with the game's own texts (LOOT_ITEM_SELF and the rest), so it
	works in any language; a line that matches none is left as it is. A chat filter (the way
	the game gives addons), loaded before Chat.lua's: the item icon and level are still added.
--]]

local _, F = ...
local ns = F.Hub

local ChatLoot = ns:NewModule("ChatLoot")

local issecretvalue = issecretvalue or function() return false end
local settings

local PLUS = "|cff40ff40+|r "
local MARKER = "\001" -- stands for a %s or %d while the rest of a text is escaped

-- A game text ("%s receives loot: %sx%d.", also with %1$s) as a pattern; order gives, for
-- each capture in the text, which argument of the format it is.
local function Compile(format)
	if type(format) ~= "string" or format == "" then return end
	local order, kinds, count = {}, {}, 0
	local function Mark(index, kind)
		count = count + 1
		order[count] = tonumber(index) or count
		kinds[count] = kind
		return MARKER
	end
	local text = format:gsub("%%(%d)%$([sd])", Mark)
	text = text:gsub("%%([sd])", function(kind) return Mark(nil, kind) end)
	text = text:gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0")
	local position = 0
	text = text:gsub(MARKER, function()
		position = position + 1
		return kinds[position] == "d" and "(%d+)" or "(.-)"
	end)
	return {pattern = "^" .. text .. "$", order = order}
end

-- The arguments of the format, in its own order, or nil when the line is not this text.
local function Match(message, rule)
	local captures = {message:match(rule.pattern)}
	if #captures == 0 then return end
	local args = {}
	for position, index in ipairs(rule.order) do
		args[index] = captures[position]
	end
	return args
end

local function Count(amount)
	amount = tonumber(amount)
	return amount and amount > 1 and (" x" .. amount) or ""
end

-- {game text, how its arguments are shown}; the "multiple" texts first (the others would
-- also take "[item]x3" as the item).
local RULES = {
	{"LOOT_ITEM_SELF_MULTIPLE", function(a) return PLUS .. a[1] .. Count(a[2]) end},
	{"LOOT_ITEM_PUSHED_SELF_MULTIPLE", function(a) return PLUS .. a[1] .. Count(a[2]) end},
	{"LOOT_ITEM_CREATED_SELF_MULTIPLE", function(a) return PLUS .. a[1] .. Count(a[2]) end},
	{"LOOT_ITEM_SELF", function(a) return PLUS .. a[1] end},
	{"LOOT_ITEM_PUSHED_SELF", function(a) return PLUS .. a[1] end},
	{"LOOT_ITEM_CREATED_SELF", function(a) return PLUS .. a[1] end},
	{"LOOT_ITEM_MULTIPLE", function(a) return a[1] .. ": " .. a[2] .. Count(a[3]) end},
	{"LOOT_ITEM_PUSHED_MULTIPLE", function(a) return a[1] .. ": " .. a[2] .. Count(a[3]) end},
	{"LOOT_ITEM", function(a) return a[1] .. ": " .. a[2] end},
	{"LOOT_ITEM_PUSHED", function(a) return a[1] .. ": " .. a[2] end},
	{"YOU_LOOT_MONEY", function(a) return PLUS .. a[1] end},
	{"LOOT_MONEY_SPLIT", function(a) return PLUS .. a[1] end},
}

local compiled -- the rules this client has texts for, built at login

local function Build()
	compiled = {}
	for _, rule in ipairs(RULES) do
		local entry = Compile(_G[rule[1]])
		if entry then
			entry.show = rule[2]
			compiled[#compiled + 1] = entry
		end
	end
end

local function Filter(_, _, message, ...)
	if not settings.compactLoot or type(message) ~= "string" or issecretvalue(message) then return false end
	for _, rule in ipairs(compiled) do
		local args = Match(message, rule)
		if args then
			local ok, short = pcall(rule.show, args)
			if ok and short then
				return false, short, ...
			end
			return false
		end
	end
	return false
end

function ChatLoot:OnInitialize()
	settings = ns.db.chat
end

function ChatLoot:OnLogin()
	Build()
	local addFilter = ChatFrame_AddMessageEventFilter or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
	if not addFilter then return end
	local tracked = ns:Track("chat:loot", Filter) -- /foui mem
	addFilter("CHAT_MSG_LOOT", tracked)
	addFilter("CHAT_MSG_MONEY", tracked)
end
