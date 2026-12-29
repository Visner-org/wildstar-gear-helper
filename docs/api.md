# WildStar add-on API facts for Gear Helper

Client build 16042. File names are the game's own Lua (`UI/...` in ClientData.archive). `data.xml` is `UI/LuaDocData/data.xml`, the source of the help file.

- **PROVEN**: the game's own Lua does it (file:line given), or FightNotes did it on this server.
- **PROVEN (exe)**: read from the client program's code on disk. Strong, but not run live.
- **DOCUMENTED**: only the help file says so. **GUESS**: neither.

Snippets here are ours. They pass a syntax check and ran against a small fake of the game; none has run in the real game yet.
Numbers (stat ids, conversions, slots) are in [stat-numbers.md](stat-numbers.md).

## 1. Items worn and carried

| Call | Gives | Mark |
|---|---|---|
| `GameLib.GetPlayerUnit()` | the player; may be nil while loading, also check `:IsValid()` (ActionBarFrame.lua:139) | PROVEN |
| `unit:GetEquippedItems()` | plain list of Item. Also holds worn bags, tool etc: filter on `item:GetSlot()` (Character.lua:682, 1027) | PROVEN |
| `unit:GetInventoryItems()` | list of `{itemInBag = Item, nBagSlot = n}` (InventoryBag.lua:619). Player only; empty for others (data.xml:8449) | PROVEN |
| `nBagSlot` | counts from 0 | PROVEN (exe) |
| `unit:GetSupplySatchelItems(0)` | crafting materials only; ignore for gear (SupplySatchel.lua:123) | PROVEN |
| `unit:GetBankItems()` | list of `{itemInSlot = Item, nBagSlot = n}`. No stock code uses it | PROVEN (exe) for names; whether it is filled away from a bank is a GUESS |
| `GameLib.GetBagItem(n)` | Item or nil, n counts from **1** | PROVEN (exe) |
| `item:GetInventoryId()` | place*256 + slot from 0. Place 0 = worn, 1 = bags. Is 0 for an item you don't own **and** possibly for the worn chest (Costumes.lua:1215 tests for 0) | PROVEN (exe) |

`item:GetSlot()` values are `GameLib.CodeEnumEquippedItems`: Chest 0, Legs, Head, Shoulder, Feet, Hands, WeaponTool, WeaponAttachment, System, Augment, Implant, Gadget, Shields, WeaponPrimary (Character.lua:1521-1537). Use the enum names. WeaponPrimary is 16 (ActionBarFrame.lua:141). There is one of each, so no "two rings" problem.

**Events** (register with `Apollo.RegisterEventHandler(name, "Method", self)`)

| Event | Args | Mark |
|---|---|---|
| `UpdateInventory` | none; something added, removed or moved | PROVEN InventoryBag.lua:184 |
| `PlayerEquippedItemChanged` | eSlot, itemNew, itemOld (either item may be nil) | PROVEN InventoryBag.lua:198, 670; Character.lua:262 |
| `ItemModified` | item; a rune changed | DOCUMENTED data.xml:887 |
| `ItemAdded` | itemBase, nCount, eReason, itemInstance | DOCUMENTED data.xml:918 |
| `ItemRemoved` | item, nCount, eReason | DOCUMENTED data.xml:924 |
| `ItemDurabilityUpdate` | item, nPrevious | DOCUMENTED data.xml:890 |
| `PersonaUpdateCharacterStats` | stats changed | PROVEN Character.lua:224 |
| `PlayerLevelChange`, `CharacterCreated`, `ChangeWorld` | | PROVEN FightNotes, live |

`UpdateInventory` can come in bursts, so wait a moment and scan once:

```lua
function GearHelper:OnInventoryChanged()
	self.scanTimer = ApolloTimer.Create(0.5, false, "Scan", self) -- keep the reference or it is collected
end

function GearHelper:Scan()
	local unit = GameLib.GetPlayerUnit()
	if not unit or not unit:IsValid() then return end
	local worn, bags = {}, {}
	for _, item in ipairs(unit:GetEquippedItems() or {}) do
		worn[item:GetSlot()] = item
	end
	for _, entry in ipairs(unit:GetInventoryItems() or {}) do
		local item = entry.itemInBag
		if item and item:IsEquippable() then
			bags[#bags + 1] = { item = item, slot = item:GetSlot(), bagIndex = entry.nBagSlot + 1 }
		end
	end
	self.worn, self.bags = worn, bags
end
```

