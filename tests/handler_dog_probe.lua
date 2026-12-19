local pending
local lookups = 0
local printed = {}
local originalPrint = print
print = function(message) printed[#printed + 1] = message end
ExecuteWithDelay = function(_, callback) pending = callback end
ExecuteInGameThread = function(callback) callback() end

local material = {}
function material:IsValid() return true end
function material:Has(name) return name == "VectorParameterValues" end
material.VectorParameterValues = {}
function material.VectorParameterValues:ForEach(callback)
    local entry = {
        ParameterInfo = {Name = {ToString = function() return "Tint" end}},
        ParameterValue = {R = 1, G = 0.5, B = 0.25, A = 1},
    }
    callback(1, {get = function() return entry end})
end
StaticFindObject = function(path)
    lookups = lookups + 1
    assert(path:find("/Player_Handler_Dog/Material/", 1, true))
    if lookups <= 5 then return nil end
    return material
end

assert(loadfile("mods\\HandlerDogWhite\\diagnostics\\material_probe.lua"))()
assert(pending, "probe not scheduled")
local callback = pending
pending = nil
callback()
assert(pending and lookups == 5, "unloaded materials were not retried")
callback = pending
pending = nil
callback()
assert(not pending and lookups == 10, "probe did not stop after finding materials")
local count = 0
for _, message in ipairs(printed) do
    if message:find("Tint = (1, 0.5, 0.25, 1)", 1, true) then count = count + 1 end
end
assert(count == 5, "probe did not report all material parameters")
print = originalPrint
print("Handler dog read-only probe tests passed")
