--[[
  Profile: a level-60 character's damage (healers: healing) per second against a raid boss, built from what its
  spec does in logged raid kills (Data/SpecProfiles.lua): every part's uses per minute times one use's worth.
    white   both hands' melee swings with the spec's swing talents (Common.White, spec.swing: off hand, Flurry),
            ranged: auto shot
    swing   extra main-hand swings (Windfury): one swing per event
    weapon / physical / spell / heal: a client weapon formula (Spells.Get key) first; what scales with attack
            power (bleeds, stings, shots) the measured base + coef * power; spells and heals the client formula
            (spell power / healing: the client's coefficients are spell coefficients), else the measured one; crit
            chance of the character times
            the measured crit multiplier; land chance of the attack table (Model.Special / SpellLanded)
    oncrit  a part that comes from crits (Deep Wounds, Ignite): crit chance times the other parts of its school
    pet / unscaled parts: the measured damage of a logged player of the spec (no gear scaling)
  k: the part's calibration (gearsim/calibrate.lua): measured damage of the part / this formula for the median
  logged raider of the spec - talents, buffs and boss debuffs the formula lacks; the formula keeps the slope.
  melee / ranged parts of any school roll the melee / ranged attack table (Seal of Command, hunter stings).
  Uses: events per minute (hits and ticks: one formula hit each); a client formula with a periodic part counts per
  cast (direct part plus its dot total). Target: level 63 (raid boss), physical parts after its armor.
  spec.form(s) (optional, Specs/Druid.lua): the snapshot the spec fights in (Cat / Bear Form: paw, form attack power).
  Profile.For(class, key) -> profile | nil;  Profile.Metric(profile[, form, swing]) -> fn(s) -> per second
  Profile.Raws(s, profile[, swing]) -> each part's value before k (s already the boss-target snapshot: Profile._Boss)
  Profile.Wrap(class, key, spec, level) -> spec with the profile metric (level 60 only; tanks keep survival first;
    mana users - spec.mana - keep their leveling cycle until a raid fight's mana is modelled)
]]
local _, ns = ...

local Profile = {}
ns.Profile = Profile

local Model = ns.Model
local BOSS_DELTA = 3      -- raid bosses are level 63 for a level-60 character (reference "Boss", Classic)
local LEVEL = 60
local HEAL_CRIT = 1 + Model.SPELL_CRIT_HEAL
local MIN_USE = 1         -- a client formula worth less is no formula (a dummy: Swiftmend consumes a heal over time)

function Profile.For(class, key)
    local c = ns.SpecProfiles and ns.SpecProfiles[class]
    return c and c[key]
end

local function Boss(s)
    if s.targetLevel == s.level + BOSS_DELTA then return s end
    local b = setmetatable({ targetLevel = s.level + BOSS_DELTA }, { __index = s })
    return b
end

Profile._Boss = Boss

local function Power(s, p)
    if p.power == "heal" or p.kind == "heal" then return s.heal or 0 end
    if p.power == "ap" then return p.ranged and (s.rap or 0) or (s.ap or 0) end
    return ns.Character.SpellPower(s, p.school)
end

-- crit chance (0..1) and the chance to land for one part
local function Rolls(s, p)
    if p.kind == "heal" then
        return math.min(1, math.max(0, ns.Character.SpellCrit(s, p.school) / 100)), 1
    end
    if p.school == "physical" or p.ranged or p.melee then
        local landed, crit = Model.Special(s, p.ranged, true)
        return landed > 0 and crit / landed or 0, landed
    end
    return math.min(1, math.max(0, ns.Character.SpellCrit(s, p.school) / 100)), Model.SpellLanded(s)
end

-- one use's worth before crit and landing, and whether it is counted per cast (periodic client formula)
local function Use(s, p)
    if p.kind == "swing" then
        local w = s.weapon or Model.UNARMED
        return (w.min + w.max) / 2 + (s.ap or 0) / Model.AP_PER_DPS * w.speed, false
    end
    local spell = p.key and ns.Spells.Get(p.key, s.level)
    if spell and spell.weapon then
        return Model.WeaponHit(s, p.ranged and s.rangedWeapon or s.weapon, spell.weapon, p.ranged), false
    end
    if p.base and p.power == "ap" then return p.base + p.coef * Power(s, p), false end
    if spell and p.school ~= "physical" then
        local power = p.kind == "heal" and (s.heal or 0) or ns.Character.SpellPower(s, p.school)
        local direct = spell.direct and spell.direct.avg + spell.direct.coef * power or 0
        local dot = spell.dot and spell.dot.total + spell.dot.coef * power or 0
        if direct + dot > MIN_USE then return direct + dot, spell.dot ~= nil end
    end
    if p.base then return p.base + p.coef * Power(s, p), false end
    return nil
end

local function Raw(s, p, perPlayer, swing)
    if p.kind == "white" then return (ns.SpecCommon.White(s, swing)) end
    if p.kind == "ranged" then return Model.RangedDps(s, p.crit) end
    if p.kind == "pet" then return perPlayer * p.share end
    local per, perCast = Use(s, p)
    if not per then return perPlayer * p.share end
    local crit, landed = Rolls(s, p)
    local mult = p.crit or (p.kind == "heal" and HEAL_CRIT or p.school == "physical" and Model.CRIT_MULT
        or 1 + Model.SPELL_CRIT_DAMAGE)
    local value = math.max(0, per) * (1 + crit * (mult - 1)) * landed
    if p.school == "physical" and p.kind ~= "heal" then value = value * Model.TargetArmorFactor(s) end
    return value * ((perCast and p.casts or p.events) or 0) / 60
end

-- every part's value before its k, in profile order: oncrit parts last, from the other parts of their school
function Profile.Raws(s, profile, swing)
    local raws, bySchool = {}, {}
    for i, p in ipairs(profile.parts) do
        if p.kind ~= "oncrit" then
            raws[i] = Raw(s, p, profile.perPlayer, swing)
            if p.kind ~= "pet" then bySchool[p.school] = (bySchool[p.school] or 0) + raws[i] end
        end
    end
    for i, p in ipairs(profile.parts) do
        if p.kind == "oncrit" then raws[i] = (Rolls(s, p)) * (bySchool[p.school] or 0) end
    end
    return raws
end

function Profile.Metric(profile, form, swing)
    return function(s)
        local raws, total = Profile.Raws(Boss(form and form(s) or s), profile, swing), 0
        for i, p in ipairs(profile.parts) do
            total = total + (p.kind == "pet" and raws[i] or raws[i] * (p.k or 1))
        end
        return total
    end
end

function Profile.Wrap(class, key, spec, level)
    -- mana users keep the leveling cycle (drinking, Model.Sustained): a raid fight's mana is not modelled yet
    local profile = (level or 0) >= LEVEL and spec and not spec.mana and Profile.For(class, key)
    if not profile then return spec end
    local wrapped = setmetatable({ profile = profile }, { __index = spec })
    local m = profile.metric == "hps" and "healing" or "damage"
    local metric = ns.SpecCommon.Metric(m, profile.metric == "hps" and "HPS" or "DPS", Profile.Metric(profile, spec.form, spec.swing))
    if spec.primary and spec.primary.key == "survival" then
        wrapped.secondary = metric
    else
        wrapped.primary = metric
    end
    return wrapped
end