## 2. What an item has

### Methods
- `item:IsEquippable()` = it is gear. `item:CanEquip()` = this player may wear it now. Stock test for "can't use": `item:IsEquippable() and not item:CanEquip()` (ToolTips.lua:2271). PROVEN. Prefer this to checking level, class and proficiency yourself.
- `item:GetEquippedItemForItemType()` = what is worn in that item's place, or nil (InventoryBag.lua:838, Dialog.lua). PROVEN. Works for quest rewards too.
- `GetName() GetIcon() GetItemQuality() GetItemId() GetSlot() GetInventoryId() GetChatLinkString() CanSalvage()`: PROVEN.
- `GetSlotName() GetItemPower() GetPowerLevel() GetEffectiveLevel() GetRequiredLevel() GetProficiencyInfo() IsSoulbound() GetDurability() GetMaxDurability() GetSetBonuses() GetRuneSlots()`: DOCUMENTED (help: Classes/Item). `GetRuneSlots()` is PROVEN too (ToolTips.lua:1490).
- `Item.GetPropertyName(eProperty)` = the stat's name in the player's language (ToolTips.lua:1343). PROVEN.
- Quality (`Item.CodeEnumItemQuality`): Inferior 1, Average, Good, Excellent, Superb, Legendary, Artifact 7.
- Help marks `Item.GetArmor`, `Item.GetWeaponPower` and similar as deprecated: use the detailed info.

### Detailed info
`Item.GetDetailedInfo(item [, itemCompare])` returns `{tPrimary = {...}, tCompare = {...}}`; `tCompare` only when comparing. PROVEN ToolTips.lua:2209, Util/ItemWindowSubclass.lua:46.

Fields below: PROVEN where ToolTips.lua uses them, else PROVEN (exe). **Parts that don't apply are missing (nil), so check each one.**

- `strName nId eFamily eCategory eType eQuality nItemLevel nEffectiveLevel nPrimeTier bPvpGear`
- `tLevelRequirement{nLevelRequired,bRequirementMet}`; `tClassRequirement tRaceRequirement tFactionRequirement tProfRequirement tUseRequirement`, each with `bRequirementMet`
- `arAllowedSlots[{eEquippedId,strName}]`
- `tBind{bOnEquip,bOnPickup,bSoulbound,bNoTrade}`, `tUnique{bUnique,bEquipped,nCount}`, `tDurability{nMax,nCurrent}`
- `bSalvagable` (spelled like this; help says `bSalvage`), `bAutoSalvage`
- **`arInnateProperties`**: main numbers: Assault/Support Power Rating, Armor, Shield (ToolTips.lua:1332)
- **`arBudgetBasedProperties`**: the other stats (ToolTips.lua:~1400)
- `tRunes{nMinimum,nMaximum,nAbsoluteMax,arRuneSlots[{eElement,bDisabled,itemRune,arProperties[{eProperty,nValue}],arSpells,arSets}]}`
- `arSets[{strName,nPower,nMaxPower,arBonuses[{bIsActive,nPower,splBonus | eProperty,nValue,nScalar}]}]`
- `arSpells[{strName,strFlavor,bActivate,bOnEquip,bProc,strFailure,splData}]`: special effects, text only. They can't be scored by number.
- `tUndefinedProperties{nRandomProperties,...}`: random stats not rolled yet (possible on a reward preview)

Both property lists hold:
`{eProperty, nValue, nDiff, nSortOrder, bPercentage, bSeconds, bInverseCompare}`
- `eProperty` is a `Unit.CodeEnumProperties` number. `nValue` may be nil: use `or 0`.
- `nDiff` (only with a compare) = this item minus the other. A stat only the other item has shows up as nValue 0 with a negative nDiff (ToolTips.lua:1351). For scoring, call without a compare.
- `bInverseCompare` = lower is better (shield delays).
- Rune stats are a separate list, and the tooltip draws them separately. That the budget list leaves runes out is a GUESS: check one runed item live before adding both.

