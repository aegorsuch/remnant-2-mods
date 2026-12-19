local TARGET_STACK_SIZE = 3
local LONG_DURATION_SECONDS = 16777216
local REFRESH_INTERVAL_MS = 1000
local ownedByInventory = {}
local itemArrayWarningShown = false
local permanentBuffsLogged = {}
local itemTypeCache = {}
local configuredStackClasses = {}
local inventoryReadyLogged = false
local BLOOD_ROOT_ACTION = "/Game/World_Base/Items/Consumables/Misc/Bloodwort/Action_Consumable_BloodRoot.Action_Consumable_BloodRoot_C"
local BLOOD_ROOT_ITEM = "/Game/World_Base/Items/Consumables/Misc/Bloodwort/Consumable_BloodRoot.Consumable_BloodRoot_C"
local CONSUMABLE_NAME_TOKENS = {
    "ammobox",
    "bandage",
    "ambitember",
    "bloodroot",
    "confidencebooster",
    "driedfruit",
    "faerieneedle",
    "gulserum",
    "koarapellet",
    "lightextract",
    "liquidescape",
    "mysteryjerky",
    "processedkoara",
    "rocketfuel",
    "sweetleaf",
    "bindingorb",
    "blacktar",
    "brightstone",
    "pipebomb"
}

local PERMANENT_BUFF_TOKENS = CONSUMABLE_NAME_TOKENS

local function for_each_inventory_item(inventory, callback)
    local itemsOk, items = pcall(function()
        return inventory:GetItems()
    end)
    if not itemsOk or not items then
        if not itemArrayWarningShown then
            print("[Consumables3] Could not read inventory items: " .. tostring(items) .. "\n")
            itemArrayWarningShown = true
        end
        return false
    end

    local iterated, err = pcall(function()
        for _, itemParameter in pairs(items) do
            if callback(itemParameter:get()) then
                break
            end
        end
    end)
    if not iterated then
        if not itemArrayWarningShown then
            print("[Consumables3] Inventory item iteration failed: " .. tostring(err) .. "\n")
            itemArrayWarningShown = true
        end
        return false
    end
    itemArrayWarningShown = false
    return true
end

local function quantity_of(entry)
    local instanceData = entry.InstanceData
    return instanceData and tonumber(instanceData.Quantity) or 1
end

local function is_consumable(className)
    if itemTypeCache[className] ~= nil then
        return itemTypeCache[className]
    end
    local normalized = className:lower():gsub("[^%w]", "")
    if normalized:find("concoction", 1, true) or normalized:find("curative", 1, true)
        or normalized:find("consumabledragonheart", 1, true) then
        itemTypeCache[className] = false
        return false
    end
    if normalized:find("consumable", 1, true) then
        itemTypeCache[className] = true
        return true
    end

    for _, token in ipairs(CONSUMABLE_NAME_TOKENS) do
        if normalized:find(token, 1, true) then
            itemTypeCache[className] = true
            return true
        end
    end
    itemTypeCache[className] = false
    return false
end

local function set_max_stack(itemClass)
    local defaultObject = itemClass:GetDefaultObject()
    if not defaultObject or not defaultObject:IsValid() then
        return
    end

    local baseMax = defaultObject:Has("BaseMaxQuantity") and tonumber(defaultObject.BaseMaxQuantity)
    if baseMax and baseMax > 0 and baseMax < TARGET_STACK_SIZE then
        defaultObject:SetPropertyValue("BaseMaxQuantity", TARGET_STACK_SIZE)
    end
    local maxStack = defaultObject:Has("MaxStackCount") and tonumber(defaultObject.MaxStackCount)
    if maxStack and maxStack > 0 and maxStack < TARGET_STACK_SIZE then
        defaultObject:SetPropertyValue("MaxStackCount", TARGET_STACK_SIZE)
    end
    return true
end

