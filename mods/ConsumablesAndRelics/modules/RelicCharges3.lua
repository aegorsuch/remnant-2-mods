local TARGET_RELIC_CHARGES = 3
local warnedMissingVitality = false
local adjustmentLogged = false

local function is_valid(object)
    return object and object:IsValid()
end

local function local_pawn()
    local controller = FindFirstOf("RemnantPlayerController")
    if not is_valid(controller) then
        return nil
    end

    local pawn = controller.Pawn
    return is_valid(pawn) and pawn or nil
end

local function vitality_component_class()
    local componentClass = StaticFindObject("/Script/GunfireRuntime.Default__VitalityComponent")
    if not is_valid(componentClass) then
        componentClass = StaticFindObject("/Script/Remnant.Default__VitalityComponent")
    end
    return is_valid(componentClass) and componentClass or nil
end

local function maintain_relic_charges()
    local pawn = local_pawn()
    if not pawn then
        return
    end

    local componentClass = vitality_component_class()
    if not componentClass then
        if not warnedMissingVitality then
            print("[RelicCharges3] Vitality component class not found\n")
            warnedMissingVitality = true
        end
        return
    end

    local charges = componentClass:GetVitality(pawn, "DragonHearts")
    if not is_valid(charges) then
        return
    end

    local current = tonumber(charges:GetValue())
    if not current or current == TARGET_RELIC_CHARGES then
        return
    end

    charges:ApplyDelta(TARGET_RELIC_CHARGES - current)
    if not adjustmentLogged then
        print("[RelicCharges3] Relic charges set to 3\n")
        adjustmentLogged = true
    end
end

local function schedule_maintenance()
    ExecuteWithDelay(1000, function()
        ExecuteInGameThread(maintain_relic_charges)
        schedule_maintenance()
    end)
end

schedule_maintenance()