**Old stats:** Strength (Brutality), Dexterity (Finesse), Technology (Tech), Magic (Moxie), Wisdom (Insight) and Stamina (Grit) are dead: worth 0 in UnitProperty2.tbl and in every class's bonus table. They stay in the enum, and 76 armor/weapon rows still carry Brutality. Score them 0. The final names are in stat-numbers.md.

**Which role an item is for:** `Assault Power Rating` (35) against `Support Power Rating` (36) is the main sign. Tanks use both: each tank stance turns part of Support into Strikethrough.

```lua
local function addStats(totals, list)
	for _, p in ipairs(list or {}) do
		totals[p.eProperty] = (totals[p.eProperty] or 0) + (p.nValue or 0)
	end
end

function GearHelper:Stats(item)
	local info = Item.GetDetailedInfo(item)
	local t = info and info.tPrimary
	if not t then return {} end
	local totals = {}
	addStats(totals, t.arInnateProperties)
	addStats(totals, t.arBudgetBasedProperties)
	for _, slot in ipairs(t.tRunes and t.tRunes.arRuneSlots or {}) do
		if slot.itemRune and not slot.bDisabled then addStats(totals, slot.arProperties) end
	end
	return totals, t
end

function GearHelper:Score(item, weights) -- weights[eProperty] = worth of one point
	local score = 0
	for property, value in pairs(self:Stats(item)) do
		score = score + value * (weights[property] or 0)
	end
	return score
end
```

## 3. Player: class, level, role, stats

- `unit:GetClassId()` against `GameLib.CodeEnumClass` (Character.lua:1346). PROVEN. Warrior 1, Engineer 2, Esper 3, Medic 4, Stalker 5, Spellslinger 7.
- `unit:GetLevel()`, `unit:GetEffectiveLevel()`, `unit:GetBasicStats()` (Character.lua:1288). The conversions use the effective level. PROVEN (exe).
- `unit:GetUnitProperty(Unit.CodeEnumProperties.X).fValue` = raw total rating (Character.lua:748-1000). PROVEN.
- These return a **table** `{nAmount = percent, eDRState = ...}` (Character.lua:748-1000; help wrongly says a number for some). PROVEN: `GetStrikethroughChance GetCritChance GetCritSeverity GetMultiHitChance GetMultiHitAmount GetVigor GetTenacity GetArmorPierce GetPhysicalMitigation GetTechMitigation GetMagicMitigation GetToughness GetGlanceAmount GetGlanceChance GetCriticalMitigation GetDeflectChance GetDeflectCritChance GetLifesteal GetFocusRegenInCombat GetIntensity GetHope`
- `eDRState` = `Unit.CodeEnumDiminishingReturnState` Linear / SoftCap / HardCap (Character.lua:1134). PROVEN. **An easy "you have enough of this" check.**
- Plain numbers (Character.lua:1097-1115): `GetAssaultPower() GetSupportPower() GetMaxHealth() GetShieldCapacityMax() GetEffectiveItemLevel()`. PROVEN.
- Rating to percent: formula and rows in stat-numbers.md. PROVEN (exe), not compared with live numbers.

**Role.** The game stores no "I am a tank" flag:
- `MatchMakingLib.GetEligibleRoles()` = what the class can be, against `MatchMakingLib.Roles.Tank / Healer / DPS` (MatchMaker.lua:890, ConfirmRole.lua:115). PROVEN. The role ticked in the group finder is only that add-on's saved setting (ConfirmRole.lua:56).
- Stance: `GameLib.GetCurrentClassInnateAbilityIndex()`. It exists (help and exe) but no stock Lua calls it: DOCUMENTED. The setter, `SetCurrentClassInnateAbilityIndex(n)`, counts from 1 (ActionBarFrame.lua:369-392): PROVEN. Meaning by the game tables:

