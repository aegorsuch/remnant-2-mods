local PREFIX = "[AlphabeticalConsumables] "
local INTERVAL_MS = 100
local disabledLists = {}
local pendingLists = {}
local nextList = 1
local activeSort

local function is_character_inventory(list)
    if not list or not list:IsValid() or not list.Category or not list.Category:IsValid()
        or not list.Category:GetFullName():find("ItemCategory_Consumables", 1, true) then
        return false
    end
    local node = list
    for _ = 1, 8 do
        if not node or not node:IsValid() then return false end
        if node:GetClass():GetFullName():find("Widget_Character.Widget_Character_C", 1, true) then
            return true
        end
        node = node:GetOuter()
    end
    return false
end

local function read_cards(grid, playerInventory, controller)
    local cards, seen = {}, {}
    local count = grid:GetChildrenCount()
    for position = 0, count - 1 do
        local card = grid:GetChildAt(position)
        if not card or not card:IsValid() or not card.Inventory or not card.Inventory:IsValid() then return nil end
        if card.Inventory:GetAddress() ~= playerInventory:GetAddress() then return nil end
        local address = card:GetAddress()
        if seen[address] then error("Duplicate card in inventory list") end
        seen[address] = true
        local info = {}
        card:Get_InspectInfo(info)
        local label = info.Label:ToString()
        if label == "" then error("Inventory card label unavailable") end
        local slot = card.Slot
        if not slot or not slot:IsValid() then error("Inventory card slot unavailable") end
        local padding = slot.Padding
        cards[#cards + 1] = {
            card = card, label = label, position = position, itemIndex = card.ItemIndex,
            padding = { Left = padding.Left, Top = padding.Top,
                Right = padding.Right, Bottom = padding.Bottom },
            fill = slot.bFillEmptySpace, span = slot.FillSpanWhenLessThan,
            newline = slot.bForceNewLine, horizontal = slot.HorizontalAlignment,
            vertical = slot.VerticalAlignment,
            focused = card.FocusButton:HasUserFocus(controller),
        }
    end
    return cards
end

local function start_sort(list, playerInventory, controller)
    local grid = list.InventoryGrid
    if not grid or not grid:IsValid() or grid:GetChildrenCount() < 2 then return end
    local original = read_cards(grid, playerInventory, controller)
    if not original then return end
    local sorted = {}
    for _, entry in ipairs(original) do sorted[#sorted + 1] = entry end
    table.sort(sorted, function(a, b)
        local left, right = a.label:lower(), b.label:lower()
        if left == right then return a.position < b.position end
        return left < right
    end)
    local changed = false
    for index, entry in ipairs(sorted) do
        if entry.position ~= index - 1 then changed = true; break end
    end
    if not changed then return end
    activeSort = { list = list, grid = grid, expected = original, sorted = sorted, next = 1 }
end

local function advance_sort(controller)
    local state = activeSort
    local list, grid = state.list, state.grid
    if not list:IsValid() or not grid:IsValid() then activeSort = nil; return end
    if grid:HasUserFocusedDescendants(controller) then return end
    if grid:GetChildrenCount() ~= #state.expected then activeSort = nil; return end
    for index, entry in ipairs(state.expected) do
        local card = grid:GetChildAt(index - 1)
        if not card:IsValid() or card:GetAddress() ~= entry.card:GetAddress() then
            activeSort = nil
            return
        end
    end

    local target = state.sorted[state.next]
    local oldPosition
    for index, entry in ipairs(state.expected) do
        if entry.card:GetAddress() == target.card:GetAddress() then oldPosition = index; break end
    end
    if not oldPosition then error("Sort target disappeared") end
    local oldCurrent = list.CurrentIndex
    local selected = oldCurrent >= 0 and state.expected[oldCurrent + 1] or nil
    if oldPosition ~= #state.expected then
        if not grid:RemoveChild(target.card) then error("Could not remove sort target") end
        local slot = grid:AddChild(target.card)
        if not slot or not slot:IsValid() then error("Could not re-add sort target") end
        slot:SetPadding(target.padding)
        slot:SetFillEmptySpace(target.fill)
        slot:SetFillSpanWhenLessThan(target.span)
        slot:SetNewLine(target.newline)
        slot:SetHorizontalAlignment(target.horizontal)
        slot:SetVerticalAlignment(target.vertical)
        table.remove(state.expected, oldPosition)
        state.expected[#state.expected + 1] = target
        for index, entry in ipairs(state.expected) do
            entry.card.ItemIndex = index - 1
            if selected == entry then list.CurrentIndex = index - 1 end
        end
    end
    state.next = state.next + 1
    if state.next > #state.sorted then
        print(PREFIX .. "Sorted " .. tostring(#state.sorted) .. " owned consumables\n")
        activeSort = nil
    end
end

local function run()
    local controller = FindFirstOf("RemnantPlayerController")
    local pawn = controller and controller:IsValid() and controller.Pawn
    local inventory = pawn and pawn:IsValid() and pawn.Inventory
    if not inventory or not inventory:IsValid() then return end
    if activeSort then
        local list = activeSort.list
        local key = list:IsValid() and list:GetAddress() or nil
        local ok, err = pcall(function() advance_sort(controller) end)
        if not ok then
            activeSort = nil
            if key then disabledLists[key] = true end
            print(PREFIX .. "Stopped sorting after error: " .. tostring(err) .. "\n")
        end
        return
    end
    if nextList > #pendingLists then
        pendingLists = FindAllOf("Widget_InventoryList_C") or {}
        nextList = 1
    end
    local list = pendingLists[nextList]
    nextList = nextList + 1
    if list and list:IsValid() then
        local key = list:GetAddress()
        if not disabledLists[key] then
            local ok, err = pcall(function()
                if is_character_inventory(list) then start_sort(list, inventory, controller) end
            end)
            if not ok then
                disabledLists[key] = true
                print(PREFIX .. "Disabled sorting for list after error: " .. tostring(err) .. "\n")
            end
        end
    end
end

local function schedule()
    ExecuteWithDelay(INTERVAL_MS, function()
        ExecuteInGameThread(run)
        schedule()
    end)
end

print(PREFIX .. "Loaded\n")
schedule()
