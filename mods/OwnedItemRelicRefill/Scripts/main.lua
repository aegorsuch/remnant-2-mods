local function observed_class_total(inventory, className)
    local total = 0
    local ok, err = pcall(function()
        for _, parameter in pairs(inventory:GetItems()) do
            local entry = parameter:get()
            local item = entry.ItemBP
            if not item or not item:IsValid() then error("item class unavailable during readback") end
            if item:GetFullName() == className then
                local data = entry.InstanceData
                local quantity = data and tonumber(data.Quantity)
                if not quantity then error("quantity unavailable for class " .. className) end
                total = total + quantity
            end
        end
    end)
    if not ok then
        print("[InventoryBatch] class readback failed: " .. tostring(err) .. "\n")
        return nil
    end
    return total
end

local function fallback_increased(inventory, className, before)
    if before == nil then
        print("[InventoryBatch] fallback baseline unavailable class=" .. className .. "\n")
        return false
    end
    local after = observed_class_total(inventory, className)
    if after == nil then return false end
    print(string.format("[InventoryBatch] fallback class=%s before=%s after=%s\n",
        className, tostring(before), tostring(after)))
    return after > before
end

local function notify_inventory_batch(inventory)
    local checked, available = pcall(function()
        return inventory:IsValid() and inventory:Has("OnRep_Items")
    end)
    if not checked then
        print("[InventoryBatch] inventory reflection failed: " .. tostring(available) .. "\n")
    elseif not available then
        print("[InventoryBatch] inventory invalid or OnRep_Items unavailable; notification skipped\n")
    else
        local called, result = pcall(function() return inventory:OnRep_Items() end)
        if called then
            print("[InventoryBatch] OnRep_Items invoked once for changed refill batch; HUD not verified\n")
        else
            print("[InventoryBatch] OnRep_Items failed: " .. tostring(result) .. "\n")
        end
    end
end

-- Refill-only isolation variant with guarded instance notifications
local function refill_and_notify(inventory, first, className, id, quantity)
    local before = tonumber(first.Quantity)
    local addressOk, address = pcall(function() return first:GetAddress() end)
    local requested = before + 3 - quantity
    local wrote, writeError = pcall(function() first.Quantity = requested end)
    if not wrote then
        print(string.format("[RefillProbe] write failed class=%s id=%s: %s\n",
            className, tostring(id), tostring(writeError)))
        return false
    end
    if id == nil or not addressOk or not address then
        print(string.format("[RefillProbe] item identity unavailable class=%s; readback and notification skipped\n", className))
        return false
    end

    local after, total = nil, 0
    local readOk, readError = pcall(function()
        local items = inventory:GetItems()
        for _, parameter in pairs(items) do
            local entry = parameter:get()
            local itemClass = entry.ItemBP
            if itemClass and itemClass:IsValid() and itemClass:GetFullName() == className then
                local data = entry.InstanceData
                total = total + (data and tonumber(data.Quantity) or 1)
                if entry.ID == id and data and data:GetAddress() == address then after = tonumber(data.Quantity) end
            end
        end
    end)
    if not readOk or after == nil then
        print(string.format("[RefillProbe] readback unavailable class=%s id=%s: %s\n",
            className, tostring(id), tostring(readError)))
        return false
    end
    print(string.format("[RefillProbe] class=%s id=%s before=%s requested=%s after=%s total=%s\n",
        className, tostring(id), tostring(before), tostring(requested), tostring(after), tostring(total)))
    if after <= before then
        print("[RefillProbe] quantity did not increase; notification skipped\n")
        return false
    end

    local reflected, available = pcall(function()
        return first:IsValid() and first:Has("OnRep_InstanceData")
    end)
    if not reflected then
        print("[RefillProbe] notification reflection failed: " .. tostring(available) .. "\n")
    elseif not available then
        print("[RefillProbe] OnRep_InstanceData unavailable; notification skipped\n")
    else
        local notified, notifyError = pcall(function() first:OnRep_InstanceData() end)
        if notified then
            print("[RefillProbe] OnRep_InstanceData invoked; quickslot refresh not yet verified\n")
        else
            print("[RefillProbe] OnRep_InstanceData failed: " .. tostring(notifyError) .. "\n")
        end
    end
    return true
end

