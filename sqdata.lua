local D = {
    classes = { -- hp, atk, def, skill
        { id = "warrior", name = "Warrior", hp = 60, atk = 11, def = 5, skill = { name = "Cleave", mult = 1.8 } },
        { id = "mage", name = "Mage", hp = 42, atk = 13, def = 2, skill = { name = "Fireball", mult = 1.7, element = "fire", status = "burn" } },
        { id = "rogue", name = "Rogue", hp = 48, atk = 12, def = 3, skill = { name = "Venom stab", mult = 1.3, status = "poison" } },
        { id = "ranger", name = "Ranger", hp = 50, atk = 12, def = 3, skill = { name = "Aimed shot", mult = 1.6, crit = true } },
        { id = "paladin", name = "Paladin", hp = 58, atk = 10, def = 5, skill = { name = "Holy strike", mult = 1.3, element = "light", heal = 0.25 } },
        { id = "necromancer", name = "Necromancer", hp = 46, atk = 12, def = 2, skill = { name = "Drain", mult = 1.4, element = "dark", heal = 0.5 } },
    },
    items = {
        { id = "potion", name = "Potion", kind = "potion", price = 10, heal = 30 },
        { id = "firebomb", name = "Fire scroll", kind = "scroll", price = 18, damage = 30, element = "fire" },
        { id = "sword", name = "Iron blade", kind = "weapon", price = 60, atk = 4 },
        { id = "steel", name = "Steel blade", kind = "weapon", price = 180, atk = 9 },
        { id = "leather", name = "Leather armour", kind = "armour", price = 50, def = 3 },
        { id = "mail", name = "Chain mail", kind = "armour", price = 160, def = 6 },
        { id = "rune", name = "Rune blade", kind = "weapon", price = 520, atk = 18 },
        { id = "plate", name = "Plate armour", kind = "armour", price = 480, def = 13 },
        { id = "star", name = "Star blade", kind = "weapon", price = 1400, atk = 32 },
        { id = "aegis", name = "Aegis mail", kind = "armour", price = 1300, def = 22 },
        { id = "bigpotion", name = "Great potion", kind = "potion", price = 35, heal = 120 },
        { id = "ring", name = "Wolf ring", kind = "ring", price = 120, atk = 2, def = 1 },
    },
    zones = {
        { id = "forest", name = "Whisperwood", boss = "treant", monsters = { "slime", "wolf", "mushroom", "bandit" },
          story = "The study-stars fell, and the woods woke angry.", outro = "The treant yields the first star shard." },
        { id = "caves", name = "Echo Caves", boss = "golem", monsters = { "bat", "spider" },
          story = "A second shard hums below the stone.", outro = "The golem crumbles around a bright shard." },
        { id = "desert", name = "Sunscar Desert", boss = "sphinx", monsters = { "scorpion", "mummy" },
          story = "Heat, sand, and a riddle nobody survived.", outro = "The sphinx bows. Third shard." },
        { id = "swamp", name = "Mirefen", boss = "hydra", monsters = { "toad", "witch" },
          story = "Something with many heads guards the fog.", outro = "The fog lifts. Fourth shard." },
        { id = "snow", name = "Frostpeak", boss = "yeti", monsters = { "icewisp", "frostwolf" },
          story = "Climb. The cold wants you to quit.", outro = "The yeti lets you pass. Fifth shard." },
        { id = "castle", name = "Hollow Castle", boss = "darkknight", monsters = { "skeleton", "gargoyle" },
          story = "Your shards open the rusted gate.", outro = "The knight remembers his name. Sixth shard." },
        { id = "abyss", name = "The Abyss", boss = "procrastinator", monsters = { "shade", "demon" },
          story = "The thief of stars waits: the Procrastinator.", outro = "The last star rises. You did the work." },
    },
    monsters = {},
}
local function m(id, name, hp, atk, def, weak, boss)
    D.monsters[id] = { name = name, hp = hp, atk = atk, def = def, weak = weak,
        xp = math.floor(hp / (boss and 1 or 2)), gold = math.floor(hp / (boss and 2 or 5)) }
end
m("slime", "Moss slime", 30, 7, 1, "fire")
m("wolf", "Grey wolf", 40, 10, 2, "light")
m("mushroom", "Spore cap", 36, 8, 3, "fire")
m("bandit", "Bandit", 48, 11, 3, "dark")
m("treant", "Elder treant", 140, 14, 5, "fire", true)
m("bat", "Cave bat", 55, 14, 3, "light")
m("spider", "Rock spider", 65, 16, 5, "fire")
m("golem", "Stone golem", 220, 20, 10, "dark", true)
m("scorpion", "Sand scorpion", 80, 21, 8, "dark")
m("mummy", "Mummy", 95, 22, 7, "fire")
m("sphinx", "Sphinx", 300, 27, 12, "dark", true)
m("toad", "Bog toad", 110, 27, 9, "light")
m("witch", "Fen witch", 105, 31, 8, "light")
m("hydra", "Hydra", 400, 34, 14, "fire", true)
m("icewisp", "Ice wisp", 125, 34, 11, "fire")
m("frostwolf", "Frost wolf", 145, 37, 12, "fire")
m("yeti", "Yeti", 520, 42, 17, "fire", true)
m("skeleton", "Skeleton", 165, 42, 15, "light")
m("gargoyle", "Gargoyle", 185, 44, 20, "dark")
m("darkknight", "Fallen knight", 650, 50, 24, "light", true)
m("shade", "Shade", 210, 52, 19, "light")
m("demon", "Demon", 240, 56, 21, "light")
m("procrastinator", "The Procrastinator", 900, 64, 28, "light", true)
D.monsters.mushroom.status, D.monsters.spider.status, D.monsters.witch.status = "poison", "poison", "poison"
D.monsters.bandit.drop, D.monsters.treant.drop = "potion", "ring"
return D
