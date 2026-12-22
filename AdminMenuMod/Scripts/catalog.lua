--[[
    catalog.lua - what the mod adds to the menu, and how it gets built.

    The mod adds two buttons: Bulk Battery and Fill Station. The game already has the
    recipes and simply never got cheat buttons for them, so the buttons are all that was
    missing.

    How it builds things
    --------------------
    Not by spawning the module actor. That was the first design and it was wrong: a
    module spawned straight from its class comes out half initialised. The battery gauge
    read 50% on a battery that was actually empty, and BP_Module_Petrol_ExtraLarge killed
    the game inside FinishSpawningActor - the module's own BeginPlay, not our code.

    The game's own buttons put down a BP_Module_Crafter and let it build the module
    through SpawnActorForItem with a full VoyageItemData. That is the pipeline this mod
    uses too, and everything comes with it for free: the build animation, correct
    initialisation, correct placement on the ground.

    Every route into that pipeline goes through a soft reference, which is what UE4SS
    crashes on in this build - except one:

        BP_Module_Crafter_C:StartCrafting(Object)

    Object is a ByteProperty over the enum CraftableObjectList, and a byte is a type
    UE4SS handles without complaint.

    The byte is looked up by name rather than hardcoded. The enum and the recipe array
    are ordered differently - the enum has Methane at 9 where the array has Oxygen -
    which proves StartCrafting resolves by name, and means a patch can renumber the enum
    without this mod quietly building the wrong thing.

    Why not the bulk tanks
    ----------------------
    The patch that added Bulk Battery also added Bulk Petrol Tank and Bulk Diesel Tank. Neither is in the enum
    (66 entries) or in the recipe array (57), and no VoyageItem asset for them is
    reachable. The only way to place those is the raw actor spawn described above, and a
    mod that can crash the game is worse than a mod that does less. They are left out
    deliberately.

    Signatures, all read from a JMAP dump of the running game:

        KismetNodeHelperLibrary:GetEnumeratorUserFriendlyName(Enum, Value) -> FString
        KismetMathLibrary:Conv_DoubleToVector(InDouble)            -> Vector
        KismetMathLibrary:MakeTransform(Location, Rotation, Scale) -> Transform
        Controller:K2_GetPawn()                                    -> Pawn
        Actor:K2_GetActorLocation() / K2_GetActorRotation() / GetActorForwardVector()
        GameplayStatics:BeginDeferredActorSpawnFromClass(
            WorldContextObject, ActorClass, SpawnTransform,
            CollisionHandlingOverride, Owner, TransformScaleMethod) -> Actor
        GameplayStatics:FinishSpawningActor(Actor, SpawnTransform, TransformScaleMethod)

    ActorClass is a ClassProperty - a hard class pointer - so it can be passed straight
    in. That is the one door in this whole system that is not soft.
--]]

local UEHelpers = require("UEHelpers")

local CRAFTER_CLASS = "/Game/Blueprints/Tests/Eric/BP_Module_Crafter.BP_Module_Crafter_C"
local CRAFTER_PACKAGE = "/Game/Blueprints/Tests/Eric/BP_Module_Crafter"
local ENUM_PATH = "/Game/Blueprints/Tests/Eric/CraftableObjectList.CraftableObjectList"
local NODE_HELPER_CDO = "/Script/Engine.Default__KismetNodeHelperLibrary"
local CDO_KISMET = "/Script/Engine.Default__KismetMathLibrary"
local CDO_GAMEPLAY = "/Script/Engine.Default__GameplayStatics"

-- How far in front of the player things are built, in centimetres.
local SPAWN_DISTANCE = 300.0

-- ESpawnActorCollisionHandlingMethod::AlwaysSpawn
local COLLISION_ALWAYS_SPAWN = 1
-- ESpawnActorScaleMethod::MultiplyWithRoot - keeps the blueprint's own root scale.
local SCALE_MULTIPLY_WITH_ROOT = 1

-- 66 in this build. A few spare cost nothing: unused values simply have no name.
local ENUM_SEARCH_LIMIT = 96

local M = {}