| Class | 1 | 2 | 3 |
|---|---|---|---|
| Warrior | Onslaught: damage | Juggernaut: **tank** | |
| Engineer | Eradicate: damage | Provoke: **tank** | |
| Stalker | Lethal: damage | Evasive: **tank** | Agile: balanced |
| Esper, Medic, Spellslinger | only one: can't tell healing from damage | | |

  That the getter counts the same way is a GUESS until tried. So: guess from the stance, and let the player choose and save it.
- Tank stances: 20% less Assault Power Rating. Juggernaut +5% health and +5% deflect; Provoke +5% health and +10% glance; Evasive +20% armor.

```lua
function GearHelper:GuessRole()
	local unit = GameLib.GetPlayerUnit()
	if not unit then return nil end
	local C, class = GameLib.CodeEnumClass, unit:GetClassId()
	if class == C.Warrior or class == C.Engineer or class == C.Stalker then
		return GameLib.GetCurrentClassInnateAbilityIndex() == 2 and "tank" or "damage"
	end
	return "damage" -- or healing: only the player knows
end

function GearHelper:NearCap(unit)
	local crit = unit:GetCritChance()
	return crit.eDRState ~= Unit.CodeEnumDiminishingReturnState.Linear, crit.nAmount
end
```

## 4. Quest rewards and tooltips

### Rewards. PROVEN
- `Dialog_ShowState(eState, queCurrent)` opens or changes the talk window; `Dialog_Close` ends it (Dialog.lua:84-85, 122).
- `queCurrent:GetRewardData()` = `{arFixedRewards, arRewardChoices}`. Each reward: `{idReward, eType, itemReward, nAmount}`; `itemReward` is an Item when `eType == Quest.Quest2RewardType_Item` (Dialog.lua:566-660). Also `DialogSys.GetViewableQuest(idQuest)`.
- When handing in (`DialogSys.DialogState_QuestComplete`) each choice is a `ResponseItem` window in `Dialog.wndPlayer`'s `ResponseItemContainer` (Dialog.lua:204-210). `ResponseItemBtn:GetData()` is the response; `:GetRewardId()` matches `idReward`.
- First click picks, second click takes (Dialog.lua:262-279). `drResponse:Select()` takes it for good: **never call it.**
- The list is rebuilt on every state (Dialog.lua:159), so our mark vanishes with it. No cleanup.

Marking a row: PROVEN parts (`FindChild`, `AddPixie` as in Util/ItemWindowSubclass.lua:52-70), but reaching into the Dialog add-on is a GUESS: only `Apollo.GetAddon("X")` for "is it there" has a stock example (PathFrame.lua:102). DOCUMENTED that it returns the add-on's table. Order of handlers isn't promised, so wait a tick. Always have a fallback (chat line or own window).

```lua
function GearHelper:OnDialogState(eState, quest)
	if eState ~= DialogSys.DialogState_QuestComplete or not quest then return end
	self.rewardQuest = quest
	self.rewardTimer = ApolloTimer.Create(0.1, false, "MarkReward", self)
end

function GearHelper:MarkReward()
	local rewards = self.rewardQuest and self.rewardQuest:GetRewardData()
	local bestId, bestGain = nil, 0
	for _, r in ipairs(rewards and rewards.arRewardChoices or {}) do
		if r.eType == Quest.Quest2RewardType_Item and r.itemReward and r.itemReward:CanEquip() then
			local worn = r.itemReward:GetEquippedItemForItemType()
			local gain = self:Score(r.itemReward, self.weights) - (worn and self:Score(worn, self.weights) or 0)
			if gain > bestGain then bestId, bestGain = r.idReward, gain end
		end
	end
	if not bestId then return end
	pcall(function()
		local list = Apollo.GetAddon("Dialog").wndPlayer:FindChild("ResponseItemContainer")
		for _, row in ipairs(list:GetChildren()) do
			local button = row:FindChild("ResponseItemBtn")
			local response = button and button:GetData()
			if response and response:GetRewardId() == bestId then
				row:AddPixie({ strSprite = "CRB_Basekit:kitIcon_Green_Checkmark",
					loc = { fPoints = { 1, 0.5, 1, 0.5 }, nOffsets = { -36, -14, -8, 14 } } })
			end
		end
	end)
end
```
(If the picture lands under the button, add it to `ResponseItemBtn` instead: a layout GUESS.)

