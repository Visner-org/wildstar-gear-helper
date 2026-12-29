# How much each gear stat is worth

Written 2026-12-27, for the final client (build 16042, "Reloaded" and later) and the Bezgelor server.
Goal: "clearly better or worse", not a perfect simulation.

**How to read a weight.** Weights are per point of *rating* as printed on the item. 1 = one point of the role's main power:
Assault Power (AP) rating for damage, Support Power (SP) rating for tanks and healers. Score = sum of points x weight.

**Where the numbers come from.** Almost all weights are **computed** by us (see "How the numbers were made"), then checked
against player guides. Only one 2015-2018 guide with real relative numbers turned up (Abux, Stalker). The others only give an order.
Compared with one live character (level 9 Stalker, 12-28): the stat formulas fit. The weights themselves are still only computed.

Confidence: **high** = game data and server code agree; **medium** = computed, and the order fits player guides;
**low** = partly a guess, or no guide to check against.

## 1. Simple rule set

1. **Weapon:** take the highest item level with the right power type. It is about 73% of all the AP on your gear. One item level is about +6% damage at level 5 and +3% at level 10; its other stats are worth about 0.2 item level.
2. **Other slots:** compare the weighted score. If that's about equal, more than about 3 item levels higher wins.
3. **Right power type first.** AP for damage and questing, SP for healing, both for tanks. A half/half item has 25% more in total, but only helps someone who uses both.
4. **Strikethrough** is the best stat until the target no longer deflects you, then it drops (section 5).
5. **Count as 0 on Bezgelor:** Reflect, Focus Recovery, Tenacity/Hope/Toughness, the old stats (Brutality, Finesse, Insight, Tech, Grit, Moxie), random stats, and PvP stats outside PvP matches.
6. **Runes:** don't spend much on them before 50. At 50, sets matter (section 7).
7. Score differences under 2-3% mean "about equal".

## 2. Stalker

| Stat (property id) | Damage 1-49 | Damage 50 | Tank 1-49 | Tank 50 | Solo mix 1-49 | Confidence (damage / tank) |
|---|---|---|---|---|---|---|
| Assault Power (35) | 1 | 1 | .5 | .3 | 1 | high / low |
| Support Power (36) | .1 | .1 | 1 | 1 | .5 | low / high (it is the unit) |
| Strikethrough (32), until capped | .5 | .75 | .25 | .4 | .5 | medium / low |
| Strikethrough, after cap | .19 | .45 | .1 | .2 | .19 | medium on Bezgelor / low |
| Vigor (57) | .39 | .55 | .15 | .25 | .39 | medium / low |
| Critical Hit Severity (47) | .08 | .55 | .04 | .1 | .08 | medium / low |
| Critical Hit Chance (34) | .2 | .47 | .1 | .15 | .2 | medium / low |
| Multi-Hit Chance (29) | .28 | .45 | .15 | .2 | .28 | medium / low |
| Multi-Hit Severity (60) | .03 | .1 | 0 | .05 | .03 | medium / low |
| Armor Pierce (59) | .2 | .53 | .1 | .2 | .2 | medium / low |
| Health (7) | .07 | .07 | .62 | 1.0 | .22 | low / medium |
| Armor (42) | .4 | .22 | 3.4 | 3.8 | 1.2 | low / medium |
| Shield Capacity (41) | .05 | .05 | .5 | .8 | .18 | low / low |
| Glance Chance (58) | .05 | .05 | .43 | 1.5 | .15 | low / medium |
| Glance Mitigation (61) | 0 | 0 | .1 | 1.0 | .03 | low / low |
| Deflect Chance (33) | .045 | .045 | .39 | 1.1 | .14 | low / medium |
| Critical Mitigation (37) | 0 | 0 | .05 | 1.0 (retail: 1.6 to cap) | .02 | low / low |

**Solo mix** = questing with a bit of toughness (65% damage, 35% survival). Suggested default for a levelling Stalker who wants both.

