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
                record.instanceData[#record.instanceData + 1] = entry.InstanceData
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
        print(string.format("[CurativesInfinite3] Restored %d owned curative type(s) to 3\n", toppedUp))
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

local function is_curative_buff(buff)
    local curativeClass = StaticFindObject(CURATIVE_CLASS_PATH)
    if curativeClass and curativeClass:IsValid() and buff:IsA(curativeClass) then
        return true
    end

    local className = buff:GetFullName():lower():gsub("[^%w]", "")
    for _, token in ipairs(CURATIVE_BUFF_TOKENS) do
        if className:find(token, 1, true) then
            return true
        end
    end
    return false
end

NotifyOnNewObject("/Script/Remnant.ActionBuff", function(buff)
    ExecuteInGameThread(function()
        if not buff or not buff:IsValid() or not is_curative_buff(buff) then
            return
        end

        buff:SetPropertyValue("Duration", LONG_DURATION_SECONDS)
        buff:SetPropertyValue("HideDuration", true)
        if not curativeBuffLogShown then
            print("[CurativesInfinite3] Curative effect duration set to infinite\n")
            curativeBuffLogShown = true
        end
    end)
end)

local function schedule_maintenance()
    ExecuteWithDelay(REFRESH_INTERVAL_MS, function()
        ExecuteInGameThread(maintain_local_inventory)
        schedule_maintenance()
    end)
end

schedule_maintenance()