-- Consumables3 refill only
;(function()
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
                record.instanceData[#record.instanceData + 1] = {data = entry.InstanceData, id = entry.ID}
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
    local batchChanged = false
    for className, itemClass in pairs(owned) do
        local record = records[className]
        if record and #record.instanceData > 0 and record.quantity < TARGET_STACK_SIZE then
            local first = record.instanceData[1]
            if refill_and_notify(inventory, first.data, className, first.id, record.quantity) then
                batchChanged = true
                toppedUp = toppedUp + 1
            end
        elseif record and record.quantity < TARGET_STACK_SIZE then
            local before = observed_class_total(inventory, className)
            inventory:K2_AddItem(itemClass, TARGET_STACK_SIZE - record.quantity, 0, "", false)
            if fallback_increased(inventory, className, before) then
                batchChanged = true
                toppedUp = toppedUp + 1
            end
        elseif not record then
            local before = observed_class_total(inventory, className)
            inventory:K2_AddItem(itemClass, TARGET_STACK_SIZE, 0, "", false)
            if fallback_increased(inventory, className, before) then
                batchChanged = true
                toppedUp = toppedUp + 1
            end
        end
    end

    if batchChanged then notify_inventory_batch(inventory) end
    if toppedUp > 0 then
        print(string.format("[Consumables3] Refill processed for %d owned consumable type(s) to 3\n", toppedUp))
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


local function schedule_maintenance()
    ExecuteWithDelay(REFRESH_INTERVAL_MS, function()
        ExecuteInGameThread(maintain_local_inventory)
        schedule_maintenance()
    end)
end
schedule_maintenance()

end)()

-- CurativesInfinite3 refill only
;(function()
local TARGET_STACK_SIZE = 3
local LONG_DURATION_SECONDS = 16777216
local REFRESH_INTERVAL_MS = 1000
local curativeBuffLogShown = false
local ownedByInventory = {}
local itemArrayWarningShown = false
local itemTypeCache = {}
local configuredStackClasses = {}
local inventoryReadyLogged = false

local CURATIVE_CLASS_PATH =
    "/Game/_Core/Blueprints/Actions/Action_Buff_Curative_Base.Action_Buff_Curative_Base_C"

local CURATIVE_NAME_TOKENS = {
    "antidote",
    "etherealorb",
    "mudrub",
    "oilskinbalm",
    "purifiedsalve",
    "timewornunguent"
}

local CURATIVE_BUFF_TOKENS = {
    "curative",
    "antidote",
    "etherealorb",
    "mudrub",
    "oilskinbalm",
    "purifiedsalve",
    "timewornunguent",
    "rootrot",
    "blightresistance",
    "fireresistance",
    "shockresistance",
    "corrosionresistance",
    "statusresistance"
}

local function for_each_inventory_item(inventory, callback)
    local itemsOk, items = pcall(function()
        return inventory:GetItems()
    end)
    if not itemsOk or not items then
        if not itemArrayWarningShown then
            print("[CurativesInfinite3] Could not read inventory items: " .. tostring(items) .. "\n")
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
            print("[CurativesInfinite3] Inventory item iteration failed: " .. tostring(err) .. "\n")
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

local function is_curative_item(className)
    if itemTypeCache[className] ~= nil then
        return itemTypeCache[className]
    end
    local normalized = className:lower():gsub("[^%w]", "")
    if normalized:find("curative", 1, true) then
        itemTypeCache[className] = true
        return true
    end

    for _, token in ipairs(CURATIVE_NAME_TOKENS) do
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
    local iterated = for_each_inventory_item(inventory, function(entry)
        local itemClass = entry.ItemBP
        if itemClass and itemClass:IsValid() then
            local className = itemClass:GetFullName()
            if not is_curative_item(className) then return end
            owned[className] = itemClass
            local record = records[className]
            if not record then
                record = { quantity = 0, instanceData = {} }
                records[className] = record
            end
            record.quantity = record.quantity + quantity_of(entry)
            if entry.InstanceData and tonumber(entry.InstanceData.Quantity) then
                record.instanceData[#record.instanceData + 1] = {data = entry.InstanceData, id = entry.ID}
            end
            local classAddress = itemClass:GetAddress()
            if configuredStackClasses[className] ~= classAddress and set_max_stack(itemClass) then
                configuredStackClasses[className] = classAddress
            end
        end
    end)
    if not iterated then
        return
    end

    local toppedUp = 0
    local batchChanged = false
    for className, itemClass in pairs(owned) do
        local record = records[className]
        if record and #record.instanceData > 0 and record.quantity < TARGET_STACK_SIZE then
            local first = record.instanceData[1]
            if refill_and_notify(inventory, first.data, className, first.id, record.quantity) then
                batchChanged = true
                toppedUp = toppedUp + 1
            end
        elseif record and record.quantity < TARGET_STACK_SIZE then
            local before = observed_class_total(inventory, className)
            inventory:K2_AddItem(itemClass, TARGET_STACK_SIZE - record.quantity, 0, "", false)
            if fallback_increased(inventory, className, before) then
                batchChanged = true
                toppedUp = toppedUp + 1
            end
        elseif not record then
            local before = observed_class_total(inventory, className)
            inventory:K2_AddItem(itemClass, TARGET_STACK_SIZE, 0, "", false)
            if fallback_increased(inventory, className, before) then
                batchChanged = true
                toppedUp = toppedUp + 1
            end
        end
    end

    if batchChanged then notify_inventory_batch(inventory) end
    if toppedUp > 0 then
        print(string.format("[CurativesInfinite3] Refill processed for %d owned curative type(s) to 3\n", toppedUp))
    end
    if not inventoryReadyLogged then
        print("[CurativesInfinite3] Inventory scan completed\n")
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


local function schedule_maintenance()
    ExecuteWithDelay(REFRESH_INTERVAL_MS, function()
        ExecuteInGameThread(maintain_local_inventory)
        schedule_maintenance()
    end)
end
schedule_maintenance()

end)()

-- InfiniteConcoctions refill only
;(function()
local CONCOCTION_CLASS_PATH = "/Game/_Core/Blueprints/Actions/Action_Buff_Concoction_Base.Action_Buff_Concoction_Base_C"
local LONG_DURATION_SECONDS = 16777216
local classLookupWarningShown = false
local TARGET_STACK_SIZE = 3
local REFRESH_INTERVAL_MS = 1000
local ownedByInventory = {}
local itemArrayWarningShown = false
local itemTypeCache = {}
local configuredStackClasses = {}
local inventoryReadyLogged = false
local stackingPawn
local stackingStats
local appliedLimitBonus = 0
local persistentConcoction

local CONCOCTION_NAME_TOKENS = {
    "barkextract",
    "bottledshaedberry",
    "chilledsteam",
    "darkcider",
    "darkfluid",
    "eggdrink",
    "meatshake",
    "mudtoothselixir",
    "mudtoothelixir",
    "mudtoothssnakeoil",
    "mudtoothsnakeoil",
    "mudtooths stew",
    "mudtoothstew",
    "mudtoothstonic",
    "mudtoothtonic",
    "numbingagent",
    "rootwater",
    "sacredlakewater",
    "sanguinevapor",
    "strongdrink",
    "tranquilityfont",
    "verdanttea",
    "xenoplasm"
}

local function for_each_inventory_item(inventory, callback)
    local itemsOk, items = pcall(function()
        return inventory:GetItems()
    end)
    if not itemsOk or not items then
        if not itemArrayWarningShown then
            print("[InfiniteConcoctions] Could not read inventory items: " .. tostring(items) .. "\n")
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
            print("[InfiniteConcoctions] Inventory item iteration failed: " .. tostring(err) .. "\n")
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

local function is_concoction(className)
    if itemTypeCache[className] ~= nil then
        return itemTypeCache[className]
    end
    local normalized = className:lower():gsub("[^%w]", "")
    if normalized:find("concoction", 1, true) then
        itemTypeCache[className] = true
        return true
    end

    for _, token in ipairs(CONCOCTION_NAME_TOKENS) do
        local normalizedToken = token:gsub("[^%w]", "")
        if normalized:find(normalizedToken, 1, true) then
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
    local iterated = for_each_inventory_item(inventory, function(entry)
        local itemClass = entry.ItemBP
        if itemClass and itemClass:IsValid() then
            local className = itemClass:GetFullName()
            if not is_concoction(className) then return end
            owned[className] = itemClass
            local record = records[className]
            if not record then
                record = { quantity = 0, instanceData = {} }
                records[className] = record
            end
            record.quantity = record.quantity + quantity_of(entry)
            if entry.InstanceData and tonumber(entry.InstanceData.Quantity) then
                record.instanceData[#record.instanceData + 1] = {data = entry.InstanceData, id = entry.ID}
            end
            local classAddress = itemClass:GetAddress()
            if configuredStackClasses[className] ~= classAddress and set_max_stack(itemClass) then
                configuredStackClasses[className] = classAddress
            end
        end
    end)
    if not iterated then
        return
    end

    local toppedUp = 0
    local batchChanged = false
    for className, itemClass in pairs(owned) do
        local record = records[className]
        if record and #record.instanceData > 0 and record.quantity < TARGET_STACK_SIZE then
            local first = record.instanceData[1]
            if refill_and_notify(inventory, first.data, className, first.id, record.quantity) then
                batchChanged = true
                toppedUp = toppedUp + 1
            end
        elseif record and record.quantity < TARGET_STACK_SIZE then
            local before = observed_class_total(inventory, className)
            inventory:K2_AddItem(
                itemClass,
                TARGET_STACK_SIZE - record.quantity,
                0,
                "",
                false
            )
            if fallback_increased(inventory, className, before) then
                batchChanged = true
                toppedUp = toppedUp + 1
            end
        elseif not record then
            local before = observed_class_total(inventory, className)
            inventory:K2_AddItem(itemClass, TARGET_STACK_SIZE, 0, "", false)
            if fallback_increased(inventory, className, before) then
                batchChanged = true
                toppedUp = toppedUp + 1
            end
        end
    end

    if batchChanged then notify_inventory_batch(inventory) end
    if toppedUp > 0 then
        print(string.format("[InfiniteConcoctions] Refill processed for %d owned concoction type(s) to 3\n", toppedUp))
    end
    if not inventoryReadyLogged then
        print("[InfiniteConcoctions] Inventory scan completed\n")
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


local function schedule_maintenance()
    ExecuteWithDelay(REFRESH_INTERVAL_MS, function()
        ExecuteInGameThread(maintain_local_inventory)
        schedule_maintenance()
    end)
end
schedule_maintenance()

end)()

;(function()
local TARGET_RELIC_CHARGES = 3
local active, timer, lastWarning, lastReady = true, nil, nil, nil

if not rml or type(rml.set_timer) ~= "function" or type(rml.clear_timer) ~= "function"
    or type(rml.on_unload) ~= "function" then
    print("[RelicCharges3] Loader timer/unload API unavailable; refill disabled\n")
    return
end

local function stop(reason)
    if not active then return end
    active = false
    if timer then rml.clear_timer(timer); timer = nil end
    print("[RelicCharges3] Stopped: " .. reason .. "\n")
end
rml.on_unload(function() stop("unloaded") end)

local function warn(message)
    if lastWarning ~= message then
        print("[RelicCharges3] " .. message .. "\n")
        lastWarning = message
    end
end

local function snapshot()
    local controller = FindFirstOf("RemnantPlayerController")
    if not controller or not controller:IsValid() then return nil end
    local pawn = controller.Pawn
    if not pawn or not pawn:IsValid() then return nil end

    local class = StaticFindObject("/Script/GunfireRuntime.Default__VitalityComponent")
    if not class or not class:IsValid() then
        class = StaticFindObject("/Script/Remnant.Default__VitalityComponent")
    end
    if not class or not class:IsValid() then error("vitality class unavailable") end
    local vitality = class:GetVitality(pawn, "DragonHearts")
    if not vitality or not vitality:IsValid() then error("DragonHearts vitality unavailable") end
    local value = tonumber(vitality:GetValue())
    if not value or value ~= value or value == math.huge or value == -math.huge
        or value < 0 or value ~= math.floor(value) then
        error("invalid DragonHearts value: " .. tostring(value))
    end
    local pawnAddress, vitalityAddress = pawn:GetAddress(), vitality:GetAddress()
    if not pawnAddress or pawnAddress == 0 or not vitalityAddress or vitalityAddress == 0 then
        error("pawn or vitality identity unavailable")
    end
    return {pawn = pawnAddress, address = vitalityAddress, value = value, vitality = vitality}
end

local function same_identity(first, second)
    return first.pawn == second.pawn and first.address == second.address
end

local function maintain()
    local current = snapshot()
    if not current then return end
    if lastReady ~= current.address then
        print(string.format("[RelicCharges3] Ready: DragonHearts current=%s\n", tostring(current.value)))
        lastReady = current.address
    end
    if current.value >= TARGET_RELIC_CHARGES then lastWarning = nil; return end

    local fresh = snapshot()
    if not fresh or not same_identity(current, fresh) or current.value ~= fresh.value then
        warn("Vitality identity or value changed; refill skipped")
        return
    end
    if not fresh.vitality:Has("ApplyDelta") then error("DragonHearts ApplyDelta unavailable") end
    local result = fresh.vitality:ApplyDelta(TARGET_RELIC_CHARGES - fresh.value)
    if result == false then error("DragonHearts ApplyDelta reported failure") end
    local after = snapshot()
    if not after or not same_identity(fresh, after) then
        error("DragonHearts identity unavailable or changed after refill")
    end
    if after.value ~= TARGET_RELIC_CHARGES then
        error(string.format("Refill readback unexpected: before=%s after=%s",
            tostring(fresh.value), tostring(after.value)))
    end
    lastWarning = nil
    print(string.format("[RelicCharges3] DragonHearts refill verified: before=%s after=%s\n",
        tostring(fresh.value), tostring(after.value)))
end

timer = rml.set_timer(1, function()
    if not active then return end
    local ok, err = pcall(maintain)
    if not ok then warn(tostring(err)) end
end, true)
if not timer then
    print("[RelicCharges3] Failed to start refill timer\n")
    active = false
    return
end
print("[RelicCharges3] Refill timer started\n")

end)()