Sources:
- Damage, order: [Abux's Stalker DPS guide, 2017](https://web.archive.org/web/20170719142250/https://forums.wildstar-online.com/forums/index.php?/topic/126292-abuxs-stalker-dps-guide/): Vigor = Strikethrough = Crit Severity, Multi-Hit "about 85%" of those, Crit "about 80%", once crit is around 19%. He wants Strikethrough about 10% (17% for Datascape), crit 17-20%, severity 230-235%. The level 50 numbers for severity, crit and Multi-Hit are nudged from our result (.46 / .49 / .33-.42) towards his.
- A [2018 comment](https://www.reddit.com/r/WildStar/comments/8ioxhg/_/dz47k7j/) roughly agrees: Strikethrough first, Multi-Hit near 20%.
- Tank: **no Stalker tank list from 2015 or later was found.** Computed, then compared with the Engineer and Warrior tank lists in section 4.

## 3. Other classes, damage

AP = 1, SP = .1 (guess). Levelling column is for level 10; it hardly changes up to 45 while gear keeps up with your level, except crit severity (about .13 by 45).
For Health/Armor/Deflect/Glance use the Stalker damage columns (low confidence).

| Stat | Warrior 1-49 / 50 | Engineer 1-49 / 50 | Medic 1-49 / 50 | Esper 1-49 / 50 | Spellslinger 1-49 / 50 |
|---|---|---|---|---|---|
| Strikethrough to cap | .43 / .66 | .43 / .66 | .5 / .74 | .57 / .8 | .57 / .8 |
| Strikethrough after cap | .16 / .44 | .16 / .44 | .19 / .49 | .21 / .53 | .21 / .53 |
| Vigor | .33 / .45 | .33 / .48 | .39 / .54 | .44 / .55 | .44 / .55 |
| Multi-Hit Chance | .24 / .35 | .24 / .5 | .28 / .55 | .32 / .4 | .32 / .4 |
| Multi-Hit Severity | .03 / .09 | .03 / .3 | .03 / .3 | .035 / .11 | .035 / .11 |
| Crit Chance | .17 / .5 | .17 / .25 | .2 / .25 | .22 / .55 | .22 / .55 |
| Crit Severity | .07 / .45 | .07 / .2 | .08 / .2 | .09 / .5 | .09 / .5 |
| Armor Pierce | .17 / .44 | .17 / .44 | .2 / .49 | .23 / .53 | .23 / .53 |
| Confidence | medium | medium | medium | **low** | medium |

Order checked against:
- **Warrior:** [Red Velvet Ninjas (RVN), Nov 2015](https://web.archive.org/web/20151127/http://www.redvelvetninjas.com:80/?page_id=355): Strikethrough cap > Crit and Vigor (30%) > Multi-Hit > Crit Severity. A [Dec 2017 post](https://www.reddit.com/r/WildStar/comments/7l2xfl/best_shield_special_for_warriors_best_gadget/drj6j4w/) says Crit > Crit Severity >= Multi-Hit > Vigor > Strikethrough. They disagree on Vigor.
- **Engineer:** [RVN](https://web.archive.org/web/20151127/http://www.redvelvetninjas.com:80/?page_id=351): Strikethrough cap > Multi-Hit (60%) > Vigor. [Enigma guild, Oct 2015](https://www.reddit.com/comments/3ovhe4/_/cw10d94): Strikethrough to 17% > Multi-Hit > Vigor > Crit Severity > Crit.
- **Medic:** [RVN](https://web.archive.org/web/20151127/http://www.redvelvetninjas.com:80/?page_id=359), same as Engineer. "Only engis and medics are multihit classes" ([2017](https://www.reddit.com/comments/6q4sa6/_/dkvawjg)).
- **Spellslinger:** [April 2016](https://www.reddit.com/comments/4eu7tc/_/d24kcnu): Strikethrough 16% > crit 20% > severity about 220% > vigor 11%. [Steam 2016](https://steamcommunity.com/app/376570/discussions/0/358415738210809943) agrees, with Multi-Hit 17% after crit.
- **Esper:** no Esper list found. Same maths and same crit build as Spellslinger assumed.
- Per-point values: [D6 theorycrafting, Sept 2015](https://docs.google.com/document/d/1MkXCZhVb29F8niRi2AZ9TFvbyPML_EeBmSzU3Nt1RzA) has Strikethrough +0.30% and Vigor +0.28% damage per 100 rating; ours fit.

## 4. Tanks and healers

### Warrior and Engineer tank (SP = 1)

| Stat | 1-49 | 50 | Confidence |
|---|---|---|---|
| Assault Power | .5 | .3 | low (guess) |
| Health | .53 | .9 | medium |
| Armor | 3.6 | 3.0 | medium |
| Shield Capacity | .4 | .7 | low (guess: .8 x Health) |
| Glance Chance | .36 | 1.4 | medium |
| Glance Mitigation | .1 | .93 | low |
| Deflect Chance | .33 | 1.0 | medium |
| Critical Mitigation | .05 | .87 (retail: 1.4 until cap) | low |
| Strikethrough / Vigor / Multi-Hit / Crit / Severity | .25 / .15 / .15 / .1 / .04 | .4 / .25 / .2 / .15 / .1 | low |

Armor looks huge per point because items carry little of it: the item budget pays 5 armor, 10 of most ratings, or 18 health for the same cost.
Per item budget the order is Glance, Health and Armor close together, then Deflect. The attack stats are our results roughly halved, because the tank guides leave them out.

Order checked against:
- [Enigma guild](https://www.reddit.com/comments/3ovhe4/_/cw10d94), Engineer: Crit Mitigation to cap > Armor = Health > Glance >>> Deflect >>>>>>> Reflect.
- [RVN Warrior](https://web.archive.org/web/20151127/http://www.redvelvetninjas.com:80/?page_id=357): 82% Crit Mitigation > 59% armor mitigation > Glance Chance > Glance Mitigation. [RVN Engineer](https://web.archive.org/web/20151127/http://www.redvelvetninjas.com:80/?page_id=353) is alike, at 87%.
- Crit Mitigation goals on retail: about 50% for dungeons, 82% Avatus, 88.86% Laveka ([2017](https://www.reddit.com/comments/6ek668/_/dib20hr)).
- Low-level tanks can use any gear; SP starts to matter for threat at 50 ([2015](https://www.reddit.com/comments/3npqfa/_/cvq8klu)).
- **Difference from the guides:** they put Crit Mitigation first. On Bezgelor enemy crits stay at 150%, not the higher retail values, so it is worth less there.

### Healers (SP = 1). When a healer quests alone, use the damage table.

| Stat | Medic 1-49 / 50 | Esper, Spellslinger 1-49 / 50 | Confidence |
|---|---|---|---|
| Assault Power | 0 / 0 | 0 / 0 | medium |
| Multi-Hit Chance | .28 / .43 | .32 / .46 | medium |
| Multi-Hit Severity | .03 / .25 | .035 / .27 | medium |
| Crit Chance | .2 / .35 | .22 / .38 | medium |
| Crit Severity | .08 / .35 | .09 / .38 | medium |
| Intensity | .3 / .3 | .3 / .3 | low |
| Focus Pool | .5 / 2 | .5 / 2 | low |
| Focus Recovery | 0 on Bezgelor | 0 on Bezgelor | high (retail: very good, number unknown) |
| Shield Capacity | .05 / .05 | .05 / .05 | low (guess, as for damage) |
| Strikethrough, Vigor | 0 | 0 | high |

Intensity computes to .46-.65, but it also makes skills cost more Focus and guides rank it low, so it is cut to .3 (judgement).
Sources: [RVN Medic healer](https://web.archive.org/web/20151127/http://www.redvelvetninjas.com:80/?page_id=361): Focus Regen > Multi-Hit Severity > Multi-Hit > Crit > Intensity > Focus Pool. [Spellslinger healer, 2017](https://www.reddit.com/comments/5sy7we/_/ddizpy7): focus regen and pool, Multi-Hit 52%, Crit 25%, Intensity 15%. [2016](https://www.reddit.com/comments/4g90t6/_/d2gf8fp): enough Focus first, then Multi-Hit. No Esper healer list found.

## 5. What each stat does, and its caps

Percent per rating point = X / your level. The same rating is worth less each level. High confidence: client tables
([stat-numbers.md](stat-numbers.md)) and Bezgelor's version of the client formula (`spell/damage_calculator.ex:1229-1263`).

| Stat | What it does | X | Rating for 1% at 50 | Gets weaker after | You start with |
|---|---|---|---|---|---|
| Assault / Support Power | base of damage / heals | rating x .25 = power | - | none | 18 rating per level |
| Strikethrough | cancels the target's deflect | .15 | 333 | 30% | 0 |
| Crit Chance | chance of a stronger hit | .125 | 400 | 30% | 5% |
| Crit Severity | how strong a crit is | .5 | 100 | 250% (max 300%) | 150% |
| Multi-Hit Chance | chance of a small extra hit | .3 | 167 | 60% | 5% |
| Multi-Hit Severity | size of that extra hit | .2 | 250 | 100% | 30% |
| Vigor | more damage the healthier you are | .14 | 357 | 30% | 0 |
| Armor Pierce | ignores some armor | .1625 | 308 | - | 0 |
| Lifesteal | heals you for part of the damage | .105 | 476 | 10% (max 30%) | 0 |
| Deflect Chance | avoids a hit | .075 | 667 | 30% | 5% |
| Glance Chance | chance to take a weaker hit | .29 | 172 | 60% | 0 |
| Glance Mitigation | how much weaker | .275 | 182 | 75% | 30% |
| Critical Mitigation | takes away enemy crit bonus | .75 | 67 | 150% (max 200%) | 0 |
| Intensity | stronger heals, higher Focus cost | .14 | 357 | 30% | 0 |
| Focus Recovery | Focus back over time | .01 | 5000 | 1.5% | - |
| Reflect Chance / Damage | sends damage back | .25 / .125 | 200 / 400 | - | - |
| CC Resilience | shorter stuns etc. | .25 | 200 | 25% (max 40%) | 0 |
| Armor | less damage taken | .4 | curved | max 75% | from gear |

**How much Strikethrough is enough** (rating ~ deflect% x level / .15):
- Normal questing enemies deflect about 1.6-3.8%: roughly 85 rating at level 5, 170 at level 10. Elites 5%. (Creature tables, medium confidence.)
- Level 50 on retail, unbuffed: dungeons 11-12%, Genetic Archives 11.3%, Datascape 16.98%, Redmoon Terror 18.95% ([2018](https://www.reddit.com/r/WildStar/comments/962rrp/warrior_dps/e3y0nt9/)). The [wiki](https://wildstar.fandom.com/wiki/Strikethrough) also gets 16.98%.
- Extra Strikethrough: on Bezgelor it becomes Armor Pierce (weight .44-.53 at 50). On retail it was [reported as bugged](https://greenyneko.com/2017/12/damage-calculation-in-wildstar.html), cutting your crits, so treat it as 0 there.

**What changed at Reloaded (29 Sep 2015):** the six old stats went; AP and SP can't be runed any more; Multi-Hit, Vigor, Critical Mitigation, Intensity, Glance and Reflect came in ([official post](https://web.archive.org/web/2015/http://www.wildstar-online.com/en/news/2015-07-22-deep-dive-combat-stat-revamp/), [wiki](https://wildstar.fandom.com/wiki/Stat)).
**Outdated, don't use:** any 2014 guide or sheet (Tentonhammer, GameSkinny, Gamepressure, the 2014 Google sheet). A 2015 page listing the Glance limit as 30% is also old: it became 60% in August 2016.

**Ask Mr. Robot:** no sign it ever supported WildStar (two searches, and nothing archived at the likely addresses). Not proven.

## 6. What the fan servers really do

### Bezgelor
Code: [Bezgelor/bezgelor](https://github.com/Bezgelor/bezgelor), commit `35b0689` (27 Dec 2026, same day as live release 1.2.11). The live server may differ slightly.
Paths are under `apps/bezgelor_world/lib/bezgelor_world/`. Read, not run.

| Stat | Works? | Where |
|---|---|---|
| Assault / Support Power | yes | `spell/damage_calculator.ex:954-986` |
| Strikethrough, extra becomes Armor Pierce | yes | same, `:340-364` |
| Armor | yes | `:1061-1074` |
| Crit, Severity, Crit Mitigation | yes, but enemy severity stays 150% | `:1087-1099`; `creature_properties.ex:28-31, 53-54, 144-145` |
| Glance | yes | `:1111-1120` |
| Multi-Hit | yes, but the extra hit never crits, and damage over time doesn't multi-hit | `:384-386, 563-575` |
| Vigor | yes, damage only | `:1148-1161` |
| Intensity, and its Focus cost | yes | `:711-721, 1215-1220`; `spell/vital.ex:299-315` |
| Heal crits / heal Multi-Hit | yes | `:674-701`; `support_effects.ex:166, 250-255` |
| Shields | yes | `:518-530` |
| Lifesteal | yes | `spell/caster.ex:9153-9173` |
| Focus Pool | yes | `spell/vital.ex:44, 459, 571-583` |
| CC Resilience | yes | `spell/cc_resilience.ex:20-31` |
| PvP Power / Defence | only in PvP matches | `pvp/combat.ex:18-66`, `pvp/rules.ex:310` |
| Rune stats and set bonuses | yes | `item_properties.ex:78-163` |
| **Reflect Chance / Damage** | **no effect** | nothing reads it (only a starting value, `player_properties.ex:55`) |
| **Focus Recovery rating** | **no effect** | Focus refill reads other properties: `spell/vital.ex:459, 571-583` |
| **Tenacity, Hope, Toughness** | **no effect** | no code found |
| **Brutality, Finesse, Insight, Tech, Grit, Moxie** | **no effect** | skills no longer use them |
| **Random stats on dropped items** | **not counted** | `item_properties.ex:33, 269-284` reads fixed stats only; no code found that rolls random ones |

**The random-stat gap matters while levelling.** 13,412 of 19,655 weapon and armour entries for levels 1-49 (68%) have *only* random extra stats.
From the code, those give just power, armor and health. On a live character (12-28) two worn items of such kinds showed no random stat, and the crit, crit severity, deflect, armor and health
totals came to exactly the fixed stats. In the add-on, count
`tUndefinedProperties.nRandomProperties` as 0.

The server owner can also scale enemy damage (`config/config.exs:177`, normally 1.0). The live value is unknown.

### NexusForever, the project many fan servers build on
Code: [NexusForever/NexusForever](https://github.com/NexusForever/NexusForever), commit `a5befcb`. File `Source/NexusForever.Game/Combat/DamageCalculator.cs`:
- Works: AP/SP `:149-198`, armor `:263-280`, deflect `:302-308`, crit chance `:313-326`, glance `:331-342`, shields.
- To-do in the code: Strikethrough, Armor Pierce and Multi-Hit (`:73`, `:304`), Critical Mitigation (`:315`), base crit severity (`:462`). Vigor, Lifesteal and Intensity are named in a formula list (`:402-421`) but not used.
- Items: random stats, imbuements and runes are to-do (`Source/NexusForever.Game/Entity/ItemInfo.cs:140, 179, 196`).

So these weights are for Bezgelor (or retail), not for a plain NexusForever server.

## 7. Gear while levelling

From the client's item formulas. High confidence for the amounts, medium for the comparisons.

- Weapons have no separate damage number. A weapon gives 98 AP or SP rating per item level; all other slots together about 36.
- A medium chest gives about 4.5 AP, 75 health and 25 armor per item level. Light armor has x.75 the armor, heavy x1.25. Chest and legs count x1.25, head/shoulder and the small slots x1, hands and feet x.75.

| Item level | Weapon AP | Chest AP | Chest: one full extra stat | Weapon: one full extra stat | One rune | One health rune |
|---|---|---|---|---|---|---|
| 5 | 490 | 22 | 116 | 69 | - | - |
| 10 | 980 | 45 | 138 | 82 | 80 | 144 |
| 20 | 1960 | 89 | 181 | 109 | 110 | 198 |
| 30 | 2940 | 134 | 225 | 135 | 140 | 252 |
| 40 | 3920 | 178 | 269 | 161 | 170 | 306 |
| 50 | 4900 | 223 | 312 | 188 | 200 | 360 |
| 80 | 7841 | 356 | 448 | 269 | 270 | 486 |
| 100 | 9801 | 446 | 569 | 342 | 330 | 594 |
| 120 | 11761 | 535 | 724 | 434 | 403 | 725 |

- **When does a lower item level win?** Weapon: if the higher one has the wrong power type, or has much worse extra stats. Armour at level 10: one full good stat is worth 8-9 item levels of pure damage, but only 2-3 once health and armor count too. So the add-on compares scores first, and item level only decides when they're about equal.
- At 50, extra stats on armour are worth more than the AP on it, so compare scores, not item level.
- A 2015 answer for new players says the same: ["just going to take the bigger assault power increase"](https://www.reddit.com/comments/3ovhe4/_/cw10d94).
- **Runes:** AP and SP can't be runed. Below 50 gear is replaced too fast to bother. At 50 set bonuses are a big part of your power. Multi-Hit Severity and Glance Mitigation came only from set bonuses in 2016 ([tank](https://web.archive.org/web/20160304013532/http://www.redvelvetninjas.com:80/tanking-runes), [healer](https://web.archive.org/web/20160304013055/http://www.redvelvetninjas.com:80/healer-runes)). The weights above don't score set bonuses.

## 8. How the numbers were made

1. Damage per skill = a share of AP + a fixed amount per level. That fixed part, from the skill tables (middle value per class), is worth this much AP *power* per level: Warrior and Engineer 31.7, Stalker and Medic 43.5, Esper and Spellslinger 53.3. The bigger it is, the less AP matters, and the more every other stat is worth.
2. Average hit = that x crit x Multi-Hit x Vigor x (1 - deflect left over) x (1 - armor left over), using the Bezgelor formulas. The fixed values in section 5 are included.
3. Weight = how much damage grows from 1 point of the stat, divided by the same for 1 point of AP.
4. Gear assumed: at your level while levelling (AP rating about 152 x level); item level about 100 at 50 (14,300 AP rating). At 50, crit builds have 27% crit, 215% severity, 15% Multi-Hit; Engineer and Medic have 12%, 160%, 45% and 50% Multi-Hit Severity.
5. Tanks: the same idea for "how long you live", mixed with SP output: 60% survival while levelling, 75% at 50. Solo mix: 35% survival. Damage columns: 15%. **These shares are our choice**, and tank weights move with them.
6. Weights were then rounded and, where noted, nudged towards the guides.

Checks that passed: estimated AP at item level 120 is about 16,900, against 17,765 in [GreenyNeko's 2017 example](https://greenyneko.com/2017/12/damage-calculation-in-wildstar.html); 333 Strikethrough rating per 1% matches Abux; armor of 6000 at level 50 gives 36.4%, as in Bezgelor's own tests.

## 9. Not known

- Whether Bezgelor will add random stats later. On 12-28 such items had none. If `/gearhelper debug` ever shows one, compare the character sheet before and after.
- Where about 11 Assault and 15 Support Power rating came from on that level 9 character: neither gear nor the 18 per level.
- Weights for Stalker tank and Esper from real players: none found. The old official forum's archive could not be searched, so guides may exist there.
- How much SP helps a damage player, and AP a tank. The .1, .3 and .5 are guesses.
- A number for Focus Recovery on retail, and a good one for Focus Pool.
- Tank stance: it is said to cut AP rating by 20% and turn some SP into Strikethrough ([api.md](api.md)). Whether Bezgelor does the second part is unchecked. If it does, SP is worth more to tanks and Strikethrough on gear less.
- Lifesteal and CC Resilience work but have no weight here: no guide values them and we didn't compute them. Show them, don't score them.
- Special effects on items, set bonuses and shield refill speed are not scored.
