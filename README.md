# Tooltip Master

A WoW: Forever addon that keeps your tooltips under control.

- **Line manager**: switch off the tooltip lines of any installed addon, limit how many lines one addon may add, hold Alt to see everything. `/ttm`
- **Damage per Mana**: spell tooltips show damage / healing per mana and per second, and an efficiency rank. `/dpm`
- **Fish Recipe Tips**: fish tooltips show what you can cook or brew with them and where to learn it. `/fishrecipe`
- **TameCheck**: beast tooltips say whether a hunter can tame them, their pet skills, and their attack speed. `/tamecheck`
- **Beast Skill Finder**: pick a pet skill, see every beast that has it. `/ttm beasts`
- **Disenchant**: weapon and armor tooltips show what they disenchant into and the chance of each. `/dechance`
- **Likely Drops**: hold Shift over a creature to see what it drops most often. Install the [forever-db](https://www.curseforge.com/wow/addons/forever-db) library by Fatedfr (not ForeverDB.net's addon, which shares the folder name) for chances on every creature; without it, Tooltip Master learns from what you loot. `/ttdrops`
- **Kill XP**: creature tooltips show the experience a kill should give you, and how many kills to your next level. `/killxp`
- **Quest Items**: item tooltips name the quest an item belongs to, with your progress. Install the [QuestieDB](https://github.com/Questie/QuestieDB) library to also see quests you don't have yet. `/questitems`
- **Profession Levels**: profession buttons on your action bars show your skill level. `/proflevels`

## Data sources

- Pet skills taught by tameable beasts, and the built-in untamable list: [Wowhead's WoW Forever Hunter Pets tool](https://www.wowhead.com/forever/hunter-pets) and NPC database.
- Disenchant chances: the Classic disenchanting tables on [warcraft.wiki.gg](https://warcraft.wiki.gg/wiki/Disenchanting_tables).
- Kill XP: the Classic formula, corrected for lower-level creatures by comparing it with kills recorded in WoW: Forever.
- Quest Items: your own quest log, plus the QuestieDB library when it is installed (read at runtime, not included).
- Fish cooking recipes: the FishingCookingEncyclopedia research (WoW: Forever 1.60.1); fish alchemy recipes are the Classic Era baseline.

## Releasing

See [PUBLISHING.md](PUBLISHING.md).