### Tooltips
- Everyone calls `Tooltip.GetItemTooltipForm(self, wndControl, item, tFlags, nCount)`, a plain Lua function that the ToolTips add-on puts in place (ToolTips.lua:2811) and callers look up each time. It returns **two** windows, and callers use them (ToolTips.lua:2341). PROVEN.
- `tFlags.strAppend` is a stock flag that adds text at the bottom (ToolTips.lua:2115, 2298, 2316; used by Costumes.lua:1562-1576). Takes markup such as `<P TextColor="Reddish">`. PROVEN.
- So wrap the function, add our text to `strAppend`, call the old one, return everything. No stock window is touched. The wrap itself is a GUESS until tried live.
- It is set only once ToolTips' form has loaded (ToolTips.lua:358-383), later than our `OnLoad`. Retry until it exists. Pass on `nil` items.

```lua
function GearHelper:HookTooltips()
	if self.tooltipHooked then return end
	if not (Tooltip and Tooltip.GetItemTooltipForm) then
		self.hookTimer = ApolloTimer.Create(1, false, "HookTooltips", self)
		return
	end
	self.tooltipHooked = true
	local original = Tooltip.GetItemTooltipForm
	Tooltip.GetItemTooltipForm = function(caller, wnd, item, flags, ...)
		local ok, line = pcall(self.TooltipLine, self, item)
		if ok and line then
			local copy = {}
			for k, v in pairs(flags or {}) do copy[k] = v end
			copy.strAppend = (copy.strAppend or "") .. line
			flags = copy
		end
		return original(caller, wnd, item, flags, ...)
	end
end

function GearHelper:TooltipLine(item)
	if not item or not Item.isInstance(item) and not Item.isData(item) then return nil end
	if not item:IsEquippable() then return nil end
	return '<P Font="CRB_InterfaceMedium" TextColor="UI_TextHoloBodyCyan">Gear Helper: better for you</P>'
end
```

## 5. Putting an item on

It is possible, with limits. The functions have no description in the help (data.xml:5203-5213) and no stock code uses them, so **nothing here has been tried live**. All PROVEN (exe):

- `GameLib.EquipBagItem(n)`: n counts from 1, so `nBagSlot + 1`. The game picks the place. It takes the same path as dragging the item.
- `GameLib.CanEquipBagItem(n)`: the same checks, does nothing.
- Both return `GameLib.CodeEnumEquipItemResult`: Ok 0, Cooldown 1, LevelTooLow 2, WrongClass 3, WrongRace 4, Invalid 5 (all else).
- I found no "must be a real click" check on it. Still, call it only from a button.
- **Refused in combat**, and while another swap is under way.
- **Ok doesn't mean worn.** An item that binds when equipped, or that can still be refunded, returns Ok but only fires `ItemConfirmSoulboundOnEquip` / `ItemConfirmClearRestockOnEquip`. The Character add-on then shows its own yes/no window (Character.lua:231, 1478-1490; PROVEN), which the player must click. Most gear binds on equip or pickup, so expect this often.
- It really is on when `PlayerEquippedItemChanged` arrives. Equip one at a time and wait for it. Slots shift after each swap: scan again.

```lua
function GearHelper:OnWearClick(wndHandler, wndControl)
	local pick = wndControl:GetData()
	local unit = GameLib.GetPlayerUnit()
	if not pick or not unit or unit:IsInCombat() then return end
	local now = GameLib.GetBagItem(pick.bagIndex)
	if not now or now:GetInventoryId() ~= pick.item:GetInventoryId() or now:GetItemId() ~= pick.item:GetItemId() then
		return self:Scan() -- the bags changed
	end
	local result = GameLib.EquipBagItem(pick.bagIndex)
	if result ~= GameLib.CodeEnumEquipItemResult.Ok then self:Say("can't wear that now") end
end
```

## 6. Window, saving, menu

