-- Fish Recipe Tips - data
-- Cooking data comes from the FishingCookingEncyclopedia research (WoW Forever 1.60.1, gathered 2026-11-19).
-- Alchemy data is the Classic Era baseline (fish alchemy recipes are unchanged in Forever as far as known).
local _, ns = ...

local A, H, N = "A", "H", "N"

-- Vendors: [npcID] = { name, zone, x, y, faction }
ns.Vendors = {
  [66]     = { "Tharynn Bouden",     "Elwynn Forest",       41.8, 67.0, A },
  [1684]   = { "Khara Deepwater",    "Loch Modan",          40.4, 39.4, A },
  [3029]   = { "Sewa Mistrunner",    "Thunder Bluff",       55.8, 47.6, H },
  [3550]   = { "Martine Tramblay",   "Tirisfal Glades",     65.8, 59.6, H },
  [4265]   = { "Nyoma",              "Teldrassil",          57.2, 61.2, A },
  [4574]   = { "Lizbeth Cromwell",   "Undercity",           81.2, 30.8, H },
  [5494]   = { "Catherine Leland",   "Stormwind City",      45.8, 58.2, A },
  [5940]   = { "Harn Longcast",      "Mulgore",             47.6, 55.0, H },
  [8508]   = { "Gretta Ganter",      "Dun Morogh",          31.6, 44.6, A },
  [4305]   = { "Kriggon Talsone",    "Westfall",            36.2, 90.0, A },
  [5162]   = { "Tansy Puddlefizz",   "Ironforge",           47.8, 6.6,  A },
  [5942]   = { "Zansoa",             "Durotar",             56.0, 73.4, H },
  [10118]  = { "Nessa Shadowsong",   "Teldrassil",          56.2, 92.4, A },
  [3027]   = { "Naal Mistrunner",    "Thunder Bluff",       51.0, 52.2, H },
  [5748]   = { "Killian Sanatha",    "Silverpine Forest",   33.0, 17.8, H },
  [2383]   = { "Lindea Rabonne",     "Hillsbrad Foothills", 50.6, 61.0, A },
  [2397]   = { "Derak Nightfall",    "Hillsbrad Foothills", 63.0, 19.6, H },
  [3497]   = { "Kilxx",              "The Barrens",         62.8, 38.2, N },
  [4553]   = { "Ronald Burch",       "Undercity",           62.4, 43.6, H },
  [3178]   = { "Stuart Fleming",     "Wetlands",            8.0,  58.2, A },
  [3333]   = { "Shankys",            "Orgrimmar",           69.8, 29.6, H },
  [4307]   = { "Heldan Galesong",    "Darkshore",           37.0, 56.2, A },
  [2664]   = { "Kelsey Yance",       "Stranglethorn Vale",  28.2, 74.4, N },
  [12033]  = { "Wulan",              "Desolace",            26.2, 69.8, H },
  [12962]  = { "Wik'Tar",            "Ashenvale",           11.8, 34.0, H },
  [8137]   = { "Gikkix",             "Tanaris",             66.6, 22.0, N },
  [8139]   = { "Jabbey",             "Tanaris",             67.0, 22.0, N },
  [7947]   = { "Vivianna",           "Feralas",             31.2, 43.4, A },
  [8145]   = { "Sheendra Tallgrass", "Feralas",             74.4, 42.8, H },
  [2381]   = { "Micha Yance",        "Hillsbrad Foothills", 49.0, 55.0, A },
  [3085]   = { "Gloria Femmel",      "Redridge Mountains",  26.6, 43.4, A },
  [3400]   = { "Xen'to",             "Orgrimmar",           57.4, 53.2, H },
  [4223]   = { "Fyldan",             "Darnassus",           48.6, 21.4, A },
  [5160]   = { "Emrul Riknussun",    "Ironforge",           60.0, 37.8, A },
  [5483]   = { "Erika Tate",         "Stormwind City",      75.8, 36.8, A },
  [8307]   = { "Tarban Hearthgrain", "The Barrens",         55.0, 32.0, H },
  [14738]  = { "Otho Moji'ko",       "The Hinterlands",     79.2, 79.0, H },
  [4200]   = { "Laird",              "Darkshore",           36.8, 44.3, A },
  [260487] = { "Gritta Chumwater",   "Riverglades",         78.4, 55.0, N },
  [255895] = { "Grizzek",            "Riverglades",         76.6, 53.1, N },
  [259962] = { "Fimbo Greasemitz",   "Riverglades",         79.0, 54.2, N },
  [272646] = { "Miranda Turner",     "Riverglades",         63.5, 82.4, N },
  [248198] = { "Aza'bek",            "The Barrens",         49.8, 29.3, H },
  [256731] = { "Kalsey Sanden",      "Redridge Mountains",  10.8, 72.7, A },
  [251905] = { "Zerril Softbreeze",  "Zephras Isle",        43.9, 43.9, N },
  [257006] = { "Nyalah Brightfire",  "Zephras Isle",        60.6, 72.7, N },
  [252083] = { "Derek Odds",         "Alterac Mountains",   nil,  nil,  A },
  [267000] = { "Paige",              "Alterac Mountains",   nil,  nil,  A },
  [270780] = { "Qujo",               "The Hinterlands",     nil,  nil,  H },
}

