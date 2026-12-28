#!/usr/bin/env python3
"""Makes addon/GearHelper/QuestRewards.lua: which quests give gear. Ids and numbers only, no names or texts.

  quest_rewards.py <folder with *.tbl> <en-US.bin> <Bezgelor source folder> [-v]

The tables say what each quest gives. Bezgelor's own test reports say which quests its test players really finished:
only those are listed, for the side (Exile or Dominion) that finished them. The language file is only read
to leave out quests without a name and group quests. A quest can need one that isn't listed: then the add-on only
names it to someone who did that one. -v prints what was left out and why.
"""
import glob, json, os, sys
from collections import Counter, defaultdict

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tbl import Table, language

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "addon", "GearHelper", "QuestRewards.lua")
SIDE = {"Exile": 1, "Dominion": 2, 0: 1, 1: 2, "exile": 1, "dominion": 2}
GEAR = (1, 2, 15)                # Item2.item2FamilyId: armor, weapon, shield and gadgets
# Item2.item2CategoryId -> who: weapons by class id, armor 6 heavy, 8 light, 9 medium, 0 anyone
WHO = {8: 1, 108: 2, 22: 3, 12: 4, 24: 5, 16: 7, 3: 6, 1: 8, 2: 9, 7: 0}
# Each side has two places to start. Someone from one doesn't get sent to the other: {top zone: start}
HOME = {1414: 1, 248: 1, 35: 2, 13: 2, 1304: 3, 37: 3, 622: 4, 483: 4}


def proven(server):
    """{quest: bit mask of the sides that finished it}, from full-speed runs and the sweeps."""
    done = defaultdict(int)
    for path in glob.glob(os.path.join(server, "docs/community/test-reports/*.json")):
        with open(path) as f:
            data = json.load(f)
        if not isinstance(data, dict):
            continue
        if data.get("schema") == "bezgelor.day_one.v1" and data.get("mode") == "strict" \
                and (data.get("config") or {}).get("time_scale", 1) == 1:
            for q in data.get("quests", []):
                if q.get("state") == "completed":
                    done[q["id"]] |= SIDE[data["faction"]]
        elif data.get("schema") == "bezgelor.coverage_sweep.v1":
            for r in data["results"]:
                if r["status"] == "pass":
                    done[r["quest"]] |= SIDE[r["faction"]]
    with open(os.path.join(server, "tools/day_one/coverage_runs.json")) as f:
        for r in json.load(f)["runs"]:
            for q in r["completed"]:
                done[q] |= SIDE[r["faction"]]
    return done