-- {button label, name of the recipe in the game's own craftable list}
M.ADDITIONS = {
    { "Bulk Battery", "Large Battery" },
    { "Fill Station", "Fill Station" },
}

local craftValues = {}
local crafterClass = nil

local function say(msg)
    print("[AdminMenu] " .. msg .. "\n")
end

-- Written BEFORE the call it describes. A native fault or a freeze leaves this as the
-- last line in the log, which is what turns "it crashed" into "it crashed on this".
local function step(what)
    print("[AdminMenu][step] " .. what .. "\n")
end

local function call(what, fn)
    step(what)
    local ok, res = pcall(fn)
    if not ok then
        say("  ! " .. what .. " failed: " .. tostring(res))
        return nil
    end
    return res
end

-- UE4SS hands back a TrivialObject, not nil, for a member that does not exist, and
-- calling IsValid on one throws. So the call has to be attempted, not tested for.
local function isValid(o)
    if o == nil then
        return false
    end
    local ok, res = pcall(function() return o:IsValid() end)
    return ok and res == true
end

local function findObject(path)
    local ok, obj = pcall(function() return StaticFindObject(path) end)
    if not ok then
        return nil
    end
    return isValid(obj) and obj or nil
end

local function friendlyName(helper, enum, value)
    local name
    local ok = pcall(function()
        name = helper:GetEnumeratorUserFriendlyName(enum, value)
    end)
    if not ok or name == nil then
        return nil
    end
    if type(name) ~= "string" then
        local converted
        if not pcall(function() converted = name:ToString() end) or converted == nil then
            return nil
        end
        name = converted
    end
    name = tostring(name)
    return name ~= "" and name or nil
end

-- Finds the byte StartCrafting wants for a named recipe. Looked up rather than
-- hardcoded, so a patch that reorders the enum cannot make this build the wrong thing.
local function resolveCraftValue(recipeName)
    if craftValues[recipeName] ~= nil then
        return craftValues[recipeName]
    end

    local enum = findObject(ENUM_PATH)
    local helper = findObject(NODE_HELPER_CDO)
    if enum == nil or helper == nil then
        return nil
    end

    for value = 0, ENUM_SEARCH_LIMIT - 1 do
        if friendlyName(helper, enum, value) == recipeName then
            craftValues[recipeName] = value
            say(string.format("'%s' is craftable value %d", recipeName, value))
            return value
        end
    end

    say("'" .. recipeName .. "' is not in the game's craftable list")
    return nil
end

--[[ Where to put the crafter ----------------------------------------------------------

    SPAWN_DISTANCE straight ahead of the player, at the height the player stands at.

    The game's own answer, GetGroundSpawnLocation on the cheat button, is not used any
    more. It looks for free space, moves closer each time something is in the way, and
    ends up returning the player's own eyes. The module was then built around the player,
    who got stuck inside it.
--]]
local function makeTransform(kismet, location, rotation)
    local scale = call("Conv_DoubleToVector(1)", function()
        return kismet:Conv_DoubleToVector(1.0)
    end)
    if scale == nil then
        return nil
    end
    return call("MakeTransform", function()
        return kismet:MakeTransform(location, rotation, scale)
    end)
end

-- Reading one component out of a Vector. Guarded: if UE4SS ever stops exposing struct
-- fields this way we want a logged failure, not a silently wrong position.
local function axis(vector, name)
    local value
    if pcall(function() value = vector[name] end) and type(value) == "number" then
        return value
    end
    return nil
end

local function playerPawn(pc)
    local pawn
    if pcall(function() pawn = pc.Pawn end) and isValid(pawn) then
        return pawn
    end
    pawn = call("K2_GetPawn", function() return pc:K2_GetPawn() end)
    return isValid(pawn) and pawn or nil
end

--[[ The height of the surface the player is standing on -------------------------------

    The crafter builds the module where it stands and lowers nothing, so it has to be put
    on the surface itself. The capsule is the part of the player that rests on it. Not
    GetActorBounds on the pawn: that measures a box around every colliding component,
    equipment included, and came out almost three metres wrong.
--]]
local function playerFeetZ(pc)
    local pawn = playerPawn(pc)
    if pawn == nil then
        return nil
    end

    local capsule
    if not pcall(function() capsule = pawn.CapsuleComponent end) or not isValid(capsule) then
        capsule = call("GetCapsuleComponent", function() return pawn:GetCapsuleComponent() end)
    end
    if not isValid(capsule) then
        say("no capsule on the player - cannot measure the standing surface")
        return nil
    end

    local half = call("GetScaledCapsuleHalfHeight", function()
        return capsule:GetScaledCapsuleHalfHeight()
    end)
    local location = call("pawn K2_GetActorLocation", function()
        return pawn:K2_GetActorLocation()
    end)
    if half == nil or location == nil then
        return nil
    end

    local z = axis(location, "Z")
    return z and (z - half) or nil
end

local function spawnTransform(kismet, pc)
    local pawn = playerPawn(pc)
    if pawn == nil then
        say("no pawn to place anything in front of")
        return nil
    end

    local location = call("K2_GetActorLocation", function() return pawn:K2_GetActorLocation() end)
    local rotation = call("K2_GetActorRotation", function() return pawn:K2_GetActorRotation() end)
    local forward = call("GetActorForwardVector", function() return pawn:GetActorForwardVector() end)
    if location == nil or rotation == nil or forward == nil then
        return nil
    end

    local x, y, z = axis(location, "X"), axis(location, "Y"), axis(location, "Z")
    local fx, fy = axis(forward, "X"), axis(forward, "Y")
    if x == nil or y == nil or z == nil or fx == nil or fy == nil then
        say("could not read where the player is")
        return nil
    end

    -- Only the horizontal direction counts, and at full length whatever the slope.
    local length = math.sqrt(fx * fx + fy * fy)
    if length < 0.01 then
        say("the player has no horizontal direction")
        return nil
    end
    local tx = x + fx / length * SPAWN_DISTANCE
    local ty = y + fy / length * SPAWN_DISTANCE
    local tz = playerFeetZ(pc) or z
    say(string.format("player at %.0f %.0f %.0f, crafter at %.0f %.0f %.0f", x, y, z, tx, ty, tz))

    local target = call("MakeVector", function() return kismet:MakeVector(tx, ty, tz) end)
    if target == nil then
        return nil
    end
    return makeTransform(kismet, target, rotation)
end

local function deferredSpawn(worldContext, cls, transform)
    local gameplay = findObject(CDO_GAMEPLAY)
    if gameplay == nil then
        return nil
    end

    local actor
    step("BeginDeferredActorSpawnFromClass")
    local ok, err = pcall(function()
        actor = gameplay:BeginDeferredActorSpawnFromClass(
            worldContext, cls, transform, COLLISION_ALWAYS_SPAWN, nil, SCALE_MULTIPLY_WITH_ROOT)
    end)
    if not ok then
        say("  ! BeginDeferredActorSpawnFromClass failed: " .. tostring(err))
        return nil
    end
    if not isValid(actor) then
        say("  ! BeginDeferredActorSpawnFromClass returned nothing")
        return nil
    end

    -- An actor left half spawned is worse than none at all, so this must always run.
    step("FinishSpawningActor")
    local finished, ferr = pcall(function()
        gameplay:FinishSpawningActor(actor, transform, SCALE_MULTIPLY_WITH_ROOT)
    end)
    if not finished then
        say("  ! FinishSpawningActor failed: " .. tostring(ferr))
    end
    return actor
end

--[[ Getting everything ready before the click -----------------------------------------

    Called while the menu is opening. A synchronous package load from inside a click
    freezes the game outright - no crash, no crash reporter, no log line beyond
    "Asset was found but not loaded, could be a package" - so nothing may be loaded
    once a button is live.
--]]
function M.preload()
    if not isValid(crafterClass) then
        crafterClass = findObject(CRAFTER_CLASS)
        if crafterClass == nil and LoadAsset ~= nil then
            pcall(function() LoadAsset(CRAFTER_PACKAGE) end)
            crafterClass = findObject(CRAFTER_CLASS)
        end
    end

    for _, entry in ipairs(M.ADDITIONS) do
        resolveCraftValue(entry[2])
    end

    return isValid(crafterClass)
end

-- Returns ok, message.
function M.craft(entry)
    local pc = UEHelpers.GetPlayerController()
    if not isValid(pc) then
        return false, "no PlayerController - load a save first"
    end
    if not isValid(crafterClass) then
        return false, "the crafter is not loaded - close and reopen the menu, then try again"
    end

    local value = resolveCraftValue(entry[2])
    if value == nil then
        return false, entry[1] .. " is not in the game's craftable list"
    end

    local kismet = findObject(CDO_KISMET)
    if kismet == nil then
        return false, "KismetMathLibrary not found"
    end

    local transform = spawnTransform(kismet, pc)
    if transform == nil then
        return false, "could not work out where to put " .. entry[1]
    end

    local crafter = deferredSpawn(pc, crafterClass, transform)
    if crafter == nil then
        return false, "could not place the crafter - see UE4SS.log"
    end

    step("StartCrafting " .. value)
    local ok, err = pcall(function() crafter:StartCrafting(value) end)
    if not ok then
        return false, "StartCrafting failed: " .. tostring(err)
    end

    return true, "building " .. entry[1]
end

return M