- **No XML file needed**: `XmlDoc.CreateFromTable({...})` + `Apollo.LoadForm(doc, "Name", parent, self)`. PROVEN FightNotes, live. Parts are `__XmlNode = "Form" / "Control" / "Event"`.
- Known good from FightNotes: `Template = "Holo_Medium"`, button `Base = "BK3:btnHolo_Blue_Med"`, fonts `CRB_Button`, `CRB_InterfaceMedium`, colours `UI_TextHoloBody`, `UI_BtnTextHoloNormal`. Buttons need `RelativeToClient = 0, NoClip = 1`, or low ones take clicks only in their upper half.
- **Item icon, simple**: `wnd:SetSprite(item:GetIcon())`. PROVEN.
- **Item icon, with quality frame**: XML `Class="Window" Subclass="ItemWindowSubclass"` (135 uses in stock XML), then `wnd:GetWindowSubclass():SetItem(item)` (Challenges/ChallengeLog.lua:670). PROVEN in XML files; from a Lua table a GUESS. Its frames: `BK3:UI_RarityBorder_` + Grey White Green Blue Purple Orange Pink. Colours: `ItemQuality_Inferior` ... `ItemQuality_Artifact` (ChatLog.lua:57).
- **List**: a Window with `VScroll = 1`; load a row form into it per item, then `list:ArrangeChildrenVert(Window.CodeEnumArrangeOrigin.LeftOrTop)`; clear with `list:DestroyChildren()` (ActionBarFrame.lua:363-383). PROVEN.
- **Tooltip on a row**: event `GenerateTooltip` with handler `(wndHandler, wndControl, eType, arg1, arg2)` calling `Tooltip.GetItemTooltipForm` (Dialog.xml:37, Dialog.lua:732). The control must not have `IgnoreMouse`. PROVEN.
- **Marks that exist** (in stock files): `CRB_Basekit:kitIcon_Holo_UpArrow`, `CRB_Basekit:kitIcon_Green_Checkmark`, `CRB_Basekit:kitIcon_Holo_Checkmark`, `CRB_DialogSprites:sprDialog_Icon_Check`. Can't use: `ClientSprites:Icon_Windows_UI_CRB_Tooltip_Restricted`.
- **More fonts**: `CRB_InterfaceSmall`, `CRB_InterfaceSmall_O`, `CRB_Header9`, `CRB_Header11`, `CRB_HeaderSmall`.
- **ActionConfirmButton** is needed only for actions such as copying to the clipboard, salvaging, or the bind confirm (list at data.xml:4630-4663). Not for `EquipBagItem`.
- **Slash command**: `Apollo.RegisterSlashCommand("gearhelper", "OnSlash", self)`; handler `(strCommand, strArgs)`. PROVEN FightNotes.
- **Saving**: `OnSave(eLevel)` returns a plain table, `OnRestore(eLevel, tData)` gets it back; `GameLib.CodeEnumAddonSaveLevel.Character` for one character (ImprovedSalvage.lua:33-47). PROVEN. Written only at logout or `/reloadui`. Items can't be saved, only ids and numbers.
- **Interface menu**: fire `InterfaceMenuList_NewAddOn` with name and `{eventToFire, keybindName or "", iconSprite or ""}`; do it at load and again on `InterfaceMenuListHasLoaded` (Character.lua:219-220, 343-345). An empty icon shows the first letter (InterfaceMenuList.lua:183). PROVEN.
- **toc.xml**: `APIVersion="16"` (FightNotes). `Apollo.RegisterAddon(self, false, "", {})`; the last list names add-ons that must load first, and we fail to load if one is missing (DOCUMENTED). Leave it empty: players may have replaced ToolTips or Dialog.

