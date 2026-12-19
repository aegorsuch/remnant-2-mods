local PREFIX = "[HandlerDogMaterialProbe] "
local ROOT = "/Game/World_Base/Characters/Critter_Dog/Player_Handler_Dog/Material/"
local MATERIALS = {
    "MI_Player_Handler_Dog_Body",
    "MI_Player_Handler_Dog_Body2",
    "MI_Player_Handler_Dog_Fur",
    "MI_Player_Handler_Dog_Fur_Head",
    "MI_Player_Handler_Dog_eyes",
}
local MAX_ATTEMPTS = 120
local seen = {}

local function inspect(material, name)
    if not material:Has("VectorParameterValues") then
        print(PREFIX .. name .. ": no exposed VectorParameterValues\n")
        return
    end
    local count = 0
    material.VectorParameterValues:ForEach(function(_, element)
        local parameter = element:get()
        local value = parameter.ParameterValue
        print(string.format("%s%s: %s = (%s, %s, %s, %s)\n",
            PREFIX, name, parameter.ParameterInfo.Name:ToString(),
            tostring(value.R), tostring(value.G), tostring(value.B), tostring(value.A)))
        count = count + 1
    end)
    if count == 0 then print(PREFIX .. name .. ": no local vector overrides\n") end
end

local function scan(attempt)
    ExecuteInGameThread(function()
        local remaining = 0
        for _, name in ipairs(MATERIALS) do
            if not seen[name] then
                local ok, err = pcall(function()
                    local material = StaticFindObject(ROOT .. name .. "." .. name)
                    if not material or not material:IsValid() then return end
                    inspect(material, name)
                    seen[name] = true
                end)
                if not ok then
                    print(PREFIX .. name .. ": inspection failed: " .. tostring(err) .. "\n")
                    seen[name] = true
                elseif not seen[name] then
                    remaining = remaining + 1
                end
            end
        end
        if remaining > 0 and attempt < MAX_ATTEMPTS then
            ExecuteWithDelay(5000, function() scan(attempt + 1) end)
        elseif remaining > 0 then
            for _, name in ipairs(MATERIALS) do
                if not seen[name] then print(PREFIX .. name .. ": not loaded\n") end
            end
        end
    end)
end

print(PREFIX .. "read-only material inspection starting\n")
ExecuteWithDelay(5000, function() scan(1) end)
