# Tooltip Master

## 1.5.0
- New module, Quest Items: item tooltips name the quest an item belongs to and your progress (2/4, ready to turn in), and say when an item starts a quest. With the QuestieDB library installed it also shows quests you don't have yet and could do, and says "completed" when you've already done the only quests that need the item. `/questitems` for options.

## 1.4.0
- New module, Kill XP: creature tooltips show the experience a kill should give you, your rested bonus, and how many kills are left to your next level. It uses Forever's own rules for lower-level creatures and learns your character's XP bonus from your solo kills; "~" marks a number it hasn't checked yet. `/killxp` for options.
- Fish Recipe Tips: only vendors your character can buy from are listed, also while holding Shift and in `/fishrecipe`. Miranda Turner (Riverglades) is now marked as Alliance.
- Likely Drops: `/ttdrops load` now says so when the forever-db library is already loaded.

## 1.3.0
- Damage per Mana: damage over time, channeled and drain spells are now worked out correctly. Drain Life and Siphon Life count as damage and healing; spells that tick "every" or "each" second (Arcane Missiles, Hellfire, Hurricane, Volley, Wrack, Penance, Mend Pet, Magma and Healing Stream Totem) count every tick; Regrowth includes its heal over time; Death Coil, Haunt and Devouring Plague include the healing they give you.
- Damage per Mana: fixed wrong numbers on Mana Burn, Chain Heal, Unstable Affliction, Holy Shock's heal and heals over 1,000, and removed made-up ones from Curse of the Elements, Mana Shield, Blessing of Sacrifice and Holy Strike.
- New module, Disenchant: green, blue and purple weapon and armor tooltips list the enchanting materials they disenchant into, with the chance and amount of each, and the Enchanting skill needed (red when yours is too low). `/dechance enchanter` shows it only on characters with Enchanting; `/dechance skill` hides the skill line.
- New module, Likely Drops: hold Shift while hovering a creature to see the 8 items it drops most often (grey items left out), with the chance of each. The chances come from the forever-db library by Fatedfr if you have it installed; otherwise Tooltip Master counts what your own characters loot and shows those numbers once you've looted a creature 3 times. `/ttdrops` for options.

## 1.2.4
- The options page ends with a short note asking for feedback. No other changes in game.

## 1.2.3
- TameCheck: the beast tooltip line now reads "Skills:" instead of "Teaches:".
- TameCheck: Faster / Slower Attack moved to their own "Attack speed:" line with the swing time (e.g. "1.5 sec (Faster Attack III)"). Attack speed stays with the tamed beast and can't be taught to another pet.
- Beast Skill Finder: same wording; Faster / Slower Attack are listed last and marked "(speed)".

## 1.2.2
- Now also available on Wago Addons. No changes in game.

## 1.2.1
- Packaging update. No changes in game.

## 1.2.0
- Beast Skill Finder: pick a pet skill and see every beast that teaches it, rank by rank, with level, family, rarity and zone. Open with `/ttm beasts`, `/tamecheck finder`, or the button in the options.
- Profession Levels: action buttons with a profession spell (Cooking, First Aid, Smelting...) show your skill level. `/proflevels max` shows "225/300".

## 1.1.0
- TameCheck: beast tooltips list the pet skills the beast knows when tamed.

## 1.0.0
- First release: Damage per Mana, Fish Recipe Tips and TameCheck in one addon, plus an on/off switch for every installed addon's tooltip lines.

---

Enjoying Tooltip Master? Please leave a constructive comment for JeanBob Eerste on the page you downloaded it from - it helps make it better.
