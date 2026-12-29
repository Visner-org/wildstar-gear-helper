# Where better gear comes from

What the game's tables (build 16042) and the open server's source say, and what "Coming up" uses of it.
Server = Bezgelor source, commit 35b0689 (27 Dec 2026). The live server may run another version.

| Source | In the game's tables? | On the server? | Used |
|---|---|---|---|
| Quest rewards | Yes: Quest2Reward → Item2, 3,461 gear rows on 591 quests; level, side, zone, quests before it in Quest2 | Yes, pays exactly those rows, and checks side, level, quests before it (`quest/quest_log.ex`, `quest/item_rewards.ex`) | **Yes** |
| Shops | Only that someone is a shop, not what they sell | 942 shops in `vendor_stock.json`: 414 from archived web pages, 15 worked out, 513 marked "guess" | No, over half guessed |
| Creature drops | No | `loot/gearhelper.json` and the like: made up by the server's makers, without the original chances | No |
| Challenges | Partly: Challenge → RewardTrack → RewardTrackRewards; not looked at further | Not checked | No |
| Path missions | PathReward, 302 rows with items or quests | Not checked | No |
| Crafting | TradeskillSchematic2, 2,867 recipes and what they make | Not checked | No: needs a skill and materials |

NexusForever (the other open server) has the basics of quest rewards too; parts of its item stats are still to do.

## Which quests really work here
Bezgelor publishes test reports of pretend players (`docs/community/test-reports/`, `tools/day_one/coverage_runs.json`).
Only quests such a player finished, for that side, are listed. That shows the quest can be finished, not that it never breaks.

`tools/quest_rewards.py` on the 584 quests with gear that a class can use:

- Listed: 220 with gear, by level 1-5: 28, 6-10: 66, 11-15: 52, 16-20: 33, 21-25: 30, 26-30: 11. **Above 30: none.**
- Left out: 209 nobody finished, 98 for groups, 24 need reputation, an item, a race or class, 17 have another
  special condition, 5 daily or weekly, 5 gone, 4 without a name, 2 with an unclear reward kind (flags 3).
- 229 more quests are listed without gear, as steps on the way.

Every quest in Everstar Grove that gives gear is listed.

## Reading the tables
- Quest2Reward: type 1 = item; flags 0 = always given, 1 = choose one, 3 = not known.
- Quest2: `conLevel` = shown level, `preq_level` = lowest level to get it, `questPlayerFactionEnum` 0 Exile, 1 Dominion,
  2 both. `preq_flags` bit 1: any one of the quests before it is enough.
- `prerequisiteId` → Prerequisite: type 6 = state of a quest, comparison 1 is, 2 isn't; `flags` bit 1 = any one is enough.
  Example: "A Plagued Forest" (6303) can only be had while "Elderoot's Request" (7540) is in the log.

## What the add-on asks the game
- Names: `Apollo.GetString(number)` gives the text with that id (program code; the game's own Protogames.lua:95 does it).
- Quest states: `QuestLib.GetAllEpisodes(true, true)` → `GetVisibleQuests(true, true, true, true)` → `GetId`, `GetState`
  (as in ErrorDialog.lua:206). 1 accepted, 2 ready to hand in, 3 done.
- `unit:GetFaction()` with `Unit.CodeEnumFaction`; `GameLib.GetCurrentZoneId()`, `GameLib.IsZoneInZone(a, b)`.
- Item numbers: `Item.GetDataFromId(id)`; `CanEquip()` says if you can wear it.

No advice at all when: the quest log is empty or has no finished quest (it may not be loaded), the side is unknown,
worn gear can't be read, or a name is missing.

## In the live game
Tried on 27 Dec 2026 with a level 5 Exile Stalker: quest and zone names, the quest log, rewards and "ready to hand in" show
up right. Not proven: that every finished quest is in that list, and `CanEquip()` for every class. `/gearhelper debug` has a "coming up" part.
