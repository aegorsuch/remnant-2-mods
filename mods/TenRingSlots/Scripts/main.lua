local prefix = "[TenRingUI] "
local extraNames = {"Ring4_5", "Ring4_6", "Ring4_7", "Ring4_8", "Ring4_9", "Ring4_10"}
local lastEquipment

local function equipment_state(inventory)
    local values = {}
    local indices = {12, 13, 14, 15, 23, 24, 25, 26, 27, 28}
    local slotCount = inventory.EquipmentSlots:GetArrayNum()
    if slotCount == 33 or slotCount == 34 then
        for index = 29, slotCount - 1 do indices[#indices + 1] = index end
    end
    for _, index in ipairs(indices) do
        local item = inventory:GetEquippedItem(index)
        values[#values + 1] = tostring(item and item:IsValid() and item:GetItemID() or "empty")
    end
    local state = table.concat(values, ",")
    if state ~= lastEquipment then
        lastEquipment = state
        print(prefix .. "Extra equipment state = " .. state .. "\n")
    end
end

local function add_slots(screen, inventory)
    if not screen or not screen:IsValid() then return end
    local reference = screen.Ring4Slot
    local panel = screen.EquipmentPanel
    local player = screen:GetOwningPlayer()
    if not reference or not reference:IsValid() or not panel or not panel:IsValid()
        or not player or not player:IsValid() then return end
    local slotCount = inventory.EquipmentSlots:GetArrayNum()
    if slotCount ~= 29 and slotCount ~= 33 and slotCount ~= 34 then return end
    local ringOffset = slotCount > 29 and 400 or 265
    local amuletNames = {}
    for suffix = 2, slotCount - 28 do
        amuletNames[#amuletNames + 1] = "Amulet_" .. suffix
    end

    local found = {}
    inventory.EquipmentSlots:ForEach(function(index, element)
        if index >= 24 and index <= slotCount then
            found[index - 23] = element:get().NameID:ToString()
        end
    end)
    for i, name in ipairs(extraNames) do
        if found[i] ~= name then
            print(prefix .. "Unexpected slot " .. tostring(i) .. ": " .. tostring(found[i]) .. "; no tiles created\n")
            return
        end
    end
    if slotCount > 29 then
        for i, name in ipairs(amuletNames) do
            if found[i + 6] ~= name then
                print(prefix .. "Unexpected amulet slot " .. tostring(i) .. ": "
                    .. tostring(found[i + 6]) .. "; no tiles created\n")
                return
            end
        end
    end

    local ok, err = pcall(function()
        local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
        local canvasClass = StaticFindObject("/Script/UMG.CanvasPanel")
        assert(wbl and wbl:IsValid() and canvasClass and canvasClass:IsValid(), "Widget classes unavailable")
        local existing = {}
        local amuletReference
        for index = 0, panel:GetChildrenCount() - 1 do
            local child = panel:GetChildAt(index)
            if child and child:IsValid()
                and child:GetClass():GetFullName():find("Widget_EquipmentSlot_C", 1, true) then
                local name = child.SlotName:ToString()
                if name == "Amulet" then amuletReference = child end
                for _, expected in ipairs(extraNames) do
                    if name == expected then
                        assert(not existing[name], "Duplicate existing tile for " .. name)
                        existing[name] = child
                    end
                end
                for _, expected in ipairs(amuletNames) do
                    if name == expected then
                        assert(not existing[name], "Duplicate existing tile for " .. name)
                        existing[name] = child
                    end
                end
            end
        end

        local groups = {{names = extraNames, reference = reference}}
        if slotCount > 29 then
            groups[#groups + 1] = {names = amuletNames, reference = amuletReference, amulets = true}
        end

        for _, group in ipairs(groups) do
            local source = group.reference
            assert(source and source:IsValid(), "Equipment reference unavailable")
            local complete = true
            for _, name in ipairs(group.names) do
                if not existing[name] then complete = false break end
            end
            if complete and not group.amulets then
                local position = source.Slot:GetPosition()
                for i, name in ipairs(group.names) do
                    local tileSlot = existing[name].Slot
                    assert(tileSlot and tileSlot:IsValid(), "Could not reposition tile")
                    local target = {
                        X = position.X + ringOffset + 115 * ((i - 1) % 2),
                        Y = position.Y - 220 + 110 * math.floor((i - 1) / 2),
                    }
                    local current = tileSlot:GetPosition()
                    if current.X ~= target.X or current.Y ~= target.Y then
                        tileSlot:SetPosition(target)
                    end
                end
            end
            if not complete then
                local sourceSlot = source.Slot
                local position = sourceSlot:GetPosition()
                local anchors = sourceSlot:GetAnchors()
                local alignment = sourceSlot:GetAlignment()
                for i, name in ipairs(group.names) do
                    local tile
                    local isNew = false
                    local tileOk, tileErr = pcall(function()
                        tile = existing[name]
                        local tileSlot
                        if tile then
                            tileSlot = tile.Slot
                        else
                            tile = wbl:Create(screen, source:GetClass(), player)
                            assert(tile and tile:IsValid(), "Could not create tile")
                            isNew = true
                            tile.SlotName = FName(name)
                            assert(tile.SlotName:ToString() == name, "Slot name did not round-trip")
                            tile.SlotType = source.SlotType
                            tile.ActionType = source.ActionType
                            tile.EmptyTexture = source.EmptyTexture
                            if group.amulets then tile:SetRenderScale({X = 0.9, Y = 0.9}) end

                            local bindingPanel = StaticConstructObject(canvasClass, screen.WidgetTree)
                            assert(bindingPanel and bindingPanel:IsValid(), "Could not create binding panel")
                            bindingPanel:AddChild(tile)
                            screen:ParseEquipmentSlots(bindingPanel)
                            bindingPanel:RemoveChild(tile)

                            tileSlot = panel:AddChild(tile)
                        end
                        assert(tileSlot and tileSlot:IsValid(), "Could not attach tile")
                        tileSlot:SetAnchors(anchors)
                        tileSlot:SetAlignment(alignment)
                        tileSlot:SetAutoSize(true)
                        if group.amulets then
                            tileSlot:SetPosition({X = position.X + 100 * i, Y = position.Y})
                        else
                            local column = (i - 1) % 2
                            local row = math.floor((i - 1) / 2)
                            tileSlot:SetPosition({X = position.X + ringOffset + 115 * column,
                                                  Y = position.Y - 220 + 110 * row})
                        end
                        tile:Cache(true)
                        print(prefix .. (isNew and "Created " or "Reused ") .. name .. "\n")
                    end)
                    if not tileOk then
                        if isNew and tile and tile:IsValid() then pcall(function() tile:RemoveFromParent() end) end
                        error("Tile " .. tostring(i) .. ": " .. tostring(tileErr))
                    end
                end
            end
        end
    end)
    if not ok then print(prefix .. "ERROR " .. tostring(err) .. "\n") end
end

local function scan()
    ExecuteInGameThread(function()
        local ok, err = pcall(function()
            local controller = FindFirstOf("RemnantPlayerController")
            local pawn = controller and controller:IsValid() and controller.Pawn
            if not pawn or not pawn:IsValid() or not pawn.Inventory or not pawn.Inventory:IsValid() then return end
            local inventory = pawn.Inventory
            equipment_state(inventory)
            local screens = FindAllOf("Widget_Equipment_Screen_C")
            if screens then
                for _, screen in ipairs(screens) do add_slots(screen, inventory) end
            end
        end)
        if not ok then print(prefix .. "scan ERROR " .. tostring(err) .. "\n") end
        ExecuteWithDelay(3000, scan)
    end)
end

ExecuteWithDelay(3000, scan)
print(prefix .. "Equipment UI test loaded; no automatic equip\n")