```lua
local GearHelper = {}
GearHelper.__index = GearHelper

local function at(node, l, t, r, b, left, top, right, bottom)
	node.LAnchorPoint, node.TAnchorPoint, node.RAnchorPoint, node.BAnchorPoint = l, t, r, b
	node.LAnchorOffset, node.TAnchorOffset, node.RAnchorOffset, node.BAnchorOffset = left, top, right, bottom
	return node
end

local function forms()
	return { __XmlNode = "Forms",
		at({ __XmlNode = "Form", Name = "GearList", Class = "Window", Template = "Holo_Medium", UseTemplateBG = 1,
			Border = 1, Picture = 0, Moveable = 1, Escapable = 1, Overlapped = 1, SwallowMouseClicks = 1,
			BGColor = "white", TextColor = "white",
			at({ __XmlNode = "Control", Name = "Rows", Class = "Window", VScroll = 1, AutoHideScroll = 1,
				RelativeToClient = 1, BGColor = "white" }, 0, 0, 1, 1, 20, 40, -20, -40),
		}, 0.5, 0.5, 0.5, 0.5, -230, -220, 230, 220),
		at({ __XmlNode = "Form", Name = "GearRow", Class = "Window", RelativeToClient = 1, BGColor = "white",
			at({ __XmlNode = "Control", Name = "Icon", Class = "Window", Picture = 1, BGColor = "white", RelativeToClient = 1,
				{ __XmlNode = "Event", Name = "GenerateTooltip", Function = "OnRowTooltip" } }, 0, 0, 0, 0, 4, 4, 40, 40),
			at({ __XmlNode = "Control", Name = "Words", Class = "Window", Font = "CRB_InterfaceMedium",
				TextColor = "UI_TextHoloBody", BGColor = "white", RelativeToClient = 1, IgnoreMouse = 1,
				DT_VCENTER = 1 }, 0, 0, 1, 1, 50, 0, -8, 0),
		}, 0, 0, 1, 0, 0, 0, -12, 44),
	}
end

function GearHelper:OnLoad()
	Apollo.RegisterSlashCommand("gearhelper", "OnSlash", self)
	Apollo.RegisterEventHandler("UpdateInventory", "OnInventoryChanged", self)
	Apollo.RegisterEventHandler("PlayerEquippedItemChanged", "OnInventoryChanged", self)
	Apollo.RegisterEventHandler("Dialog_ShowState", "OnDialogState", self)
	Apollo.RegisterEventHandler("InterfaceMenuListHasLoaded", "OnMenuLoaded", self)
	Apollo.RegisterEventHandler("GearHelper_Toggle", "OnSlash", self)
	self:OnMenuLoaded()
	self:HookTooltips()
end

function GearHelper:OnMenuLoaded()
	Event_FireGenericEvent("InterfaceMenuList_NewAddOn", "Gear Helper", { "GearHelper_Toggle", "", "" })
end

function GearHelper:OnSlash()
	if self.wnd and self.wnd:IsValid() then self.wnd:Destroy() self.wnd = nil return end
	self:Scan()
	self.doc = self.doc or XmlDoc.CreateFromTable(forms())
	self.wnd = Apollo.LoadForm(self.doc, "GearList", nil, self)
	local list = self.wnd:FindChild("Rows")
	for _, pick in ipairs(self.bags or {}) do
		local row = Apollo.LoadForm(self.doc, "GearRow", list, self)
		row:FindChild("Icon"):SetSprite(pick.item:GetIcon())
		row:FindChild("Icon"):SetData(pick.item)
		row:FindChild("Words"):SetText("Wear this: " .. pick.item:GetName())
	end
	list:ArrangeChildrenVert(Window.CodeEnumArrangeOrigin.LeftOrTop)
end

function GearHelper:OnRowTooltip(wndHandler, wndControl)
	local item = wndControl:GetData()
	if wndHandler ~= wndControl or not item then return end
	Tooltip.GetItemTooltipForm(self, wndControl, item, { bPrimary = true, itemCompare = item:GetEquippedItemForItemType() })
end

function GearHelper:OnSave(eLevel)
	if eLevel ~= GameLib.CodeEnumAddonSaveLevel.Character then return nil end
	return { role = self.role }
end

function GearHelper:OnRestore(eLevel, tData)
	if eLevel == GameLib.CodeEnumAddonSaveLevel.Character and type(tData) == "table" then self.role = tData.role end
end

Apollo.RegisterAddon(setmetatable({}, GearHelper), false, "", {})
```

## Try live first
1. A debug slash command that prints `GetDetailedInfo` on one runed item (are rune stats counted twice?).
2. Compare the formula in stat-numbers.md with the Character window.
3. Stance index for a tank.
4. The tooltip line, then the reward mark, then `EquipBagItem` with a cheap item.
5. "Coming up": quest names by number, the finished quests, `CanEquip` on items you don't have (docs/sources.md).
