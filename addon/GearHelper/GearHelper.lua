-- Gear Helper, an add-on for WildStar: says which gear in your bags is better than what you wear.
-- Copyright (C) 2026 Visner-org. GPL-3.0-or-later, see LICENSE.
--
-- /gearhelper (or /ghelp) opens the window: what to put on, and quests that give something better. /gearhelper quiet turns the "better item" chat lines off or on, /gearhelper help lists all.
-- It never sells, deletes or salvages anything, and never picks a quest reward for you.

require "Apollo"
require "GameLib"
pcall(require, "Item")
pcall(require, "Unit")
pcall(require, "Quest")
pcall(require, "DialogSys")
pcall(require, "Tooltip")
pcall(require, "ApolloTimer")
pcall(require, "QuestLib")
pcall(require, "Episode")

local VERSION = "0.2.3"   -- toc.xml's

--------------------------------------------------------------------------------------------------
-- What each stat is worth (from docs/weights.md)
--------------------------------------------------------------------------------------------------

-- Do random stats on items do anything? On Bezgelor no: items that should have one come without it (seen 12-28).
local RANDOM_STATS_COUNT = false

local CLEAR = 3          -- percent: a smaller difference isn't worth changing for
local LEVELS_WIN = 3     -- below level 50, when the points don't decide, an item more than this many item levels higher wins
local TOP_LEVEL = 50

-- Strikethrough only helps until enemies no longer deflect you. How much is enough, for each character level:
-- normal enemies while levelling, dungeons at 50.
local STRIKE_ENOUGH, STRIKE_ENOUGH_TOP = 17, 77

-- The game's names for the stats (Unit.CodeEnumProperties), with their numbers in case the game lacks a name.
local STAT = {
	AssaultRating = 35, SupportRating = 36, Armor = 42, BaseHealth = 7, ShieldCapacityMax = 41,
	Rating_AvoidReduce = 32,          -- Strikethrough
	Rating_CritChanceIncrease = 34, RatingCritSeverityIncrease = 47,
	RatingMultiHitChance = 29, RatingMultiHitAmount = 60, RatingVigor = 57, RatingArmorPierce = 59,
	Rating_AvoidIncrease = 33,        -- Deflect
	RatingGlanceChance = 58, RatingGlanceAmount = 61, RatingCriticalMitigation = 37,
	RatingIntensity = 56, BaseFocusPool = 5,
}

-- Worth of one point: { level 1-49, level 50 }. Strikethrough has two more, for what's over the limit.
-- A stat that isn't listed is worth 0. That goes for the old stats (Strength, Dexterity, Technology, Magic,
-- Wisdom, Stamina) and for those the server ignores (Reflect, Focus Recovery, Tenacity, Hope, Toughness).
local function with(base, more)
	local all = {}
	for stat, worth in pairs(base) do all[stat] = worth end
	for stat, worth in pairs(more) do all[stat] = worth end
	return all
end

local DAMAGE = { AssaultRating = { 1, 1 }, SupportRating = { .1, .1 }, BaseHealth = { .07, .07 }, Armor = { .4, .22 },
	ShieldCapacityMax = { .05, .05 }, RatingGlanceChance = { .05, .05 }, Rating_AvoidIncrease = { .045, .045 } }

local TANK = { AssaultRating = { .5, .3 }, SupportRating = { 1, 1 }, BaseHealth = { .53, .9 }, Armor = { 3.6, 3.0 },
	ShieldCapacityMax = { .4, .7 }, RatingGlanceChance = { .36, 1.4 }, RatingGlanceAmount = { .1, .93 },
	Rating_AvoidIncrease = { .33, 1.0 }, RatingCriticalMitigation = { .05, .87 }, Rating_AvoidReduce = { .25, .4, .1, .2 },
	RatingVigor = { .15, .25 }, RatingMultiHitChance = { .15, .2 }, Rating_CritChanceIncrease = { .1, .15 },
	RatingCritSeverityIncrease = { .04, .1 } }

local CASTER_DAMAGE = with(DAMAGE, { Rating_AvoidReduce = { .57, .8, .21, .53 }, RatingVigor = { .44, .55 },
	RatingMultiHitChance = { .32, .4 }, RatingMultiHitAmount = { .035, .11 }, Rating_CritChanceIncrease = { .22, .55 },
	RatingCritSeverityIncrease = { .09, .5 }, RatingArmorPierce = { .23, .53 } })

local CASTER_HEALING = { SupportRating = { 1, 1 }, RatingMultiHitChance = { .32, .46 }, RatingMultiHitAmount = { .035, .27 },
	Rating_CritChanceIncrease = { .22, .38 }, RatingCritSeverityIncrease = { .09, .38 }, RatingIntensity = { .3, .3 },
	BaseFocusPool = { .5, 2 }, ShieldCapacityMax = { .05, .05 } }

local WEIGHTS = {
	Stalker = {
		-- A bit of damage and a bit of staying alive. Below level 50 only.
		questing = { AssaultRating = { 1 }, SupportRating = { .5 }, Rating_AvoidReduce = { .5, nil, .19 }, RatingVigor = { .39 },
			RatingCritSeverityIncrease = { .08 }, Rating_CritChanceIncrease = { .2 }, RatingMultiHitChance = { .28 },
			RatingMultiHitAmount = { .03 }, RatingArmorPierce = { .2 }, BaseHealth = { .22 }, Armor = { 1.2 },
			ShieldCapacityMax = { .18 }, RatingGlanceChance = { .15 }, RatingGlanceAmount = { .03 },
			Rating_AvoidIncrease = { .14 }, RatingCriticalMitigation = { .02 } },
		damage = with(DAMAGE, { Rating_AvoidReduce = { .5, .75, .19, .45 }, RatingVigor = { .39, .55 },
			RatingCritSeverityIncrease = { .08, .55 }, Rating_CritChanceIncrease = { .2, .47 }, RatingMultiHitChance = { .28, .45 },
			RatingMultiHitAmount = { .03, .1 }, RatingArmorPierce = { .2, .53 } }),
		tank = with(TANK, { BaseHealth = { .62, 1.0 }, Armor = { 3.4, 3.8 }, ShieldCapacityMax = { .5, .8 },
			RatingGlanceChance = { .43, 1.5 }, RatingGlanceAmount = { .1, 1.0 }, Rating_AvoidIncrease = { .39, 1.1 },
			RatingCriticalMitigation = { .05, 1.0 }, RatingMultiHitAmount = { 0, .05 }, RatingArmorPierce = { .1, .2 } }),
	},
	Warrior = {
		damage = with(DAMAGE, { Rating_AvoidReduce = { .43, .66, .16, .44 }, RatingVigor = { .33, .45 },
			RatingMultiHitChance = { .24, .35 }, RatingMultiHitAmount = { .03, .09 }, Rating_CritChanceIncrease = { .17, .5 },
			RatingCritSeverityIncrease = { .07, .45 }, RatingArmorPierce = { .17, .44 } }),
		tank = TANK,
	},
	Engineer = {
		damage = with(DAMAGE, { Rating_AvoidReduce = { .43, .66, .16, .44 }, RatingVigor = { .33, .48 },
			RatingMultiHitChance = { .24, .5 }, RatingMultiHitAmount = { .03, .3 }, Rating_CritChanceIncrease = { .17, .25 },
			RatingCritSeverityIncrease = { .07, .2 }, RatingArmorPierce = { .17, .44 } }),
		tank = TANK,
	},
	Medic = {
		damage = with(DAMAGE, { Rating_AvoidReduce = { .5, .74, .19, .49 }, RatingVigor = { .39, .54 },
			RatingMultiHitChance = { .28, .55 }, RatingMultiHitAmount = { .03, .3 }, Rating_CritChanceIncrease = { .2, .25 },
			RatingCritSeverityIncrease = { .08, .2 }, RatingArmorPierce = { .2, .49 } }),
		healing = with(CASTER_HEALING, { RatingMultiHitChance = { .28, .43 }, RatingMultiHitAmount = { .03, .25 },
			Rating_CritChanceIncrease = { .2, .35 }, RatingCritSeverityIncrease = { .08, .35 } }),
	},
	Esper = { damage = CASTER_DAMAGE, healing = CASTER_HEALING },
	Spellslinger = { damage = CASTER_DAMAGE, healing = CASTER_HEALING },
}

-- The buttons, in this order. Questing falls away at level 50.
local ROLES = { "questing", "damage", "tank", "healing" }

-- The power each role needs on an item. Tanks use both.
local POWER = { questing = { "AssaultRating" }, damage = { "AssaultRating" }, healing = { "SupportRating" },
	tank = { "AssaultRating", "SupportRating" } }

-- The worn places it looks at. Not the tool: a mining tool and a logging tool can't be compared.
local SLOTS = {
	{ "WeaponPrimary", "Weapon" }, { "Shields", "Shield" }, { "Head", "Head" }, { "Shoulder", "Shoulders" },
	{ "Chest", "Chest" }, { "Hands", "Hands" }, { "Legs", "Legs" }, { "Feet", "Feet" },
	{ "WeaponAttachment", "Weapon attachment" }, { "System", "Support system" }, { "Gadget", "Gadget" },
	{ "Augment", "Augment" }, { "Implant", "Implant" },
}

local MAX_ROWS = 7       -- in the window

-- "Coming up": quest rewards, at most this many, this much better, for quests up to this many levels ahead,
-- with at most this many quests to do before it.
local COMING, COMING_CLEAR, COMING_LEVELS, COMING_STEPS = 3, 10, 3, 5
-- As in QuestRewards.lua.
local CLASS_ID = { Warrior = 1, Engineer = 2, Esper = 3, Medic = 4, Stalker = 5, Spellslinger = 7 }
local CLASS_ARMOR = { Warrior = 6, Engineer = 6, Esper = 8, Medic = 9, Stalker = 9, Spellslinger = 8 }
-- The zones everybody starts in. You leave them for good, so their quests only count while you're there.
local START_ZONES = { [1414] = true, [35] = true, [1304] = true, [622] = true }

local GearHelper = {}
GearHelper.__index = GearHelper

--------------------------------------------------------------------------------------------------
-- Small helpers: any part of the game may be missing or say nil
--------------------------------------------------------------------------------------------------

-- obj:method(...), or nil when the game lacks it or it fails.
local function call(obj, method, ...)
	if obj == nil then return nil end
	local ok, value = pcall(function(...) return obj[method](obj, ...) end, ...)
	if ok then return value end
	return nil
end

-- The game's libraries by name. Written out, as the game's own code never looks them up in _G.
local LIBRARIES = {
	GameLib = function() return GameLib end, Item = function() return Item end, Unit = function() return Unit end,
	Quest = function() return Quest end, DialogSys = function() return DialogSys end,
	Tooltip = function() return Tooltip end, ApolloTimer = function() return ApolloTimer end,
	QuestLib = function() return QuestLib end, Apollo = function() return Apollo end,
	AbilityBook = function() return AbilityBook end,
	ActionSetLib = function() return ActionSetLib end, Spell = function() return Spell end }

-- game("GameLib", "CodeEnumClass", "Stalker"), or nil when a part is missing.
local function game(library, ...)
	local value = LIBRARIES[library]()
	for i = 1, select("#", ...) do
		local ok, found = pcall(function(key) return value[key] end, (select(i, ...)))
		if not ok or found == nil then return nil end
		value = found
	end
	return value
end

-- library.name(...), the same way.
local function ask(library, name, ...)
	local f = game(library, name)
	if f == nil then return nil end
	local ok, value = pcall(f, ...)
	if ok then return value end
	return nil
end

-- For lists that may be missing.
local function each(list) return ipairs(type(list) == "table" and list or {}) end

local function say(text)
	text = "Gear Helper: " .. text
	local ok = pcall(function()
		ChatSystemLib.PostOnChannel(ChatSystemLib.ChatChannel_Command, text, "")
	end)
	if not ok then pcall(function() Print(text) end) end
end

local function player()
	local unit = ask("GameLib", "GetPlayerUnit")
	if unit == nil or call(unit, "IsValid") == false then return nil end
	return unit
end

local function in_combat() return call(player(), "IsInCombat") == true end
local function name_of(item) return tostring(call(item, "GetName") or "?") end

-- A one-time timer. Keep what it returns, or the game throws it away. nil = it can't.
local function after(seconds, method, owner)
	local create = game("ApolloTimer", "Create")
	if not create then return nil end
	local ok, timer = pcall(create, seconds, false, method, owner)
	return ok and timer or nil
end

local function stat_id(name) return game("Unit", "CodeEnumProperties", name) or STAT[name] end

local function slot_names()
	local names = {}
	for order, slot in ipairs(SLOTS) do
		local number = game("GameLib", "CodeEnumEquippedItems", slot[1])
		if number ~= nil then names[number] = { order = order, text = slot[2], weapon = slot[1] == "WeaponPrimary" } end
	end
	return names
end

--------------------------------------------------------------------------------------------------
-- Role
--------------------------------------------------------------------------------------------------

local function class_name(unit)
	local id = call(unit, "GetClassId")
	for class in pairs(WEIGHTS) do
		if id ~= nil and game("GameLib", "CodeEnumClass", class) == id then return class end
	end
	return nil
end

