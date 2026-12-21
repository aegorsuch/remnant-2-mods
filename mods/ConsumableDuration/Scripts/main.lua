local TARGETS = {
    ["/Game/World_Base/Items/Consumables/Potions/RocketFuel/Action_Consumable_RocketFuel.Action_Consumable_RocketFuel_C"] = "Rocket Fuel",
    ["/Game/World_Base/Items/Consumables/Potions/ConfidenceBooster/Action_Consumable_ConfidenceBooster.Action_Consumable_ConfidenceBooster_C"] = "Confidence Booster",
    ["/Game/World_Base/Items/Consumables/Potions/GulSerum/Action_Consumable_GulSerum.Action_Consumable_GulSerum_C"] = "Gul Serum",
    ["/Game/World_Base/Items/Consumables/Potions/Antidote/Action_Consumable_Antidote.Action_Consumable_Antidote_C"] = "Antidote",
    ["/Game/World_Base/Items/Consumables/Potions/MudRub/Action_Consumable_MudRub.Action_Consumable_MudRub_C"] = "Mud Rub",
    ["/Game/World_Base/Items/Consumables/Potions/EtherealOrb/Action_Consumable_EtherealOrb.Action_Consumable_EtherealOrb_C"] = "Ethereal Orb",
    ["/Game/World_Base/Items/Consumables/Potions/OilskinTonic/Action_Consumable_OilskinBalm.Action_Consumable_OilskinBalm_C"] = "Oilskin Balm",
}
local DURATION = 16777216
local MAX_ACTIONS = 256
local BLOOD_ROOT = "/Game/World_Base/Items/Consumables/Misc/Bloodwort/Action_Consumable_BloodRoot.Action_Consumable_BloodRoot_C"
local BLOOD_ROOT_ITEM = "/Game/World_Base/Items/Consumables/Misc/Bloodwort/Consumable_BloodRoot.Consumable_BloodRoot_C"
local active, queued, timer = true, false, nil
local bloodRootEnabled = true

if not rml or type(rml.set_timer) ~= "function" or type(rml.clear_timer) ~= "function"
    or type(rml.on_unload) ~= "function" or type(ExecuteInGameThread) ~= "function" then
    print("[ConsumableDuration] Required timer or unload API unavailable; disabled\n")
    return
end

local function stop(reason)
    if not active then return end
    active = false
    if timer then
        local ok, err = pcall(rml.clear_timer, timer)
        if not ok then print("[ConsumableDuration] Timer cleanup failed: " .. tostring(err) .. "\n") end
        timer = nil
    end
    print("[ConsumableDuration] Stopped: " .. reason .. "\n")
end

local function extend(action, component, class, name)
    local outer = action:GetOuter()
    if not outer or not outer:IsValid() then error("action owner unavailable") end
    local address = component:GetAddress()
    if not address or address == 0 then error("local action component address unavailable") end
    if outer:GetAddress() ~= address then return end

    local default = class:GetDefaultObject()
    if not default or not default:IsValid() then error(name .. " default object unavailable") end
    if default.Persistent ~= false or action.Persistent ~= false then
        error(name .. " nonpersistent default and instance not established: default="
            .. tostring(default.Persistent) .. " instance=" .. tostring(action.Persistent))
    end

    local before = tonumber(action.Duration)
    if not before or before ~= before or before == math.huge or before == -math.huge or before <= 0 then
        error("invalid " .. name .. " duration: " .. tostring(before))
    end
    if before >= DURATION and action.HideDuration == true then return end
    if before < DURATION then action:SetPropertyValue("Duration", DURATION) end
    action:SetPropertyValue("HideDuration", true)
    local after = tonumber(action.Duration)
    if not after or after ~= after or after == math.huge or after < DURATION
        or action.HideDuration ~= true or action.Persistent ~= false or default.Persistent ~= false then
        error(name .. " duration or persistence readback failed")
    end
    print(string.format("[ConsumableDuration] Extended local %s action id=%s before=%s after=%s defaultPersistent=false instancePersistent=false\n",
        name, tostring(action.ActionID), tostring(before), tostring(after)))
end

