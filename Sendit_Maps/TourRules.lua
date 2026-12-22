--[[
  TourRules: what the walked ways cannot know about a run (hand-kept, by boss NPC ID; every dungeon with a last boss
  or an event boss):
    final = the wing's last boss (a run ends there);  after = bosses that must be dead first (a door, an event);
    skip = summoned or event bosses no ready-made tour counts.
  ns.TourRules[npc] -> { final = true | nil, after = { npc, ... } | nil, skip = true | nil } | nil
]]
local _, ns = ...

ns.TourRules = {
    -- Blackrock Spire, lower: Gizrul comes after Halycon; Urok is summoned
    [9568] = { final = true }, [10268] = { after = { 10220 } }, [10584] = { skip = true },
    -- Blackrock Spire, upper: the doors behind Emberseer, Rend, the Beast; Valthalak is summoned
    [10429] = { after = { 9816 } }, [10430] = { after = { 10429 } },
    [10363] = { final = true, after = { 10430 } }, [16042] = { skip = true },
    -- Blackrock Depths: the Emperor after Magmus; the princess stays out of a run
    [9019] = { final = true, after = { 9938 } }, [8929] = { skip = true },
    -- Dire Maul (North: Cho'Rush stands by the king's throne and dies or gives up with him - no stop of his own)
    [11492] = { final = true }, [11486] = { final = true }, [11501] = { final = true }, [14324] = { skip = true },
    -- Scholomance: Gandling's door after the six bosses of the rooms around him; Kirtonos is summoned
    [1853] = { final = true, after = { 10901, 10507, 10502, 10504, 11261, 10505 } }, [10506] = { skip = true },
    -- Stratholme: the Baron after Ramstein, Ramstein after the three ziggurats; event and rare bosses out
    [10440] = { final = true, after = { 10439 } }, [10439] = { after = { 10436, 10437, 10438 } },
    [10809] = { skip = true }, [10393] = { skip = true }, [11121] = { skip = true }, [11120] = { skip = true },
    -- Maraudon, Zul'Farrak (Gahz'rilla is summoned), Sunken Temple (the Shade after Jammal'an and the dragons;
    -- Atal'alarion and the Avatar of Hakkar are events; Morphaz and Hazzas stand on the same floor before Jammal'an,
    -- Weaver and Dreamscythe fly in only once the six balcony trolls are dead - events too)
    [12201] = { final = true }, [7267] = { final = true }, [7273] = { skip = true },
    [5709] = { final = true, after = { 5710, 5719, 5722 } }, [8580] = { skip = true }, [8443] = { skip = true },
    [5720] = { skip = true }, [5721] = { skip = true },
    -- the classic dungeons below 50: each wing's last boss last, event bosses out of the count
    [3654] = { skip = true },                                   -- Wailing Caverns: Mutanus comes after Naralex's escort
    [639] = { final = true },                                   -- the Deadmines: VanCleef
    [4275] = { final = true },                                  -- Shadowfang Keep: Arugal
    [4829] = { final = true },                                  -- Blackfathom Deeps: Aku'mai
    [7800] = { final = true },                                  -- Gnomeregan: Thermaplugg
    [4421] = { final = true },                                  -- Razorfen Kraul: Charlga Razorflank
    [7358] = { final = true }, [7355] = { skip = true },        -- Razorfen Downs: Amnennar; Tuten'kash comes to the gong
    [3975] = { final = true },                                  -- Scarlet Monastery, Armory: Herod
    [3977] = { final = true, after = { 3976 } },                -- Cathedral: Whitemane after Mograine
    [6487] = { final = true },                                  -- Library: Doan
    [4543] = { final = true },                                  -- Graveyard: Thalnos
    [2748] = { final = true },                                  -- Uldaman: Archaedas
}
