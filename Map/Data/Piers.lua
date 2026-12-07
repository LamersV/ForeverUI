-- Generated from MapUtils 1.10.15 (D4KiR, all rights reserved) for personal use. Do not distribute.
local _, F = ...
local ns = F.Map
ns.piers = {
	[1411] = {
		{n = "Orgrimmar", x = 0.509, y = 0.139, f = "Horde", t = "zeppelin", r = {{m = 1420, d = "Undercity"}}},
		{n = "Orgrimmar", x = 0.506, y = 0.126, f = "Horde", t = "zeppelin", r = {{m = 1434, d = "Grom'gol Base Camp"}}},
	},
	[1412] = {
		{n = "Mulgore", x = 0.34285, y = 0.25755, f = "Horde", t = "zeppelin", nm = 1412, r = {{m = 2521}}},
	},
	[1413] = {
		{n = "Ratchet", x = 0.6367, y = 0.3843, f = "Neutral", r = {{m = 1434, d = "Booty Bay"}}},
	},
	[1420] = {
		{n = "Undercity", x = 0.607, y = 0.588, f = "Horde", t = "zeppelin", r = {{m = 1411, d = "Orgrimmar"}}},
		{n = "Undercity", x = 0.619, y = 0.591, f = "Horde", t = "zeppelin", r = {{m = 1434, d = "Grom'gol Base Camp"}}},
	},
	[1421] = {
		{n = "Dalaran", x = 0.71914, y = 0.40518, f = "Alliance", t = "zeppelin", r = {{m = 2521}}},
	},
	[1424] = {
		{n = "Southshore", x = 0.5057, y = 0.6967, r = {{m = 1439, d = "Auberdine"}}},
	},
	[1434] = {
		{n = "Grom'gol Base Camp", x = 0.314, y = 0.302, f = "Horde", t = "zeppelin", r = {{m = 1411, d = "Orgrimmar"}}},
		{n = "Grom'gol Base Camp", x = 0.316, y = 0.291, f = "Horde", t = "zeppelin", r = {{m = 1420, d = "Undercity"}}},
		{n = "Booty Bay", x = 0.2586, y = 0.7299, f = "Neutral", r = {{m = 1413, d = "Ratchet"}}},
	},
	[1437] = {
		{n = "Menethil Harbor", x = 0.0464, y = 0.5717, r = {{m = 1424, d = "Southshore"}, {m = 1439, d = "Auberdine"}}},
		{n = "Menethil Harbor", x = 0.0508, y = 0.6341, r = {{m = 1445, d = "Theramore Isle"}}},
	},
	[1438] = {
		{n = "Rut'theran Village", x = 0.5486, y = 0.9677, r = {{m = 1439, d = "Auberdine"}}},
	},
	[1439] = {
		{n = "Auberdine", x = 0.3242, y = 0.4377, r = {{m = 1437, d = "Menethil Harbor"}, {m = 1424, d = "Southshore"}}},
		{n = "Auberdine", x = 0.3074, y = 0.4103, r = {{m = 1453, d = "Stormwind Harbor"}}},
		{n = "Auberdine", x = 0.3319, y = 0.4013, r = {{m = 1438, d = "Rut'theran Village"}}},
	},
	[1444] = {
		{n = "The Forgotten Coast", x = 0.433, y = 0.428, r = {{m = 1444, d = "Feathermoon Stronghold"}}},
		{n = "Feathermoon Stronghold", x = 0.31, y = 0.398, r = {{m = 1444, d = "The Forgotten Coast"}}},
	},
	[1445] = {
		{n = "Theramore Isle", x = 0.7151, y = 0.5634, r = {{m = 1437, d = "Menethil Harbor"}}},
	},
	[1446] = {
		{n = "Tanaris", x = 0.6813, y = 0.2254, f = "Neutral", nm = 1446, r = {{m = 2548}}},
	},
	[1453] = {
		{n = "Stormwind Harbor", x = 0.2253, y = 0.562, r = {{m = 1439, d = "Auberdine"}}},
		{n = "Dwarven District", x = 0.6901, y = 0.3071, t = "tram", r = {{m = 1455, d = "Tinker Town"}}},
	},
	[1455] = {
		{n = "Tinker Town", x = 0.76676, y = 0.51133, t = "tram", r = {{m = 1453, d = "Dwarven District"}}},
	},
	[2521] = {
		{n = "Zephras Isle", x = 0.58051, y = 0.80671, f = "Horde", t = "zeppelin", nm = 2521, r = {{m = 1412}}},
		{n = "Zephras Isle", x = 0.65863, y = 0.83226, f = "Alliance", t = "zeppelin", nm = 2521, r = {{m = 1421, d = "Dalaran"}}},
	},
	[2548] = {
		{n = "Riverglades", x = 0.8024, y = 0.5408, f = "Neutral", nm = 2548, r = {{m = 1446}}},
	},
}
