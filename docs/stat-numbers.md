# Numbers for scoring

Small set of facts worked out from the client's tables (build 16042) and its program code. Sources: UnitProperty2, GameFormula (rows 1230-1274, 2378-2380), Item2, ItemStat, ItemRandomStatGroup, ItemSlot, ItemQuality, ItemProficiency, Class .tbl.

## Rating to percent

Read from the client program: PROVEN (exe), and it matches a live level 9 Stalker on Bezgelor (12-28) for crit chance, crit severity, deflect and armor.
L = effective level. `base` = the character's base for that stat (0.05 = 5%), from `GetUnitProperty(...Base...).fValue`.

```lua
local function percent(rating, level, start, cap, slope50, soft, k, base)
	local slope = 50 / level * slope50
	local edge = (soft - start) / slope
	local p
	if rating < edge then
		p = start + slope * rating
	else
		local x = rating - edge
		p = soft + slope * x * math.cos(math.pi / 2 * x / (x + k))
	end
	return math.min(cap, p + 100 * (base or 0))
end
```

Straight line up to the soft cap, then each point gives less and less. At level L, 1% costs `points at 50 * L / 50`: a point is worth more at low level.

| Stat | `Unit.CodeEnumProperties` | id | start | cap % | slope50 | soft cap % | k | points per 1% at 50 | rating at soft cap, 50 | % from 2000 at 50 |
|---|---|---|---|---|---|---|---|---|---|---|
| Strikethrough | Rating_AvoidReduce | 32 | 0 | 100 | 0.003 | 30 | 5000 | 333 | 10000 | 6.0 |
| Critical Hit Chance | Rating_CritChanceIncrease | 34 | 0 | 100 | 0.0025 | 30 | 7000 | 400 | 12000 | 5.0 |
| Critical Hit Severity | RatingCritSeverityIncrease | 47 | 0 | 300 | 0.01 | 250 | 5500 | 100 | 25000 | 20.0 |
| Multi-Hit Chance | RatingMultiHitChance | 29 | 0 | 100 | 0.006 | 60 | 5000 | 167 | 10000 | 12.0 |
| Multi-Hit Severity | RatingMultiHitAmount | 60 | 0 | 100 | 0.004 | 100 | 3000 | 250 | 25000 | 8.0 |
| Vigor | RatingVigor | 57 | 100 | 600 | 0.0028 | 130 | 5000 | 357 | 10714 | 105.6 |
| Tenacity | RatingTenacity | 168 | 0 | 600 | 0.0028 | 30 | 5000 | 357 | 10714 | 5.6 |
| Armor Pierce | RatingArmorPierce | 59 | 0 | 100 | 0.00325 | 100 | 3000 | 308 | 30769 | 6.5 |
| Lifesteal | RatingLifesteal | 25 | 0 | 30 | 0.0021 | 10 | 6200 | 476 | 4762 | 4.2 |
| Armor (to mitigation) | Armor | 42 | 0 | 75 | 0.008 | 0 | 7250 | 125 | 0 | 15.1 |
| Deflect | Rating_AvoidIncrease | 33 | 0 | 100 | 0.0015 | 30 | 7000 | 667 | 20000 | 3.0 |
| Deflect Critical | Rating_CritChanceDecrease | 43 | 0 | 100 | 0.0025 | 100 | 778 | 400 | 40000 | 5.0 |
| Glance Chance | RatingGlanceChance | 58 | 0 | 100 | 0.005792 | 60 | 4000 | 173 | 10359 | 11.6 |
| Glance Mitigation | RatingGlanceAmount | 61 | 0 | 100 | 0.0055 | 75 | 4000 | 182 | 13636 | 11.0 |
| Critical Mitigation | RatingCriticalMitigation | 37 | 0 | 200 | 0.015 | 150 | 2750 | 67 | 10000 | 30.0 |
| Toughness | RatingToughness | 170 | 0 | 75 | 0.01 | 0 | 5000 | 100 | 0 | 18.0 |
| Reflect Chance | RatingDamageReflectChance | 63 | 0 | 100 | 0.005 | 100 | 3000 | 200 | 20000 | 10.0 |
| Reflect Damage | RatingDamageReflectAmount | 62 | 0 | 500 | 0.0025 | 100 | 3000 | 400 | 40000 | 5.0 |
| Intensity | RatingIntensity | 56 | 0 | 500 | 0.0028 | 30 | 5000 | 357 | 10714 | 5.6 |
| Hope | RatingHope | 169 | 0 | 500 | 0.005 | 100 | 4000 | 200 | 20000 | 10.0 |

