local pending
local messages = {}
local originalPrint = print
print = function(message) messages[#messages + 1] = message end
ExecuteWithDelay = function(_, callback) pending = callback end
ExecuteInGameThread = function(callback) callback() end
FName = function(name) return name end

local function object(address)
    return {IsValid = function() return true end, GetAddress = function() return address end}
end
local localPawn = object(1)
local otherPawn = object(2)
local iris = object(3)
local irisLoaded = false
local failHead = true
local root = "/Game/World_Base/Characters/Critter_Dog/Player_Handler_Dog/Material/"
local function material(name, address)
    local result = object(address)
    function result:GetFullName()
        return "MaterialInstanceConstant " .. root .. name .. "." .. name
    end
    return result
end
local function mesh(address)
    local result = object(address)
    result.slots = {
        [0] = material("MI_Player_Handler_Dog_eyes", 10),
        [1] = material("MI_Player_Handler_Dog_Body2", 11),
        [2] = material("MI_Player_Handler_Dog_Fur", 12),
        [3] = material("MI_Player_Handler_Dog_VestScarf_01", 13),
        [4] = material("MI_Player_Handler_Dog_Fur_Head", 14),
    }
    function result:GetNumMaterials() return 5 end
    function result:GetMaterial(index) return self.slots[index] end
    function result:SetMaterial(index, original) self.slots[index] = original end
    function result:CreateDynamicMaterialInstance(index, original)
        local dynamic = object(100 + index)
        function dynamic:GetFullName() return "MaterialInstanceDynamic test" end
        function dynamic:SetVectorParameterValue(name, value)
            if index == 4 and failHead then error("simulated failure") end
            self[name] = value
        end
        function dynamic:SetScalarParameterValue(name, value) self[name] = value end
        function dynamic:SetTextureParameterValue(name, value) self[name] = value end
        function dynamic:K2_GetTextureParameterValue(name) return self[name] end
        self.slots[index] = dynamic
        return dynamic
    end
    return result
end
local localMesh = mesh(20)
local otherMesh = mesh(21)
local dogs = {
    {IsValid = function() return true end, GetOwner = function() return localPawn end, Mesh = localMesh},
    {IsValid = function() return true end, GetOwner = function() return otherPawn end, Mesh = otherMesh},
}
FindFirstOf = function() return {IsValid = function() return true end, Pawn = localPawn} end
FindAllOf = function() return dogs end
StaticFindObject = function(path)
    assert(path:find("Player_Eye_Iris_blue_diff", 1, true))
    return irisLoaded and iris or nil
end

assert(loadfile("mods\\HandlerDogWhite\\Scripts\\main.lua"))()
local function tick()
    assert(pending, "scan not scheduled")
    local callback = pending
    pending = nil
    callback()
end
tick()
assert(localMesh.slots[0]:GetAddress() == 10, "missing iris changed eye material")
assert(localMesh.slots[1].AlbedoSaturation == 0.1, "body not desaturated")
assert(localMesh.slots[2].Color_Overall.R == 1.5, "fur not brightened")
assert(localMesh.slots[2].Color_Overall.G > localMesh.slots[2].Color_Overall.B, "fur not cream colored")
assert(localMesh.slots[3]:GetAddress() == 13, "unrelated material changed")
assert(localMesh.slots[4]:GetAddress() == 14, "failed material not restored")
assert(otherMesh.slots[1]:GetAddress() == 11, "other player's dog changed")
irisLoaded = true
tick()
assert(localMesh.slots[0].IrisColor == iris, "loaded iris not applied")
assert(localMesh.slots[0].IrisBRightness == 5, "iris brightness not increased")
assert(localMesh.slots[0].CloudyIris.B == 1, "cloudy iris not tinted blue")
assert(localMesh.slots[0].CloudyIris_Radius == 0.8 and localMesh.slots[0].PupilScale == 1.6,
       "blue eye settings not applied")
local failures = 0
for _, message in ipairs(messages) do
    if message:find("head_fur material failed:", 1, true) then failures = failures + 1 end
end
assert(failures == 1, "failed material should not be retried repeatedly")
failHead = false
local respawnedMesh = mesh(22)
dogs[1].Mesh = respawnedMesh
tick()
assert(respawnedMesh.slots[4].Diffuse_Boost == 4, "head fur not brightened")
assert(respawnedMesh.slots[4].ColorDepthMultiply.R == 0.15, "head fur depth color not adjusted")
print = originalPrint
print("Handler dog cosmetic tests passed")
