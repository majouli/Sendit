--[[
  RealsBosses: the dungeon bosses that give Tarnished Undermine Reals and how many - a hand table from the published
  per-boss list of the Forever dungeons (each gives them once a day; bosses not listed give none or are unknown).
  Keys: "e<encounterID>", "n<npcID>" for a boss without an encounter. GROUP: bosses the list counts as one (either
  corpse may hold the Reals; one share for both).
  Reals learns amounts the loot shows beyond this table.
]]
local _, ns = ...

ns.RealsBosses = {
    COUNT = {
        -- Blackmaw Hold
        e3315 = 1, e3316 = 1, e3322 = 1, e3323 = 1, e3327 = 1, e3334 = 1, e3336 = 1,
        -- Blackrock Depths
        e2790 = 2, e232 = 1, e234 = 1, e235 = 1, e236 = 1, e237 = 1, e238 = 1, e239 = 1, e242 = 1, e244 = 1,
        -- Lower Blackrock Spire
        e275 = 3, e267 = 1, e268 = 1, e269 = 1, e270 = 1, e271 = 1, e273 = 1, e274 = 1,
        -- Upper Blackrock Spire
        e3069 = 3, e3062 = 1, e3063 = 1, e3068 = 1,
        -- Dire Maul east, north, west
        e343 = 1, e344 = 1, e345 = 1, e346 = 1, e2792 = 1,
        e368 = 3,
        e347 = 1, e348 = 1, e349 = 1, e350 = 1, e361 = 1,
        -- Scholomance
        e2801 = 1, e2802 = 1, e2803 = 1, e2804 = 1, e2805 = 1, e2806 = 1, e2807 = 1, e2808 = 1, e2809 = 1,
        e2810 = 1, e2811 = 1, e2812 = 1, e2813 = 1,
        -- The Shaper's Terrace
        e3498 = 1, e3500 = 1, e3501 = 1, e3502 = 1, e3503 = 1, e3505 = 1, e3507 = 1, e3597 = 1, e3600 = 1, n261811 = 1,
        -- Stratholme, living and undead side
        e472 = 1, e474 = 1, e475 = 1, e476 = 1, e477 = 1, e478 = 1, e2797 = 1, e2798 = 1,
        e484 = 2, e479 = 1, e480 = 1, e481 = 1, e482 = 1, e483 = 1,
        -- Sunken Temple
        e3582 = 1, e3583 = 1, e3584 = 1, e3585 = 1, e3586 = 1, e3587 = 1, e3588 = 1, e3589 = 1,
    },
    GROUP = {
        n5711 = "e3589",   -- Ogom the Wretched with Jammal'an the Prophet
    },
}
