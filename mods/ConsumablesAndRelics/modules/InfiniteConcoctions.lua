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
local stackingWarningShown = false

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
            inventory:K2_AddItem(
                itemClass,
                TARGET_STACK_SIZE - record.quantity,
                0,
                "",
                false
            )
            toppedUp = toppedUp + 1
        elseif not record then
            inventory:K2_AddItem(itemClass, TARGET_STACK_SIZE, 0, "", false)
            toppedUp = toppedUp + 1
        end
    end

    if toppedUp > 0 then
        print(string.format("[InfiniteConcoctions] Restored %d owned concoction type(s) to 3\n", toppedUp))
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

local function is_active(buff)
    if not buff or not buff:IsValid() then return false end
    local component = buff:GetOuter()
    if not component or not component:IsValid() then return false end
    local name = buff:GetFullName()
    local active = false
    component.Actions:ForEach(function(_, element)
        local action = element:get()
        if action and action:IsValid() and action:GetFullName() == name then
            active = true
            return true
        end
    end)
    return active
end

local function extend_concoction(buff)
    if not is_active(buff) then return end
    buff:SetPropertyValue("Duration", LONG_DURATION_SECONDS)
    buff:SetPropertyValue("HideDuration", true)
    print("[InfiniteConcoctions] Applied extended duration to " .. buff:GetFullName() .. "\n")
    ExecuteWithDelay(10000, function()
        ExecuteInGameThread(function()
            if buff and buff:IsValid() then
                print("[InfiniteConcoctions] Check after 10 seconds: " .. buff:GetFullName()
                    .. " duration=" .. tostring(buff.Duration) .. " active=" .. tostring(is_active(buff)) .. "\n")
            end
        end)
    end)
end

NotifyOnNewObject("/Script/Remnant.ActionBuff", function(buff)
    ExecuteInGameThread(function()
        if not buff or not buff:IsValid() then
            return
        end

        local concoctionClass = StaticFindObject(CONCOCTION_CLASS_PATH)
        if not concoctionClass or not concoctionClass:IsValid() then
            if not classLookupWarningShown then
                print("[InfiniteConcoctions] Concoction buff class not found\n")
                classLookupWarningShown = true
            end
            return
        end

        if buff:IsA(concoctionClass) then
            ExecuteWithDelay(1000, function()
                ExecuteInGameThread(function() extend_concoction(buff) end)
            end)
        end
    end)
end)

ExecuteWithDelay(1000, function()
    ExecuteInGameThread(function()
        local controller = FindFirstOf("RemnantPlayerController")
        local pawn = controller and controller:IsValid() and controller.Pawn
        local concoctionClass = StaticFindObject(CONCOCTION_CLASS_PATH)
        if not pawn or not pawn:IsValid() or not pawn.ActionComp:IsValid()
            or not concoctionClass or not concoctionClass:IsValid() then
            print("[InfiniteConcoctions] Could not inspect active concoctions\n")
            return
        end
        pawn.ActionComp.Actions:ForEach(function(_, element)
            local action = element:get()
            if action and action:IsValid() and action:IsA(concoctionClass) then
                extend_concoction(action)
            end
        end)
    end)
end)

local function maintain_active_concoctions()
    local controller = FindFirstOf("RemnantPlayerController")
    local pawn = controller and controller:IsValid() and controller.Pawn
    local concoctionClass = StaticFindObject(CONCOCTION_CLASS_PATH)
    if not pawn or not pawn:IsValid() or not pawn.ActionComp:IsValid() or not pawn.StatsComp:IsValid()
        or not concoctionClass or not concoctionClass:IsValid() then
        return
    end

    pawn.ActionComp.Actions:ForEach(function(_, element)
        local action = element:get()
        if action and action:IsValid() and action:IsA(concoctionClass) then
            if not action.IsSelfSufficient then
                action:SetPropertyValue("IsSelfSufficient", true)
                local ok, err = pcall(function()
                    pawn.StatsComp:ModifyStat(FName("ConcoctionLimitBonus"), 1)
                end)
                if not ok then
                    action:SetPropertyValue("IsSelfSufficient", false)
                    print("[InfiniteConcoctions] Could not increase concoction limit: " .. tostring(err) .. "\n")
                else
                    print("[InfiniteConcoctions] Enabled stacking for " .. action:GetFullName() .. "\n")
                    if not stackingWarningShown then
                        print("[InfiniteConcoctions] Stacking flags may persist in saved buffs after mod removal\n")
                        stackingWarningShown = true
                    end
                end
            end
            if action.Duration < LONG_DURATION_SECONDS then
                extend_concoction(action)
            end
        end
    end)
end

local function schedule_maintenance()
    ExecuteWithDelay(REFRESH_INTERVAL_MS, function()
        ExecuteInGameThread(function()
            maintain_active_concoctions()
            maintain_local_inventory()
        end)
        schedule_maintenance()
    end)
end

schedule_maintenance()