-- Names for reagents the client may not have cached yet.
ns.ReagentNames = {
  [2678] = "Mild Spices", [2692] = "Hot Spices", [3713] = "Soothing Spices", [159] = "Refreshing Spring Water",
  [1179] = "Ice Cold Milk", [3371] = "Empty Vial", [3372] = "Leaded Vial", [2449] = "Earthroot",
  [12184] = "Raptor Flesh", [3712] = "Turtle Meat", [3404] = "Buzzard Wing", [5468] = "Soft Frenzy Flesh",
  [6291] = "Raw Brilliant Smallfish", [6303] = "Raw Slitherskin Mackerel", [6289] = "Raw Longjaw Mud Snapper",
  [6317] = "Raw Loch Frenzy", [6361] = "Raw Rainbow Fin Albacore", [21071] = "Raw Sagefish",
  [6522] = "Deviate Fish", [251524] = "Whimsyfin", [6308] = "Raw Bristle Whisker Catfish",
  [6362] = "Raw Rockscale Cod", [8365] = "Raw Mithril Head Trout", [21153] = "Raw Greater Sagefish",
  [8959] = "Raw Spinefin Halibut", [4603] = "Raw Spotted Yellowtail", [13754] = "Raw Glossy Mightfish",
  [13758] = "Raw Redgill", [13890] = "Raw Plated Armorfish", [13755] = "Winter Squid",
  [13756] = "Raw Summer Bass", [13759] = "Raw Nightfin Snapper", [13760] = "Raw Sunscale Salmon",
  [13888] = "Darkclaw Lobster", [13893] = "Large Raw Mightfish", [13889] = "Raw Whitescale Salmon",
  [7974] = "Zesty Clam Meat", [5503] = "Clam Meat", [5504] = "Tangy Clam Meat", [4655] = "Giant Clam Meat",
  [6358] = "Oily Blackmouth", [6359] = "Firefin Snapper", [13422] = "Stonescale Eel",
}

