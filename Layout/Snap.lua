--[[
	ForeverUI - the geometry of the HUD boxes (no frames here: Layout/EditMode.lua uses it)

	A rect is {l, r, b, t} (left, right, bottom, top) in UIParent units, with .id for a frame
	that can be linked to (our HUD key, or "blizz:<global name>" for one of the game's).

	Snap.Find(box, targets, opts, noLink) -> dx, dy, lineX, lineY, link
		Where a box dropped here snaps, like the game's EditModeMagnetismManager and finer
		(opts.screen, opts.range, opts.gap; noLink: no link worked out, the lines only; no table
		made per call but the link):
		  - the screen's sides and centre, and the grid lines (targets.vertical/horizontal);
		  - the facing sides of a frame beside it or over/under it, opts.gap apart ("touching");
		  - the same sides and centres of any other frame ("aligned": left with left, top with
		    top, centre with centre).
		Each axis snaps on its own (both can), to the closest within opts.range. The guide lines
		are where it snapped. link is set when it touches a frame (the closest touch): {to = id,
		point, relPoint, x, y}: the box's point at the frame's relPoint plus x, y, as the
		box ends up (the other axis by the same frame's sides when it is aligned to it too,
		else centre to centre).

	Snap.PointOf(rect, point) -> x, y   a point ("TOPLEFT", "CENTER"...) of a rect

	Snap.Arrange(units, obstacles, screen, gap) -> {[unit] = {dx, dy}}
		Clears overlaps: each unit (biggest first) that overlaps an obstacle or a unit already
		placed, or leaves the screen, goes to the nearest free place next to one of them
		(touching, gap apart, aligned with one of its sides) or at the screen's sides. A unit
		with no free place stays.
--]]

local _, F = ...

local Snap = {}
F.HUDSnap = Snap

local EPSILON = 0.01
local abs = math.abs


--[[ Points ]]--

local function XOf(rect, side)
	if side == "LEFT" then return rect[1] elseif side == "RIGHT" then return rect[2] end
	return (rect[1] + rect[2]) / 2
end

local function YOf(rect, side)
	if side == "BOTTOM" then return rect[3] elseif side == "TOP" then return rect[4] end
	return (rect[3] + rect[4]) / 2
end

-- "TOPLEFT" -> "TOP", "LEFT"; "CENTER" -> "", ""
local function Split(point)
	local y = point:find("TOP") and "TOP" or (point:find("BOTTOM") and "BOTTOM" or "")
	local x = point:find("LEFT") and "LEFT" or (point:find("RIGHT") and "RIGHT" or "")
	return y, x
end

local function Join(y, x)
	local point = (y or "") .. (x or "")
	return point ~= "" and point or "CENTER"
end

function Snap.PointOf(rect, point)
	local y, x = Split(point)
	return XOf(rect, x), YOf(rect, y)
end


--[[ Finding the snap ]]--

-- The closer of best and a candidate within range. kind: "screen", "grid", "touch", "align";
-- mine/theirs: the sides ("LEFT", "", "TOP"...). best: the axis' table, filled again at each
-- look (best.distance false until a candidate is in range).
local function Consider(best, range, source, target, kind, frame, mine, theirs)
	local distance = abs(target - source)
	if distance > range or (best.distance and distance >= best.distance) then return best end
	best.distance, best.delta, best.line = distance, target - source, target
	best.kind, best.frame, best.mine, best.theirs = kind, frame, mine, theirs
	return best
end

local bestX, bestY, moved = {}, {}, {} -- (Snap.Find's own: read before it returns)

local function AxisX(box, targets, screen, range, gap)
	local l, r = box[1], box[2]
	local cx = (l + r) / 2
	local best = bestX
	best.distance = false
	local sl, sr = screen[1], screen[2]
	local scx = (sl + sr) / 2
	best = Consider(best, range, l, sl, "screen")
	best = Consider(best, range, r, sr, "screen")
	best = Consider(best, range, cx, scx, "screen")
	best = Consider(best, range, l, scx, "screen")
	best = Consider(best, range, r, scx, "screen")
	for _, x in ipairs(targets.vertical) do
		best = Consider(best, range, l, x, "grid")
		best = Consider(best, range, r, x, "grid")
		best = Consider(best, range, cx, x, "grid")
	end
	for _, f in ipairs(targets.frames) do
		local fl, fr = f[1], f[2]
		-- touching: side by side (overlapping up and down)
		if box[4] >= f[3] and box[3] <= f[4] then
			if (fl + fr) / 2 <= cx then
				best = Consider(best, range, l, fr + gap, "touch", f, "LEFT", "RIGHT")
			else
				best = Consider(best, range, r, fl - gap, "touch", f, "RIGHT", "LEFT")
			end
		end
		-- aligned
		best = Consider(best, range, l, fl, "align", f, "LEFT", "LEFT")
		best = Consider(best, range, r, fr, "align", f, "RIGHT", "RIGHT")
		best = Consider(best, range, cx, (fl + fr) / 2, "align", f, "", "")
	end
	return best.distance and best or nil
end

local function AxisY(box, targets, screen, range, gap)
	local b, t = box[3], box[4]
	local cy = (b + t) / 2
	local best = bestY
	best.distance = false
	local sb, st = screen[3], screen[4]
	local scy = (sb + st) / 2
	best = Consider(best, range, t, st, "screen")
	best = Consider(best, range, b, sb, "screen")
	best = Consider(best, range, cy, scy, "screen")
	best = Consider(best, range, t, scy, "screen")
	best = Consider(best, range, b, scy, "screen")
	for _, y in ipairs(targets.horizontal) do
		best = Consider(best, range, t, y, "grid")
		best = Consider(best, range, b, y, "grid")
		best = Consider(best, range, cy, y, "grid")
	end
	for _, f in ipairs(targets.frames) do
		local fb, ft = f[3], f[4]
		-- touching: one over the other (overlapping sideways)
		if box[2] >= f[1] and box[1] <= f[2] then
			if (fb + ft) / 2 >= cy then
				best = Consider(best, range, t, fb - gap, "touch", f, "TOP", "BOTTOM")
			else
				best = Consider(best, range, b, ft + gap, "touch", f, "BOTTOM", "TOP")
			end
		end
		best = Consider(best, range, t, ft, "align", f, "TOP", "TOP")
		best = Consider(best, range, b, fb, "align", f, "BOTTOM", "BOTTOM")
		best = Consider(best, range, cy, (fb + ft) / 2, "align", f, "", "")
	end
	return best.distance and best or nil
end

-- The link of a box (already moved) touching frame: its sides on the touching axis, the same
-- frame's sides on the other when aligned to it, else centre to centre; offsets as it stands.
local function Link(box, touch, other, axisX)
	local f = touch.frame
	local myX, theirX, myY, theirY
	if axisX then
		myX, theirX = touch.mine, touch.theirs
		if other and other.frame == f then myY, theirY = other.mine, other.theirs else myY, theirY = "", "" end
	else
		myY, theirY = touch.mine, touch.theirs
		if other and other.frame == f then myX, theirX = other.mine, other.theirs else myX, theirX = "", "" end
	end
	local point, relPoint = Join(myY, myX), Join(theirY, theirX)
	return {
		to = f.id, point = point, relPoint = relPoint,
		x = XOf(box, myX) - XOf(f, theirX),
		y = YOf(box, myY) - YOf(f, theirY),
	}
end

function Snap.Find(box, targets, opts, noLink)
	local screen, range, gap = opts.screen, opts.range, opts.gap or 0
	local x = AxisX(box, targets, screen, range, gap)
	local y = AxisY(box, targets, screen, range, gap)
	local dx, dy = x and x.delta or 0, y and y.delta or 0
	local link
	local touchX = x and x.kind == "touch" and x.frame.id and x
	local touchY = y and y.kind == "touch" and y.frame.id and y
	if (touchX or touchY) and not noLink then
		moved[1], moved[2], moved[3], moved[4] = box[1] + dx, box[2] + dx, box[3] + dy, box[4] + dy
		if touchX and (not touchY or touchX.distance <= touchY.distance) then
			link = Link(moved, touchX, y, true)
		else
			link = Link(moved, touchY, x, false)
		end
	end
	return dx, dy, x and x.line, y and y.line, link
end


--[[ Arranging ]]--

local function Overlaps(a, b, gap)
	return a[1] < b[2] + gap - EPSILON and a[2] > b[1] - gap + EPSILON
		and a[3] < b[4] + gap - EPSILON and a[4] > b[3] - gap + EPSILON
end

local function Inside(a, screen)
	return a[1] >= screen[1] - EPSILON and a[2] <= screen[2] + EPSILON
		and a[3] >= screen[3] - EPSILON and a[4] <= screen[4] + EPSILON
end

local function Free(rect, placed, screen, gap)
	if not Inside(rect, screen) then return false end
	for _, other in ipairs(placed) do
		if Overlaps(rect, other, gap) then return false end
	end
	return true
end

-- Every left (xs) and bottom (ys) worth trying for a w x h unit: where it is, the screen's
-- sides, and touching or aligned with each placed rect.
local function Candidates(unit, placed, screen, gap)
	local w, h = unit[2] - unit[1], unit[4] - unit[3]
	local xs, ys = {unit[1], screen[1], screen[2] - w}, {unit[3], screen[3], screen[4] - h}
	for _, p in ipairs(placed) do
		xs[#xs + 1], xs[#xs + 2], xs[#xs + 3], xs[#xs + 4] = p[2] + gap, p[1] - gap - w, p[1], p[2] - w
		ys[#ys + 1], ys[#ys + 2], ys[#ys + 3], ys[#ys + 4] = p[4] + gap, p[3] - gap - h, p[3], p[4] - h
	end
	return xs, ys, w, h
end

function Snap.Arrange(units, obstacles, screen, gap)
	gap = gap or 0
	local placed = {}
	for _, rect in ipairs(obstacles) do placed[#placed + 1] = rect end
	local order = {}
	for _, unit in ipairs(units) do order[#order + 1] = unit end
	table.sort(order, function(a, b)
		return (a[2] - a[1]) * (a[4] - a[3]) > (b[2] - b[1]) * (b[4] - b[3])
	end)

	local moves = {}
	for _, unit in ipairs(order) do
		local final = unit
		if not Free(unit, placed, screen, gap) then
			local xs, ys, w, h = Candidates(unit, placed, screen, gap)
			-- the nearest free place: every pair, nearest first, the first free one wins
			local pairsList = {}
			for i, x in ipairs(xs) do
				for j, y in ipairs(ys) do
					local dx, dy = x - unit[1], y - unit[3]
					pairsList[#pairsList + 1] = {dx * dx + dy * dy, i, j}
				end
			end
			table.sort(pairsList, function(a, b) return a[1] < b[1] end)
			local rect = {0, 0, 0, 0}
			for _, pair in ipairs(pairsList) do
				local x, y = xs[pair[2]], ys[pair[3]]
				rect[1], rect[2], rect[3], rect[4] = x, x + w, y, y + h
				if Free(rect, placed, screen, gap) then
					final = {x, x + w, y, y + h}
					moves[unit] = {x - unit[1], y - unit[3]}
					break
				end
			end
		end
		placed[#placed + 1] = final
	end
	return moves
end