local function roles_of(class, level)
	local roles = {}
	for _, role in ipairs(ROLES) do
		if class and WEIGHTS[class][role] and (role ~= "questing" or level < TOP_LEVEL) then roles[#roles + 1] = role end
	end
	return #roles > 0 and roles or { "damage" }
end

-- Everything scoring needs to know about the player. role: another one than the player's own.
-- The player's role is the one they chose. Else questing, else what the stance says, else damage.
function GearHelper:Player(role)
	local unit = player()
	local me = { unit = unit, class = class_name(unit), level = tonumber(call(unit, "GetLevel")) or 1 }
	me.roles = roles_of(me.class, me.level)
	local possible = {}
	for _, name in ipairs(me.roles) do possible[name] = true end
	me.role = role or possible[self.role] and self.role or possible.questing and "questing"
		-- Every tank's second stance is the tank one.
		or possible.tank and ask("GameLib", "GetCurrentClassInnateAbilityIndex") == 2 and "tank" or "damage"

	local column = me.level >= TOP_LEVEL and 2 or 1
	me.weights, me.power = {}, {}
	for stat, worth in pairs(WEIGHTS[me.class or "Stalker"][me.role] or {}) do me.weights[stat_id(stat)] = worth[column] end
	for _, stat in ipairs(POWER[me.role]) do me.power[stat_id(stat)] = true end
	local strike = (WEIGHTS[me.class or "Stalker"][me.role] or {}).Rating_AvoidReduce
	if strike then
		me.strike, me.strikeAfter = strike[column], strike[column + 2]
		me.strikeEnough = (tonumber(call(unit, "GetEffectiveLevel")) or me.level) * (column == 2 and STRIKE_ENOUGH_TOP or STRIKE_ENOUGH)
		local now = call(unit, "GetUnitProperty", stat_id("Rating_AvoidReduce"))
		me.strikeNow = type(now) == "table" and tonumber(now.fValue) or 0
	end
	return me
end

--------------------------------------------------------------------------------------------------
-- Scoring
--------------------------------------------------------------------------------------------------

local function info_of(item)
	local info = ask("Item", "GetDetailedInfo", item)
	return type(info) == "table" and type(info.tPrimary) == "table" and info.tPrimary or nil
end

local function unrolled(info)
	return type(info) == "table" and type(info.tUndefinedProperties) == "table"
		and tonumber(info.tUndefinedProperties.nRandomProperties) or 0
end

-- The stats this kind of item always has, or nil if it has no random ones (or the game won't tell).
-- What a real item has more than those was rolled at random.
function GearHelper:Fixed(id)
	if id == nil then return nil end
	if self.fixed[id] == nil then
		local base = info_of(ask("Item", "GetDataFromId", id))
		if not base then return nil end   -- maybe later
		self.fixed[id] = false
		if unrolled(base) > 0 then
			local stats = {}
			for _, stat in each(base.arBudgetBasedProperties) do
				if type(stat) == "table" and stat.eProperty ~= nil then stats[stat.eProperty] = true end
			end
			self.fixed[id] = stats
		end
	end
	return self.fixed[id] or nil
end

local function add_stats(totals, list, fixed)
	local left_out = false
	for _, stat in each(list) do
		local property, value
		if type(stat) == "table" then property, value = stat.eProperty, tonumber(stat.nValue) end
		if fixed and property ~= nil and not fixed[property] then
			left_out = true
		elseif property ~= nil and value then
			totals[property] = (totals[property] or 0) + value
		end
	end
	return left_out
end

-- What an item gives, or nil if the game won't tell.
function GearHelper:Stats(item)
	local info = item and info_of(item)
	if not info then return nil end
	local fixed = not RANDOM_STATS_COUNT and self:Fixed(call(item, "GetItemId")) or nil
	local stats, runes = {}, {}
	add_stats(stats, info.arInnateProperties)
	local random = add_stats(stats, info.arBudgetBasedProperties, fixed)
	for _, slot in each(type(info.tRunes) == "table" and info.tRunes.arRuneSlots) do
		if slot.itemRune and not slot.bDisabled then add_stats(runes, slot.arProperties) end
	end
	return { stats = stats, runes = runes, random = random or unrolled(info) > 0, unrolled = unrolled(info) > 0,
		level = tonumber(info.nEffectiveLevel) or tonumber(info.nItemLevel),
		effect = type(info.arSpells) == "table" and #info.arSpells > 0 }   -- a special effect can't be scored
end

-- Strikethrough the player has without this worn item (nil = nothing worn there).
local function strike_without(me, worn)
	local id = stat_id("Rating_AvoidReduce")
	return math.max(0, (me.strikeNow or 0) - (worn and (worn.stats[id] or 0) + (worn.runes[id] or 0) or 0))
end

local function score(me, strike, ...)
	local id, total, points = stat_id("Rating_AvoidReduce"), 0, 0
	for _, stats in ipairs({ ... }) do
		for property, value in pairs(stats) do
			if property == id then points = points + value else total = total + value * (me.weights[property] or 0) end
		end
	end
	if me.strike then
		local useful = math.min(points, math.max(0, me.strikeEnough - strike))
		total = total + useful * me.strike + (points - useful) * me.strikeAfter
	end
	return total
end

-- Stats plus what they're worth to this player. strike: see strike_without.
-- Not known yet: whether the game counts rune stats in the item's own stats too. So there are two scores, without
-- and with runes added, and an item is only called better when both say so.
function GearHelper:Weigh(item, me, strike)
	local worth = self:Stats(item)
	if not worth then return nil end
	worth.score, worth.full = score(me, strike, worth.stats), score(me, strike, worth.stats, worth.runes)
	local right, wrong = false, false
	for _, stat in ipairs({ "AssaultRating", "SupportRating" }) do
		if (worth.stats[stat_id(stat)] or 0) > 0 then
			if me.power[stat_id(stat)] then right = true else wrong = true end
		end
	end
	worth.wrong = wrong and not right   -- support power for a damage role, or the other way round
	return worth
end

-- By the numbers only: "better" / "worse" / "same" and the difference in percent. nil = can't tell.
local function by_score(new, old)
	if old.score <= 0 and new.score <= 0 then return "same" end
	if old.score <= 0 then return not old.effect and "better" or nil end
	if new.score <= 0 then return not new.effect and "worse" or nil end
	local a, b = (new.score / old.score - 1) * 100, (new.full / old.full - 1) * 100
	local low, high = math.min(a, b), math.max(a, b)
	if low > CLEAR then return "better", low end
	if high < -CLEAR then return "worse", high end
	if low >= -CLEAR and high <= CLEAR then return "same" end
	return nil
end

-- new against old: "better", "worse", "same", or "higher" / "lower" when only the item level says so.
-- Then the difference in percent, if there is a fair one. nil = can't tell.
local function compare(new, old, me, weapon)
	if not new or not old then return nil end
	local kind, percent = by_score(new, old)
	if weapon and new.wrong ~= old.wrong then
		if new.wrong then return "worse" end
		if kind == "better" then return kind, percent end
		return "better"
	end
	-- Armor for the other role has more health and armor when it's newer. That's no gain for pure damage or healing.
	if kind == "better" and new.wrong and not old.wrong and me.role ~= "questing" then return nil end
	if kind == "better" or kind == "worse" then return kind, percent end
	local gap = (new.level and old.level) and new.level - old.level or 0
	-- A weapon is nearly all power, and that comes with its level.
	local enough = weapon and 0 or LEVELS_WIN
	if math.abs(gap) > enough and new.wrong == old.wrong and (weapon or me.level < TOP_LEVEL) then
		return gap > 0 and "higher" or "lower"
	end
	-- No numbers at all, or only random stats set them apart: then the newer one.
	local unclear = new.score <= 0 or (me.level < TOP_LEVEL and new.wrong == old.wrong and (new.random or old.random))
	if kind == "same" and unclear and gap ~= 0 then return gap > 0 and "higher" or "lower" end
	if RANDOM_STATS_COUNT and new.unrolled then return nil end
	return kind, percent
end

-- Should new go on instead of old? old = nil means the place is empty.
-- Gives { kind = "empty" / "better" / "higher", percent, gain }, or nil for no.
local function upgrade(new, old, me, weapon)
	if not new then return nil end
	if not old then return { kind = "empty", gain = new.score } end
	local kind, percent = compare(new, old, me, weapon)
	if kind ~= "better" and kind ~= "higher" then return nil end
	return { kind = kind, percent = percent, gain = new.score - old.score }
end

-- "Best gear for tanking"
local function doing(role) return role == "tank" and "tanking" or role end

local function round(number) return math.floor(number + 0.5) end

-- "12% better than Old Helmet", for the window.
local function reason(up, old)
	if up.kind == "empty" then return "Empty now" end
	local than = " than " .. name_of(old.item) .. (old.worth.effect and " (but that has a special effect)" or "")
	if up.kind == "higher" then return "Higher level" .. than end
	if not up.percent or up.percent >= 100 then return "Much better" .. than end
	return round(up.percent) .. "% better" .. than
end

-- "+12%", for chat.
local function short(up)
	if up.kind == "empty" then return "nothing there now" end
	if up.kind == "higher" then return "higher level" end
	if not up.percent or up.percent >= 100 then return "much better" end
	return "+" .. round(up.percent) .. "%"
end

--------------------------------------------------------------------------------------------------
-- Looking through the gear
--------------------------------------------------------------------------------------------------

-- Looks in half a second, however many changes come in.
function GearHelper:Schedule(seconds)
	if self.scanTimer then return end
	self.scanTimer = after(type(seconds) == "number" and seconds or 0.5, "OnScanTimer", self)
end

function GearHelper:OnChange() self:Schedule() end

-- A loading screen: start waiting anew, in case it swallowed a timer.
function GearHelper:OnChangeWorld()
	self.scanTimer, self.wearTimer, self.wearing = nil, nil, nil
	self.swapTimer, self.swap, self.specTimer, self.wanted = nil, nil, nil, nil
	self:Schedule(3)
end

function GearHelper:OnScanTimer()
	self.scanTimer = nil
	if self:Scan() then
		if not self.told then   -- once, for everyone's characters
			self.told = true
			say('new button! Open the game menu (bottom left) and pin "Gear Helper" to your bar.')
		end
		self:Announce()
		self:Refresh()
	elseif self.tries < 30 then   -- still loading
		self.tries = self.tries + 1
		self:Schedule(2)
	end
end

-- Fills self.worn and self.best (the upgrade for each place). False when the character isn't there yet.
function GearHelper:Scan()
	local unit = player()
	local wornList, bagList = call(unit, "GetEquippedItems"), call(unit, "GetInventoryItems")
	if type(wornList) ~= "table" or type(bagList) ~= "table" then return false end
	-- Nothing worn at all means it's still loading, also after a loading screen. Unless it stays that way.
	if #wornList == 0 and self.tries < 30 then return false end
	if #wornList > 0 then self.tries = 0 end
	self.ready = true

	local me, names = self:Player(), slot_names()
	self.me, self.worn, self.best, self.unread = me, {}, {}, next(names) == nil
	for _, item in ipairs(wornList) do
		local slot = call(item, "GetSlot")
		if slot ~= nil and names[slot] then
			local strike = strike_without(me, self:Stats(item))
			local worth = self:Weigh(item, me, strike)
			if not worth then self.unread = true end
			self.worn[slot] = { item = item, id = call(item, "GetItemId"), worth = worth, strike = strike }
		end
	end
	for _, entry in ipairs(bagList) do
		local item = type(entry) == "table" and entry.itemInBag or nil
		local slot = call(item, "GetSlot")
		if slot ~= nil and names[slot] and call(item, "IsEquippable") and call(item, "CanEquip") then
			local old, best, weapon = self.worn[slot], self.best[slot], names[slot].weapon
			local worth = self:Weigh(item, me, old and old.strike or strike_without(me))
			if not worth then self.unread = true end
			-- Worn but unreadable: no advice.
			local up = (not old or old.worth) and upgrade(worth, old and old.worth, me, weapon)
			if up and (not best or upgrade(worth, best.worth, me, weapon)) then
				self.best[slot] = { item = item, id = call(item, "GetItemId"), place = call(item, "GetInventoryId"),
					bag = entry.nBagSlot, slot = slot, name = names[slot], worth = worth, up = up, old = old }
			end
		end
	end
	return true
end

-- Is this item better than the best the player has, in the bags too? Gives the upgrade or nil, then whether the
-- item could be read.
function GearHelper:Gain(item, slot, name)
	local worn = self.worn[slot]
	local have = self.best[slot] or worn
	local worth = self:Weigh(item, self.me, worn and worn.strike or strike_without(self.me))
	return (not have or have.worth) and upgrade(worth, have and have.worth, self.me, name.weapon) or nil, worth ~= nil
end

-- One chat line when a better item came in, once for each item and not in a fight.
function GearHelper:Announce(quietly)
	for _, worn in pairs(self.worn) do
		if worn.id then self.known[worn.id] = true end
	end
	-- Nothing new came in at login or when only the role changed.
	local role = self.me.role
	local silent = quietly or self.quiet or self.saidRole ~= role
	if in_combat() and not silent then return end
	self.saidRole = role
	local new = {}
	for _, pick in pairs(self.best) do
		if pick.id and not self.known[pick.id] then
			self.known[pick.id] = true
			new[#new + 1] = pick
		end
	end
	if silent or #new == 0 then return end
	if #new == 1 then
		say(string.format("better for %s: %s (%s). Type /gearhelper to put it on.", doing(role), name_of(new[1].item), short(new[1].up)))
	else
		say(#new .. " better items in your bags. Type /gearhelper to put them on.")
	end
end

function GearHelper:OnCombat(unit, inCombat)
	if not inCombat and call(unit, "IsThePlayer") then self:Schedule() end
end

--------------------------------------------------------------------------------------------------
-- Coming up: quest rewards that would be better (docs/sources.md)
--------------------------------------------------------------------------------------------------

local ACCEPTED, READY, DONE = 1, 2, 3   -- a quest's state; 0 is not known, higher ones count as 0

-- QuestRewards.lua's list, with the quests by id. False when it isn't there.
local function quest_list()
	local _, data = pcall(function() return GearHelperQuestRewards end)
	if type(data) ~= "table" then
		local package = ask("Apollo", "GetPackage", "GearHelper:QuestRewards")
		data = type(package) == "table" and package.tPackage or nil
	end
	if type(data) ~= "table" or type(data.quests) ~= "table" or type(data.zones) ~= "table" then return false end
	local quests = {}
	for _, row in ipairs(data.quests) do
		quests[row[1]] = { id = row[1], title = row[2], zone = row[3], level = row[4], lowest = row[5], sides = row[6],
			any = row[7] == 1, before = row[8], never = row[9], rewards = row[10], anyCondition = row[11] == 1, conditions = row[12] }
	end
	return { zones = data.zones, quests = quests }
end

-- The quests in the player's log and the finished ones: { state = { [id] = state }, quest = { [id] = quest } }.
-- nil when the game doesn't tell. Someone without one finished quest isn't believed: then finished ones may be missing.
local function quest_book()
	if ask("QuestLib", "IsInitialized") == false then return nil end
	local book, done = { state = {}, quest = {} }, false
	for _, episode in each(ask("QuestLib", "GetAllEpisodes", true, true)) do
		for _, quest in each(call(episode, "GetVisibleQuests", true, true, true, true)) do
			local id, state = call(quest, "GetId"), call(quest, "GetState")
			if id ~= nil and type(state) == "number" then
				book.state[id], book.quest[id] = state <= DONE and state or 0, quest
				done = done or state == DONE
			end
		end
	end
	return done and book or nil
end

-- A text of the game by its number, or nil.
local function game_text(id)
	local text = ask("Apollo", "GetString", id)
	text = type(text) == "string" and text:gsub("^%s+", ""):gsub("%s+$", "") or ""
	return text ~= "" and text ~= tostring(id) and not text:find("[#<]") and text or nil
end

-- Where the player is: { side, here = { [zone] = true }, starts = { [start] = true } }. nil = can't tell.
local function whereabouts(unit, list, book)
	local faction, side = call(unit, "GetFaction"), nil
	if faction ~= nil and faction == game("Unit", "CodeEnumFaction", "ExilesPlayer") then side = 1 end
	if faction ~= nil and faction == game("Unit", "CodeEnumFaction", "DominionPlayer") then side = 2 end
	if not side then return nil end
	local where, now = { side = side, here = {}, starts = {} }, ask("GameLib", "GetCurrentZoneId")
	for zone, about in pairs(list.zones) do
		if now ~= nil and (now == zone or ask("GameLib", "IsZoneInZone", now, zone) == true) then
			where.here[zone] = true
			if about[2] > 0 then where.starts[about[2]] = true end
		end
	end
	for id, state in pairs(book.state) do
		local quest = state > 0 and list.quests[id]
		local start = quest and list.zones[quest.zone] and list.zones[quest.zone][2] or 0
		if start > 0 then where.starts[start] = true end
	end
	return where
end

-- What to do before this quest can be had, as a list of quest ids in order. {} = nothing. nil = it can't be had,
-- or that isn't sure. trail, deep: the quests this one is asked for, against going round in circles.
local function way_to(id, about, trail, deep)
	local list, state, where = about.list, about.book.state, about.where
	if state[id] == ACCEPTED or state[id] == READY then return {} end
	local quest = list.quests[id]
	if not quest or state[id] == DONE or trail[id] or deep > COMING_STEPS then return nil end
	if quest.sides ~= 3 and quest.sides ~= where.side then return nil end
	if math.max(quest.level, quest.lowest) > about.level + COMING_LEVELS then return nil end
	if START_ZONES[quest.zone] and not where.here[quest.zone] then return nil end
	-- Don't send anyone to the other place where their side starts.
	local start = list.zones[quest.zone] and list.zones[quest.zone][2] or 0
	if start > 0 and not where.starts[start] then return nil end
	for _, other in ipairs(quest.never) do if (state[other] or 0) > 0 then return nil end end

	local function until_state(other, wanted)
		local now = state[other] or 0
		if now >= wanted then return now == wanted and {} or nil end
		trail[id] = true
		local steps = way_to(other, about, trail, deep + 1)
		trail[id] = nil
		if not steps then return nil end
		local out = {}
		for _, step in ipairs(steps) do out[#out + 1] = step end
		out[#out + 1] = other
		return out
	end
	local needs = {}
	for _, other in ipairs(quest.before) do needs[#needs + 1] = until_state(other, DONE) or false end
	local conditions = {}
	for i = 1, #quest.conditions, 2 do
		local other, is, wanted = quest.conditions[i], quest.conditions[i + 1] < 20, quest.conditions[i + 1] % 10
		local met = ((state[other] or 0) == wanted) == is
		conditions[#conditions + 1] = met and {} or is and until_state(other, wanted)
			or not is and wanted == 0 and until_state(other, ACCEPTED) or false
	end

	local out, seen = {}, {}
	local function take(ways, any)
		if #ways == 0 then return true end
		local best
		for _, way in ipairs(ways) do
			if not way and not any then return false end
			if way and (not best or #way < #best) then best = way end
		end
		for _, way in ipairs(any and { best } or ways) do
			for _, step in ipairs(way) do
				if not seen[step] then seen[step], out[#out + 1] = true, step end
			end
		end
		return best ~= nil
	end
	if not take(needs, quest.any) or not take(conditions, quest.anyCondition) or #out > COMING_STEPS then return nil end
	return out
end

-- Could the player wear it by the time they have the quest? Only a too low level may be in the way now.
local function wearable(item, level)
	if not call(item, "IsEquippable") then return false end
	if call(item, "CanEquip") == true then return true end
	local info = info_of(item)
	local need = info and info.tLevelRequirement
	if type(need) ~= "table" or need.bRequirementMet ~= false or (tonumber(need.nLevelRequired) or 99) > level then return false end
	for _, name in ipairs({ "tProfRequirement", "tClassRequirement", "tFactionRequirement" }) do
		if type(info[name]) == "table" and info[name].bRequirementMet == false then return false end
	end
	return true
end

-- The best reward of this quest that's clearly better: { item, slot, name, up }, or nil.
function GearHelper:BestReward(quest, names)
	local class, best = self.me.class, nil
	for _, reward in ipairs(quest.rewards) do
		local who = reward % 10
		if who == 0 or who == CLASS_ID[class] or who == CLASS_ARMOR[class] then
			local item = ask("Item", "GetDataFromId", (reward - who) / 10)
			local slot = call(item, "GetSlot")
			if slot ~= nil and names[slot] and wearable(item, math.max(quest.level, self.me.level)) then
				local up = self:Gain(item, slot, names[slot])
				-- "Higher level" alone is no promise.
				local clear = up and (up.kind == "empty" or up.kind == "better" and (not up.percent or up.percent >= COMING_CLEAR))
				if clear and (not best or up.gain > best.up.gain) then best = { item = item, slot = slot, name = names[slot], up = up } end
			end
		end
	end
	return best
end

-- Needs a Scan first. Gives the list for the window (may be empty), then a line on why for /gearhelper debug.
function GearHelper:Coming()
	local ok, picks, why = pcall(function()
		if not self.me or not self.best or not self.me.class then return {}, "no gear" end
		if self.unread then return {}, "gear not read" end
		if self.list == nil then self.list = quest_list() end
		if not self.list then return {}, "no quest list" end
		local book = quest_book()
		if not book then return {}, "quest log not told" end
		local where = whereabouts(self.me.unit, self.list, book)
		if not where then return {}, "side not told" end
		local about, names, all = { list = self.list, book = book, where = where, level = self.me.level }, slot_names(), {}
		local reachable = 0
		for id, quest in pairs(self.list.quests) do
			local steps = #quest.rewards > 0 and way_to(id, about, {}, 0)
			if steps then
				reachable = reachable + 1
				local pick, held = self:BestReward(quest, names), book.quest[id]
				local title = pick and (call(held, "GetTitle") or game_text(quest.title))
				local first = steps[1] and self.list.quests[steps[1]]
				first = pick and steps[1] and (call(book.quest[steps[1]], "GetTitle") or first and game_text(first.title))
				if title and title ~= "" and (first or #steps == 0) then
					pick.quest, pick.title, pick.first, pick.steps, pick.level = id, title, first, #steps, quest.level
					pick.zone, pick.state = self.list.zones[quest.zone] and game_text(self.list.zones[quest.zone][1]), book.state[id] or 0
					all[#all + 1] = pick
				end
			end
		end
		-- The soonest first: in the log, then the fewest quests before it, then the lowest level.
		table.sort(all, function(a, b)
			if (a.state > 0) ~= (b.state > 0) then return a.state > 0 end
			if a.steps ~= b.steps then return a.steps < b.steps end
			if a.level ~= b.level then return a.level < b.level end
			if a.name.order ~= b.name.order then return a.name.order < b.name.order end
			return a.quest < b.quest
		end)
		-- One for each place. A weapon matters most, so it's always in, and on top.
		local out, used = {}, {}
		for _, weapon in ipairs({ true, false }) do
			for _, pick in ipairs(all) do
				if (pick.name.weapon == true) == weapon and not used[pick.slot] and #out < COMING then
					used[pick.slot], out[#out + 1] = true, pick
				end
			end
		end
		return out, string.format("side %d, zone %s, %d quests to have, %d better", where.side,
			tostring(ask("GameLib", "GetCurrentZoneId")), reachable, #all)
	end)
	if ok then return picks, why end
	return {}, "problem: " .. tostring(picks)
end

-- "Weapon: 40% better", "from the quest X in Celestion (level 7)"
local function coming_text(pick)
	local what = pick.name.text .. ": " .. (pick.up.kind == "empty" and "you wear nothing there now"
		or (not pick.up.percent or pick.up.percent >= 100) and "much better" or round(pick.up.percent) .. "% better")
	local from = "from the quest " .. pick.title
	if pick.state == READY then return what, from .. ", ready to hand in" end
	if pick.state == ACCEPTED then return what, from .. ", which you have now" end
	from = from .. (pick.zone and " in " .. pick.zone or "") .. " (level " .. pick.level .. ")"
	if pick.steps == 1 then from = from .. ". First: " .. pick.first
	elseif pick.steps > 1 then from = from .. ". First: " .. pick.first .. " and " .. (pick.steps - 1) .. " more" end
	return what, from
end

--------------------------------------------------------------------------------------------------
-- The window, made here so the add-on needs no form file
--------------------------------------------------------------------------------------------------

-- Heights: one row, above the rows, below them. EDGE: from a window's side to well inside its frame, which starts 30 in.
local ROW, TOP, BOTTOM, EDGE = 58, 156, 146, 48
local SETS_BOTTOM, SET_ROW = 190, 34   -- the sets tab has its buttons below
local HEADING = 34
local WIDTH = 772         -- the same on every tab
-- The sets tab, from the list's left edge: abilities (name, then a dot), room for the lines, gear (a dot, then name).
local NAME_WIDTH, DOT, GEAR_LEFT, GEAR_RIGHT = 232, 24, 412, 676
local ABILITY_DOT = NAME_WIDTH + 6
-- One colour for each gear set, so crossing lines can be told apart.
local COLORS = { "ff33ccff", "ffffaa33", "ff66dd55", "ffff66aa", "ffffee44", "ffaa88ff",
	"ffff6655", "ff44ddbb", "ffcc9966", "ff99aaff", "ffddff77", "ffffffff" }
local SET_CONTROLS = {
	abilities = { "WearAbilities", "UpdateAbilities", "DeleteAbilities" },
	gear = { "WearGear", "UpdateGear", "DeleteGear" },
}
local KINDS = { "abilities", "gear" }
local UNLINKED = "ff4a6a70"   -- a dot with no line
-- A heading (one word in a list), a line across ("-"), or a name in the left column and what it does.
local HELP = {
	{ "Set up" },
	{ "1.", "Wear your gear, press + New under Gear" },
	{ "2.", "Set up abilities, press + New under Abilities" },
	{ "3.", "Click an ability dot, then a gear dot" },
	"-",
	{ "Buttons" },
	{ "Wear", "Abilities bring their gear. Gear is gear only." },
	{ "Update", "Saves what you have now over that set" },
	{ "Backups", "All your sets, from the last 28 hours" },
	"-",
	{ "Before you wear" },
	{ "", "Abilities not saved as a set are replaced for good" },
}
local HELP_STEP, HELP_HEAD, HELP_RULE, HELP_COLUMN = 26, 30, 22, 110
local BACKUP_EVERY, BACKUP_KEEP = 3600, 28 * 3600
local BACKUP_EXTRA = 8                     -- copies taken just before something was overwritten or deleted
local BACKUP_DOWN, BACKUP_WIDTH = 12, 224  -- the list of them: rows in a column, and a column's width

local function place(node, l, t, r, b, left, top, right, bottom)
	node.LAnchorPoint, node.TAnchorPoint, node.RAnchorPoint, node.BAnchorPoint = l, t, r, b
	node.LAnchorOffset, node.TAnchorOffset, node.RAnchorOffset, node.BAnchorOffset = left, top, right, bottom
	return node
end

local function event(name, method) return { __XmlNode = "Event", Name = name, Function = method } end

local function button(node)
	node.__XmlNode, node.Class, node.Font = "Control", node.Class or "Button", "CRB_Button"
	node.ButtonType, node.Base = node.ButtonType or "PushButton", node.Base or "BK3:btnHolo_Blue_Med"
	node.DT_CENTER, node.DT_VCENTER, node.BGColor, node.TextColor = 1, 1, "white", "white"
	-- Without these two only the upper half of a low button takes clicks.
	node.RelativeToClient, node.NoClip = 0, 1
	node.NormalTextColor, node.PressedTextColor = "UI_BtnTextHoloNormal", "UI_BtnTextHoloPressed"
	node.FlybyTextColor, node.PressedFlybyTextColor = "UI_BtnTextHoloFlyby", "UI_BtnTextHoloPressedFlyby"
	return node
end

local function tab_button(name, left)
	return place(button({ Name = name, ButtonType = "Check", Base = "BK3:btnHolo_ListView_Simple",
		event("ButtonCheck", "OnTab"), event("ButtonUncheck", "OnTab") }), 0.5, 0, 0.5, 0, left, 72, left + 150, 104)
end

local function words(node)
	node.__XmlNode, node.Class, node.Font = "Control", "Window", node.Font or "CRB_InterfaceMedium"
	node.TextColor, node.BGColor, node.Text = node.TextColor or "UI_TextHoloBody", "white", ""
	node.RelativeToClient, node.IgnoreMouse, node.DT_WORDBREAK = 1, 1, 1
	return node
end

-- Straight in a window with a frame: measured from its edge like the rest there, not from inside the frame.
local function framed(node)
	node.RelativeToClient, node.NoClip = 0, 1
	return node
end

local function window(node)
	node.__XmlNode, node.Class, node.Template, node.UseTemplateBG = "Form", "Window", "Holo_Medium", 1
	node.Border, node.Picture, node.Moveable, node.Escapable = 1, 0, 1, 1
	node.Overlapped, node.SwallowMouseClicks, node.BGColor, node.TextColor = 1, 1, "white", "white"
	return node
end

-- The look of the role buttons: the Holo_Blue ones are squashed to a line when this low.
local SET_BUTTON = "BK3:btnHolo_ListView_Simple"

local function set_button(name, text, method, left, right)
	return place(button({ Name = name, Base = SET_BUTTON, Text = text, event("ButtonSignal", method) }),
		0, 1, 0, 1, EDGE + left, -150, EDGE + right, -110)
end

local function forms()
	return { __XmlNode = "Forms",
		place(window({ Name = "GearHelperMain",
			place(framed(words({ Name = "Title", Font = "CRB_HeaderSmall", TextColor = "UI_TextHoloTitle", DT_CENTER = 1 })), 0, 0, 1, 0, EDGE, 42, -EDGE, 68),
			tab_button("Tab1", -150), tab_button("Tab2", 0),
			place(button({ Name = "Help", Base = SET_BUTTON, Text = "?", event("ButtonSignal", "OnHelp") }), 1, 0, 1, 0, -76, 40, -44, 70),
			place(button({ Name = "Backups", Base = SET_BUTTON, Text = "Backups", event("ButtonSignal", "OnBackups") }),
				0, 0, 0, 0, 44, 40, 140, 70),
			place(button({ Name = "Role", Base = SET_BUTTON, event("ButtonSignal", "OnRole") }), 0.5, 0, 0.5, 0, -110, 112, 110, 148),
			place({ __XmlNode = "Control", Name = "Rows", Class = "Window", BGColor = "white", RelativeToClient = 0, NoClip = 1 },
				0, 0, 1, 1, EDGE, TOP, -EDGE, -BOTTOM),
			place(framed(words({ Name = "Empty", DT_CENTER = 1, DT_VCENTER = 1 })), 0, 0, 1, 0, EDGE, TOP, -EDGE, TOP + ROW),
			place(framed(words({ Name = "Status", DT_CENTER = 1, TextColor = "UI_TextHoloBodyHighlight" })), 0, 1, 1, 1, EDGE, -BOTTOM, -EDGE, -106),
			place(button({ Name = "Close", Text = "Close", event("ButtonSignal", "OnClose") }), 0.5, 1, 0.5, 1, -80, -110, 80, -37),
			set_button("WearAbilities", "Wear", "OnWearAbilities", 0, 70),
			set_button("UpdateAbilities", "Update", "OnUpdateAbilities", 73, 155),
			set_button("DeleteAbilities", "Delete", "OnDeleteAbilities", 158, NAME_WIDTH),
			set_button("WearGear", "Wear", "OnWearGear", GEAR_RIGHT - NAME_WIDTH, GEAR_RIGHT - 162),
			set_button("UpdateGear", "Update", "OnUpdateGear", GEAR_RIGHT - 159, GEAR_RIGHT - 77),
			set_button("DeleteGear", "Delete", "OnDeleteGear", GEAR_RIGHT - 74, GEAR_RIGHT),
		}), 0.5, 0.5, 0.5, 0.5, -WIDTH / 2, -200, WIDTH / 2, 200),
		place({ __XmlNode = "Form", Name = "GearHelperRow", Class = "Window", BGColor = "white", TextColor = "white", RelativeToClient = 1,
			place({ __XmlNode = "Control", Name = "Icon", Class = "Window", Picture = 1, BGColor = "white", RelativeToClient = 1,
				event("GenerateTooltip", "OnRowTooltip") }, 0, 0, 0, 0, 4, 7, 48, 51),
			place(words({ Name = "What", TextColor = "UI_TextHoloTitle" }), 0, 0, 1, 0, 58, 5, -136, 27),
			place(words({ Name = "Why", Font = "CRB_InterfaceSmall" }), 0, 0, 1, 1, 58, 26, -136, 0),
			place(button({ Name = "Wear", Text = "Put on", Base = "BK3:btnHolo_Blue_Small", event("ButtonSignal", "OnWear") }),
				1, 0, 1, 0, -130, 2, 0, 55),
		}, 0, 0, 1, 0, 0, 0, 0, ROW),
		place({ __XmlNode = "Form", Name = "GearHelperHeading", Class = "Window", BGColor = "white", TextColor = "white", RelativeToClient = 1,
			place(words({ Name = "Heading", Font = "CRB_HeaderSmall", TextColor = "UI_TextHoloTitle", DT_CENTER = 1 }), 0, 0, 1, 1, 0, 8, 0, 0),
		}, 0, 0, 1, 0, 0, 0, 0, HEADING),
		place({ __XmlNode = "Form", Name = "GearHelperComing", Class = "Window", BGColor = "white", TextColor = "white", RelativeToClient = 1,
			place({ __XmlNode = "Control", Name = "Icon", Class = "Window", Picture = 1, BGColor = "white", RelativeToClient = 1,
				event("GenerateTooltip", "OnRowTooltip") }, 0, 0, 0, 0, 4, 7, 48, 51),
			place(words({ Name = "What", TextColor = "UI_TextHoloTitle" }), 0, 0, 1, 0, 58, 3, 0, 25),
			place(words({ Name = "Why", Font = "CRB_InterfaceSmall" }), 0, 0, 1, 1, 58, 24, 0, 0),
		}, 0, 0, 1, 0, 0, 0, 0, ROW),
		place((function()
			local node = button({ Name = "GearHelperSetRow", ButtonType = "Check", Base = SET_BUTTON,
				event("ButtonCheck", "OnChooseSet"), event("ButtonUncheck", "OnChooseSet") })
			node.__XmlNode = "Form"
			return node
		end)(), 0, 0, 0, 0, 0, 0, NAME_WIDTH, SET_ROW),
		place((function()
			local node = button({ Name = "GearHelperDot", Base = "", event("ButtonSignal", "OnDot"),
				place(framed({ __XmlNode = "Control", Name = "Mark", Class = "Window", Picture = 1, Sprite = "BasicSprites:WhiteCircle",
					BGColor = "white", IgnoreMouse = 1 }), 0, 0, 1, 1, 5, 5, -5, -5) })
			node.__XmlNode = "Form"
			return node
		end)(), 0, 0, 0, 0, 0, 0, DOT, DOT),
		place({ __XmlNode = "Form", Name = "GearHelperLine", Class = "Window", BGColor = "white", TextColor = "white", RelativeToClient = 1,
			place(words({ Name = "Key", Font = "CRB_InterfaceLarge", TextColor = "UI_TextHoloTitle" }), 0, 0, 0, 1, 8, 0, HELP_COLUMN, 0),
			place(words({ Name = "Line", Font = "CRB_InterfaceLarge" }), 0, 0, 1, 1, HELP_COLUMN, 0, 0, 0),
		}, 0, 0, 1, 0, 0, 0, 0, HELP_STEP),
		place({ __XmlNode = "Form", Name = "GearHelperRule", Class = "Window", Picture = 1, Sprite = "BasicSprites:WhiteFill",
			BGColor = "4033ccff", RelativeToClient = 1 }, 0, 0, 1, 0, 0, 0, 0, 1),
		place((function()
			local node = button({ Name = "GearHelperBackupRow", Base = SET_BUTTON, event("ButtonSignal", "OnBackup") })
			node.__XmlNode = "Form"
			return node
		end)(), 0, 0, 0, 0, 0, 0, BACKUP_WIDTH, SET_ROW),
		place(window({ Name = "GearHelperName",
			-- The frame alone lets the window behind show through. Everything is inside the background, so it's on top.
			place({ __XmlNode = "Control", Name = "Back", Class = "Window", Picture = 1, Sprite = "BasicSprites:WhiteFill",
				BGColor = "ff0c262c", RelativeToClient = 0, NoClip = 1,
				place(framed(words({ Name = "Words", DT_CENTER = 1 })), 0, 0, 1, 0, 8, 8, -8, 52),
				place({ __XmlNode = "Control", Name = "Input", Class = "EditBox", Font = "CRB_InterfaceLarge", Text = "",
					Template = "Holo_InputBox", UseTemplateBG = 1, Border = 1, TextColor = "UI_TextHoloBodyHighlight", BGColor = "white",
					DT_VCENTER = 1, RelativeToClient = 0, NoClip = 1, MaxTextLength = 20,
					event("EditBoxReturn", "OnNameSave") }, 0, 0, 1, 0, 16, 60, -16, 98),
				place(button({ Name = "Save", Text = "Save", event("ButtonSignal", "OnNameSave") }), 0.5, 1, 0.5, 1, -200, -76, 0, -3),
				place(button({ Name = "Cancel", Text = "Cancel", event("ButtonSignal", "OnNameCancel") }), 0.5, 1, 0.5, 1, 10, -76, 200, -3),
			}, 0, 0, 1, 1, 40, 40, -40, -34),
		}), 0.5, 0.5, 0.5, 0.5, -270, -130, 270, 130),
		place(window({ Name = "GearHelperCopy",
			place(framed(words({ Name = "Words", DT_CENTER = 1 })), 0, 0, 1, 1, EDGE, 48, -EDGE, -112),
			place(button({ Name = "Copy", Class = "ActionConfirmButton", Text = "Copy" }), 0.5, 1, 0.5, 1, -200, -110, 0, -37),
			place(button({ Name = "Close", Text = "Close", event("ButtonSignal", "OnCloseCopy") }), 0.5, 1, 0.5, 1, 10, -110, 200, -37),
		}), 0.5, 0.5, 0.5, 0.5, -270, -140, 270, 140) }
end

function GearHelper:Load(name, parent)
	self.doc = self.doc or XmlDoc.CreateFromTable(forms())
	return Apollo.LoadForm(self.doc, name, parent, self)
end

function GearHelper:Text(name, text) call(call(self.wnd, "FindChild", name), "SetText", text) end

-- The line above the Close button. It goes away once that item (id) is on.
function GearHelper:Status(text, id)
	self.statusId = id
	self:Text("Status", text)
end

function GearHelper:Open()
	self:OnClose()
	local loaded = self:Scan()
	if loaded then self:Announce(true) end   -- the window says it already
	local ok = pcall(function()
		self.wnd = self:Load("GearHelperMain", nil)
		self.wnd:Show(true)
	end)
	if not ok or not self.wnd then
		self:OnClose()
		return self:Tell(loaded)
	end
	if loaded then
		self:Refresh()
	else
		for _, name in ipairs({ "Role", "Backups", "Tab1", "Tab2", "Help", "WearAbilities", "UpdateAbilities", "DeleteAbilities",
				"WearGear", "UpdateGear", "DeleteGear" }) do
			call(call(self.wnd, "FindChild", name), "Show", false)
		end
		self:Text("Title", "Gear Helper")
		self:Text("Empty", "Your gear isn't loaded yet. Try again in a moment.")
	end
end

local function sorted(best)
	local picks = {}
	for _, pick in pairs(best) do picks[#picks + 1] = pick end
	table.sort(picks, function(a, b) return a.name.order < b.name.order end)
	return picks
end

-- What to say when there's nothing to put on.
function GearHelper:Nothing()
	return self.unread and "The game didn't show all your gear's numbers. Try again in a moment."
		or "Nothing in your bags is clearly better."
end

-- The same in chat, when the window won't open.
function GearHelper:Tell(loaded)
	if not loaded then return say("your gear isn't loaded yet. Try again in a moment.") end
	local picks = sorted(self.best)
	if #picks == 0 then say(self:Nothing()) end
	for _, pick in ipairs(picks) do
		say(string.format("put on: %s (%s, %s)", name_of(pick.item), pick.name.text, short(pick.up)))
	end
	for _, pick in ipairs(self:Coming()) do
		local what, from = coming_text(pick)
		say("coming up: " .. what .. ", " .. from)
	end
end

local function capital(text) return text:sub(1, 1):upper() .. text:sub(2) end

-- One button that goes round the roles.
function GearHelper:DrawRole()
	local wnd = self.wnd:FindChild("Role")
	wnd:Show(#self.me.roles > 1)
	wnd:SetText("For: " .. capital(self.me.role) .. "  >")
end

function GearHelper:DrawRow(list, i, pick)
	local row = self:Load("GearHelperRow", list)
	row:SetAnchorOffsets(0, (i - 1) * ROW, 0, i * ROW)
	row:FindChild("What"):SetText("Put on: " .. name_of(pick.item))
	row:FindChild("Why"):SetText(pick.name.text .. ": " .. reason(pick.up, pick.old))
	row:FindChild("Wear"):SetData(pick)
	row:FindChild("Icon"):SetData(pick.item)
	row:FindChild("Icon"):SetSprite(call(pick.item, "GetIcon") or "")
end

function GearHelper:DrawComing(list, top, pick)
	local row = self:Load("GearHelperComing", list)
	row:SetAnchorOffsets(0, top, 0, top + ROW)
	local what, from = coming_text(pick)
	row:FindChild("What"):SetText(what)
	row:FindChild("Why"):SetText(capital(from))
	row:FindChild("Icon"):SetData(pick.item)
	row:FindChild("Icon"):SetSprite(call(pick.item, "GetIcon") or "")
end

function GearHelper:DrawHeading(list, top)
	local row = self:Load("GearHelperHeading", list)
	row:SetAnchorOffsets(0, top, 0, top + HEADING)
	row:FindChild("Heading"):SetText("Coming up")
end

local TABS = { { "upgrades", "Upgrades" }, { "sets", "Sets" } }

function GearHelper:Refresh()
	if not self.wnd or not self.best then return end
	if call(self.wnd, "IsValid") == false or call(self.wnd, "IsShown") == false then return self:OnClose() end
	local function part(name) return call(self.wnd, "FindChild", name) end
	local tab = self.tab or "upgrades"
	self:Text("Title", tab == "help" and "Gear Helper" or tab == "sets" and "Your sets" or tab == "backups" and "Backups"
		or "Best gear for " .. doing(self.me.role))
	self.drawing = true   -- in case SetCheck counts as a click
	pcall(function()
		for i, entry in ipairs(TABS) do
			local button = self.wnd:FindChild("Tab" .. i)
			button:Show(true)
			button:SetText(entry[2])
			button:SetData(entry[1])
			button:SetCheck(entry[1] == tab)
		end
	end)
	call(part("Help"), "Show", true)
	call(part("Backups"), "Show", tab == "sets" or tab == "backups")
	self:Text("Backups", tab == "backups" and "Back" or "Backups")
	if tab == "upgrades" then
		pcall(self.DrawRole, self)
	else
		call(part("Role"), "Show", false)
	end
	self.drawing = false
	for _, worn in pairs(self.worn) do
		if self.statusId and worn.id == self.statusId then self:Status("") end
	end

	local bottom = (tab == "sets" or tab == "backups") and SETS_BOTTOM or BOTTOM
	local top_edge = tab == "upgrades" and TOP or 116
	local list = part("Rows")
	call(list, "DestroyChildren")
	call(list, "DestroyAllPixies")
	call(list, "SetAnchorOffsets", EDGE, top_edge, -EDGE, -bottom)
	call(part("Status"), "SetAnchorOffsets", EDGE, -bottom, -EDGE, -bottom + 40)
	call(part("Empty"), "Show", tab == "upgrades")
	if tab ~= "sets" then
		for _, kind in ipairs(KINDS) do
			for _, name in ipairs(SET_CONTROLS[kind]) do call(part(name), "Show", false) end
		end
	end

	local height
	if tab == "help" then
		local ok, drawn = pcall(self.DrawHelp, self, list)
		height = ok and drawn or 300
	elseif tab == "sets" then
		height = self:DrawSets(list)
	elseif tab == "backups" then
		height = self:DrawBackups(list)
	else
		local picks = sorted(self.best)
		local shown = math.min(#picks, MAX_ROWS)
		self:Text("Empty", #picks == 0 and self:Nothing() or "")
		for i = 1, shown do pcall(self.DrawRow, self, list, i, picks[i]) end
		if #picks > shown and not self.statusId then self:Status((#picks - shown) .. " more after these.") end
		-- What's in the bags comes first: with many rows of that there's less room for this.
		height = math.max(shown, 1) * ROW
		local coming = self:Coming()
		local more = math.min(#coming, MAX_ROWS - math.max(shown, 1))
		if more > 0 and pcall(self.DrawHeading, self, list, height) then
			height = height + HEADING
			for i = 1, more do
				if pcall(self.DrawComing, self, list, height, coming[i]) then height = height + ROW end
			end
		end
	end
	pcall(function()
		local left, top, right = self.wnd:GetAnchorOffsets()
		local middle = (left + right) / 2
		self.wnd:SetAnchorOffsets(middle - WIDTH / 2, top, middle + WIDTH / 2, top + top_edge + bottom + height)
	end)
end

function GearHelper:OnClose()
	local wnd = self.wnd
	self.wnd, self.statusId = nil, nil
	self.sure, self.linking = nil, nil
	self:OnNameCancel()
	if wnd then call(wnd, "Destroy") end
end

function GearHelper:OnRole()
	local roles = self.me and self.me.roles
	if not roles then return end
	for i, role in ipairs(roles) do
		if role == self.me.role then self.role = roles[i % #roles + 1] break end
	end
	self.sure = nil
	if self:Scan() then
		self:Announce()
		self:Refresh()
	end
end

function GearHelper:OnRowTooltip(handler, control)
	local item = call(control, "GetData")
	if handler ~= control or not item then return end
	pcall(function()
		Tooltip.GetItemTooltipForm(self, control, item, { bPrimary = true, itemCompare = call(item, "GetEquippedItemForItemType") })
	end)
end

--------------------------------------------------------------------------------------------------
-- Putting an item on
--------------------------------------------------------------------------------------------------

-- The item's place for EquipBagItem, only if it's surely the same item. That counts from 1, nBagSlot from 0.
local function bag_index(pick)
	if type(pick.bag) ~= "number" or pick.id == nil or pick.place == nil then return nil end
	for _, index in ipairs({ pick.bag + 1, pick.bag }) do
		local item = ask("GameLib", "GetBagItem", index)
		if item and call(item, "GetItemId") == pick.id and call(item, "GetInventoryId") == pick.place then return index end
	end
	return nil
end

-- Right-click only surely puts it on when nothing else is open: with mail open it attaches the item, with costumes
-- open it unlocks the look, and at a shop it may sell it (that part is inside the game, not in its Lua).
function GearHelper:ByHand(pick)
	self:Status("Close shops and other windows, then right-click it in your bags: " .. name_of(pick.item), pick.id)
end

function GearHelper:OnWear(_, control)
	local pick = call(control, "GetData")
	if type(pick) ~= "table" then return end
	if in_combat() then return self:Status("You're in a fight. Try again after it.") end
	if self.wearing or self.swap then return self:Status("One at a time.", self.wearing and self.wearing.id) end
	if not game("GameLib", "EquipBagItem") or not game("GameLib", "GetBagItem") or pick.place == nil then return self:ByHand(pick) end
	local index = bag_index(pick)
	if not index then
		self.lastWear = "not found in the bag"
		self:Schedule()
		return self:Status("Your bags changed. Try again.")
	end
	pick.sets = self:WornSets()
	self.wearing, self.asked = pick, false
	self:Status("Putting it on...", pick.id)
	local ok, result = pcall(function() return GameLib.EquipBagItem(index) end)
	self.lastWear = "result " .. tostring(result) .. " for bag place " .. index
	local fine = game("GameLib", "CodeEnumEquipItemResult", "Ok") or 0
	if not ok or (result ~= nil and result ~= fine) then
		self.wearing = nil
		return self:ByHand(pick)
	end
	-- "Ok" doesn't mean it's on: look again in a moment.
	self.wearTimer = after(1.5, "OnWearCheck", self)
	if not self.wearTimer then
		self.wearing = nil
		if not self.asked then self:ByHand(pick) end
	end
end

-- The game's own yes/no window came up, for an item that binds to you.
function GearHelper:OnGameAsks()
	if not self.wearing then return end
	self.asked = true
	self:Status("The game asks if you're sure. Answer there.", self.wearing.id)
end

function GearHelper:OnWearCheck()
	local pick = self.wearing
	self.wearing, self.wearTimer = nil, nil
	if not pick then return end
	if not self:Scan() then return self:Schedule(2) end
	local worn = self.worn[pick.slot]
	local on = worn ~= nil and worn.id == pick.id
	self.lastWear = tostring(self.lastWear) .. (on and ", worn" or self.asked and ", the game asked" or ", not worn")
	if not on and not self.asked then self:ByHand(pick) end
	if on and pick.old then self:FollowUpgrade(pick.sets, pick.slot, pick.old.id, pick.item) end
	self:Refresh()
end

--------------------------------------------------------------------------------------------------
-- Sets, in two lists of their own: abilities (with an Action Set, and maybe the gear that goes with them) and gear
--------------------------------------------------------------------------------------------------

local MAX_SETS = 12     -- in each list
local NAME_LENGTH = 20

-- In the window when it's open, else in chat.
function GearHelper:Report(text)
	if self.wnd then self:Status(text) else say(text) end
end

local function pieces(n) return n .. (n == 1 and " piece" or " pieces") end

local function proper(text) return text:sub(1, 1):upper() .. text:sub(2) end

-- self.sets.abilities = { picked = 1, list = { { name, spec, skills = { { slot, id, tier } }, gear = a gear set's name, last } } }
-- self.sets.gear = { picked = 1, list = { { name, items = { { slot, id, name } } } } }
function GearHelper:Picked(kind)
	local group = self.sets[kind]
	if not group then return nil end
	return group.list[group.picked] or group.list[1], group
end

function GearHelper:Named(kind, name)
	local group = self.sets[kind]
	for i, set in ipairs(group and group.list or {}) do
		if set.name:lower() == tostring(name):lower() then return set, i end
	end
end

local function current_spec() return tonumber(ask("AbilityBook", "GetCurrentSpec")) end

-- What's worn now, as a set's list. nil = it can't be read.
function GearHelper:Worn()
	if not self:Scan() then return nil end
	local items = {}
	for slot, worn in pairs(self.worn) do
		if worn.id then items[#items + 1] = { slot = slot, id = worn.id, name = name_of(worn.item) } end
	end
	return items
end

-- The abilities of the Action Set in use: places 1 to 8 on the bar, 9 the gadget. 10 is the path's, left alone.
local BAR = 9

local function bar()
	local ids = ask("ActionSetLib", "GetCurrentActionSet")
	return type(ids) == "table" and ids or nil
end

-- { [ability] = the tier it's at }
local function tiers()
	local out = {}
	for _, tag in ipairs({ "Assault", "Support", "Utility" }) do
		local kind = game("Spell", "CodeEnumSpellTag", tag)
		for _, ability in pairs(kind ~= nil and ask("AbilityBook", "GetAbilitiesList", kind) or {}) do
			if type(ability) == "table" and ability.nId and ability.bIsActive then out[ability.nId] = ability.nCurrentTier end
		end
	end
	return out
end

local function skills_now()
	local ids = bar()
	if not ids then return nil end
	local at, out = tiers(), {}
	for slot = 1, BAR do
		local id = tonumber(ids[slot]) or 0
		if id ~= 0 then out[#out + 1] = { slot = slot, id = id, tier = at[id] } end
	end
	return #out > 0 and out or nil
end

-- Puts a set's abilities on the Action Set in use. "same", "changed" or "failed".
local function load_skills(skills)
	local ids = bar()
	if not ids or not game("ActionSetLib", "RequestActionSetChanges") then return "failed" end
	local want, at, same = { 0, 0, 0, 0, 0, 0, 0, 0, 0, ids[10] or 0, 0, 0 }, tiers(), true
	for _, skill in ipairs(skills) do
		want[skill.slot] = skill.id
		if skill.tier and at[skill.id] ~= skill.tier then same = false end
	end
	for slot = 1, BAR do
		if (ids[slot] or 0) ~= want[slot] then same = false end
	end
	if same then return "same" end
	local ok, result = pcall(function()
		AbilityBook.ClearCachedLASUpdates()
		-- What's on the bar gives its points back first, as taking it off by hand does.
		for slot = 1, BAR do
			if (ids[slot] or 0) ~= 0 and at[ids[slot]] then AbilityBook.UpdateSpellTier(ids[slot], 1) end
		end
		for _, skill in ipairs(skills) do
			if skill.tier then AbilityBook.UpdateSpellTier(skill.id, skill.tier) end
		end
		return ActionSetLib.RequestActionSetChanges(want)
	end)
	local fine = game("ActionSetLib", "CodeEnumLimitedActionSetResult", "Ok")
	if ok and type(result) == "table" and result.eResult == fine then return "changed" end
	pcall(function() AbilityBook.ClearCachedLASUpdates() end)
	return "failed"
end

-- Several ability sets can be for one Action Set: switching by hand puts on the gear of the one saved or worn last.
function GearHelper:Used(set)
	for _, other in ipairs(self.sets.abilities and self.sets.abilities.list or {}) do
		if other.spec == set.spec then other.last = nil end
	end
	set.last = true
end

-- A new set under this name, or with no name: what you have now goes over the picked one.
function GearHelper:SaveSet(kind, name)
	local set, group = self:Picked(kind)
	local fresh = name or not set
	if fresh and group and #group.list >= MAX_SETS then return self:Report("That's " .. MAX_SETS .. ". Delete one first.") end
	local what, has
	if kind == "gear" then
		what = self:Worn()
		if not what then return self:Report("Your gear isn't loaded yet. Try again in a moment.") end
		if #what == 0 then return self:Report("You're not wearing anything to save.") end
		has = pieces(#what)
	else
		what = skills_now()
		if not what or not current_spec() then return self:Report("No abilities on your bar to save.") end
		has = #what .. (#what == 1 and " ability" or " abilities")
	end
	self:Backup(not fresh)
	if fresh then
		group = group or { picked = 1, list = {} }
		set = { name = name or proper(kind) }
		group.list[#group.list + 1] = set
		group.picked, self.sets[kind] = #group.list, group
	end
	if kind == "gear" then
		set.items = what
	else
		set.skills, set.spec = what, current_spec()
		self:Used(set)
	end
	self.sure = nil
	self:Refresh()
	self:Report("Saved " .. set.name .. ": " .. has .. ".")
end

function GearHelper:DeleteSet(kind)
	local set, group = self:Picked(kind)
	if not set then return end
	self:Backup(true)
	for i, other in ipairs(group.list) do
		if other == set then table.remove(group.list, i) break end
	end
	group.picked, self.linking = 1, nil
	if #group.list == 0 then self.sets[kind] = nil end
	if kind == "gear" then
		for _, build in ipairs(self.sets.abilities and self.sets.abilities.list or {}) do
			if build.gear == set.name then build.gear = nil end
		end
	end
	self:Refresh()
	self:Report("Deleted " .. set.name .. ".")
end

function GearHelper:Busy()
	if in_combat() then self:Report("You're in a fight. Try again after it.") return true end
	if self.wearing or self.swap then self:Report("One at a time.") return true end
	return false
end

-- A gear set's pieces, one after another. changed: the abilities were just swapped too.
function GearHelper:PutOn(set, name, problem, changed)
	if not self:Scan() then return self:Report("Your gear isn't loaded yet. Try again in a moment.") end
	if not game("GameLib", "EquipBagItem") or not game("GameLib", "GetBagItem") then
		return self:Report("The game won't let add-ons put gear on.")
	end
	self.swap = { set = name, todo = {}, done = 0, missed = {}, problem = problem }
	for _, piece in ipairs(set.items) do
		local worn = self.worn[piece.slot]
		if not worn or worn.id ~= piece.id then self.swap.todo[#self.swap.todo + 1] = piece end
	end
	if #self.swap.todo == 0 then
		self.swap = nil
		return self:Report((changed and "Wearing " or "You're already wearing ") .. name .. "." .. (problem and " " .. problem or ""))
	end
	self:Report("Putting on " .. name .. "...")
	self:NextPiece()
end

function GearHelper:WearGear(set)
	set = set or self:Picked("gear")
	if not set then return self:Report("No gear set saved yet.") end
	if self:Busy() then return end
	self:PutOn(set, set.name)
end

function GearHelper:WearAbilities(build)
	build = build or self:Picked("abilities")
	if not build then return self:Report("No abilities saved yet.") end
	if self:Busy() then return end
	if not build.spec then return self:Report("Press Update to save these again first.") end
	-- Their Action Set first: the game then says it changed, and the rest goes on from there.
	if build.spec ~= current_spec() then
		if game("AbilityBook", "SetCurrentSpec") and pcall(function() AbilityBook.SetCurrentSpec(build.spec) end) then
			self.wanted = build
			return self:Report("Switching to Action Set " .. build.spec .. "...")
		end
		return self:Report("Switch to Action Set " .. build.spec .. " first.")   -- never over another one
	end
	self:Used(build)
	local result = load_skills(build.skills)
	local problem = result == "failed" and "The game didn't take the abilities." or nil
	local gear = build.gear and self:Named("gear", build.gear)
	if gear then return self:PutOn(gear, build.name, problem, result == "changed") end
	self:Report(problem or (result == "changed" and "Wearing " or "You're already wearing ") .. build.name .. ".")
end

-- One piece at a time: the next one goes when this one is seen to be on.
function GearHelper:NextPiece()
	local swap = self.swap
	if not swap then return end
	while true do
		local piece = not in_combat() and table.remove(swap.todo, 1)
		if not piece then return self:EndSwap() end
		local unit, entry = player(), nil
		for _, candidate in each(call(unit, "GetInventoryItems")) do
			local item = type(candidate) == "table" and candidate.itemInBag or nil
			if item and call(item, "GetItemId") == piece.id then entry = candidate break end
		end
		local index = entry and bag_index({ bag = entry.nBagSlot, id = piece.id, place = call(entry.itemInBag, "GetInventoryId") })
		if index then
			local ok, result = pcall(function() return GameLib.EquipBagItem(index) end)
			self.lastWear = "set: result " .. tostring(result) .. " for bag place " .. index
			if ok and (result == nil or result == (game("GameLib", "CodeEnumEquipItemResult", "Ok") or 0)) then
				swap.piece, swap.looks = piece, 0
				self.swapTimer = after(0.5, "OnSwapCheck", self)
				if self.swapTimer then return end
				swap.todo = {}   -- without timers, one piece for each press
				swap.done = swap.done + 1
				return self:EndSwap()
			end
		end
		swap.missed[#swap.missed + 1] = piece.name
	end
end

function GearHelper:OnSwapCheck()
	local swap = self.swap
	self.swapTimer = nil
	if not swap or not swap.piece then return end
	self:Scan()
	local worn = self.worn and self.worn[swap.piece.slot]
	if worn and worn.id == swap.piece.id then
		swap.done = swap.done + 1
	elseif swap.looks < 2 then   -- the game can take a moment
		swap.looks = swap.looks + 1
		self.swapTimer = after(1, "OnSwapCheck", self)
		if self.swapTimer then return end
	else
		swap.missed[#swap.missed + 1] = swap.piece.name
	end
	swap.piece = nil
	self:NextPiece()
end

function GearHelper:EndSwap()
	local swap = self.swap
	self.swap = nil
	local text
	if #swap.todo > 0 then
		text = "Stopped for the fight. Press it again after."
	elseif #swap.missed > 0 then
		text = "Couldn't put on: " .. table.concat(swap.missed, ", ")
	else
		text = "Wearing " .. swap.set .. "."
	end
	if swap.problem then text = text .. " " .. swap.problem end
	if self:Scan() then self:Refresh() end
	self:Report(text)
end

-- The gear sets you have all of on right now.
function GearHelper:WornSets()
	local out = {}
	for _, set in ipairs(self.sets.gear and self.sets.gear.list or {}) do
		local all = true
		for _, piece in ipairs(set.items) do
			local worn = self.worn[piece.slot]
			if not worn or worn.id ~= piece.id then all = false break end
		end
		if all then out[#out + 1] = set end
	end
	return out
end

-- An upgrade put on from the window takes the old piece's place in the sets you were wearing.
function GearHelper:FollowUpgrade(sets, slot, old, item)
	for _, set in ipairs(sets or {}) do
		for _, piece in ipairs(set.items) do
			if piece.slot == slot and piece.id == old then
				piece.id, piece.name = call(item, "GetItemId"), name_of(item)
			end
		end
	end
end

function GearHelper:OnSpecChanged(_, problem)
	local fine = game("AbilityBook", "CodeEnumSpecError", "Ok")
	if problem ~= nil and fine ~= nil and problem ~= fine then
		self.wanted = nil
		return self:Report("The game didn't switch the Action Set. Try again in a moment.")
	end
	-- The game needs a moment after the switch.
	self.specTimer = after(1, "OnSpecSwap", self)
end

function GearHelper:OnSpecSwap()
	self.specTimer = nil
	local spec, wanted = current_spec(), self.wanted
	self.wanted = nil
	if not spec then return end
	if wanted and wanted.spec == spec then return self:WearAbilities(wanted) end
	local found, index
	for i, build in ipairs(self.sets.abilities and self.sets.abilities.list or {}) do
		if build.spec == spec and (not found or build.last) then found, index = build, i end
	end
	if found then self.sets.abilities.picked = index end
	self:Refresh()
	local gear = found and found.gear and self:Named("gear", found.gear)
	if gear and not self:Busy() then self:PutOn(gear, gear.name) end
end

local function color(value)
	if ApolloColor then return ApolloColor.new(value) end
	return value
end

-- A dot's middle: beside the abilities or the gear in this row.
local function dot_at(kind, i)
	local left = kind == "abilities" and ABILITY_DOT or GEAR_LEFT
	return left + DOT / 2, HEADING + (i - 1) * SET_ROW + SET_ROW / 2
end

-- lit: the colour inside it, or nothing.
function GearHelper:DrawDot(list, kind, i, lit)
	local dot = self:Load("GearHelperDot", list)
	local x, y = dot_at(kind, i)
	dot:SetAnchorOffsets(x - DOT / 2, y - DOT / 2, x + DOT / 2, y + DOT / 2)
	dot:SetData({ kind = kind, i = i })
	local mark = dot:FindChild("Mark")
	mark:SetBGColor(color(lit or UNLINKED))
end

-- The sets tab: abilities on the left, gear on the right, and a line from each ability set to its gear.
function GearHelper:DrawSets(list)
	local function part(name) return call(self.wnd, "FindChild", name) end
	local longest = 0
	self.drawing = true   -- in case SetCheck counts as a click
	pcall(function()
		for _, kind in ipairs(KINDS) do
			local set, group = self:Picked(kind)
			for _, name in ipairs(SET_CONTROLS[kind]) do call(part(name), "Show", set ~= nil) end
			self:Text("Delete" .. proper(kind), set and self.sure == set and "Sure?" or "Delete")
			local abilities = kind == "abilities"
			local left = abilities and 0 or GEAR_LEFT + DOT + 4
			local right = abilities and NAME_WIDTH or GEAR_RIGHT
			local heading = self:Load("GearHelperHeading", list)
			heading:SetAnchorOffsets(left, 0, right - GEAR_RIGHT, HEADING)
			local count = group and #group.list or 0
			heading:FindChild("Heading"):SetText(proper(kind) .. "  " .. count .. "/" .. MAX_SETS)
			for i = 1, math.min(count + 1, MAX_SETS) do
				local other, top = group and group.list[i], HEADING + (i - 1) * SET_ROW
				local row = self:Load("GearHelperSetRow", list)
				row:SetAnchorOffsets(left, top, right, top + SET_ROW)
				row:SetText(not other and "+ New..." or other.name .. (other.spec and "  (AS " .. other.spec .. ")" or ""))
				row:SetData({ kind = kind, i = other and i or "new" })
				row:SetCheck(other ~= nil and other == set)
				if other then
					local lit = not abilities and COLORS[i] or nil
					if abilities then
						local _, at = self:Named("gear", other.gear)
						if other == self.linking then lit = "ffffffff" elseif at then lit = COLORS[at] end
						if at then
							local x1, y1 = dot_at("abilities", i)
							local x2, y2 = dot_at("gear", at)
							list:AddPixie({ bLine = true, fWidth = 3, cr = color(COLORS[at]),
								loc = { fPoints = { 0, 0, 0, 0 }, nOffsets = { x1 + DOT / 2, y1, x2 - DOT / 2, y2 } } })
						end
					end
					self:DrawDot(list, kind, i, lit)
				end
				longest = math.max(longest, i)
			end
		end
	end)
	self.drawing = false
	return HEADING + longest * SET_ROW
end

function GearHelper:OnChooseSet(_, control)
	local choice = call(control, "GetData")
	if self.drawing or type(choice) ~= "table" then return end
	self.sure = nil
	if choice.i == "new" then
		self:Refresh()
		return self:OpenName(choice.kind)
	end
	if self.sets[choice.kind] then self.sets[choice.kind].picked = choice.i end
	self:Refresh()
	local set = self:Picked(choice.kind)
	if set then self:Status("Press Wear to switch to " .. set.name .. ".") end
end

-- Linking: the dot beside an ability set, then the dot beside a gear set. The same two again unlinks them.
function GearHelper:OnDot(_, control)
	local data = call(control, "GetData")
	if type(data) ~= "table" then return end
	local group = self.sets[data.kind]
	local set = group and group.list[data.i]
	if not set then return end
	self.sure = nil
	if data.kind == "abilities" then
		self.linking = self.linking ~= set and set or nil
		group.picked = data.i
		self:Refresh()
		return self:Status(self.linking and "Now click the dot beside a gear set." or "")
	end
	local build = self.linking
	if not build then return self:Status("Click the dot beside abilities first.") end
	self.linking = nil
	self:Backup()
	build.gear = build.gear ~= set.name and set.name or nil
	self:Refresh()
	self:Status(build.gear and build.name .. " goes with " .. build.gear .. "." or build.name .. " leaves your gear alone.")
end

-- Backups ----------------------------------------------------------------------------------------

local function copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = copy(v) end
	return out
end

-- What's saved, as text, to tell two copies apart. Which row was clicked or worn last doesn't count.
local function print_of(value)
	if type(value) ~= "table" then return tostring(value) end
	local keys = {}
	for k in pairs(value) do
		if k ~= "picked" and k ~= "last" then keys[#keys + 1] = k end
	end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for i, k in ipairs(keys) do keys[i] = tostring(k) .. "=" .. print_of(value[k]) end
	return "{" .. table.concat(keys, ",") .. "}"
end

local function when(at) return (os.date("%a %I:%M %p", at):gsub(" 0", " ")) end

local function count(sets, kind) return sets[kind] and #sets[kind].list or 0 end

-- Old ones go after 28 hours. The newest always stays, however long you were away.
function GearHelper:Prune()
	local now, extra = os.time(), 0
	for i = #self.backups, 1, -1 do
		local one = self.backups[i]
		if one.extra then extra = extra + 1 end
		if i < #self.backups and (now - one.at > BACKUP_KEEP or one.extra and extra > BACKUP_EXTRA) then
			table.remove(self.backups, i)
		end
	end
end

-- A copy of the sets, if they changed: at most one an hour, or right now before something is overwritten (now).
function GearHelper:Backup(now)
	self:Prune()
	if count(self.sets, "abilities") + count(self.sets, "gear") == 0 then return end
	local time, newest = os.time(), self.backups[#self.backups]
	if newest and print_of(newest.sets) == print_of(self.sets) then return end
	if not now then
		for i = #self.backups, 1, -1 do
			if not self.backups[i].extra then
				if time - self.backups[i].at < BACKUP_EVERY then return end
				break
			end
		end
	end
	self.backups[#self.backups + 1] = { at = time, sets = copy(self.sets), extra = now or nil }
	self:Prune()
end

function GearHelper:OnBackupTimer()
	self:Backup()
	self.backupTimer = after(300, "OnBackupTimer", self)   -- looks often, copies at most hourly
end

-- Newest first, down and then across.
function GearHelper:DrawBackups(list)
	self:Backup()
	local total = #self.backups
	for n = 1, math.min(total, BACKUP_DOWN * 3) do
		local i = total - n + 1
		local one = self.backups[i]
		local across, down = math.floor((n - 1) / BACKUP_DOWN), (n - 1) % BACKUP_DOWN
		local row = self:Load("GearHelperBackupRow", list)
		row:SetAnchorOffsets(across * (BACKUP_WIDTH + 2), down * SET_ROW, across * (BACKUP_WIDTH + 2) + BACKUP_WIDTH, (down + 1) * SET_ROW)
		row:SetText(when(one.at) .. "   " .. count(one.sets, "abilities") .. " + " .. count(one.sets, "gear"))
		row:SetData(i)
	end
	if not self.statusId and not self.sure then
		self:Status(total == 0 and "No backups yet. Save a set first." or "Abilities + gear sets in each. Press one to bring it back.")
	end
	return math.max(math.min(total, BACKUP_DOWN), 1) * SET_ROW
end

function GearHelper:OnBackups()
	self:ShowTab(self.tab == "backups" and "sets" or "backups")
end

-- Asks first, and keeps a copy of what you have now, so it can be undone from the same list.
function GearHelper:OnBackup(_, control)
	local one = self.backups[call(control, "GetData") or 0]
	if not one then return end
	if self.sure ~= one then
		self.sure = one
		local names = {}
		for _, kind in ipairs(KINDS) do
			for _, set in ipairs(one.sets[kind] and one.sets[kind].list or {}) do names[#names + 1] = set.name end
		end
		return self:Status("Press again to bring back: " .. table.concat(names, ", "))
	end
	self.sure = nil
	self:Backup(true)
	self.sets, self.linking = copy(one.sets), nil
	self:ShowTab("sets")
	self:Status("Your sets are back as they were " .. when(one.at) .. ".")
end

function GearHelper:OpenName(kind)
	self:OnNameCancel()
	local ok = pcall(function()
		self.nameWnd = self:Load("GearHelperName", nil)
		self.nameKind = kind
		self.nameWnd:FindChild("Words"):SetText(kind == "gear" and "A name for this gear set. It saves what you're wearing now."
			or "A name for these abilities. It saves your Action Set as it is now.")
		self.nameWnd:Show(true)
		call(self.nameWnd:FindChild("Input"), "SetFocus")
	end)
	if not ok then
		self:OnNameCancel()
		self:SaveSet(kind)   -- better a set with a plain name than none
	end
end

function GearHelper:OnNameSave()
	local wnd, kind = self.nameWnd, self.nameKind
	if not wnd then return end
	local name = tostring(call(wnd:FindChild("Input"), "GetText") or ""):gsub("%c", ""):match("^%s*(.-)%s*$"):sub(1, NAME_LENGTH)
	local problem = name == "" and "Type a name first." or self:Named(kind, name) and "That name is taken."
	if problem then return call(wnd:FindChild("Words"), "SetText", problem) end
	self:OnNameCancel()
	self:SaveSet(kind, name)
end

function GearHelper:OnNameCancel()
	local wnd = self.nameWnd
	self.nameWnd = nil
	if wnd then call(wnd, "Destroy") end
end

function GearHelper:OnTab(_, control)
	local tab = call(control, "GetData")
	if tab and not self.drawing then self:ShowTab(tab) end
end

-- Gives the height.
function GearHelper:DrawHelp(list)
	local top = 0
	for _, part in ipairs(HELP) do
		if part == "-" then
			local rule = self:Load("GearHelperRule", list)
			rule:SetAnchorOffsets(0, top + HELP_RULE / 2, 0, top + HELP_RULE / 2 + 1)
			top = top + HELP_RULE
		elseif not part[2] then
			local row = self:Load("GearHelperHeading", list)
			row:SetAnchorOffsets(0, top - 6, 0, top + HELP_HEAD - 6)
			row:FindChild("Heading"):SetText(part[1]:upper())
			top = top + HELP_HEAD
		else
			local row = self:Load("GearHelperLine", list)
			row:SetAnchorOffsets(0, top, 0, top + HELP_STEP)
			row:FindChild("Key"):SetText(part[1])
			row:FindChild("Line"):SetText(part[2])
			top = top + HELP_STEP
		end
	end
	return top
end

-- The ? in the corner: the help, and back again.
function GearHelper:OnHelp()
	if self.tab == "help" then return self:ShowTab(self.before or "upgrades") end
	self.before = self.tab or "upgrades"
	self:ShowTab("help")
end

function GearHelper:ShowTab(tab)
	self.tab, self.sure, self.statusId, self.linking = tab, nil, nil, nil
	self:Text("Status", "")
	if self:Scan() then
		self:Announce(true)
		self:Refresh()
	end
end

function GearHelper:OnWearAbilities() self.sure = nil self:WearAbilities() end
function GearHelper:OnUpdateAbilities() self.sure = nil self:SaveSet("abilities") end
function GearHelper:OnWearGear() self.sure = nil self:WearGear() end
function GearHelper:OnUpdateGear() self.sure = nil self:SaveSet("gear") end

-- Delete asks first.
function GearHelper:AskDelete(kind)
	local set = self:Picked(kind)
	if not set then return end
	if self.sure ~= set then
		self.sure = set
		return self:Refresh()
	end
	self.sure = nil
	self:DeleteSet(kind)
end

function GearHelper:OnDeleteAbilities() self:AskDelete("abilities") end
function GearHelper:OnDeleteGear() self:AskDelete("gear") end

--------------------------------------------------------------------------------------------------
-- Quest rewards
--------------------------------------------------------------------------------------------------

function GearHelper:OnDialog(state, quest)
	self.rewardQuest = nil
	if quest == nil or state == nil or state ~= game("DialogSys", "DialogState_QuestComplete") then return end
	self.rewardQuest = quest
	-- The game's window has to draw its list first.
	self.rewardTimer = after(0.1, "OnReward", self)
	if not self.rewardTimer then self:OnReward() end
end

function GearHelper:OnDialogClose() self.rewardQuest, self.rewardSaid = nil, nil end

local function sell_price(item) return tonumber(call(call(item, "GetSellPrice"), "GetAmount")) or 0 end

function GearHelper:OnReward()
	local quest = self.rewardQuest
	self.rewardQuest = nil
	local data = call(quest, "GetRewardData")
	local kind, choices = game("Quest", "Quest2RewardType_Item"), {}
	for _, reward in each(type(data) == "table" and data.arRewardChoices) do
		if type(reward) == "table" and reward.itemReward and reward.eType == kind then choices[#choices + 1] = reward end
	end
	if #choices < 2 or not self:Scan() then return end   -- nothing to choose

	local me, names, best, richest, unsure = self.me, slot_names(), nil, nil, self.unread
	for _, reward in ipairs(choices) do
		local item = reward.itemReward
		local slot = call(item, "GetSlot")
		if slot ~= nil and names[slot] and call(item, "IsEquippable") and call(item, "CanEquip") then
			local up, read = self:Gain(item, slot, names[slot])
			if not read then unsure = true end
			if up and (not best or up.gain > best.up.gain) then best = { item = item, id = reward.idReward, up = up } end
		end
		local price = sell_price(item)
		if price > 0 and (not richest or price > richest.price) then richest = { item = item, price = price } end
	end

	local text
	if best then
		text = string.format("Best reward for %s: %s (%s)", doing(me.role), name_of(best.item), short(best.up))
	else
		text = unsure and "Can't compare these rewards." or "No reward is clearly better than your gear."
		if richest then text = text .. " Sells for the most: " .. name_of(richest.item) end
	end
	if text ~= self.rewardSaid then say(text) end   -- the window can redraw
	self.rewardSaid = text
	if best then self:MarkReward(best.id) end
end

-- Draws an arrow on the best reward in the game's own window. Only draws: it never presses anything.
function GearHelper:MarkReward(id)
	self.lastMark = "not found"
	local ok, problem = pcall(function()
		local list = Apollo.GetAddon("Dialog").wndPlayer:FindChild("ResponseItemContainer")
		for _, row in ipairs(list:GetChildren()) do
			local wnd = row:FindChild("ResponseItemBtn")
			if wnd and id ~= nil and call(call(wnd, "GetData"), "GetRewardId") == id then
				wnd:AddPixie({ strSprite = "CRB_Basekit:kitIcon_Holo_UpArrow", cr = "white",
					loc = { fPoints = { 1, 0.5, 1, 0.5 }, nOffsets = { -40, -14, -12, 14 } } })
				self.lastMark = "drawn"
			end
		end
	end)
	if not ok then self.lastMark = "failed: " .. tostring(problem) end
end

--------------------------------------------------------------------------------------------------
-- The line in item tooltips
--------------------------------------------------------------------------------------------------

function GearHelper:TooltipLine(item)
	if not item or not call(item, "IsEquippable") or not call(item, "CanEquip") then return nil end
	local slot = call(item, "GetSlot")
	local name = slot ~= nil and slot_names()[slot]
	-- Wait for the first look at the gear: before that, "nothing worn there" can't be trusted.
	if not name or not self.ready then return nil end
	local worn = call(item, "GetEquippedItemForItemType") or self.worn[slot] and self.worn[slot].item
	if worn and call(worn, "GetItemId") == call(item, "GetItemId")
		and call(worn, "GetInventoryId") == call(item, "GetInventoryId") then return nil end   -- this is the worn one
	local me, text = self:Player(), nil
	local strike = strike_without(me, worn and self:Stats(worn))
	local new = self:Weigh(item, me, strike)
	if not new then return nil end
	if not worn then
		text = "You wear nothing there now"
	else
		local old = self:Weigh(worn, me, strike)
		local kind, percent = compare(new, old, me, name.weapon)
		if kind == "better" then
			text = (percent and percent < 100 and round(percent) .. "% better for " or "Much better for ") .. doing(me.role)
		elseif kind == "worse" then text = "Worse for " .. doing(me.role)
		elseif kind == "higher" then text = "Higher level than yours"
		elseif kind == "lower" then text = "Lower level than yours"
		elseif kind == "same" and (RANDOM_STATS_COUNT or not (new.random or old.random)) then
			text = "About the same for " .. doing(me.role)
		end
	end
	if not text then return nil end
	return '<P Font="CRB_InterfaceMedium" TextColor="UI_TextHoloTitle">Gear Helper: ' .. text .. "</P>"
end

-- The game's tooltip function is wrapped: it gets our line as extra text, and its answer goes back unchanged.
-- The game sets that function a while after loading, over ours if we were first, so this keeps looking.
function GearHelper:OnHookTooltips()
	local current = game("Tooltip", "GetItemTooltipForm")
	-- The limit: another add-on that also puts its own back must not end in an endless chain.
	if current and current ~= self.hook and self.hooks < 10 then
		local function wrap(caller, wnd, item, flags, ...)
			-- Two of our wraps in one chain: only the outer one adds the line.
			if self.inTooltip then return current(caller, wnd, item, flags, ...) end
			self.tips.calls = self.tips.calls + 1
			local ok, more = pcall(function()
				-- Not while making or changing an item: its numbers aren't final. Nor in the costume list (bSimple).
				if type(flags) ~= "table" or flags.bSimple or flags.itemModData or flags.tGlyphData or flags.arGlyphIds then return nil end
				local line = self:TooltipLine(item)
				if not line then return nil end
				local copy = {}
				for key, value in pairs(flags) do copy[key] = value end
				copy.strAppend = (copy.strAppend or "") .. line
				self.tips.lines = self.tips.lines + 1
				return copy
			end)
			if not ok then self.tips.problem = tostring(more) end
			self.inTooltip = true
			local function done(fine, ...)
				self.inTooltip = false
				if not fine then error((...), 0) end
				return ...
			end
			return done(pcall(current, caller, wnd, item, ok and more or flags, ...))
		end
		if pcall(function() Tooltip.GetItemTooltipForm = wrap end) then self.hook, self.hooks, self.hooked = wrap, self.hooks + 1, true end
	end
	self.hookTimer = after(self.hooked and 5 or 1, "OnHookTooltips", self)
end

--------------------------------------------------------------------------------------------------
-- /gearhelper debug: the raw facts, to paste to whoever works on this add-on. No character or account names.
--------------------------------------------------------------------------------------------------

-- Power, health and shield first: a copy before and one after putting an item on show what it really does.
local SHOWN = { "GetAssaultPower", "GetSupportPower", "GetMaxHealth", "GetShieldCapacityMax", "GetEffectiveItemLevel",
	"GetStrikethroughChance", "GetCritChance", "GetCritSeverity", "GetMultiHitChance", "GetMultiHitAmount",
	"GetVigor", "GetTenacity", "GetArmorPierce", "GetPhysicalMitigation", "GetTechMitigation", "GetMagicMitigation",
	"GetToughness", "GetGlanceAmount", "GetGlanceChance", "GetCriticalMitigation", "GetDeflectChance", "GetDeflectCritChance",
	"GetLifesteal", "GetFocusRegenInCombat", "GetIntensity", "GetHope" }

local NEEDED = { { "GameLib", "GetBagItem" }, { "GameLib", "EquipBagItem" }, { "GameLib", "CodeEnumEquippedItems" },
	{ "GameLib", "GetCurrentClassInnateAbilityIndex" }, { "Item", "GetDetailedInfo" }, { "Item", "GetDataFromId" },
	{ "Unit", "CodeEnumProperties" }, { "ApolloTimer", "Create" }, { "Tooltip", "GetItemTooltipForm" },
	{ "DialogSys", "DialogState_QuestComplete" }, { "Quest", "Quest2RewardType_Item" },
	{ "AbilityBook", "GetCurrentSpec" }, { "AbilityBook", "SetCurrentSpec" }, { "AbilityBook", "GetAbilitiesList" },
	{ "AbilityBook", "UpdateSpellTier" }, { "ActionSetLib", "GetCurrentActionSet" }, { "ActionSetLib", "RequestActionSetChanges" },
	{ "QuestLib", "GetAllEpisodes" }, { "GameLib", "GetCurrentZoneId" }, { "GameLib", "IsZoneInZone" },
	{ "Unit", "CodeEnumFaction" }, { "Apollo", "GetString" } }

local function stats_text(list, fixed)
	local out = {}
	for _, stat in each(list) do
		out[#out + 1] = string.format("%s %s=%s%s", tostring(stat.eProperty),
			tostring(ask("Item", "GetPropertyName", stat.eProperty) or "?"), tostring(stat.nValue),
			fixed and not fixed[stat.eProperty] and " RANDOM" or "")
	end
	return #out > 0 and table.concat(out, ", ") or "none"
end

function GearHelper:DebugItem(out, where, item, players)
	local function add(...) out[#out + 1] = string.format(...) end
	local info, id = info_of(item), call(item, "GetItemId")
	add("%s: %s | id %s | slot %s | place %s | can wear %s", where, name_of(item), tostring(id),
		tostring(call(item, "GetSlot")), tostring(call(item, "GetInventoryId")), tostring(call(item, "CanEquip")))
	if not info then return add("  no details") end
	local scores, base = {}, info_of(ask("Item", "GetDataFromId", id))
	for _, me in ipairs(players) do
		local worth = self:Weigh(item, me, 0)
		scores[#scores + 1] = string.format("%s %.1f, with runes %.1f", me.role, worth.score, worth.full)
	end
	add("  level %s/%s | quality %s | %s", tostring(info.nItemLevel), tostring(info.nEffectiveLevel), tostring(info.eQuality),
		table.concat(scores, " | "))
	add("  main: %s", stats_text(info.arInnateProperties))
	add("  other: %s", stats_text(info.arBudgetBasedProperties, self:Fixed(id)))
	add("  random: %s not rolled yet, this kind has %s, always has: %s", tostring(unrolled(info)),
		base and tostring(unrolled(base)) or "?", base and stats_text(base.arBudgetBasedProperties) or "?")
	for i, slot in each(type(info.tRunes) == "table" and info.tRunes.arRuneSlots) do
		add("  rune %d: %s, off %s, %s", i, slot.itemRune and "filled" or "empty", tostring(slot.bDisabled), stats_text(slot.arProperties))
	end
	for _, spell in each(info.arSpells) do add("  effect: %s", tostring(spell.strName)) end
	if type(info.tBind) == "table" then add("  binds when worn %s, bound %s", tostring(info.tBind.bOnEquip), tostring(info.tBind.bSoulbound)) end
end

function GearHelper:DebugText()
	local me, players = self:Player(), {}
	local unit, out = me.unit, { "Gear Helper " .. VERSION }
	local function add(...) out[#out + 1] = string.format(...) end
	for _, role in ipairs(me.roles) do players[#players + 1] = self:Player(role) end
	add("class %s (%s) | level %s, effective %s | stance %s | role %s, chosen %s", tostring(me.class),
		tostring(call(unit, "GetClassId")), tostring(call(unit, "GetLevel")), tostring(call(unit, "GetEffectiveLevel")),
		tostring(ask("GameLib", "GetCurrentClassInnateAbilityIndex")), me.role, tostring(self.role))
	add("strikethrough %s, enough %s | random stats count: %s", tostring(me.strikeNow), tostring(me.strikeEnough), tostring(RANDOM_STATS_COUNT))
	add("tooltip hook %s, put in %d times, called %d, lines %d, problem %s | last put on: %s | last reward mark: %s", tostring(self.hooked), self.hooks, self.tips.calls, self.tips.lines, tostring(self.tips.problem), tostring(self.lastWear), tostring(self.lastMark))
	for _, path in ipairs(NEEDED) do
		if game(path[1], path[2]) == nil then add("missing: %s.%s", path[1], path[2]) end
	end

	add("-- coming up")
	self:Scan()
	local coming, why = self:Coming()
	add("%s", why)
	for _, pick in ipairs(coming) do add("quest %d, item %s: %s, %s", pick.quest, tostring(call(pick.item, "GetItemId")), coming_text(pick)) end

	add("-- stats shown")
	for _, method in ipairs(SHOWN) do
		local value = call(unit, method)
		if type(value) == "table" then value = tostring(value.nAmount) .. " state " .. tostring(value.eDRState) end
		add("%s %s", method:sub(4), tostring(value))
	end
	add("-- raw stats (0 left out)")
	local stats = {}
	pcall(function()
		for name, number in pairs(Unit.CodeEnumProperties) do
			local value = call(unit, "GetUnitProperty", number)
			value = type(value) == "table" and tonumber(value.fValue)
			if value and value ~= 0 then stats[#stats + 1] = string.format("%s %s %s", tostring(name), tostring(number), tostring(value)) end
		end
	end)
	table.sort(stats)
	for _, line in ipairs(stats) do out[#out + 1] = line end

	add("-- worn")
	for _, item in each(call(unit, "GetEquippedItems")) do self:DebugItem(out, "worn", item, players) end
	add("-- in bags")
	for _, entry in each(call(unit, "GetInventoryItems")) do
		local item = type(entry) == "table" and entry.itemInBag or nil
		if item and call(item, "IsEquippable") then
			self:DebugItem(out, "bag " .. tostring(entry.nBagSlot), item, players)
			local worn = call(item, "GetEquippedItemForItemType")
			out[#out + 1] = "  goes in place of: " .. (worn and name_of(worn) or "nothing")
		end
	end
	return table.concat(out, "\n") .. "\n", #out
end

function GearHelper:OpenDebug()
	self:OnCloseCopy()
	local ok = pcall(function()
		local text, count = self:DebugText()
		self.copyWnd = self:Load("GearHelperCopy", nil)
		self.copyWnd:FindChild("Words"):SetText(count .. " lines about your gear, without your name. Press Copy, then paste them.")
		self.copyWnd:FindChild("Copy"):SetActionData(GameLib.CodeEnumConfirmButtonType.CopyToClipboard, text)
		self.copyWnd:Show(true)
	end)
	if not ok then
		self:OnCloseCopy()
		say("couldn't open the copy window.")
	end
end

function GearHelper:OnCloseCopy()
	local wnd = self.copyWnd
	self.copyWnd = nil
	if wnd then call(wnd, "Destroy") end
end

--------------------------------------------------------------------------------------------------
-- Starting, commands, saving
--------------------------------------------------------------------------------------------------

function GearHelper:new()
	return setmetatable({ sets = {}, backups = {}, known = {}, fixed = {}, tries = 0, hooks = 0, tips = { calls = 0, lines = 0 }, quiet = false }, self)
end

function GearHelper:OnLoad()
	for name, method in pairs({
		UpdateInventory = "OnChange",
		PlayerEquippedItemChanged = "OnChange",
		ItemModified = "OnChange",
		CharacterCreated = "OnChange",
		ChangeWorld = "OnChangeWorld",
		PlayerLevelChange = "OnChange",
		UnitEnteredCombat = "OnCombat",
		ItemConfirmSoulboundOnEquip = "OnGameAsks",
		ItemConfirmClearRestockOnEquip = "OnGameAsks",
		Dialog_ShowState = "OnDialog",
		Dialog_Close = "OnDialogClose",
		InterfaceMenuListHasLoaded = "OnMenu",
		GearHelperToggle = "OnToggle",
		SpecChanged = "OnSpecChanged",
	}) do
		pcall(function() Apollo.RegisterEventHandler(name, method, self) end)
	end
	for _, command in ipairs({ "gearhelper", "ghelp" }) do   -- not /gear: another add-on, Gear, has it
		pcall(function() Apollo.RegisterSlashCommand(command, "OnSlash", self) end)
	end
	self:OnMenu()
	self:OnHookTooltips()
	self:Schedule(3)
	self.backupTimer = after(10, "OnBackupTimer", self)
end

-- A line in the game's menu at the bottom left, which can be pinned to the bar. Said on loading too, as the menu
-- may be there before us.
function GearHelper:OnMenu()
	pcall(function()
		Event_FireGenericEvent("InterfaceMenuList_NewAddOn", "Gear Helper",
			{ "GearHelperToggle", "", "Icon_Windows32_UI_CRB_InterfaceMenu_Keybindings" })
	end)
end

-- Its button there opens the window, and closes it again.
function GearHelper:OnToggle()
	if self.wnd and call(self.wnd, "IsShown") ~= false then self:OnClose() else self:Open() end
end

function GearHelper:OnSlash(_, args)
	local word, name = tostring(args or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
	if word == "" then
		self:Open()
	elseif word == "quiet" then
		self.quiet = not self.quiet
		say(self.quiet and "quiet. No more chat lines about better items in your bags. /gearhelper quiet turns them back on."
			or "you'll get a chat line when a better item enters your bags.")
	elseif word == "wear" then
		local build, gear = self:Named("abilities", name), self:Named("gear", name)
		if build then self:WearAbilities(build)
		elseif gear then self:WearGear(gear)
		else say("nothing saved as \"" .. name .. "\".") end
	elseif word == "debug" then
		self:OpenDebug()
	else
		say("/gearhelper shows what to put on, and quests that give something better.")
		say("/gearhelper wear and a saved set's name puts it on.")
		say("/gearhelper quiet turns the chat lines about better items off or on.")
		say("/gearhelper debug copies your gear's numbers, to report a problem.")
	end
end

local function read_items(saved)
	local items = {}
	for _, piece in each(saved) do
		if type(piece) == "table" and piece.id and tonumber(piece.slot) then
			items[#items + 1] = { slot = tonumber(piece.slot), id = tonumber(piece.id) or piece.id, name = tostring(piece.name) }
		end
	end
	return items
end

local function read_skills(saved)
	local skills = {}
	for _, skill in each(saved) do
		if type(skill) == "table" and tonumber(skill.id) and tonumber(skill.slot) then
			skills[#skills + 1] = { slot = tonumber(skill.slot), id = tonumber(skill.id), tier = tonumber(skill.tier) }
		end
	end
	return skills
end

-- The two lists, as saved.
local function read_sets(sets)
	local out = {}
	for _, kind in ipairs(KINDS) do
		local saved = type(sets[kind]) == "table" and sets[kind] or {}
		local group = { picked = tonumber(saved.picked) or 1, list = {} }
		for _, set in each(saved.list) do
			if type(set) == "table" and set.name then
				local items, skills = read_items(set.items), read_skills(set.skills)
				if kind == "gear" and #items > 0 then
					group.list[#group.list + 1] = { name = tostring(set.name), items = items }
				elseif kind == "abilities" and #skills > 0 then
					group.list[#group.list + 1] = { name = tostring(set.name), spec = tonumber(set.spec), skills = skills,
						gear = set.gear and tostring(set.gear) or nil, last = set.last and true or nil }
				end
			end
		end
		if #group.list > 0 then out[kind] = group end
	end
	return out
end

function GearHelper:OnSave(level)
	if level ~= nil and level == game("GameLib", "CodeEnumAddonSaveLevel", "Account") then return { told = self.told } end
	if level == nil or level ~= game("GameLib", "CodeEnumAddonSaveLevel", "Character") then return nil end
	return { version = 2, role = self.role, quiet = self.quiet, sets = self.sets, backups = self.backups }
end

function GearHelper:OnRestore(level, data)
	if type(data) ~= "table" or level == nil then return end
	if level == game("GameLib", "CodeEnumAddonSaveLevel", "Account") then self.told = data.told == true return end
	if level ~= game("GameLib", "CodeEnumAddonSaveLevel", "Character") then return end
	if type(data.role) == "string" then self.role = data.role end
	self.quiet = data.quiet == true
	self.sets, self.backups = {}, {}
	local sets = type(data.sets) == "table" and data.sets or {}
	for _, one in each(data.backups) do
		if type(one) == "table" and tonumber(one.at) and type(one.sets) == "table" then
			self.backups[#self.backups + 1] = { at = tonumber(one.at), sets = read_sets(one.sets), extra = one.extra and true or nil }
		end
	end
	table.sort(self.backups, function(a, b) return a.at < b.at end)
	if data.version == 2 then
		self.sets = read_sets(sets)
		return
	end
	-- Before the two lists: sets under each role, gear and abilities in one (and before that, one unnamed set of gear).
	local order, known = { "questing", "damage", "tank", "healing" }, {}
	for _, role in ipairs(order) do known[role] = true end
	for role in pairs(sets) do
		if not known[role] then order[#order + 1] = role end
	end
	local function add(kind, set)
		self.sets[kind] = self.sets[kind] or { picked = 1, list = {} }
		local name, n = set.name, 1
		while self:Named(kind, set.name) do n = n + 1 set.name = name .. " " .. n end
		table.insert(self.sets[kind].list, set)
	end
	for _, role in ipairs(order) do
		local saved = sets[role]
		if type(saved) == "table" then
			for _, set in each(saved.list or { { name = proper(tostring(role)), items = saved } }) do
				if type(set) == "table" then
					local items, skills, gear = read_items(set.items), read_skills(set.skills), nil
					if #items > 0 then
						gear = { name = tostring(set.name), items = items }
						add("gear", gear)
					end
					-- "from" says which Action Set the abilities came from: without it they're never loaded anywhere.
					if #skills > 0 then
						add("abilities", { name = tostring(set.name), spec = tonumber(set.from), skills = skills,
							gear = gear and gear.name, last = set.last and set.from == set.spec and true or nil })
					end
				end
			end
		end
	end
end

pcall(function() Apollo.RegisterAddon(GearHelper:new(), false, "", {}) end)