-- Recipe spell IDs (used with IsPlayerSpell as a live "known" check) and spell names that differ from the recipe name.
ns.SpellIDs = {
  ["Brilliant Smallfish"] = 7751, ["Slitherskin Mackerel"] = 7752, ["Longjaw Mud Snapper"] = 7753,
  ["Loch Frenzy Delight"] = 7754, ["Rainbow Fin Albacore"] = 7827, ["Smoked Sagefish"] = 25704,
  ["Savory Deviate Delight"] = 8238, ["Savory Whimsyfin Delight"] = 1252566, ["Bristle Whisker Catfish"] = 7755,
  ["Rockscale Cod"] = 7828, ["Mithril Head Trout"] = 20916, ["Sagefish Delight"] = 25954,
  ["Spinefin Halibut"] = 1247741, ["Spotted Yellowtail"] = 18238, ["Cooked Glossy Mightfish"] = 18239,
  ["Filet of Redgill"] = 18241, ["Plated Armorfish"] = 1319313, ["Grilled Squid"] = 18240,
  ["Hot Smoked Bass"] = 18242, ["Nightfin Soup"] = 18243, ["Poached Sunscale Salmon"] = 18244,
  ["Lobster Stew"] = 18245, ["Mightfish Steak"] = 18246, ["Baked Salmon"] = 18247,
  ["Specklefin Feast"] = 1225762, ["Grand Lobster Banquet"] = 1225763, ["Boiled Clams"] = 6499,
  ["Clam Chowder"] = 6501, ["Goblin Deviled Clams"] = 6500, ["Giant Clam Scorcho"] = 7213,
  ["Undermine Clam Chowder"] = 20626, ["Clam Linguine"] = 1250158,
  ["Blackmouth Oil"] = 7836, ["Fire Oil"] = 7837, ["Stonescale Oil"] = 17551, ["Elixir of Giant Growth"] = 8240,
}
-- Item each recipe makes (the cooked dish / potion), so its tooltip can show the recipe too.
ns.Creates = {
  ["Brilliant Smallfish"] = 6290, ["Slitherskin Mackerel"] = 787, ["Longjaw Mud Snapper"] = 4592,
  ["Loch Frenzy Delight"] = 6316, ["Rainbow Fin Albacore"] = 5095, ["Smoked Sagefish"] = 21072,
  ["Savory Deviate Delight"] = 6657, ["Savory Whimsyfin Delight"] = 251525, ["Bristle Whisker Catfish"] = 4593,
  ["Rockscale Cod"] = 4594, ["Mithril Head Trout"] = 8364, ["Sagefish Delight"] = 21217,
  ["Spinefin Halibut"] = 8957, ["Spotted Yellowtail"] = 6887, ["Cooked Glossy Mightfish"] = 13927,
  ["Filet of Redgill"] = 13930, ["Plated Armorfish"] = 286152, ["Grilled Squid"] = 13928,
  ["Hot Smoked Bass"] = 13929, ["Nightfin Soup"] = 13931, ["Poached Sunscale Salmon"] = 13932,
  ["Lobster Stew"] = 13933, ["Mightfish Steak"] = 13934, ["Baked Salmon"] = 13935,
  ["Specklefin Feast"] = 238641, ["Grand Lobster Banquet"] = 238642, ["Boiled Clams"] = 5525,
  ["Clam Chowder"] = 5526, ["Goblin Deviled Clams"] = 5527, ["Giant Clam Scorcho"] = 6038,
  ["Undermine Clam Chowder"] = 16766, ["Clam Linguine"] = 250081,
  ["Blackmouth Oil"] = 6370, ["Fire Oil"] = 6371, ["Stonescale Oil"] = 13423, ["Elixir of Giant Growth"] = 6662,
}
ns.AltNames ={ ["Mithril Head Trout"] = "Mithril Headed Trout" }

-- Items whose tooltip gets the recipe section (fish and fished clam meat).
ns.Fish = {}
for _, id in ipairs({ 6291, 6303, 6289, 6317, 6361, 21071, 6522, 251524, 6308, 6362, 8365, 21153, 8959, 4603,
                      13754, 13758, 13890, 13755, 13756, 13759, 13760, 13888, 13893, 13889,
                      7974, 5503, 5504, 4655, 6358, 6359, 13422 }) do
  ns.Fish[id] = true
end

local SAGEFISH = { 2381, 2397, 2664, 3027, 3085, 3400, 4223, 4265, 4553, 5160, 5483, 8307, 12033, 14738,
                   248198, 256731, 251905, 257006, 259962, 272646, 252083, 267000, 270780 }
local COD_TROUT = { 2383, 2664, 3178, 3333, 4307, 4574, 5162, 12033, 12962 }
local FERALAS = { 7947, 8145 }

local function vendor(price, ids) return { type = "vendor", price = price, vendors = ids } end

