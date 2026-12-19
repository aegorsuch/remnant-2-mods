local PREFIX = "[HandlerDogWhite] "
local ROOT = "/Game/World_Base/Characters/Critter_Dog/Player_Handler_Dog/Material/"
local BLUE_IRIS = "/Game/Characters/Player/Eyes/Textures/R2_Eye_Color/Player_Eye_Iris_blue_diff.Player_Eye_Iris_blue_diff"
local FUR = {
    Color_Overall = {R = 1.5, G = 1.39, B = 1.2, A = 1},
    Color_Root = {R = 1.5, G = 1.39, B = 1.2, A = 0.979},
    Color_Tip = {R = 1.5, G = 1.39, B = 1.2, A = 0},
    ["Fuzz Color"] = {R = 1.5, G = 1.39, B = 1.2, A = 1},
}
local MATERIALS = {
    MI_Player_Handler_Dog_Fur = "fur",
    MI_Player_Handler_Dog_Fur_Head = "head_fur",
    MI_Player_Handler_Dog_Body2 = "body",
    MI_Player_Handler_Dog_eyes = "eyes",
}
local failed = {}
local irisWarningShown = false

local function valid(object)
    return object and object:IsValid()
end

local function material_kind(material)
    if not valid(material) then return nil end
    local fullName = material:GetFullName()
    for name, kind in pairs(MATERIALS) do
        if fullName == "MaterialInstanceConstant " .. ROOT .. name .. "." .. name then
            return kind
        end
    end
end

local function apply_material(mesh, index, original, kind, iris)
    local key = tostring(mesh:GetAddress()) .. ":" .. index .. ":" .. tostring(original:GetAddress())
    if failed[key] then return end
    local created
    local ok, err = pcall(function()
        created = mesh:CreateDynamicMaterialInstance(index, original, FName("None"))
        assert(valid(created), "dynamic material unavailable")
        if kind == "fur" or kind == "head_fur" then
            for name, value in pairs(FUR) do
                created:SetVectorParameterValue(FName(name), value)
            end
            created:SetScalarParameterValue(FName("_ColorOverallSaturation"), 0.1)
            created:SetScalarParameterValue(FName("_ColorOverall Diffuse Brightness"), kind == "head_fur" and 6 or 4)
            created:SetScalarParameterValue(FName("Diffuse_Boost"), kind == "head_fur" and 4 or 2)
            if kind == "head_fur" then
                created:SetVectorParameterValue(FName("ColorDepthMultiply"), {R = 0.15, G = 0.137, B = 0.12, A = 0.273})
            end
        elseif kind == "body" then
            created:SetScalarParameterValue(FName("AlbedoSaturation"), 0.1)
            created:SetScalarParameterValue(FName("AlbedoBrightness"), 6)
        else
            created:SetTextureParameterValue(FName("IrisColor"), iris)
            created:SetScalarParameterValue(FName("IrisBRightness"), 5)
            created:SetVectorParameterValue(FName("CloudyIris"), {R = 0.02, G = 0.18, B = 1, A = 1})
            created:SetScalarParameterValue(FName("CloudyIris_Radius"), 0.8)
            created:SetScalarParameterValue(FName("PupilScale"), 1.6)
            local applied = created:K2_GetTextureParameterValue(FName("IrisColor"))
            assert(valid(applied) and applied:GetAddress() == iris:GetAddress(), "iris texture override not applied")
        end
    end)
    if not ok then
        if valid(mesh) and valid(original) then
            local restored, restoreErr = pcall(function() mesh:SetMaterial(index, original) end)
            if not restored then print(PREFIX .. "Could not restore material: " .. tostring(restoreErr) .. "\n") end
        end
        failed[key] = true
        print(PREFIX .. kind .. " material failed: " .. tostring(err) .. "\n")
        return
    end
    print(PREFIX .. "Applied " .. kind .. " to slot " .. index .. "\n")
end

local function scan()
    ExecuteInGameThread(function()
        local ok, err = pcall(function()
            local controller = FindFirstOf("RemnantPlayerController")
            local pawn = valid(controller) and controller.Pawn
            if not valid(pawn) then return end
            local iris = StaticFindObject(BLUE_IRIS)
            if not valid(iris) and not irisWarningShown then
                print(PREFIX .. "Blue iris texture is not loaded; will retry\n")
                irisWarningShown = true
            elseif valid(iris) then
                irisWarningShown = false
            end
            for _, dog in ipairs(FindAllOf("Character_HandlerCompanion_C") or {}) do
                if valid(dog) then
                    local owner = dog:GetOwner()
                    local mesh = dog.Mesh
                    if valid(owner) and owner:GetAddress() == pawn:GetAddress() and valid(mesh) then
                        for index = 0, mesh:GetNumMaterials() - 1 do
                            local material = mesh:GetMaterial(index)
                            local kind = material_kind(material)
                            if kind and (kind ~= "eyes" or valid(iris)) then
                                apply_material(mesh, index, material, kind, iris)
                            end
                        end
                    end
                end
            end
        end)
        if not ok then print(PREFIX .. "Scan failed: " .. tostring(err) .. "\n") end
        ExecuteWithDelay(10000, scan)
    end)
end

print(PREFIX .. "Experimental local companion cosmetic loaded\n")
ExecuteWithDelay(1000, scan)
