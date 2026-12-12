--[[
  TourRules: what the walked ways cannot know about a run (hand-kept, by boss NPC ID; the level 50+ dungeons):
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
    -- Dire Maul
    [11492] = { final = true }, [11486] = { final = true }, [11501] = { final = true },
    -- Scholomance: Gandling's door after the six bosses of the rooms around him; Kirtonos is summoned
    [1853] = { final = true, after = { 10901, 10507, 10502, 10504, 11261, 10505 } }, [10506] = { skip = true },
    -- Stratholme: the Baron after Ramstein, Ramstein after the three ziggurats; event and rare bosses out
    [10440] = { final = true, after = { 10439 } }, [10439] = { after = { 10436, 10437, 10438 } },
    [10809] = { skip = true }, [10393] = { skip = true }, [11121] = { skip = true }, [11120] = { skip = true },
    -- Maraudon, Zul'Farrak (Gahz'rilla is summoned), Sunken Temple (the Shade after Jammal'an and the dragons;
    -- Atal'alarion is an event)
    [12201] = { final = true }, [7267] = { final = true }, [7273] = { skip = true },
    [5709] = { final = true, after = { 5710, 5719, 5720, 5721, 5722 } }, [8580] = { skip = true },
}