-- learn.type: vendor | trainer | drop | object | unknown
ns.Recipes = {
  -- COOKING ------------------------------------------------------------------------------------------
  { prof = "Cooking", name = "Brilliant Smallfish", skill = 1, reagents = { {6291,1} }, effect = "+2 Attack Power",
    learn = vendor(40, { 66, 1684, 3029, 3550, 4265, 4574, 5494, 5940, 8508 }) },
  { prof = "Cooking", name = "Slitherskin Mackerel", skill = 1, reagents = { {6303,1} }, effect = "+6 Attack Power",
    learn = vendor(40, { 3550, 4305, 5162, 5942, 10118 }) },
  { prof = "Cooking", name = "Longjaw Mud Snapper", skill = 50, reagents = { {6289,1} }, effect = "+10 Attack Power",
    learn = vendor(400, { 66, 1684, 3027, 4265, 4574, 5162, 5748, 5940 }) },
  { prof = "Cooking", name = "Loch Frenzy Delight", skill = 50, reagents = { {6317,1}, {2678,1} }, effect = "+3 Fishing",
    learn = vendor(400, { 1684 }) },
  { prof = "Cooking", name = "Rainbow Fin Albacore", skill = 50, reagents = { {6361,1} }, effect = "+1 Spell Damage",
    learn = vendor(400, { 3178, 3333, 3497, 4305, 4307, 4553, 5494, 5748, 5942, 10118, 260487 }) },
  { prof = "Cooking", name = "Smoked Sagefish", skill = 80, reagents = { {21071,1}, {2678,1} }, effect = "+4 Spell Damage",
    learn = vendor(500, SAGEFISH) },
  { prof = "Cooking", name = "Savory Deviate Delight", skill = 85, reagents = { {6522,1}, {2678,1} }, effect = "Random costume transform",
    learn = { type = "drop", note = "Recipe is a rare world drop from mobs in The Barrens (not sold by vendors; check the Auction House)." } },
  { prof = "Cooking", name = "Savory Whimsyfin Delight", skill = 85, reagents = { {251524,1}, {2678,1} }, effect = "Transform",
    learn = { type = "drop", note = "Recipe is a rare drop from Redridge Mountains mobs (Dire Condor, Blackrock Sentry, Greater Tarantula, Redridge Mystic...)." } },
  { prof = "Cooking", name = "Bristle Whisker Catfish", skill = 100, reagents = { {6308,1} }, effect = "+8 Fishing",
    learn = vendor(1200, { 2383, 2397, 3027, 3029, 3497, 4553, 5494, 260487 }) },
  { prof = "Cooking", name = "Rockscale Cod", skill = 175, reagents = { {6362,1} }, effect = "+12 Fishing",
    learn = vendor(2200, COD_TROUT) },
  { prof = "Cooking", name = "Mithril Head Trout", skill = 175, reagents = { {8365,1} }, effect = "+20 Attack Power",
    learn = vendor(2200, COD_TROUT) },
  { prof = "Cooking", name = "Sagefish Delight", skill = 175, reagents = { {21153,1}, {2692,1} }, effect = "+7 Spell Damage",
    learn = vendor(5000, SAGEFISH) },
  { prof = "Cooking", name = "Spinefin Halibut", skill = 210, reagents = { {8959,1} }, effect = "+18 Fishing",
    learn = { type = "unknown", note = "Recipe source not confirmed yet for Forever." } },
  { prof = "Cooking", name = "Spotted Yellowtail", skill = 225, reagents = { {4603,1} }, effect = "+22 Spell Damage",
    learn = vendor(16000, { 8137 }) },
  { prof = "Cooking", name = "Cooked Glossy Mightfish", skill = 225, reagents = { {13754,1}, {3713,1} }, effect = "+30 Attack Power",
    learn = vendor(16000, { 2664 }) },
  { prof = "Cooking", name = "Filet of Redgill", skill = 225, reagents = { {13758,1} }, effect = "+18 Fishing",
    learn = vendor(16000, { 2664 }) },
  { prof = "Cooking", name = "Plated Armorfish", skill = 225, reagents = { {13890,1}, {3713,1} }, effect = "+150 Armor",
    learn = { type = "object", note = "Loot the 'Recipe: Raw Plated Armorfish' chest in Deadwind Pass (52.5, 34.6)." } },
  { prof = "Cooking", name = "Grilled Squid", skill = 240, reagents = { {13755,1}, {3713,1} }, effect = "+1% Crit",
    learn = vendor(16000, { 8137 }) },
  { prof = "Cooking", name = "Hot Smoked Bass", skill = 240, reagents = { {13756,1}, {2692,2} }, effect = "+1% Crit",
    learn = vendor(16000, { 2664 }) },
  { prof = "Cooking", name = "Nightfin Soup", skill = 250, reagents = { {13759,1}, {159,1} }, effect = "+22 Spell Damage",
    learn = vendor(20000, { 8137 }) },
  { prof = "Cooking", name = "Poached Sunscale Salmon", skill = 250, reagents = { {13760,1} }, effect = "+40 Attack Power",
    learn = vendor(20000, { 8137 }) },
  { prof = "Cooking", name = "Lobster Stew", skill = 275, reagents = { {13888,1}, {159,1} }, effect = "+28 Spell Damage",
    learn = vendor(20000, FERALAS) },
  { prof = "Cooking", name = "Mightfish Steak", skill = 275, reagents = { {13893,1}, {2692,1}, {3713,1} }, effect = "+40 Attack Power",
    learn = vendor(20000, FERALAS) },
  { prof = "Cooking", name = "Baked Salmon", skill = 275, reagents = { {13889,1}, {3713,1} }, effect = "+28 Spell Damage",
    learn = vendor(20000, FERALAS) },
  { prof = "Cooking", name = "Specklefin Feast", skill = 280, reagents = { {4603,12}, {12184,4}, {6362,3}, {239017,1} }, effect = "40-player feast",
    learn = { type = "unknown", note = "In the Forever database, but no recipe source found yet." } },
  { prof = "Cooking", name = "Grand Lobster Banquet", skill = 280, reagents = { {13888,12}, {3712,4}, {3404,3}, {239017,1} }, effect = "40-player feast",
    learn = { type = "unknown", note = "In the Forever database, but no recipe source found yet." } },
  { prof = "Cooking", name = "Boiled Clams", skill = 50, reagents = { {5503,1}, {159,1} }, effect = "Health only",
    learn = { type = "trainer", cost = 100 } },
  { prof = "Cooking", name = "Clam Chowder", skill = 90, reagents = { {5503,1}, {1179,1}, {2678,1} }, effect = "Health only",
    learn = vendor(800, { 4305, 4307 }) },
  { prof = "Cooking", name = "Goblin Deviled Clams", skill = 125, reagents = { {5504,1}, {2692,1} }, effect = "+6 Stamina & Spirit",
    learn = { type = "trainer", cost = 300 } },
  { prof = "Cooking", name = "Giant Clam Scorcho", skill = 175, reagents = { {4655,1}, {2692,1} }, effect = "+10 Stamina",
    learn = vendor(5000, { 2664 }) },
  { prof = "Cooking", name = "Undermine Clam Chowder", skill = 225, reagents = { {7974,2}, {2692,1}, {1179,1} }, effect = "Health only",
    learn = vendor(3000, { 8139, 255895 }) },
  { prof = "Cooking", name = "Clam Linguine", skill = 275, reagents = { {7974,3}, {3713,4} }, effect = "Health only",
    learn = { type = "drop", note = "Recipe drops from Spitelash Enchantress in Azshara (~9%)." } },

  -- ALCHEMY ------------------------------------------------------------------------------------------
  { prof = "Alchemy", name = "Blackmouth Oil", skill = 80, reagents = { {6358,2}, {3371,1} }, effect = "Alchemy reagent",
    learn = { type = "trainer" } },
  { prof = "Alchemy", name = "Elixir of Giant Growth", skill = 90, reagents = { {6522,1}, {2449,1}, {3371,1} }, effect = "+8 Strength, 1 hr",
    learn = { type = "drop", note = "Recipe is a world drop from mobs in The Barrens (not sold by vendors; check the Auction House)." } },
  { prof = "Alchemy", name = "Fire Oil", skill = 130, reagents = { {6359,2}, {3371,1} }, effect = "Alchemy reagent",
    learn = { type = "trainer" } },
  { prof = "Alchemy", name = "Stonescale Oil", skill = 250, reagents = { {13422,1}, {3372,1} }, effect = "Alchemy reagent",
    learn = { type = "trainer" } },
}
