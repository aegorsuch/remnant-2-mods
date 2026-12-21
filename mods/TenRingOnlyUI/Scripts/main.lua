local prefix = "[TenRingUI] "
local extraNames = {"Ring4_5", "Ring4_6", "Ring4_7", "Ring4_8", "Ring4_9", "Ring4_10"}
local lastEquipment

local function ring_position(position, i)
    return {X = position.X + 135 + 115 * ((i - 1) % 3),
            Y = position.Y - 610 + 110 * math.floor((i - 1) / 3)}
end

local function equipment_state(inventory)
    local values = {}
    for _, index in ipairs({12, 13, 14, 15, 23, 24, 25, 26, 27, 28}) do
        local item = inventory:GetEquippedItem(index)
        values[#values + 1] = tostring(item and item:IsValid() and item:GetItemID() or "empty")
    end
    local state = table.concat(values, ",")
    if state ~= lastEquipment then
        lastEquipment = state
        print(prefix .. "Equipment slots 12-15,23-28 = " .. state .. "\n")
    end
end

local function add_slots(screen, inventory)
    if not screen or not screen:IsValid() then return end
    local reference = screen.Ring4Slot
    local panel = screen.EquipmentPanel
    local player = screen:GetOwningPlayer()
    if not reference or not reference:IsValid() or not panel or not panel:IsValid()
        or not player or not player:IsValid() then return end
    if inventory.EquipmentSlots:GetArrayNum() ~= 29 then return end

    local found = {}
    inventory.EquipmentSlots:ForEach(function(index, element)
        if index >= 24 and index <= 29 then
            found[index - 23] = element:get().NameID:ToString()
        end
    end)
    for i, name in ipairs(extraNames) do
        if found[i] ~= name then
            print(prefix .. "Unexpected slot " .. tostring(i) .. ": " .. tostring(found[i]) .. "; no tiles created\n")
            return
        end
    end

    local ok, err = pcall(function()
        local existing = {}
        for index = 0, panel:GetChildrenCount() - 1 do
            local child = panel:GetChildAt(index)
            if child and child:IsValid()
                and child:GetClass():GetFullName():find("Widget_EquipmentSlot_C", 1, true) then
                local name = child.SlotName:ToString()
                for _, expected in ipairs(extraNames) do
                    if name == expected then
                        assert(not existing[name], "Duplicate existing tile for " .. name)
                        existing[name] = child
                    end
                end
            end
        end

        local complete = true
        for _, name in ipairs(extraNames) do
            if not existing[name] then complete = false break end
        end
        local sourceSlot = reference.Slot
        local position = sourceSlot:GetPosition()
        if complete then
            for i, name in ipairs(extraNames) do
                local tileSlot = existing[name].Slot
                assert(tileSlot and tileSlot:IsValid(), "Could not reposition tile")
                local target = ring_position(position, i)
                local current = tileSlot:GetPosition()
                if current.X ~= target.X or current.Y ~= target.Y then tileSlot:SetPosition(target) end
            end
            return
        end

        local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
        local canvasClass = StaticFindObject("/Script/UMG.CanvasPanel")
        assert(wbl and wbl:IsValid() and canvasClass and canvasClass:IsValid(), "Widget classes unavailable")
        local anchors = sourceSlot:GetAnchors()
        local alignment = sourceSlot:GetAlignment()
        for i, name in ipairs(extraNames) do
            local tile
            local isNew = false
            local tileOk, tileErr = pcall(function()
                tile = existing[name]
                local tileSlot
                if tile then
                    tileSlot = tile.Slot
                else
                    tile = wbl:Create(screen, reference:GetClass(), player)
                    assert(tile and tile:IsValid(), "Could not create tile")
                    isNew = true
                    tile.SlotName = FName(name)
                    assert(tile.SlotName:ToString() == name, "Slot name did not round-trip")
                    tile.SlotType = reference.SlotType
                    tile.ActionType = reference.ActionType
                    tile.EmptyTexture = reference.EmptyTexture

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
                tileSlot:SetPosition(ring_position(position, i))
                tile:Cache(true)
                print(prefix .. (isNew and "Created " or "Reused ") .. name .. "\n")
            end)
            if not tileOk then
                if isNew and tile and tile:IsValid() then pcall(function() tile:RemoveFromParent() end) end
                error("Tile " .. tostring(i) .. ": " .. tostring(tileErr))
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
            if inventory.EquipmentSlots:GetArrayNum() ~= 29 then return end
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
print(prefix .. "Ring-only equipment UI loaded; no automatic equip\n")
