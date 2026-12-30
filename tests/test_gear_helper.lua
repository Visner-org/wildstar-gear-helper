-- Runs the add-on against a pretend WildStar: luajit tests/test_gear_helper.lua
-- (from the project's main folder; Lua 5.1 works too). One argument: the folder with the game's own files,
-- to check that the pictures, fonts and colours the add-on uses exist there.
-- Copyright (C) 2026 Visner-org. GPL-3.0-or-later, see LICENSE.
local FILE = "addon/GearHelper/GearHelper.lua"
local AP, SP, ARMOR, HEALTH, STRIKE, CRIT, VIGOR, BRUTALITY = 35, 36, 42, 7, 32, 34, 57, 0
local SLOT = { Chest = 0, Legs = 1, Head = 2, Shoulder = 3, Feet = 4, Hands = 5, WeaponTool = 6, WeaponAttachment = 7,
	System = 8, Augment = 9, Implant = 10, Gadget = 11, Shields = 15, WeaponPrimary = 16 }

local FACTS = "addon/GearHelper/QuestRewards.lua"
local addon, handlers, chat, timers, me, worn, bags, base, equip, combat, forms, windows, copied, drawn, taken
local log, zone, titles, asked   -- quest states by id, where the player is, texts by number, how often the log was asked

-- An item. more: main, other, runes, level, cant, price, spells, unrolled, id
local nextId = 100
local function item(name, slot, stats, more)
	more = more or {}
	nextId = nextId + 1
	local it = { id = more.id or nextId, name = name, slot = SLOT[slot], more = more, place = 0 }
	local function list(from)
		local out = {}
		for property, value in pairs(from or {}) do out[#out + 1] = { eProperty = property, nValue = value } end
		return out
	end
	it.info = { nItemLevel = more.level or 5, nEffectiveLevel = more.level or 5, eQuality = 2, strMakersMark = "Zyxwina",
		arInnateProperties = list(stats), arBudgetBasedProperties = more.other and list(more.other),
		arSpells = more.spells and { { strName = more.spells } }, tBind = { bOnEquip = true },
		tUndefinedProperties = more.unrolled and { nRandomProperties = more.unrolled },
		tRunes = more.runes and { arRuneSlots = { { itemRune = {}, arProperties = list(more.runes) }, { bDisabled = true } } } }
	function it:GetName() return self.name end
	function it:GetItemId() return self.id end
	function it:GetSlot() return self.slot end
	function it:GetInventoryId() return self.place end
	function it:GetIcon() return "icon" end
	function it:IsEquippable() return self.slot ~= nil end
	function it:CanEquip() return not self.more.cant end
	function it:GetEquippedItemForItemType() return worn[self.slot] end
	function it:GetSellPrice() return { GetAmount = function() return self.more.price or 0 end } end
	return it
end
local function wear(...) worn = {} for _, it in ipairs({ ... }) do worn[it.slot], it.place = it, it.slot end end
local function carry(...) bags = { ... } for i, it in ipairs(bags) do it.place = 256 + i - 1 end end

local function fake_window(node)
	local wnd = { node = node, kids = {}, byName = {}, shown = true, offsets = { 0, 0, 0, 0 } }
	windows[#windows + 1] = wnd
	for _, kid in ipairs(node) do
		if kid.__XmlNode == "Control" then
			local child = fake_window(kid)
			wnd.byName[kid.Name] = child
		elseif kid.__XmlNode == "Event" then assert(type(addon[kid.Function]) == "function", kid.Function) end
	end
	function wnd:FindChild(name)
		if self.byName[name] then return self.byName[name] end
		for _, kid in pairs(self.byName) do local found = kid:FindChild(name) if found then return found end end
	end
	function wnd:SetText(text) assert(type(text) == "string") self.text = text end
	function wnd:SetData(data) self.data = data end
	function wnd:GetData() return self.data end
	function wnd:SetCheck(on) self.checked = on end
	function wnd:SetFocus() end
	function wnd:GetText() return self.text end
	function wnd:SetSprite(sprite) self.sprite = sprite end
	function wnd:Show(on) self.shown = on end
	function wnd:IsShown() return self.shown end
	function wnd:IsValid() return not self.gone end
	function wnd:Destroy() self.gone = true end
	function wnd:DestroyChildren() self.kids = {} end
	function wnd:GetChildren() return self.kids end
	function wnd:GetAnchorOffsets() return unpack(self.offsets) end
	function wnd:SetAnchorOffsets(...) self.offsets = { ... } end
	function wnd:SetActionData(kind, text) assert(kind == 7) copied = text end
	function wnd:AddPixie(pixie) drawn[#drawn + 1] = { self, pixie } end
	function wnd:DestroyAllPixies() for i = #drawn, 1, -1 do if drawn[i][1] == self then table.remove(drawn, i) end end end
	function wnd:SetBGColor(color) self.color = color end
	return wnd
end

local function new_game(class, level)
	chat, timers, handlers, windows, drawn, base, worn, bags = {}, {}, {}, {}, {}, {}, {}, {}
	equip, combat, copied, taken = nil, false, nil, 0
	log, zone, titles, asked = { [1] = 3 }, 14140, {}, 0
	GearHelperQuestRewards = nil
	me = { class = class or 5, level = level or 5, stance = 1, strike = 0 }
	local unit = {
		IsValid = function() return true end, IsThePlayer = function() return true end, IsInCombat = function() return combat end,
		GetName = function() return "Zyxwina" end, GetAccountName = function() return "Zyxwina" end,
		GetClassId = function() return me.class end, GetLevel = function() return me.level end, GetEffectiveLevel = function() return me.level end,
		GetEquippedItems = function() local out = {} for _, it in pairs(worn) do out[#out + 1] = it end return out end,
		GetInventoryItems = function() local out = {} for i, it in ipairs(bags) do out[i] = { itemInBag = it, nBagSlot = i - 1 } end return out end,
		GetUnitProperty = function(_, property) return { fValue = property == STRIKE and me.strike or property == AP and 400 or 0 } end,
		GetCritChance = function() return { nAmount = 5.5, eDRState = 1 } end, GetAssaultPower = function() return 123 end,
		GetFaction = function() return me.faction or 167 end,
		GetSupportPower = function() return 45 end, GetMaxHealth = function() return 6789 end }
	Apollo = { RegisterAddon = function(a) addon = a end,
		RegisterEventHandler = function(e, h, o) assert(type(o[h]) == "function", h) handlers[e] = h end,
		RegisterSlashCommand = function(name, h, o) assert((name == "gearhelper" or name == "ghelp") and type(o[h]) == "function") handlers.slash = h end,
		GetAddon = function() return nil end, GetPackage = function() return nil end, RegisterPackage = function() end,
		GetString = function(id) return titles[id] or "" end,
		LoadForm = function(doc, name, parent, owner)
			assert(owner == addon)
			for _, form in ipairs(doc) do
				if form.Name == name then
					local wnd = fake_window(form)
					if parent then parent.kids[#parent.kids + 1] = wnd end
					return wnd
				end
			end
			error("no form " .. name)
		end }
	XmlDoc = { CreateFromTable = function(t) assert(t.__XmlNode == "Forms") forms = t return t end }
	ApolloTimer = { Create = function(seconds, again, method, owner)
		assert(again == false and type(owner[method]) == "function")
		timers[#timers + 1] = { seconds = seconds, method = method }
		return timers[#timers]
	end }
	ChatSystemLib = { ChatChannel_Command = 1, PostOnChannel = function(kind, text) assert(kind == 1, "wrong chat type") chat[#chat + 1] = text end }
	GameLib = { CodeEnumAddonSaveLevel = { Account = 1, Character = 3 }, CodeEnumEquippedItems = SLOT,
		CodeEnumClass = { Warrior = 1, Engineer = 2, Esper = 3, Medic = 4, Stalker = 5, Spellslinger = 7 },
		CodeEnumEquipItemResult = { Ok = 0, Invalid = 5 }, CodeEnumConfirmButtonType = { CopyToClipboard = 7 },
		GetPlayerUnit = function() return unit end, GetCurrentClassInnateAbilityIndex = function() return me.stance end,
		GetBagItem = function(n) return bags[n] end, EquipBagItem = function(n) return equip(n) end,
		GetCurrentZoneId = function() return zone end, IsZoneInZone = function(a, b) return math.floor(a / 10) == b end }
	QuestLib = { IsInitialized = function() return true end, GetAllEpisodes = function(done, known)
		assert(done == true and known == true) asked = asked + 1
		return { { GetVisibleQuests = function() local out = {}
			for id, state in pairs(log) do out[#out + 1] = { GetId = function() return id end, GetState = function() return state end,
				GetTitle = function() return "Log " .. id end } end
			return out end } }
	end }
	Unit = { CodeEnumFaction = { DominionPlayer = 166, ExilesPlayer = 167 }, CodeEnumProperties = { AssaultRating = AP, SupportRating = SP, Armor = ARMOR, BaseHealth = HEALTH,
		Rating_AvoidReduce = STRIKE, Rating_CritChanceIncrease = CRIT, Strength = BRUTALITY } }   -- the rest by number
	Item = { GetDetailedInfo = function(it) return { tPrimary = it.info } end, GetPropertyName = function(p) return "stat" .. p end,
		GetDataFromId = function(id) return base[id] end }
	Quest = { Quest2RewardType_Item = 1 }
	DialogSys = { DialogState_QuestComplete = 9 }
	Tooltip = {}
	me.spec = 1
	me.bar, me.tiers, me.refuse = { 11, 12, 0, 0, 0, 0, 0, 0, 90, 500 }, { [11] = 3, [12] = 2, [13] = 1 }, false
	Spell = { CodeEnumSpellTag = { Assault = 1, Support = 2, Utility = 3 } }
	ActionSetLib = { CodeEnumLimitedActionSetResult = { Ok = 0, InCombat = 4 },
		GetCurrentActionSet = function() local out = {} for i, id in ipairs(me.bar) do out[i] = id end return out end,
		RequestActionSetChanges = function(ids) if me.refuse then return { eResult = 4 } end me.bar = ids return { eResult = 0 } end }
	AbilityBook = { ClearCachedLASUpdates = function() end, UpdateSpellTier = function(id, tier) me.tiers[id] = tier end,
		GetAbilitiesList = function(tag) local out = {}
			if tag == 1 then for id, tier in pairs(me.tiers) do out[#out + 1] = { nId = id, bIsActive = true, nCurrentTier = tier } end end
			return out end,
		CodeEnumSpecError = { Ok = 0, InCombat = 3 }, GetCurrentSpec = function() return me.spec end,
		SetCurrentSpec = function(n) me.spec = n handlers.switched = n end }
	Print = function() end
	-- What the add-on must never touch.
	for _, name in ipairs({ "SellItemToVendor", "DeleteItem", "SalvageItem" }) do GameLib[name] = function() error(name) end end
end
for _, name in ipairs({ "Apollo", "GameLib", "Item", "Unit", "Quest", "ApolloTimer", "QuestLib", "Episode", "AbilityBook", "ActionSetLib", "Spell" }) do package.preload[name] = function() return true end end

local function fire(e, ...) addon[handlers[e]](addon, ...) end
local function tick()   -- runs the timers set until now
	local due = timers
	timers = {}
	for _, timer in ipairs(due) do addon[timer.method](addon) end
end
-- Timers set, without the one that keeps an eye on the tooltip function.
local function waiting()
	local n = 0
	for _, timer in ipairs(timers) do if timer.method ~= "OnHookTooltips" and timer.method ~= "OnBackupTimer" then n = n + 1 end end
	return n
end
local function start(untold) dofile(FILE) addon:OnLoad() addon.told = not untold tick() end
local function gear() fire("slash", "gearhelper", "") return addon.wnd end
local function rows() return addon.wnd:FindChild("Rows").kids end
local function text(i, part) return rows()[i]:FindChild(part).text end
local function status() return addon.wnd:FindChild("Status").text end
local function role(name)
	for _ = 1, 4 do
		if addon.me.role == name then return end
		local b = addon.wnd:FindChild("Role") addon:OnRole(b, b)
	end
	error("no role " .. name)
end
local function eq(a, b) if a ~= b then error(tostring(a) .. "\n  is not\n" .. tostring(b), 2) end end
local function has(where, what) if not tostring(where):find(what, 1, true) then error(tostring(where) .. "\n  lacks\n" .. what, 2) end end
local function lacks(where, what) if tostring(where):find(what, 1, true) then error(tostring(where) .. "\n  has\n" .. what, 2) end end

local tests = {}
local function test(name, f) tests[#tests + 1] = { name, f } end

test("an upgrade for each role", function()
	new_game()
	wear(item("Old Hat", "Head", { [AP] = 100, [ARMOR] = 10 }))
	carry(item("Sharp Hat", "Head", { [AP] = 130, [ARMOR] = 10 }), item("Tough Hat", "Head", { [SP] = 100, [ARMOR] = 60 }))
	start() gear()
	eq(addon.wnd:FindChild("Title").text, "Best gear for questing")
	eq(addon.wnd:FindChild("Role").text, "For: Questing  >")
	role("damage") eq(#rows(), 1) eq(text(1, "What"), "Put on: Sharp Hat")
	eq(text(1, "Why"), "Head: 29% better than Old Hat") eq(rows()[1]:FindChild("Icon").sprite, "icon")   -- 134 / 104
	role("tank") eq(text(1, "What"), "Put on: Tough Hat")
	eq(addon.wnd:FindChild("Role").text, "For: Tank  >")
	eq(#chat, 0)
end)

test("nothing better, about equal, junk input", function()
	new_game()
	wear(item("Old Hat", "Head", { [AP] = 100 }))
	carry(item("Worse Hat", "Head", { [AP] = 50 }), item("Same-ish Hat", "Head", { [AP] = 102 }), item("Drill", "WeaponTool", { [AP] = 999 }))
	bags[4] = { GetName = function() return "Apple" end }
	start() gear()
	eq(#rows(), 0) eq(addon.wnd:FindChild("Empty").text, "Nothing in your bags is clearly better.")
end)

test("empty place, unwearable item, old stats", function()
	new_game()
	wear(item("Old Hat", "Head", { [AP] = 100 }, { other = { [BRUTALITY] = 5 } }))
	carry(item("Gloves", "Hands", { [AP] = 20 }), item("Plate Hat", "Head", { [AP] = 900 }, { cant = true }),
		item("Brute Hat", "Head", { [AP] = 100 }, { other = { [BRUTALITY] = 5000 } }))
	start() gear()
	eq(#rows(), 1) eq(text(1, "Why"), "Hands: Empty now")
end)

test("only the best of several for one place", function()
	new_game()
	wear(item("Old Hat", "Head", { [AP] = 100 }))
	carry(item("B", "Head", { [AP] = 120 }), item("C", "Head", { [AP] = 150 }), item("C", "Head", { [AP] = 150 }), item("D", "Head", { [AP] = 130 }))
	start() gear() eq(#rows(), 1) eq(text(1, "What"), "Put on: C") eq(rows()[1]:FindChild("Wear").data.bag, 1)
end)

test("weapons: item level with the right power", function()
	new_game()
	wear(item("Claws", "WeaponPrimary", { [AP] = 490 }, { level = 5 }))
	carry(item("Healer Claws", "WeaponPrimary", { [SP] = 5000 }, { level = 12 }), item("New Claws", "WeaponPrimary", { [AP] = 588 }, { level = 6 }))
	start() gear() role("damage") eq(#rows(), 1) eq(text(1, "Why"), "Weapon: 20% better than Claws")
	wear(item("Healer Claws", "WeaponPrimary", { [SP] = 980 }, { level = 10 }))
	carry(item("Claws", "WeaponPrimary", { [AP] = 490 }, { level = 5 }))
	addon:OnChange() tick() eq(#rows(), 1) has(text(1, "Why"), "better than Healer Claws")
	-- A higher level wins from nicer extra stats of about the same worth.
	wear(item("Fine Claws", "WeaponPrimary", { [AP] = 3920 }, { level = 40, other = { [VIGOR] = 240 } }))
	carry(item("Plain Claws", "WeaponPrimary", { [AP] = 4018 }, { level = 41 }))
	addon:OnChange() tick() eq(text(1, "Why"), "Weapon: Higher level than Fine Claws")
end)

test("points beat item level, both ways", function()
	new_game(1, 50)
	-- A weapon one level lower with good extra stats.
	wear(item("Old", "WeaponPrimary", { [AP] = 9801 }, { level = 100 }))
	carry(item("Fine", "WeaponPrimary", { [AP] = 9703 }, { level = 99, other = { [CRIT] = 500, [VIGOR] = 500 } }))
	start() gear() role("damage") eq(text(1, "Why"), "Weapon: 4% better than Old")
	-- A tank keeps the hat that's better for tanking.
	new_game(1, 10)
	wear(item("Tank Hat", "Head", { [SP] = 60, [ARMOR] = 20 }, { level = 10 }))
	carry(item("Sharp Hat", "Head", { [AP] = 70, [ARMOR] = 10 }, { level = 14 }))
	start() gear() role("tank") eq(#rows(), 0)
	-- Armor many levels lower, but clearly better.
	new_game()
	wear(item("Plain", "Chest", { [AP] = 100 }, { level = 12 }))
	carry(item("Fine", "Chest", { [AP] = 120 }, { level = 8 }))
	start() gear() eq(text(1, "Why"), "Chest: 20% better than Plain")
end)

test("armor for the other role is no gain for damage", function()
	new_game(5, 10)
	wear(item("Mine", "Chest", { [AP] = 45, [HEALTH] = 750, [ARMOR] = 250 }, { level = 10 }))
	carry(item("Healer's", "Chest", { [SP] = 63, [HEALTH] = 1050, [ARMOR] = 350 }, { level = 14 }))
	start() gear() role("damage") eq(#rows(), 0)
	role("questing") eq(#rows(), 1)   -- there the health and armor do help
	bags[1], worn[SLOT.Chest] = worn[SLOT.Chest], bags[1]
	worn[SLOT.Chest].place, bags[1].place = 0, 256
	addon:OnChange() tick() role("damage") eq(#rows(), 0)   -- and no swapping back and forth
	carry(item("Old", "Chest", { [AP] = 80, [HEALTH] = 1050, [ARMOR] = 350 }, { level = 14 }))
	addon:OnChange() tick() has(text(1, "Why"), "better than Healer's")
end)

test("healers: a stronger shield", function()
	new_game(4, 10)
	wear(item("Old Shield", "Shields", { [41] = 500 }, { level = 10 }))
	carry(item("New Shield", "Shields", { [41] = 600 }, { level = 10 }))
	start() gear() role("healing") eq(text(1, "Why"), "Shield: 20% better than Old Shield")
end)

test("a stat the game says nothing about", function()
	new_game()
	local hat = item("Hat", "Head", { [AP] = 100 }, { unrolled = 1 })
	hat.info.arBudgetBasedProperties = { { nValue = 5 }, 7 }
	base[hat.id] = hat
	wear(item("Old", "Head", { [AP] = 50 })) carry(hat)
	start() gear() eq(text(1, "Why"), "Head: Much better than Old")
end)

test("item level wins when far apart and about equal, not at 50", function()
	new_game()
	local old, new = item("Old", "Legs", { [AP] = 100 }, { level = 5 }), item("New", "Legs", { [AP] = 98 }, { level = 9 })
	wear(old) carry(new) start() gear() eq(text(1, "Why"), "Legs: Higher level than Old")
	new.info.nEffectiveLevel = 8 addon:OnChange() tick() eq(#rows(), 0)
	new.info.nEffectiveLevel = 90 me.level = 50 addon:OnChange() tick() eq(#rows(), 0)
	eq(addon.wnd:FindChild("Role").text, "For: Damage  >") eq(addon.wnd:FindChild("Role").shown, true)
end)

test("places without numbers, special effects", function()
	new_game()
	wear(item("Old Gadget", "Gadget", {}, { level = 5, spells = "Boom" }))
	carry(item("New Gadget", "Gadget", {}, { level = 7 }))
	start() gear() eq(text(1, "Why"), "Gadget: Higher level than Old Gadget (but that has a special effect)")
	carry(item("Same Gadget", "Gadget", {}, { level = 5 })) addon:OnChange() tick() eq(#rows(), 0)
end)

test("strikethrough counts less after the limit", function()
	new_game()
	wear(item("Old", "Feet", { [AP] = 100 }))
	carry(item("Strike", "Feet", { [AP] = 80 }, { other = { [STRIKE] = 60 } }))
	start() gear() role("damage") eq(#rows(), 1)   -- 80 + 30
	me.strike = 85 addon:OnChange() tick() eq(#rows(), 0)   -- 80 + 11
end)

test("runes: only better when better both ways", function()
	new_game()
	wear(item("Runed", "Chest", { [AP] = 100 }, { runes = { [AP] = 50 } }))
	carry(item("Plain", "Chest", { [AP] = 120 })) start() gear() eq(#rows(), 0)
	carry(item("Great", "Chest", { [AP] = 180 })) addon:OnChange() tick() eq(text(1, "Why"), "Chest: 20% better than Runed")
end)

test("random stats don't count, and nothing is said about them", function()
	new_game()
	local plain = item("Rolled", "Legs", { [AP] = 100 }, { unrolled = 1, id = 7 })
	base[7] = plain
	wear(item("Old", "Legs", { [AP] = 100 }))
	local rolled = item("Rolled", "Legs", { [AP] = 100 }, { id = 7, other = { [CRIT] = 900 } })
	carry(rolled) start() gear() eq(#rows(), 0) eq(addon:TooltipLine(rolled), nil)
	fire("slash", "gearhelper", "debug") has(copied, "34 stat34=900 RANDOM") has(copied, "random stats count: false")
	base[7] = nil addon.fixed = {} addon:OnChange() tick() eq(#rows(), 1)   -- the game can't tell which are random
end)

local BY_HAND = "Close shops and other windows, then right-click it in your bags: New Hat"
test("putting on", function()
	new_game()
	local old, new = item("Old Hat", "Head", { [AP] = 100 }), item("New Hat", "Head", { [AP] = 200 })
	wear(old) carry(new) start() gear()
	local function press() local b = rows()[1]:FindChild("Wear") addon:OnWear(b, b) end
	combat = true press() eq(status(), "You're in a fight. Try again after it.") combat = false
	equip = function() return 5 end press() eq(status(), BY_HAND)
	equip = function() error("no") end press() eq(status(), BY_HAND)
	equip = function() return 0 end press() eq(status(), "Putting it on...") press() eq(status(), "One at a time.")
	tick() eq(status(), BY_HAND)
	equip = function() return 0 end press() fire("ItemConfirmSoulboundOnEquip", 1, 2, 3)
	eq(status(), "The game asks if you're sure. Answer there.") tick() eq(status(), "The game asks if you're sure. Answer there.")
	carry(item("Other", "Feet", {}, { cant = true }), new) equip = function() error("wrong place") end
	press() eq(status(), "Your bags changed. Try again.") tick()
	equip = function(n) eq(n, 2) wear(new) carry(old) fire("PlayerEquippedItemChanged", 2, new, old) return 0 end
	press() tick() eq(#rows(), 0) eq(status(), "")
	eq(addon.wnd:FindChild("Empty").text, "Nothing in your bags is clearly better.") eq(#chat, 0)
end)

test("chat line for a better item, once, not in a fight, quiet", function()
	new_game()
	local old, new = item("Old Hat", "Head", { [AP] = 100 }), item("New Hat", "Head", { [AP] = 150 })
	Tooltip.GetItemTooltipForm = function() end
	wear(old) carry() start()
	combat = true carry(new) for _ = 1, 20 do fire("UpdateInventory") end eq(waiting(), 1) eq(timers[#timers].seconds, 0.5)
	tick() eq(#chat, 0)
	combat = false fire("UnitEnteredCombat", GameLib.GetPlayerUnit(), false) tick()
	eq(chat[1], "Gear Helper: better for questing: New Hat (+50%). Type /gearhelper to put it on.")
	fire("UpdateInventory") tick() eq(#chat, 1)
	carry(new, item("Boots", "Feet", { [AP] = 9 }), item("Gloves", "Hands", { [AP] = 9 })) fire("UpdateInventory") tick()
	eq(chat[2], "Gear Helper: 2 better items in your bags. Type /gearhelper to put them on.")
	fire("slash", "gearhelper", "quiet") eq(#chat, 3)
	carry(new, item("Pants", "Legs", { [AP] = 9 })) fire("UpdateInventory") tick() eq(#chat, 3)
	fire("slash", "gearhelper", "quiet") fire("UpdateInventory") tick() eq(#chat, 4)
	fire("slash", "gearhelper", "help") eq(#chat, 8)
end)

test("role: stance, healers, saved", function()
	new_game(1) me.stance = 2 wear(item("Old Hat", "Head", { [AP] = 100 })) start() gear()
	eq(addon.wnd:FindChild("Title").text, "Best gear for tanking")
	new_game(4) wear(item("Old Hat", "Head", { [AP] = 100 })) start() gear()
	eq(addon.wnd:FindChild("Title").text, "Best gear for damage") role("healing")
	eq(addon.wnd:FindChild("Title").text, "Best gear for healing")
	fire("slash", "gearhelper", "quiet")
	eq(addon:OnSave(1).role, nil) local saved = addon:OnSave(3)
	dofile(FILE) addon:OnRestore(1, { role = "damage" }) addon:OnRestore(3, saved) addon:OnRestore(3, nil) addon:OnLoad() tick() gear()
	eq(addon.wnd:FindChild("Title").text, "Best gear for healing") assert(addon.quiet)
	new_game(5, 50) wear(item("Old Hat", "Head", { [AP] = 100 })) dofile(FILE) addon:OnRestore(3, { role = "questing" })
	addon:OnLoad() tick() gear() eq(addon.wnd:FindChild("Title").text, "Best gear for damage")
end)

local function quest(...)
	local choices = {}
	for i, it in ipairs({ ... }) do choices[i] = { idReward = i, eType = 1, itemReward = it, nAmount = 1 } end
	return { GetRewardData = function() return { arRewardChoices = choices } end }
end
test("quest rewards", function()
	new_game()
	wear(item("Old Hat", "Head", { [AP] = 100 }), item("Old Boots", "Feet", { [AP] = 10 }))
	Tooltip.GetItemTooltipForm = function() end
	start()
	local q = quest(item("Hat", "Head", { [AP] = 108 }), item("Boots", "Feet", { [AP] = 9 }, { price = 70 }), item("Plate", "Head", { [AP] = 900 }, { cant = true }))
	local list = fake_window({}) list.kids = {}
	for i = 1, 3 do
		list.kids[i] = fake_window({ { __XmlNode = "Control", Name = "ResponseItemBtn" } })
		list.kids[i]:FindChild("ResponseItemBtn").data = { GetRewardId = function() return i end, Select = function() taken = taken + 1 end }
	end
	Apollo.GetAddon = function(name) assert(name == "Dialog") return { wndPlayer = { FindChild = function() return list end } } end
	fire("Dialog_ShowState", 3, q) eq(waiting(), 0) fire("Dialog_ShowState", 9, q) fire("Dialog_ShowState", 9, q) tick()
	eq(chat[1], "Gear Helper: Best reward for questing: Hat (+8%)") eq(#chat, 1) eq(drawn[1][1], list.kids[1]:FindChild("ResponseItemBtn"))
	Apollo.GetAddon = function() error("gone") end
	fire("Dialog_ShowState", 9, q) tick() eq(#chat, 1) fire("Dialog_Close")
	fire("Dialog_ShowState", 9, quest(item("Bad", "Head", { [AP] = 9 }, { price = 5 }), item("Dear", "Feet", { [AP] = 1 }, { price = 70 }))) tick()
	eq(chat[2], "Gear Helper: No reward is clearly better than your gear. Sells for the most: Dear")
	fire("Dialog_ShowState", 9, quest(item("Alone", "Head", { [AP] = 900 }))) tick() fire("Dialog_ShowState", 9, nil) tick() eq(#chat, 2)
	-- Better than worn, but there's better in the bags already.
	carry(item("Best", "Head", { [AP] = 200 })) fire("Dialog_Close")
	fire("Dialog_ShowState", 9, quest(item("Hat", "Head", { [AP] = 120 }), item("Bad", "Feet", { [AP] = 1 }))) tick()
	has(chat[3], "No reward is clearly better") eq(taken, 0)
end)

test("tooltips: hook, answers unchanged, survives errors", function()
	new_game()
	wear(item("Old Hat", "Head", { [AP] = 100 }), item("Healer Claws", "WeaponPrimary", { [AP] = 100 })) start()
	assert(not addon.hooked) local seen
	Tooltip.GetItemTooltipForm = function(caller, wnd, it, flags, count) seen = { caller, wnd, it, flags, count } return "one", nil, "three" end
	tick() assert(addon.hooked)
	local function tip(it, flags)
		local out = { n = select("#", Tooltip.GetItemTooltipForm("c", "w", it, flags, 5)), Tooltip.GetItemTooltipForm("c", "w", it, flags, 5) }
		eq(out.n, 3) eq(out[1], "one") eq(out[2], nil) eq(out[3], "three") eq(seen[1], "c") eq(seen[2], "w") eq(seen[3], it) eq(seen[5], 5)
		return seen[4] and seen[4].strAppend
	end
	local flags = { bPrimary = true, strAppend = "mine" }
	has(tip(item("New", "Head", { [AP] = 112 }), flags), "mine<P Font") has(seen[4].strAppend, "Gear Helper: 12% better for questing</P>")
	eq(flags.strAppend, "mine") eq(seen[4].bPrimary, true)
	has(tip(item("Bad", "Head", { [AP] = 12 }), {}), "Worse for questing") has(tip(item("Same", "Head", { [AP] = 101 }), {}), "About the same for questing")
	has(tip(item("Gloves", "Hands", { [AP] = 1 }), {}), "You wear nothing there now")
	eq(tip(worn[SLOT.Head], {}), nil) eq(tip(item("Plate", "Head", { [AP] = 900 }, { cant = true }), {}), nil)
	eq(tip(item("New", "Head", { [AP] = 112 }), { tGlyphData = {} }), nil)
	eq(tip(nil, {}), nil) eq(tip("text", {}), nil) eq(tip({}, {}), nil) eq(tip(item("New", "Head", { [AP] = 112 }), nil), nil)
	eq(tip(item("New", "Head", { [AP] = 112 }), { bSimple = true }), nil)   -- the costume list
	addon.TooltipLine = function() error("broken") end eq(tip(item("New", "Head", { [AP] = 112 }), flags), "mine") eq(seen[4], flags)
end)

test("tooltips: the game puts its own function over ours", function()
	new_game()
	wear(item("Old Hat", "Head", { [AP] = 100 }))
	local first, seen = function() return "early" end, nil
	Tooltip.GetItemTooltipForm = first
	start() assert(addon.hooked and Tooltip.GetItemTooltipForm ~= first)
	local function stock(_, _, _, flags) seen = flags return "one" end
	Tooltip.GetItemTooltipForm = stock
	tick() assert(Tooltip.GetItemTooltipForm ~= stock)
	local new = item("New", "Head", { [AP] = 112 })
	eq(Tooltip.GetItemTooltipForm("c", "w", new, {}), "one") has(seen.strAppend, "12% better")
	-- Another add-on wraps ours: one line, not two
	local ours = Tooltip.GetItemTooltipForm
	Tooltip.GetItemTooltipForm = function(...) return ours(...) end
	tick()
	eq(Tooltip.GetItemTooltipForm("c", "w", new, {}), "one") eq(select(2, seen.strAppend:gsub("Gear Helper", "")), 1)
	-- An error of the game's own still comes out, and the next tooltip is fine
	Tooltip.GetItemTooltipForm = function() error("stock", 0) end
	tick()
	local ok, why = pcall(Tooltip.GetItemTooltipForm, "c", "w", new, {}) eq(ok, false) eq(why, "stock") eq(addon.inTooltip, false)
	for _ = 1, 30 do Tooltip.GetItemTooltipForm = function() return "one" end tick() end
	assert(addon.hooks <= 10)
	fire("slash", "gearhelper", "debug")
end)

test("debug text", function()
	new_game()
	wear(item("Old Hat", "Head", { [AP] = 100 }, { runes = { [CRIT] = 7 }, spells = "Zap" })) carry(item("50% Hat", "Head", { [AP] = 120 }))
	start() fire("slash", "gearhelper", "debug")
	for _, part in ipairs({ "class Stalker (5) | level 5", "stance 1", "AssaultPower 123", "SupportPower 45", "MaxHealth 6789",
		"CritChance 5.5 state 1", "AssaultRating 35 400", "worn: Old Hat", "rune 1: filled, off nil, 34 stat34=7", "effect: Zap",
		"bag 0: 50% Hat", "goes in place of: Old Hat", "questing 100.0", "tank 50.0" }) do has(copied, part) end
	lacks(copied, "Zyxwina")
	addon:OnCloseCopy() eq(addon.copyWnd, nil)
	XmlDoc = nil addon.doc = nil fire("slash", "gearhelper", "debug") has(chat[#chat], "couldn't open")
	fire("slash", "gearhelper", "") eq(chat[#chat], "Gear Helper: put on: 50% Hat (Head, +18%)")
end)

test("only random stats: a newer item is still named", function()
	new_game()
	local function rolled(name, id, level, power, crit)
		base[id] = item(name, "Legs", { [AP] = power }, { unrolled = 1, id = id })
		return item(name, "Legs", { [AP] = power }, { id = id, level = level, other = { [CRIT] = crit } })
	end
	local old, new = rolled("Old", 7, 40, 178, 50), rolled("New", 8, 41, 182, 60)
	wear(old) carry(new) start() gear() eq(text(1, "Why"), "Legs: Higher level than Old")
	has(addon:TooltipLine(new), "Higher level than yours")
	wear(new) carry(old) addon:OnChange() tick() eq(#rows(), 0) has(addon:TooltipLine(old), "Lower level than yours")
end)

test("a loading screen isn't an empty character", function()
	new_game()
	Tooltip.GetItemTooltipForm = function() end
	local hat = item("Old Hat", "Head", { [AP] = 100 })
	wear(hat) carry(item("Bad Hat", "Head", { [AP] = 10 }), item("Bad Hat 2", "Head", { [AP] = 9 })) start()
	fire("UpdateInventory") eq(waiting(), 1)
	fire("ChangeWorld") eq(timers[#timers].seconds, 3) timers = { timers[#timers] }   -- the first timer never came
	worn = {} tick() eq(#chat, 0) eq(waiting(), 1)
	wear(hat) tick() eq(#chat, 0) eq(waiting(), 0) eq(addon.tries, 0)
	worn = {} fire("UpdateInventory") for _ = 1, 31 do tick() end eq(#chat, 1)   -- really wears nothing
end)

test("the role button goes round", function()
	new_game()
	wear(item("Old Hat", "Head", { [AP] = 100 })) start() gear()
	local b = addon.wnd:FindChild("Role")
	eq(addon.role, nil) addon:OnRole(b, b) eq(addon.role, "damage") addon:OnRole(b, b) eq(addon.role, "tank")
	eq(addon.wnd:FindChild("Title").text, "Best gear for tanking")
	addon:OnRole(b, b) eq(addon.role, "questing")
end)

test("putting on: never an item it can't be sure of", function()
	new_game()
	local new, twin = item("New Hat", "Head", { [AP] = 200 }, { id = 9 }), item("New Hat", "Head", { [AP] = 1 }, { id = 9 })
	wear(item("Old Hat", "Head", { [AP] = 100 })) carry(new, twin) start() gear()
	local b = rows()[1]:FindChild("Wear")
	equip = function() error("put on the wrong one") end
	bags = { twin } addon:OnWear(b, b) eq(status(), "Your bags changed. Try again.")   -- the same kind, from another place
	b.data.place = nil addon:OnWear(b, b) eq(status(), BY_HAND)
end)

test("more rows than fit: doesn't hide what to do", function()
	new_game()
	wear(item("Drill", "WeaponTool", {}))
	local all = {}
	for _, slot in ipairs({ "Head", "Chest", "Legs", "Feet", "Hands", "Shoulder", "Shields", "Gadget" }) do all[#all + 1] = item(slot, slot, { [AP] = 9 }) end
	carry(unpack(all)) start() gear() eq(#rows(), 7) eq(status(), "1 more after these.")
	equip = function() return 5 end
	local b = rows()[1]:FindChild("Wear") addon:OnWear(b, b) addon:Refresh() has(status(), "right-click it in your bags")
end)

test("sets tab: abilities and gear apart, linked by a button", function()
	new_game()
	local hat, gloves = item("Tank Hat", "Head", { [SP] = 50 }), item("Tank Gloves", "Hands", { [SP] = 50 })
	wear(hat, gloves) start() gear()
	local function part(name) return addon.wnd:FindChild(name) end
	local function tab(i) addon:OnTab(part("Tab" .. i), part("Tab" .. i)) end
	local function row(kind, i)
		for _, r in ipairs(rows()) do if type(r.data) == "table" and r.data.kind == kind and r.data.i == i then return r end end
	end
	local function choose(kind, i) local r = assert(row(kind, i), "no row") addon:OnChooseSet(r, r) end
	local function dot(kind, i)
		for _, r in ipairs(rows()) do
			if r.node.Name == "GearHelperDot" and r.data.kind == kind and r.data.i == i then return r end
		end
	end
	local function click(kind, i) local d = assert(dot(kind, i), "no dot") addon:OnDot(d, d) end
	local function join(a, g) click("abilities", a) click("gear", g) end
	local function lines()   -- "ability row-gear row" for each line drawn
		local out = {}
		for _, d in ipairs(drawn) do
			local at = d[2].loc.nOffsets
			if d[2].bLine then out[#out + 1] = (at[2] - 17) / 34 .. "-" .. (at[4] - 17) / 34 end
		end
		return table.concat(out, " ")
	end
	local function name(text) addon.nameWnd:FindChild("Input").text = text addon:OnNameSave() end
	local function wait() tick() tick() tick() tick() end
	local function list(kind) return addon.sets[kind].list end
	equip = function(n)
		local new = bags[n] local old = worn[new.slot]
		worn[new.slot], bags[n], new.place, old.place = new, old, new.slot, 256 + n - 1
		return 0
	end
	eq(part("WearGear").shown, false)
	tab(2) eq(part("Title").text, "Your sets") eq(part("Role").shown, false)
	eq(row("abilities", "new").text, "+ New...") eq(row("gear", "new").text, "+ New...")
	eq(part("WearGear").shown, false) eq(part("WearAbilities").shown, false)

	choose("gear", "new") name("  ") eq(addon.nameWnd:FindChild("Words").text, "Type a name first.")
	name("Tank gear") eq(status(), "Saved Tank gear: 2 pieces.") eq(row("gear", 1).text, "Tank gear") assert(row("gear", 1).checked)
	eq(part("WearGear").shown, true) eq(part("WearAbilities").shown, false)
	local heads = {}
	for _, r in ipairs(rows()) do if r.node.Name == "GearHelperHeading" then heads[#heads + 1] = r:FindChild("Heading").text end end
	eq(table.concat(heads, ", "), "Abilities  0/12, Gear  1/12")
	choose("abilities", "new") name("Dungeon") eq(status(), "Saved Dungeon: 3 abilities.")
	eq(row("abilities", 1).text, "Dungeon  (AS 1)") eq(lines(), "") eq(dot("abilities", 1):FindChild("Mark").color, "ff4a6a70")

	local hat2, gloves2 = item("Other Hat", "Head", { [AP] = 10 }), item("Other Gloves", "Hands", { [AP] = 10 })
	wear(hat2, gloves2) carry(hat, gloves)
	choose("gear", "new") name("tank GEAR") eq(addon.nameWnd:FindChild("Words").text, "That name is taken.")
	name("PvP gear")
	-- Two dots make a line; the same two again take it away.
	click("gear", 1) eq(status(), "Click the dot beside abilities first.")
	click("abilities", 1) eq(status(), "Now click the dot beside a gear set.") eq(dot("abilities", 1):FindChild("Mark").color, "ffffffff")
	click("abilities", 1) eq(status(), "") eq(dot("abilities", 1):FindChild("Mark").color, "ff4a6a70")
	join(1, 2) eq(status(), "Dungeon goes with PvP gear.") eq(lines(), "1-2")
	join(1, 2) eq(status(), "Dungeon leaves your gear alone.") eq(lines(), "")
	join(1, 2) join(1, 1) eq(lines(), "1-1")   -- another gear moves the line
	eq(dot("abilities", 1):FindChild("Mark").color, dot("gear", 1):FindChild("Mark").color)
	-- A second build on the same Action Set, sharing the gear.
	me.bar, me.tiers = { 13, 0, 0, 0, 0, 0, 0, 0, 90, 500 }, { [11] = 1, [12] = 1, [13] = 4 }
	choose("abilities", "new") name("Solo") join(2, 1) eq(lines(), "1-1 2-1")

	-- Gear alone never touches abilities.
	choose("gear", 1) eq(status(), "Press Wear to switch to Tank gear.")
	combat = true addon:OnWearGear() eq(status(), "You're in a fight. Try again after it.") combat = false
	addon:OnWearGear() eq(status(), "Putting on Tank gear...") addon:OnWearGear() eq(status(), "One at a time.")
	wait() eq(worn[SLOT.Head], hat) eq(status(), "Wearing Tank gear.") eq(me.bar[1], 13)
	addon:OnWearGear() eq(status(), "You're already wearing Tank gear.")
	-- Abilities bring their gear.
	wear(hat2, gloves2) carry(hat, gloves) choose("abilities", 1) addon:OnWearAbilities()
	eq(table.concat(me.bar, ","), "11,12,0,0,0,0,0,0,90,500,0,0") eq(me.tiers[11], 3) wait()
	eq(worn[SLOT.Head], hat) eq(status(), "Wearing Dungeon.")
	me.refuse = true choose("abilities", 2) addon:OnWearAbilities() has(status(), "The game didn't take the abilities.") me.refuse = false
	-- A piece that's gone is named, the rest still goes on.
	choose("abilities", 1) wear(hat2, gloves2) carry(gloves) addon:OnWearAbilities() wait()
	eq(status(), "Couldn't put on: Tank Hat") eq(worn[SLOT.Hands], gloves)

	-- Another Action Set: switches first, then abilities and gear.
	me.spec, me.bar = 2, { 12, 0, 0, 0, 0, 0, 0, 0, 90, 500 }
	choose("abilities", "new") name("Healing") join(3, 2) eq(lines(), "1-1 2-1 3-2")
	me.spec = 1 wear(hat, gloves) carry(hat2, gloves2) choose("abilities", 3) addon:OnWearAbilities()
	eq(handlers.switched, 2) eq(status(), "Switching to Action Set 2...") eq(worn[SLOT.Head], hat)
	fire("SpecChanged", 2, 0) wait() eq(worn[SLOT.Head], hat2) eq(status(), "Wearing Healing.")
	-- Switched by hand: the gear of the build last used there, abilities left alone.
	me.spec, me.bar = 1, { 12, 0, 0, 0, 0, 0, 0, 0, 90, 500 } carry(hat, gloves)
	fire("SpecChanged", 1, 0) wait() eq(worn[SLOT.Head], hat) eq(me.bar[1], 12) assert(row("abilities", 1).checked)
	fire("SpecChanged", 2, 3) eq(status(), "The game didn't switch the Action Set. Try again in a moment.")

	-- An upgrade joins the gear sets you were wearing all of.
	local better = item("Better Hat", "Head", { [AP] = 500 }) carry(better)
	tab(1) addon:OnChange() tick()
	local b = rows()[1]:FindChild("Wear") addon:OnWear(b, b) tick()
	eq(list("gear")[1].items[1].name ~= "x" and #addon:WornSets(), 1) eq(addon:WornSets()[1].name, "Tank gear")

	-- Saved with the character, and read back.
	tab(2)
	local saved = addon:OnSave(3)
	addon.sets = {} addon:OnRestore(3, saved) eq(#list("abilities"), 3) eq(#list("gear"), 2)
	eq(list("abilities")[3].spec, 2) eq(list("abilities")[3].gear, "PvP gear")
	addon:Refresh() eq(lines(), "1-1 2-1 3-2")
	-- Delete asks first, and unlinks.
	addon:Refresh() choose("gear", 2) addon:OnDeleteGear() eq(part("DeleteGear").text, "Sure?") addon:OnDeleteGear()
	eq(status(), "Deleted PvP gear.") eq(lines(), "1-1 2-1")
	-- Twelve of each, no more.
	for i = #list("gear") + 1, 12 do addon:SaveSet("gear", "G" .. i) end
	eq(row("gear", "new"), nil) eq(#list("gear"), 12) addon:SaveSet("gear", "one more") eq(status(), "That's 12. Delete one first.")
	-- Help.
	addon:OnHelp() eq(part("Title").text, "Gear Helper") eq(part("WearGear").shown, false) eq(#rows(), 12)
	eq(rows()[1]:FindChild("Heading").text, "SET UP") eq(rows()[7]:FindChild("Key").text, "Wear")
	eq(rows()[12]:FindChild("Line").text, "Abilities not saved as a set are replaced for good")
	addon:OnHelp() eq(part("Title").text, "Your sets")
	addon:OnClose() chat = {} fire("slash", "gearhelper", "wear nope") has(chat[1], 'nothing saved as "nope"')
	me.spec = 1 fire("slash", "gearhelper", "wear tank gear") has(chat[2], "Tank gear")
end)

test("backups: hourly and before anything is lost, for 28 hours", function()
	new_game()
	local clock, real = 1000000, os.time
	os.time = function() return clock end
	wear(item("A Hat", "Head", { [AP] = 1 })) start() gear()
	local function part(name) return addon.wnd:FindChild(name) end
	local function sets_tab() addon:OnTab(part("Tab2"), part("Tab2")) end
	local function press(n) local r = rows()[n] addon:OnBackup(r, r) end
	addon:OnBackupTimer() eq(#addon.backups, 0)   -- nothing saved, nothing to copy
	sets_tab() eq(part("Backups").shown, true)
	addon:SaveSet("gear", "One") addon:OnBackupTimer() eq(#addon.backups, 1)
	clock = clock + 60 addon:SaveSet("gear", "Two") addon:OnBackupTimer() eq(#addon.backups, 1)   -- once an hour
	clock = clock + 3600 addon:OnBackupTimer() eq(#addon.backups, 2)
	clock = clock + 3600 addon:OnBackupTimer() eq(#addon.backups, 2)   -- nothing changed
	-- Deleting takes a copy first, however fresh the last one.
	addon:SaveSet("gear", "Three") local had = #addon.backups
	addon:DeleteSet("gear") eq(#addon.backups, had + 1) eq(#addon.sets.gear.list, 2)
	addon:DeleteSet("gear") addon:DeleteSet("gear") eq(addon.sets.gear, nil)
	-- Brought back from the list, asked first.
	addon:OnBackups() eq(part("Title").text, "Backups") eq(part("Backups").text, "Back") eq(part("WearGear").shown, false)
	local n = #addon.backups
	has(rows()[1].text, "0 + 1") eq(#rows(), n)
	local three
	for i = 1, #rows() do if rows()[i].text:find("0 + 3", 1, true) then three = i end end
	press(three) has(status(), "Press again to bring back: One, Two, Three") eq(addon.sets.gear, nil)
	press(three) eq(#addon.sets.gear.list, 3) eq(part("Title").text, "Your sets") has(status(), "back as they were")
	-- Kept with the character.
	local saved = addon:OnSave(3)
	addon.backups, addon.sets = {}, {} addon:OnRestore(3, saved) eq(#addon.backups, #saved.backups) eq(#addon.sets.gear.list, 3)
	-- Gone after 28 hours, but never the newest.
	clock = clock + 29 * 3600 addon:Prune() eq(#addon.backups, 1)
	for i = 1, 40 do clock = clock + 3600 addon:SaveSet("gear", "x") addon:DeleteSet("gear") addon:OnBackupTimer() end
	assert(#addon.backups <= 37, #addon.backups)
	os.time = real
end)

test("sets from before the two lists are carried over", function()
	new_game() wear(item("Old Hat", "Head", { [AP] = 100 })) start()
	local piece, skill = { slot = SLOT.Head, id = 7, name = "Hat" }, { slot = 1, id = 11, tier = 2 }
	addon:OnRestore(3, { version = 1, sets = {
		tank = { list = { { name = "Set 1", spec = 1, items = { piece } } } },
		questing = { list = { { name = "Set 1", spec = 1, from = 1, last = true, items = { piece }, skills = { skill } },
			{ name = "Set 3", items = { piece }, skills = { skill } } } } } })
	local gear, builds = addon.sets.gear.list, addon.sets.abilities.list
	eq(#gear, 3) eq(gear[1].name, "Set 1") eq(gear[2].name, "Set 3") eq(gear[3].name, "Set 1 2")
	eq(#builds, 2) eq(builds[1].spec, 1) eq(builds[1].gear, "Set 1") assert(builds[1].last)
	eq(builds[2].spec, nil) eq(builds[2].gear, "Set 3")
	addon:WearAbilities(builds[2]) has(chat[#chat], "Press Update")
	-- The oldest shape, only pieces.
	addon:OnRestore(3, { sets = { tank = { piece } } })
	eq(addon.sets.gear.list[1].name, "Tank") eq(addon.sets.abilities, nil)
end)

test("the new button is told about once", function()
	new_game() wear(item("Old Hat", "Head", { [AP] = 100 })) start(true)
	eq(#chat, 1) has(chat[1], 'pin "Gear Helper"')
	fire("UpdateInventory") tick() eq(#chat, 1)
	local saved = addon:OnSave(1) assert(saved.told)
	addon.told = false addon:OnRestore(1, saved) assert(addon.told)
end)

-- A made-up quest list. q: id, level, rewards and what differs from "nothing special".
local function facts(...)
	local quests = {}
	for i, q in ipairs({ ... }) do
		titles[q.id] = "Quest " .. q.id
		quests[i] = { q.id, q.id, q.zone or 1414, q.level or 5, q.lowest or 1, q.sides or 1, q.any or 0, q.before or {}, q.never or {},
			q.rewards or {}, q.anyCondition or 0, q.conditions or {} }
	end
	titles[9001], titles[9002], titles[9003], titles[9004] = "Everstar Grove", "Celestion", "Northern Wilds", "Algoroc"
	GearHelperQuestRewards = { quests = quests, zones = { [1414] = { 9001, 1 }, [248] = { 9002, 1 }, [35] = { 9003, 2 }, [13] = { 9004, 2 } } }
end
local function reward(id, name, slot, stats, more, who)
	more = more or {} more.id = id base[id] = item(name, slot, stats, more)
	return id * 10 + (who or 0)
end
-- The add-on's list as short text: "quest:place, ..."
local function coming()
	assert(addon:Scan())
	local out = {}
	for i, pick in ipairs((addon:Coming())) do out[i] = pick.quest .. ":" .. pick.name.text end
	return table.concat(out, ", ")
end
local function questing() new_game() wear(item("Old Claws", "WeaponPrimary", { [AP] = 100 }), item("Old Hat", "Head", { [AP] = 100 }), item("Old Boots", "Feet", { [AP] = 100 })) end

test("coming up: the window and its words", function()
	questing()
	facts({ id = 11, zone = 248, level = 7, rewards = { reward(501, "New Claws", "WeaponPrimary", { [AP] = 140 }, nil, 5) } },
		{ id = 12, level = 5, rewards = { reward(502, "Gloves", "Hands", { [AP] = 9 }) }, before = { 13 } }, { id = 13 },
		{ id = 14, level = 6, rewards = { reward(503, "Great Hat", "Head", { [AP] = 300 }) } },
		{ id = 15, level = 6, rewards = { reward(504, "Boots", "Feet", { [AP] = 200 }) } })
	log[14] = 1
	start() gear()
	eq(addon.wnd:FindChild("Empty").text, "Nothing in your bags is clearly better.")
	eq(#rows(), 4) eq(text(1, "Heading"), "Coming up")
	eq(text(2, "What"), "Weapon: 40% better") eq(text(2, "Why"), "From the quest Quest 11 in Celestion (level 7)")
	eq(text(3, "What"), "Head: much better") eq(text(3, "Why"), "From the quest Log 14, which you have now")
	eq(text(4, "What"), "Feet: much better") eq(rows()[2]:FindChild("Icon").data, base[501]) eq(rows()[2]:FindChild("Wear"), nil)
	eq(rows()[1].offsets[2], 58) eq(rows()[2].offsets[2], 92) eq(rows()[4].offsets[4], 266)
	eq(addon.wnd.offsets[4] - addon.wnd.offsets[2], 156 + 146 + 58 + 34 + 3 * 58)
	log[14], log[15] = 2, 3 addon:Refresh()
	eq(text(3, "Why"), "From the quest Log 14, ready to hand in")
	eq(text(4, "What"), "Hands: you wear nothing there now")
	eq(text(4, "Why"), "From the quest Quest 12 in Everstar Grove (level 5). First: Quest 13")
	eq(#chat, 0)
	-- Something in the bags: that's on top, and the rewards must beat it.
	carry(item("Bag Hat", "Head", { [AP] = 290 })) addon:OnChange() tick()
	eq(text(1, "What"), "Put on: Bag Hat") eq(text(2, "Heading"), "Coming up") eq(coming(), "11:Weapon, 12:Hands")
	carry() chat = {} Apollo.LoadForm = nil gear() eq(chat[2], "Gear Helper: coming up: Weapon: 40% better, from the quest Quest 11 in Celestion (level 7)")
end)

test("coming up: only quests the player can have", function()
	questing()
	local claws = reward(501, "New Claws", "WeaponPrimary", { [AP] = 150 }, nil, 5)
	start()
	local function gives(want, q, state)
		q.id, q.rewards = 11, q.rewards or { claws }
		log = { [1] = 3 } for id, value in pairs(state or {}) do log[id] = value end
		facts(q, { id = 12 }, { id = 13, before = { 12 } }, { id = 14, before = { 99 } }, { id = 15, before = { 16 } }, { id = 16, before = { 15 } }) addon.list = nil
		eq(coming(), want and "11:Weapon" or "")
		return want and select(1, addon:Coming())[1] or nil
	end
	gives(true, {})
	gives(false, {}, { [11] = 3 }) gives(true, {}, { [11] = 1 }) gives(true, {}, { [11] = 6 })   -- done, in the log, given up
	gives(true, { level = 8 }) gives(false, { level = 9 }) gives(false, { lowest = 9 }) gives(true, { level = 9 }, { [11] = 1 })
	gives(false, { sides = 2 }) gives(true, { sides = 3 })
	gives(true, { zone = 248 }) gives(false, { zone = 13 }) gives(false, { zone = 35 })   -- the other start
	gives(false, { never = { 12 } }, { [12] = 3 }) gives(false, { never = { 12 } }, { [12] = 1 }) gives(true, { never = { 12 } })
	-- Quests before it
	eq(gives(true, { before = { 12 } }).steps, 1) eq(gives(true, { before = { 12 } }, { [12] = 3 }).steps, 0)
	local pick = gives(true, { before = { 13 } }) eq(pick.steps, 2) eq(pick.first, "Quest 12")
	eq(gives(true, { before = { 13 } }, { [12] = 1 }).first, "Log 12") eq(gives(true, { before = { 77 } }, { [77] = 1 }).first, "Log 77")
	gives(false, { before = { 14 } }) gives(false, { before = { 12, 99 } }) gives(false, { before = { 15 } })
	eq(gives(true, { before = { 99, 13, 12 }, any = 1 }).steps, 1) gives(true, { before = { 99 } }, { [99] = 3 })
	-- Conditions: 13 is done, 11 is accepted, 20 isn't unknown, 23 isn't done
	eq(gives(true, { conditions = { 12, 13 } }).steps, 1) gives(true, { conditions = { 12, 11 } }, { [12] = 1 })
	gives(false, { conditions = { 12, 11 } }, { [12] = 3 }) gives(false, { conditions = { 99, 13 } }) gives(false, { conditions = { 12, 23 } }, { [12] = 3 })
	eq(gives(true, { conditions = { 12, 20 } }).steps, 1) gives(true, { conditions = { 99, 13, 12, 13 }, anyCondition = 1 })
	gives(false, { conditions = { 99, 13, 12, 13 } }) gives(true, { conditions = { 12, 10 } }) gives(false, { conditions = { 12, 10 } }, { [12] = 1 })
	-- Not in a starting zone any more; who's from where when the zone says nothing
	zone = 2480 gives(false, {}) gives(true, { zone = 248 }) zone = 10 gives(false, { zone = 248 }) gives(true, { zone = 248 }, { [12] = 3 })
	zone = nil gives(false, {}) zone = 14140
	me.faction = 166 gives(false, {}) gives(true, { sides = 2 }) me.faction = 1 gives(false, {}) me.faction = nil
	-- What it gives
	local function item_gives(want, ...) gives(want, { rewards = { reward(...) } }) end
	item_gives(false, 502, "Pistols", "WeaponPrimary", { [AP] = 900 }, nil, 7) item_gives(false, 503, "Plain", "WeaponPrimary", { [AP] = 108 }, nil, 5)
	item_gives(false, 504, "Newer", "WeaponPrimary", { [AP] = 101 }, { level = 8 }, 5) item_gives(false, 505, "Healer's", "WeaponPrimary", { [SP] = 900 }, nil, 5)
	item_gives(false, 506, "No", "WeaponPrimary", { [AP] = 900 }, { cant = true }, 5)
	reward(507, "Soon", "WeaponPrimary", { [AP] = 900 }, { cant = true }, 5)
	base[507].info.tLevelRequirement = { bRequirementMet = false, nLevelRequired = 7 }
	gives(true, { level = 7, rewards = { 5075 } }) gives(false, { level = 6, rewards = { 5075 } })
	base[507].info.tProfRequirement = { bRequirementMet = false } gives(false, { level = 7, rewards = { 5075 } })
	gives(false, { rewards = { 6660 } })   -- the game doesn't know the item
end)

test("coming up: one for each place, three at most, the soonest", function()
	questing()
	local hat = reward(501, "Hat", "Head", { [AP] = 200 })
	facts({ id = 11, level = 6, rewards = { hat } }, { id = 12, level = 5, rewards = { hat, reward(502, "Better Hat", "Head", { [AP] = 210 }) } },
		{ id = 13, level = 4, before = { 11 }, rewards = { hat } }, { id = 14, level = 5, rewards = { reward(503, "Gloves", "Hands", { [AP] = 5 }) } },
		{ id = 15, level = 5, rewards = { reward(504, "Pants", "Legs", { [AP] = 5 }) } },
		{ id = 16, level = 8, before = { 11 }, rewards = { reward(505, "Claws", "WeaponPrimary", { [AP] = 200 }, nil, 5) } })
	start() eq(coming(), "16:Weapon, 12:Head, 14:Hands") eq(addon:Coming()[2].item, base[502])
	eq(asked, 2) for _ = 1, 20 do fire("UpdateInventory") end tick() eq(asked, 2)   -- the window isn't open: nothing to look up
	local many = {}
	for _, slot in ipairs({ "Chest", "Shoulder", "Shields", "Gadget", "System", "Implant" }) do many[#many + 1] = item(slot, slot, { [AP] = 9 }) end
	carry(unpack(many)) gear() eq(#rows(), 6 + 2)   -- room for one
	many[7] = item("Augment", "Augment", {}) carry(unpack(many)) gear() eq(#rows(), 7)
end)

test("coming up: says nothing when the game doesn't tell enough", function()
	local function quiet(f)
		questing() facts({ id = 11, rewards = { reward(501, "Hat", "Head", { [AP] = 200 }) } }) f() start() gear() eq(#rows(), 0)
		fire("slash", "gearhelper", "debug") return copied
	end
	has(quiet(function() log = {} end), "quest log not told") has(quiet(function() log = { [7] = 1 } end), "quest log not told")
	has(quiet(function() QuestLib = nil end), "missing: QuestLib.GetAllEpisodes")
	quiet(function() QuestLib.IsInitialized = function() return false end end)
	has(quiet(function() GearHelperQuestRewards = nil end), "no quest list")
	has(quiet(function() GearHelperQuestRewards = { quests = { { 11 } }, zones = {} } end), "problem:")
	quiet(function() titles = {} end) quiet(function() titles[11] = "#11#" end) quiet(function() Apollo.GetString = nil end)
	-- No zone name: left out. The list handed over as a package works too.
	questing() facts({ id = 11, rewards = { reward(501, "Hat", "Head", { [AP] = 200 }) } }) titles[9001] = nil
	local list = GearHelperQuestRewards GearHelperQuestRewards = nil
	Apollo.GetPackage = function(name) assert(name == "GearHelper:QuestRewards") return { tPackage = list } end
	start() gear() eq(text(2, "Why"), "From the quest Quest 11 (level 5)")
	fire("slash", "gearhelper", "debug") has(copied, "side 1, zone 14140, 1 quests to have, 1 better") has(copied, "quest 11, item 501: Head: much better")
end)

test("the real quest list is sound, holds only numbers, and works", function()
	new_game()
	dofile(FACTS)
	local data, known, gear_quests = GearHelperQuestRewards, {}, 0
	for _, q in ipairs(data.quests) do
		eq(#q, 12) assert(not known[q[1]]) known[q[1]] = q
		for i, part in ipairs(q) do
			local list = i == 8 or i == 9 or i == 10 or i == 12
			eq(type(part), list and "table" or "number") if list then for _, n in ipairs(part) do eq(type(n), "number") end end
		end
		assert(data.zones[q[3]] and q[4] >= 1 and q[4] <= 50 and q[5] <= q[4] and q[6] >= 1 and q[6] <= 3, q[1]) eq(#q[12] % 2, 0)
		for _, n in ipairs(q[10]) do assert(({ [0] = 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 })[n % 10]) end
		if #q[10] > 0 then gear_quests = gear_quests + 1 end
	end
	assert(gear_quests > 150)
	for line in io.lines(FACTS) do if not line:find("^%-%-") and line:find('"') then has(line, "RegisterPackage") end end
	-- Every quest has a way out and nothing breaks, for each class, side and level.
	wear(item("Old Hat", "Head", { [AP] = 1 })) start() me.level = 5
	GameLib.IsZoneInZone = function(a, b) return a == b end
	Apollo.GetString = function(id) return "Text " .. id end
	Item.GetDataFromId = function(id) return item("Item " .. id, "Head", { [AP] = 100 }, { id = id }) end
	for _, class in ipairs({ 1, 2, 3, 4, 5, 7 }) do for _, faction in ipairs({ 166, 167 }) do for level = 3, 50, 4 do
		me.class, me.faction, me.level = class, faction, level
		zone = faction == 167 and (level < 6 and 1414 or 248) or (level < 6 and 1304 or 37)
		assert(addon:Scan()) local picks, why = addon:Coming() has(why, "quests to have")
		if level < 24 then assert(#picks == 1, class .. " " .. faction .. " " .. level .. " " .. why) end
		for _, pick in ipairs(picks) do assert(pick.level <= level + 3) local q = known[pick.quest] assert(q[6] == 3 or q[6] == (faction == 167 and 1 or 2)) end
	end end end
end)

-- Everything the add-on does, whatever happens.
local function everything()
	dofile(FILE)
	addon:OnRestore(3, { role = "tank" }) addon:OnLoad() tick() tick() tick()
	for _, e in ipairs({ "UpdateInventory", "PlayerEquippedItemChanged", "ItemModified", "UnitEnteredCombat", "Dialog_Close",
		"ItemConfirmSoulboundOnEquip", "PlayerLevelChange", "CharacterCreated", "ChangeWorld" }) do if handlers[e] then fire(e) end end
	for _, word in ipairs({ "", "help", "debug", "quiet", "quiet" }) do addon:OnSlash("gearhelper", word) tick() end
	addon:OnSlash() if addon.wnd then
		for i = 1, #windows do
			local name = windows[i].node.Name
			if name == "Wear" then addon:OnWear(windows[i], windows[i]) tick() end
			if name == "Icon" then addon:OnRowTooltip(windows[i], windows[i]) end
		end
	end
	addon:OnRole() addon:OnWear() addon:OnRowTooltip() addon:OnWearCheck()
	addon:OnDialog(9, quest(item("A", "Head", { [AP] = 500 }), item("B", "Head", { [AP] = 1 }))) tick()
	if Tooltip and Tooltip.GetItemTooltipForm then eq(Tooltip.GetItemTooltipForm("c", "w", item("A", "Head", { [AP] = 500 }), {}), "one") end
	addon:OnSave(3) addon:OnClose() addon:OnCloseCopy()
end
local function full_game()
	new_game()
	wear(item("Old Hat", "Head", { [AP] = 100 })) carry(item("New Hat", "Head", { [AP] = 200 }))
	equip = function() return 0 end
	facts({ id = 11, rewards = { reward(501, "Newest Hat", "Head", { [AP] = 300 }) }, before = { 12 } }, { id = 12 })
	Tooltip.GetItemTooltipForm = function() return "one", "two" end
end
test("any missing or broken part of the game", function()
	full_game() everything()
	local count = 0
	for _, library in ipairs({ "GameLib", "Item", "Unit", "Quest", "DialogSys", "Tooltip", "ApolloTimer", "ChatSystemLib", "XmlDoc", "Print", "QuestLib" }) do
		full_game() _G[library] = nil everything()
		full_game()
		for name in pairs(type(_G[library]) == "table" and _G[library] or {}) do
			full_game() _G[library][name] = nil everything() count = count + 1
			if type(_G[library] and _G[library][name]) == "nil" and name:match("^[GCEI]") and not name:match("^CodeEnum") and library ~= "Tooltip" then
				full_game() _G[library][name] = function() error("broken") end everything() count = count + 1
			end
		end
	end
	for _, name in ipairs({ "LoadForm", "GetAddon", "RegisterEventHandler", "RegisterSlashCommand", "GetString", "GetPackage" }) do
		full_game() Apollo[name] = nil everything() count = count + 1
	end
	full_game() local unit = GameLib.GetPlayerUnit()
	for name in pairs(unit) do
		full_game() GameLib.GetPlayerUnit()[name] = nil everything()
		full_game() GameLib.GetPlayerUnit()[name] = function() return nil end everything() count = count + 2
	end
	full_game()
	for name, value in pairs(worn[SLOT.Head]) do if type(value) == "function" then
		full_game() worn[SLOT.Head][name], bags[1][name] = nil, nil everything() count = count + 1
	end end
	for name in pairs(worn[SLOT.Head].info) do
		full_game() worn[SLOT.Head].info[name], bags[1].info[name] = nil, nil everything()
		full_game() worn[SLOT.Head].info[name], bags[1].info[name] = "junk", "junk" everything() count = count + 2
	end
	full_game() local real = fake_window({})
	for name, value in pairs(real) do if type(value) == "function" then
		full_game() local load = Apollo.LoadForm
		Apollo.LoadForm = function(...) local wnd = load(...) wnd[name] = nil return wnd end everything() count = count + 1
	end end
	print("  " .. count .. " parts taken away")
	-- Unreadable gear is never "nothing better".
	full_game() Item.GetDetailedInfo = nil start() gear() has(addon.wnd:FindChild("Empty").text, "didn't show all")
	full_game() GameLib.GetPlayerUnit = function() return nil end start() gear() has(addon.wnd:FindChild("Empty").text, "isn't loaded yet")
end)

test("every weight is for a real stat, and the form is sound", function()
	full_game() start() gear() fire("slash", "gearhelper", "debug")
	local function walk(node)
		for _, kid in ipairs(node) do walk(kid) end
		if node.Class == "Button" or node.Class == "ActionConfirmButton" then eq(node.RelativeToClient, 0) eq(node.NoClip, 1) end
		if node.__XmlNode ~= "Event" and node.__XmlNode ~= "Forms" then assert(node.LAnchorOffset and node.BAnchorPoint, node.Name) end
	end
	walk(forms)
	if not arg[1] then return print("  (no game folder given: pictures not checked)") end
	local want = { ["CRB_Basekit:kitIcon_Holo_UpArrow"] = true, UI_TextHoloTitle = true }
	local function collect(node)
		for _, key in ipairs({ "Base", "Font", "Template", "TextColor", "NormalTextColor", "PressedTextColor", "FlybyTextColor", "PressedFlybyTextColor" }) do
			if node[key] and node[key] ~= "white" then want[node[key]] = true end
		end
		for _, kid in ipairs(node) do collect(kid) end
	end
	collect(forms)
	for what in pairs(want) do
		local found = os.execute("grep -rqF --include=*.xml --include=*.lua '\"" .. what .. "\"' '" .. arg[1] .. "'")
		assert(found == 0 or found == true, "not in the game's files: " .. what) print("  in the game's files: " .. what)
	end
end)

-- Every number in docs/weights.md against what the add-on uses, for each class, role and level column.
test("weights are the ones in docs/weights.md", function()
	local ID = { ["assault power"] = 35, ["support power"] = 36, vigor = 57, ["crit severity"] = 47, severity = 47,
		["critical hit severity"] = 47, ["crit chance"] = 34, crit = 34, ["critical hit chance"] = 34, ["multi-hit chance"] = 29,
		["multi-hit"] = 29, ["multi-hit severity"] = 60, ["armor pierce"] = 59, health = 7, armor = 42, ["shield capacity"] = 41,
		["glance chance"] = 58, ["glance mitigation"] = 61, ["deflect chance"] = 33, ["critical mitigation"] = 37,
		intensity = 56, ["focus pool"] = 5, ["focus recovery"] = 6, strikethrough = 32 }
	local want = {}   -- [class][role][column][stat id, or "after"]
	local function put(class, role, column, name, cell)
		local after = name:find("after cap", 1, true)
		local stat = name:gsub("%b()", ""):gsub(",.*", ""):gsub(" to cap", ""):gsub(" after cap", ""):gsub("^%s+", ""):gsub("%s+$", "")
		local number = tonumber(cell:match("^%s*([%d%.]+)"))
		assert(ID[stat] and number, "can't read: " .. name .. " | " .. cell)
		local at = want
		for _, key in ipairs({ class, role, column }) do at[key] = at[key] or {} at = at[key] end
		at[after and "after" or ID[stat]] = number
	end
	local function split(text, by)
		local out = {}
		for part in (text .. by):gmatch("(.-)" .. by) do out[#out + 1] = part end
		return out
	end
	local section, count = nil, 0
	for line in io.lines("docs/weights.md") do
		if line:match("^##") then section = line end
		if line:match("^| ") and not line:match("^| Stat") then
			local cells = split(line:sub(2), "|")
			local name = cells[1]:lower()
			if name:find("confidence", 1, true) then name = nil end
			if name and section:find("^## 2%. Stalker") then
				for i, at in ipairs({ { "damage", 1 }, { "damage", 2 }, { "tank", 1 }, { "tank", 2 }, { "questing", 1 } }) do
					put("Stalker", at[1], at[2], name, cells[i + 1]) count = count + 1
				end
			elseif name and section:find("^## 3%.") then
				for i, class in ipairs({ "Warrior", "Engineer", "Medic", "Esper", "Spellslinger" }) do
					for column, cell in ipairs(split(cells[i + 1], "/")) do put(class, "damage", column, name, cell) count = count + 1 end
				end
			elseif name and section:find("^### Warrior and Engineer tank") then
				for column = 1, 2 do
					local names, numbers = split(name, "/"), split(#split(name, "/") > 1 and cells[column + 1] or cells[column + 1]:gsub("%(.*", ""), "/")
					eq(#names, #numbers)
					for i = 1, #names do
						for _, class in ipairs({ "Warrior", "Engineer" }) do put(class, "tank", column, names[i], numbers[i]) count = count + 1 end
					end
				end
			elseif name and section:find("^### Healers") then
				for i, classes in ipairs({ { "Medic" }, { "Esper", "Spellslinger" } }) do
					local both = split(cells[i + 1], "/")
					for column = 1, 2 do
						for _, stat in ipairs(split(name, ",")) do
							for _, class in ipairs(classes) do put(class, "healing", column, stat, both[column] or both[1]) count = count + 1 end
						end
					end
				end
			end
		end
	end
	for class, roles in pairs(want) do
		for role, columns in pairs(roles) do
			for column, numbers in pairs(columns) do
				-- Said in the text: AP 1 and SP .1 for damage, SP 1 for tanks and healers, armor and the like as the Stalker's.
				if role == "damage" and class ~= "Stalker" then
					numbers[35], numbers[36] = 1, .1
					for _, id in ipairs({ 7, 42, 41, 58, 61, 33, 37 }) do numbers[id] = want.Stalker.damage[column][id] end
				elseif role ~= "damage" and class ~= "Stalker" then numbers[36] = 1 end
				new_game(GameLib and GameLib.CodeEnumClass[class], column == 2 and 50 or 10) start()
				local me = addon:Player(role)
				eq(me.class, class)
				local where = class .. " " .. role .. " " .. column .. " "
				for id, number in pairs(numbers) do
					if id == "after" then eq(where .. "after " .. me.strikeAfter, where .. "after " .. number)
					else eq(where .. id .. " " .. (me.weights[id] or 0), where .. id .. " " .. number) end
				end
				for id, worth in pairs(me.weights) do
					if not numbers[id] and worth ~= 0 then
						error(where .. id .. " isn't in the document")
					end
				end
				if numbers[32] and numbers[32] > 0 then eq(me.strike, numbers[32]) end
			end
		end
	end
	assert(count > 250, count) print("  " .. count .. " numbers compared")
end)

for _, t in ipairs(tests) do
	local ok, problem = xpcall(t[2], debug.traceback)
	print((ok and "ok    " or "FAIL  ") .. t[1])
	if not ok then print(problem) os.exit(1) end
end
print("ALL OK")