local function maintain_inventory(inventory)
    local inventoryKey = inventory:GetFullName()
    local owned = ownedByInventory[inventoryKey]
    if not owned then
        owned = {}
        ownedByInventory[inventoryKey] = owned
    end

    local records = {}
    if not for_each_inventory_item(inventory, function(entry)
        local itemClass = entry.ItemBP
        if itemClass and itemClass:IsValid() then
            local className = itemClass:GetFullName()
            if not is_consumable(className) then return end
            owned[className] = itemClass
            local record = records[className]
            if not record then
                record = { quantity = 0, instanceData = {} }
                records[className] = record
            end
            record.quantity = record.quantity + quantity_of(entry)
            if entry.InstanceData and tonumber(entry.InstanceData.Quantity) then
                record.instanceData[#record.instanceData + 1] = entry.InstanceData
            end
            local classAddress = itemClass:GetAddress()
            if configuredStackClasses[className] ~= classAddress and set_max_stack(itemClass) then
                configuredStackClasses[className] = classAddress
            end
        end
    end) then
        return
    end

    local toppedUp = 0
    for className, itemClass in pairs(owned) do
        local record = records[className]
        if record and #record.instanceData > 0 and record.quantity < TARGET_STACK_SIZE then
            local first = record.instanceData[1]
            first.Quantity = tonumber(first.Quantity) + TARGET_STACK_SIZE - record.quantity
            toppedUp = toppedUp + 1
        elseif record and record.quantity < TARGET_STACK_SIZE then
            inventory:K2_AddItem(itemClass, TARGET_STACK_SIZE - record.quantity, 0, "", false)
            toppedUp = toppedUp + 1
        elseif not record then
            inventory:K2_AddItem(itemClass, TARGET_STACK_SIZE, 0, "", false)
            toppedUp = toppedUp + 1
        end
    end

    if toppedUp > 0 then
        print(string.format("[Consumables3] Restored %d owned consumable type(s) to 3\n", toppedUp))
    end
    if not inventoryReadyLogged then
        print("[Consumables3] Inventory scan completed\n")
        inventoryReadyLogged = true
    end
end

local function maintain_local_inventory()
    local controller = FindFirstOf("RemnantPlayerController")
    if not controller or not controller:IsValid() then
        return
    end

    local pawn = controller.Pawn
    if not pawn or not pawn:IsValid() then
        return
    end

    local inventory = pawn.Inventory
    if inventory and inventory:IsValid() then
        maintain_inventory(inventory)
    end
end

local function extend_blood_root(buff)
    if not buff or not buff:IsValid() then return end
    local controller = FindFirstOf("RemnantPlayerController")
    local pawn = controller and controller.Pawn
    if not pawn or not pawn:IsValid() then return end
    local owner = buff:GetOwner()
    if not owner or not owner:IsValid() or owner:GetAddress() ~= pawn:GetAddress() then return end

    local cause = buff:GetCause()
    if not cause or not cause:IsValid() or cause:GetClass():GetFullName() ~= "BlueprintGeneratedClass " .. BLOOD_ROOT_ITEM then
        print("[Consumables3] Blood Root item unavailable; duration unchanged\n")
        return
    end
    local original = cause.Duration
    cause:SetPropertyValue("Duration", LONG_DURATION_SECONDS)
    local ok, err = pcall(function() buff:InitializeFromCause() end)
    if not ok then
        cause:SetPropertyValue("Duration", original)
        print("[Consumables3] Blood Root duration update failed: " .. tostring(err) .. "\n")
        return
    end
    buff:SetPropertyValue("HideDuration", true)
    print("[Consumables3] Extended Blood Root duration from live item\n")
end

local function hide_active_blood_root_duration()
    local controller = FindFirstOf("RemnantPlayerController")
    local pawn = controller and controller.Pawn
    if not pawn or not pawn:IsValid() or not pawn.ActionComp:IsValid() then return end
    pawn.ActionComp.Actions:ForEach(function(_, element)
        local action = element:get()
        if action and action:IsValid()
            and action:GetClass():GetFullName() == "BlueprintGeneratedClass " .. BLOOD_ROOT_ACTION then
            action:SetPropertyValue("HideDuration", true)
            print("[Consumables3] Hidden active Blood Root duration\n")
        end
    end)
end

NotifyOnNewObject("/Script/Remnant.ActionBuff", function(buff)
    ExecuteInGameThread(function()
        if not buff or not buff:IsValid() then
            return
        end

        local class = buff:GetClass()
        if not class or not class:IsValid() then return end
        local fullClassName = class:GetFullName()
        if fullClassName == "BlueprintGeneratedClass " .. BLOOD_ROOT_ACTION then
            ExecuteWithDelay(1000, function()
                ExecuteInGameThread(function()
                    local ok, err = pcall(function() extend_blood_root(buff) end)
                    if not ok then print("[Consumables3] Blood Root extension failed: " .. tostring(err) .. "\n") end
                end)
            end)
            return
        end
        local classPath = fullClassName:lower()
        if not classPath:find("/items/consumables/", 1, true) then return end
        local className = classPath:gsub("[^%w]", "")
        if className:find("curative", 1, true) or className:find("concoction", 1, true)
            or className:find("bloodroot", 1, true) then
            return
        end

        local matchedToken
        if className:find("consumable", 1, true) then
            matchedToken = "consumable"
        else
            for _, token in ipairs(PERMANENT_BUFF_TOKENS) do
                if className:find(token, 1, true) then
                    matchedToken = token
                    break
                end
            end
        end

        if matchedToken then
            buff:SetPropertyValue("Duration", LONG_DURATION_SECONDS)
            buff:SetPropertyValue("HideDuration", true)
            if not permanentBuffsLogged[matchedToken] then
                print(string.format("[Consumables3] Attempted to extend %s effect duration\n", matchedToken))
                permanentBuffsLogged[matchedToken] = true
            end
        end
    end)
end)

ExecuteWithDelay(1000, function()
    ExecuteInGameThread(function()
        local ok, err = pcall(hide_active_blood_root_duration)
        if not ok then print("[Consumables3] Could not hide Blood Root duration: " .. tostring(err) .. "\n") end
    end)
end)

local function schedule_maintenance()
    ExecuteWithDelay(REFRESH_INTERVAL_MS, function()
        ExecuteInGameThread(maintain_local_inventory)
        schedule_maintenance()
    end)
end

schedule_maintenance()