- Armor and Toughness have a soft cap of 0: they shrink from the first point. Resist ratings (Physical 26, Tech 27, Magic 28) are added to Armor.
- Vigor starts at 100. Base crit severity is 1.5 (= 150%).
- Focus Recovery (`RatingFocusRecovery` 6) uses a variant with maximum focus in it. CC Resilience (`RatingCCResilience` 64) has its own formula, not decoded.
- Assault Power = Assault Power Rating x 0.25, Support Power the same. PROVEN (exe) for the shape; 0.25 is right on a live character (838.88 -> 209.72, 12-28).

## What the stats do (from the game's own text, shortened)

- Assault Power: most damage. Support Power: healing, and the damage of most support skills.
- Strikethrough: beats the foe's deflect; anything over becomes armor pierce.
- Multi-Hit: chance of an extra, weaker hit or heal; severity is how strong it is.
- Vigor: more damage while your own health is high. Tenacity: more damage the lower the target's health.
- Intensity: more healing, but skills cost more focus. Hope: more healing the lower the target's health.
- Glance: chance to take a weaker hit; mitigation is how much weaker. Critical Mitigation: foes' critical hits hurt less.
- Toughness: less damage taken the lower your own health.

## Other stats on gear

| Stat | enum | id |
|---|---|---|
| Assault Power Rating | AssaultRating | 35 |
| Support Power Rating | SupportRating | 36 |
| Max Health | BaseHealth | 7 |
| Shield Capacity | ShieldCapacityMax | 41 |
| Focus Pool | BaseFocusPool | 5 |
| Suit Power | ResourceMax_3 | 12 |
| PvP Offense / Defense | PvPOffensiveRating / PvPDefensiveRating | 48 / 49 |
| Shield: absorb share, regen, tick time, delay | ShieldMitigationMax, ShieldRegenPct, ShieldTickTime, ShieldRebootTime | 175-178 |
| Dead stats, score 0 | Strength, Dexterity, Technology, Magic, Wisdom, Stamina | 0-4, 40 |

`RatingTenacity`, `RatingHope` and `RatingToughness` are missing from the help file, but the game's Character window uses them.

## What the game charges per point (item budget)

UnitProperty2 `valuePerPoint`: a fair first guess for weights, as items trade stats at these rates.

| Points | Stat |
|---|---|
| 10 | nearly every rating, including Assault and Support |
| 20 | Hope |
| 18 | Max Health |
| 5 | Armor |
| 1.5 | Focus Pool |
| 0.2 | Suit Power |

## Which stats belong to which role

Groups the game rolls random stats from (ItemRandomStatGroup). Role names are my reading of them:

- Damage: Crit Chance, Crit Severity, Strikethrough, sometimes Multi-Hit Chance and Vigor
- Healing: Crit Chance, Crit Severity, Focus Pool, sometimes Multi-Hit Chance and Intensity
- Tank: Glance Chance, Deflect, Strikethrough, sometimes Multi-Hit Chance and Critical Mitigation

Fixed stats on 37,492 armor and weapon rows: Crit Chance 4720, Multi-Hit Chance 4585, Crit Severity 4293, Strikethrough 4251, Vigor 1559, Deflect 1355, Glance 1311, Focus Pool 1263, Intensity 726, Crit Mitigation 708, Focus Recovery 147, Health 84, Brutality 76 (dead).

## Slots, armor, weapons

- Armor share: chest and legs 1.25, head and shoulder 1, feet and hands 0.75. Light 0.75, medium 1, heavy 1.25.
- First level for a slot: hands 3, weapon attachment / support system / implant 5, shoulder 12, head 25, augment 35.
- Rune slots at first / at most by quality 1-7: 0/0, 0/1, 1/2, 2/3, 3/4, 4/5, 5/6.

| Class | id | Armor | Weapon |
|---|---|---|---|
| Warrior | 1 | Heavy | Great Weapon |
| Engineer | 2 | Heavy | Heavy Gun |
| Esper | 3 | Light | Psyblade |
| Medic | 4 | Medium | Resonators |
| Stalker | 5 | Medium | Claws |
| Spellslinger | 7 | Light | Pistols |

These are what each class starts with. `item:CanEquip()` is the real check.