local function finite(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function extend_blood_root(action, component, class)
    local outer = action:GetOuter()
    local address = component:GetAddress()
    if not outer or not outer:IsValid() or not address or address == 0 then error("owner unavailable") end
    if outer:GetAddress() ~= address then return end
    local default = class:GetDefaultObject()
    if not default or not default:IsValid() or default.Persistent ~= false or action.Persistent ~= false then
        error("nonpersistent default and instance not established")
    end
    local duration, elapsed = tonumber(action.Duration), tonumber(action.ElapsedTime)
    if not finite(duration) or duration <= 0 or not finite(elapsed) or elapsed < 0 then error("invalid timing") end
    if elapsed < 1 then return end
    if action.RecalcRegenEachStatCompute == false and duration >= DURATION and action.HideDuration == true then return end
    if duration >= DURATION then error("unexpected pre-existing long duration") end
    if action.RecalcRegenEachStatCompute ~= true or default.RecalcRegenEachStatCompute ~= true then
        error("unexpected healing recalculation setting")
    end
    local cause = action:GetCause()
    local causeClass = cause and cause:IsValid() and cause:GetClass()
    if not causeClass or not causeClass:IsValid() or causeClass:GetPathName() ~= BLOOD_ROOT_ITEM then
        error("Blood Root item cause unavailable")
    end
    local causeDuration, causeRegen = tonumber(cause.Duration), tonumber(cause.HealthRegen)
    local regen, perUpdate = tonumber(action.HealthRegen), tonumber(action.HealingPerUpdate)
    local interval, percent = tonumber(action.UpdateFrequency), tonumber(action.HealthPercent)
    local wasHidden = action.HideDuration
    if wasHidden ~= true and wasHidden ~= false then error("duration visibility unavailable") end
    if not finite(causeDuration) or causeDuration <= 0 or not finite(causeRegen) or causeRegen <= 0
        or not finite(regen) or regen <= 0 or not finite(perUpdate) or perUpdate <= 0
        or not finite(interval) or interval <= 0 or not finite(percent) or percent ~= 0
        or math.abs(regen - causeRegen) > 0.0001
        or math.abs(perUpdate - regen * interval) > 0.0001 then
        error("native healing values not established")
    end
    local ok, err = pcall(function()
        action:SetPropertyValue("RecalcRegenEachStatCompute", false)
        action:SetPropertyValue("Duration", DURATION)
        if not wasHidden then action:SetPropertyValue("HideDuration", true) end
        if action.RecalcRegenEachStatCompute ~= false or tonumber(action.Duration) ~= DURATION
            or action.Persistent ~= false or default.Persistent ~= false
            or tonumber(cause.Duration) ~= causeDuration or tonumber(cause.HealthRegen) ~= causeRegen
            or tonumber(action.HealingPerUpdate) ~= perUpdate or action.HideDuration ~= true then
            error("readback failed")
        end
    end)
    if not ok then
        local restored, restoreErr = pcall(function()
            action:SetPropertyValue("Duration", duration)
            action:SetPropertyValue("RecalcRegenEachStatCompute", true)
            if action.HideDuration ~= wasHidden then action:SetPropertyValue("HideDuration", wasHidden) end
            if tonumber(action.Duration) ~= duration or action.RecalcRegenEachStatCompute ~= true
                or action.HideDuration ~= wasHidden then
                error("rollback readback failed")
            end
        end)
        if not restored then error("extension failed: " .. tostring(err) .. "; rollback failed: " .. tostring(restoreErr)) end
        error("extension failed and was rolled back: " .. tostring(err))
    end
    print(string.format("[ConsumableDuration] Extended Blood Root action id=%s before=%s after=%s healingPerUpdate=%s; native recalculation disabled\n",
        tostring(action.ActionID), tostring(duration), tostring(action.Duration), tostring(perUpdate)))
end

local function scan()
    local controller = FindFirstOf("RemnantPlayerController")
    local pawn = controller and controller:IsValid() and controller.Pawn
    if not pawn or not pawn:IsValid() then return end
    local component = pawn.ActionComp
    if not component or not component:IsValid() then return end
    local actions = component.Actions
    local count = actions:GetArrayNum()
    if type(count) ~= "number" or count < 0 or count > MAX_ACTIONS or count % 1 ~= 0 then
        error("unexpected local action count: " .. tostring(count))
    end
    actions:ForEach(function(_, parameter)
        local action = parameter:get()
        if not action or not action:IsValid() then return end
        local class = action:GetClass()
        local path = class and class:IsValid() and class:GetPathName()
        if bloodRootEnabled and path == BLOOD_ROOT then
            local ok, err = pcall(extend_blood_root, action, component, class)
            if not ok then
                bloodRootEnabled = false
                print("[ConsumableDuration] Blood Root disabled: " .. tostring(err) .. "\n")
            end
            return
        end
        local name = path and TARGETS[path]
        if name then
            extend(action, component, class, name)
        end
    end)
end

rml.on_unload(function() stop("unloaded") end)
timer = rml.set_timer(2, function()
    if not active or queued then return end
    queued = true
    local ok, err = pcall(ExecuteInGameThread, function()
        queued = false
        if not active then return end
        local success, failure = pcall(scan)
        if not success then stop("scan failed: " .. tostring(failure)) end
    end)
    if not ok then
        queued = false
        stop("could not queue scan: " .. tostring(err))
    end
end, true)
if not timer then
    stop("timer creation failed")
    return
end
print("[ConsumableDuration] Exact-class local timer started\n")
