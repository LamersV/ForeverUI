--[[
	ForeverUI - the medallion: a window's emblem in its top left corner

	A rounded square of M.SIZE px whose edges lie on the window's (M.X / M.Y), drawn like a
	window: the window's sliced fill and rim (same width and colour; Media/Window/medal_fill,
	medal_rim, tools/make_medallion.py) with the top right and bottom left corners square, where
	it meets the window's border and runs on into it. Our painted icon M.ICON px in the middle,
	or a game picture (a portrait) under our rounded-square mask. Even sizes and whole offsets:
	on the pixel grid. The same on our windows (Widgets/Window.lua) and on the game's
	(Blizzard/Window.lua: Kit.Medallion, and every skin with a medallion of its own).

		M.Art(under, over, anchor, x, y)    plate (on under), rim and hidden icon (on over); x, y
		                                    from anchor's top left (default M.X / M.Y)
		M.Holder(window, opts)              a frame of ours over window's corner with the art:
		                                    holder, icon, plate. opts.x (added to M.X), opts.above
		                                    ("children": over every child of window, lift levels;
		                                    default: window's level + lift), opts.lift (default 1)
		M.Icon(icon, name, portrait)        our painted icon shown (portrait held at alpha 0), or
		                                    hidden with no name (the portrait back)
		M.Mask(owner, picture, plate)       our rounded-square mask on a picture in the medallion
		M.Picture(owner, picture, plate, gameMask)   a game picture placed and masked in it
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin

local M = {}
T.Medallion = M

M.X, M.Y, M.SIZE, M.ICON = 0, 0, 50, 40
-- the game's portrait PORTRAIT px at PORTRAIT_X / PORTRAIT_Y from the medallion's top left: 1 px
-- past the mask's sides and its top on the mask's, 2 px past its bottom (the game's own mask
-- also left more of the picture's bottom out)
local PORTRAIT, PORTRAIT_X, PORTRAIT_Y = 48, 1, -2
local MEDIA = F.media .. "Media\\Window\\"

-- plate (BACKGROUND of under), rim (OVERLAY of over, the window's rim colour) and our icon
-- (ARTWORK of over, under the rim; hidden until M.Icon shows it). Returns plate, rim, icon.
function M.Art(under, over, anchor, x, y)
	local plate = under:CreateTexture(nil, "BACKGROUND")
	plate:SetTexture(MEDIA .. "medal_fill")
	Skin.Slice(plate)
	plate:SetVertexColor(T.RGBA("control"))
	plate:SetSize(M.SIZE, M.SIZE)
	plate:SetPoint("TOPLEFT", anchor, "TOPLEFT", x or M.X, y or M.Y)
	local rim = over:CreateTexture(nil, "OVERLAY")
	rim:SetTexture(MEDIA .. "medal_rim")
	Skin.Slice(rim)
	rim:SetVertexColor(T.RGBA("rim"))
	rim:SetAllPoints(plate)
	local inset = (M.SIZE - M.ICON) / 2
	local icon = over:CreateTexture(nil, "ARTWORK")
	icon:SetSize(M.ICON, M.ICON)
	icon:SetPoint("TOPLEFT", plate, "TOPLEFT", inset, -inset)
	icon:SetTexCoord(0, 1, 0, 1)
	icon:Hide()
	return plate, rim, icon
end

-- The highest frame level among window and its children (a holder over them all).
local function TopLevel(window)
	local top = window:GetFrameLevel()
	for _, child in ipairs({window:GetChildren()}) do top = math.max(top, child:GetFrameLevel()) end
	return top
end

-- A frame of ours over window's top left corner holding the medallion's art (no mouse: the title
-- bar under it still drags). Returns holder, icon, plate.
function M.Holder(window, opts)
	opts = opts or {}
	local lift = opts.lift or 1
	local holder = CreateFrame("Frame", nil, window)
	holder:SetSize(M.SIZE, M.SIZE)
	holder:SetPoint("TOPLEFT", window, "TOPLEFT", M.X + (opts.x or 0), M.Y)
	local base = opts.above == "children" and TopLevel(window) or window:GetFrameLevel()
	holder:SetFrameLevel(base + lift)
	holder:EnableMouse(false)
	local plate, _, icon = M.Art(holder, holder, holder, 0, 0)
	return holder, icon, plate
end

-- Our painted icon on a medallion: name is a tab icon of Media/Tabs, or a path from the addon's
-- folder holding a slash ("Media/Micro/micro_guild", "Hub/Media/icon"); the game's portrait (when
-- given) held at alpha 0 under it. Without a name ours hidden and the portrait back.
function M.Icon(icon, name, portrait)
	if name then
		local path = name:find("[/\\]") and name:gsub("/", "\\") or ("Media\\Tabs\\" .. name)
		icon:SetTexture(F.media .. path, nil, nil, "TRILINEAR")
		icon:Show()
	else
		icon:Hide()
	end
	if F.IsFrame(portrait) then portrait:SetAlpha(name and 0 or 1) end
end

-- Our rounded-square mask (made on owner, over plate) on a picture shown in the medallion; nil
-- on a client without masks.
function M.Mask(owner, picture, plate)
	if type(owner.CreateMaskTexture) ~= "function" or type(picture.AddMaskTexture) ~= "function" then return end
	local mask = owner:CreateMaskTexture()
	mask:SetTexture(MEDIA .. "medal_mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(plate)
	picture:AddMaskTexture(mask)
	return mask
end

-- A game's picture (a texture of owner: a portrait, an avatar, a tabard's background) in the
-- medallion: PORTRAIT px at PORTRAIT_X / PORTRAIT_Y from plate's top left, the game's own mask
-- (gameMask, when given: its round CircleMask) taken off and our rounded square put on. For
-- pictures the game never anchors again (it only sets their texture).
function M.Picture(owner, picture, plate, gameMask)
	if not (F.IsFrame(picture) and picture:IsObjectType("Texture")) then return end
	picture:ClearAllPoints()
	picture:SetSize(PORTRAIT, PORTRAIT)
	picture:SetPoint("TOPLEFT", plate, "TOPLEFT", PORTRAIT_X, PORTRAIT_Y)
	if F.IsFrame(gameMask) and type(picture.RemoveMaskTexture) == "function" then
		picture:RemoveMaskTexture(gameMask)
	end
	return M.Mask(owner, picture, plate)
end
