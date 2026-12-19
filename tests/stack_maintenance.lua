local cases = {
    {"Consumables3", "Consumable_AmmoBox"},
    {"CurativesInfinite3", "Consumable_Antidote"},
    {"InfiniteConcoctions", "Consumable_Concoction"},
}

for _, module in ipairs(cases) do
    for _, quantities in ipairs({{5}, {2, 2}, {1, 1}, {3}, {1}}) do
        local pending = {}
        ExecuteWithDelay = function(_, callback) pending[#pending + 1] = callback end
        ExecuteInGameThread = function(callback) callback() end
        NotifyOnNewObject = function() end
        StaticFindObject = function() return nil end

        local baseMax = quantities[1] == 5 and -1 or 10
        local defaults = {BaseMaxQuantity = baseMax, MaxStackCount = 1}
        function defaults:IsValid() return true end
        function defaults:Has(name) return self[name] ~= nil end
        function defaults:SetPropertyValue(name, value) self[name] = value end
        local itemClass = {}
        function itemClass:IsValid() return true end
        function itemClass:GetFullName() return module[2] end
        function itemClass:GetAddress() return 1 end
        function itemClass:GetDefaultObject() return defaults end

        local entries, instances = {}, {}
        for i, quantity in ipairs(quantities) do
            instances[i] = {Quantity = quantity}
            local entry = {ItemBP = itemClass, InstanceData = instances[i]}
            entries[i] = {get = function() return entry end}
        end
        local inventory = {}
        function inventory:IsValid() return true end
        function inventory:GetFullName() return "inventory" end
        function inventory:GetItems() return entries end
        function inventory:K2_AddItem() error("unexpected item addition") end
        local invalidComponent = {IsValid = function() return false end}
        local pawn = {Inventory = inventory, ActionComp = invalidComponent, StatsComp = invalidComponent}
        function pawn:IsValid() return true end
        local controller = {Pawn = pawn}
        function controller:IsValid() return true end
        FindFirstOf = function() return controller end

        assert(loadfile("mods\\ConsumablesAndRelics\\modules\\" .. module[1] .. ".lua"))()
        local initial = #pending
        for i = 1, initial do pending[i]() end

        local before, after = 0, 0
        for i, quantity in ipairs(quantities) do
            before = before + quantity
            after = after + instances[i].Quantity
            if before > 3 or #quantities > 1 then
                assert(instances[i].Quantity >= quantity, module[1] .. " reduced an entry")
            end
        end
        assert(after == math.max(before, 3), module[1] .. " changed total incorrectly")
        assert(defaults.BaseMaxQuantity == baseMax, module[1] .. " changed existing stack maximum")
        assert(defaults.MaxStackCount == 3, module[1] .. " did not raise low stack maximum")
    end
end
print("Stack maintenance tests passed")
