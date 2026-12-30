# Gear Helper

A WildStar add-on for people who don't want to think about gear. Type `/gearhelper` (or `/ghelp`) and it tells you:

- **What to put on:** gear in your bags that's better than what you wear, with a button to put it on.
- **What's coming up:** quests near your level that give something better.
- **Sets:** save your abilities and your gear, and swap them together.

You can choose between questing, damage and tanking or healing, depending on your class. It also adds a line to an
item's tooltip, and says so in chat when you pick up something better.

It never sells, deletes or salvages anything, and it never picks a quest reward for you.

## Install

1. Download [GearHelper-addon.zip](https://github.com/Visner-org/wildstar-gear-helper/releases/latest/download/GearHelper-addon.zip)
   and unpack its `GearHelper` folder into the game's `Addons` folder, so you get `Addons\GearHelper\toc.xml`.
   - Windows: `%APPDATA%\NCSOFT\WildStar\Addons` (paste that in Explorer's address bar; make the folder if it isn't there).
   - Mac and Linux: the same folder inside the Wine prefix or bottle the game runs in, under
     `drive_c/users/<name>/AppData/Roaming/NCSOFT/WildStar/Addons`.
2. If the game is open, type `/reloadui`. Otherwise, start it. Then type `/gearhelper`.

## Commands

- `/gearhelper` opens the window.
- **Button:** open the game menu (bottom left) and pin **Gear Helper** to your bar.
- **Sets:** on the **Sets** tab, abilities and gear are saved apart, up to 12 of each.
  1. Wear your gear, press **+ New...** under Gear.
  2. Set up your Action Set, press **+ New...** under Abilities.
  3. Link them: click the dot beside the abilities, then the dot beside the gear. The same two again unlinks.

  Wearing abilities puts on the linked gear too, and so does switching to their Action Set yourself.
  Wearing gear changes only gear. **Update** saves what you have now over a set. **Backups** holds copies of all your
  sets, made hourly if changed and before Update or Delete, for 28 hours. For a macro: `/gearhelper wear` and the set's name.
- `/gearhelper quiet` turns the chat lines about better items off or on.
- `/gearhelper debug` copies your gear's numbers, to report a problem.

## Good to know

- It's new, and has only been tried on the Bezgelor server, on a low-level Stalker. Other classes and level 50 gear follow
  the game's numbers, but nobody has checked them in the game yet.
- "Coming up" knows quests up to about level 30. It doesn't know shops or what monsters drop.
- Wrong advice? [Open an issue](https://github.com/Visner-org/wildstar-gear-helper/issues) and paste what `/gearhelper debug` copied.
  That has your class, level and gear in it.

## License

GPL-3.0-or-later, see [LICENSE](LICENSE). A fan project: WildStar belongs to NCSOFT, which has nothing to do with this.