def main():
    args = [a for a in sys.argv[1:] if a != "-v"]
    if len(args) != 3:
        sys.exit(__doc__)
    tables, words, server = args[0], language(args[1]), args[2]
    table = lambda name: {r["ID"]: r for r in Table(os.path.join(tables, name + ".tbl"))}
    quests, items, zones, done = table("Quest2"), table("Item2"), table("WorldZone"), proven(server)
    conditions = table("Prerequisite")

    rewards, unclear = defaultdict(set), set()
    for r in table("Quest2Reward").values():
        item = items.get(r["objectId"])
        if r["quest2RewardTypeId"] != 1 or not item or item["item2FamilyId"] not in GEAR:
            continue
        if r["flags"] not in (0, 1):     # 0 always given, 1 choose one, 3 not known
            unclear.add(r["quest2Id"])
        elif item["item2CategoryId"] in WHO:
            rewards[r["quest2Id"]].add(r["objectId"] * 10 + WHO[item["item2CategoryId"]])

    def top(zone):
        while zone in zones and zones[zone]["parentZoneId"] in zones:
            zone = zones[zone]["parentZoneId"]
        return zone if zone in zones and words.get(zones[zone]["localizedTextIdName"]) else 0

    def problem(quest):
        q = quests.get(quest)
        if not q: return "gone from the game"
        title = words.get(q["localizedTextIdTitle"], "").strip()
        if not title or title == "None": return "no name"
        if "[" in title or q["groupSize"] > 1 or q["questContentFinderTypeEnum"]: return "for a group"
        if q["questRepeatPeriodEnum"]: return "daily or weekly"
        if q["prerequisiteId"] and not condition(quest): return "has a special condition"
        if q["preq_race"] or q["preq_class"] or q["preq_item"] or any(q["factionIdPreq" + n] for n in ("0", "01", "02")):
            return "for one race or class, or needs an item or reputation"
        if not sides(quest): return "nobody finished it on this server"

    def sides(quest):
        return done[quest] & {0: 1, 1: 2, 2: 3}.get(quests[quest]["questPlayerFactionEnum"], 0)

    def before(quest):
        q = quests[quest]
        return [q[k] for k in ("preq_quest0", "preq_quest01", "preq_quest02") if q[k]]

    # A special condition, when it's only about other quests: [quest, comparison * 10 + state, ...].
    # Comparison 1 is, 2 isn't. State 0 not known, 1 accepted, 2 ready to hand in, 3 done. None = something else too.
    def condition(quest):
        entry, out = conditions.get(quests[quest]["prerequisiteId"]), []
        for n in "012":
            kind = entry["prerequisiteTypeId" + n] if entry else 0
            if not kind: continue
            if kind != 6 or entry["prerequisiteComparisonId" + n] not in (1, 2) or entry["value" + n] > 3: return None
            out += [entry["objectId" + n], entry["prerequisiteComparisonId" + n] * 10 + entry["value" + n]]
        return out

    listed, why = set(), Counter()
    def add(quest):
        if quest in listed: return
        listed.add(quest)
        for q in before(quest) + condition(quest)[::2]:
            if not problem(q): add(q)
    for quest in sorted(rewards):
        reason = "unclear reward" if quest in unclear else problem(quest)
        why[reason or "listed"] += 1
        if reason and "-v" in sys.argv: print(quest, reason)
        if not reason: add(quest)

    rows, used = [], set()
    numbers = lambda list_: "{" + ",".join(map(str, list_)) + "}"
    for quest in sorted(listed):
        q, zone = quests[quest], top(quests[quest]["worldZoneId"])
        used.add(zone)
        blocked = [q[k] for k in ("questIdExclusionPreq0", "questIdExclusionPreq1", "questIdExclusionPreq2") if q.get(k)]
        gear = [] if quest in unclear else sorted(rewards.get(quest, []))
        rows.append("{%d,%d,%d,%d,%d,%d,%d,%s,%s,%s,%d,%s}," % (quest, q["localizedTextIdTitle"], zone, q["conLevel"], q["preq_level"],
            sides(quest), q["preq_flags"] & 1, numbers(before(quest)), numbers(blocked), numbers(gear),
            conditions.get(q["prerequisiteId"], {}).get("flags", 0) & 1, numbers(condition(quest))))
    used.discard(0)
    with open(OUT, "w") as f:
        f.write("-- Which quests give gear. Made by tools/quest_rewards.py, don't change it by hand. Only ids and numbers:\n"
                "-- the names come from the game itself.\n"
                "-- zones: [zone] = { its name's text id, the start it belongs to (0 none) }\n"
                "-- quests: { quest, its name's text id, zone, level, lowest level to get it, sides (1 Exile, 2 Dominion, 3 both),\n"
                "--   1 if any one of the quests before it is enough, the quests before it, quests that rule it out, rewards,\n"
                "--   1 if any one condition is enough, conditions: quest, 10 (is) or 20 (isn't) + state, ... }\n"
                "-- rewards: item id * 10 + who (0 anyone, 1-5 and 7 that class's weapon, 6 heavy, 8 light, 9 medium armor)\n"
                "local data = {\nzones = {\n")
        for zone in sorted(used):
            f.write("[%d]={%d,%d},\n" % (zone, zones[zone]["localizedTextIdName"], HOME.get(zone, 0)))
        f.write("},\nquests = {\n" + "\n".join(rows) + "\n},\n}\n")
        f.write("GearHelperQuestRewards = data\n"
                'pcall(function() Apollo.RegisterPackage(data, "GearHelper:QuestRewards", 1, {}) end)\n')
    print(dict(why))
    gear = [q for q in listed if rewards.get(q)]
    print(len(rows), "quests,", len(gear), "with gear,", os.path.getsize(OUT), "bytes")
    print("with gear, by level:", sorted(Counter((quests[q]["conLevel"] - 1) // 5 * 5 + 1 for q in gear).items()))


if __name__ == "__main__":
    main()
