local INTERVAL_MS = 1000
local BATCH_SIZE = 8
local VISUALS_PATH = "/Game/UI/UI_Inventory/Widget_InventoryItem.Widget_InventoryItem_C:Initialize_Visuals"
local marked = {}
local classEffects = {}
local lastError
local begin_scan
local firstScan = true
local lastPawn
local activeIds = {}
local hookRegistered = false
local markSerial = 0

local function valid(object)
    return object and object:IsValid()
end

local function report_error(err)
    if tostring(err) ~= lastError then
        print("[ActiveConsumableIndicators] update failed: " .. tostring(err) .. "\n")
        lastError = tostring(err)
    end
end

local function later(delay, callback)
    ExecuteWithDelay(delay, function()
        ExecuteInGameThread(function()
            local ok, err = pcall(callback)
            if not ok then
                report_error(err)
                later(INTERVAL_MS, begin_scan)
            end
        end)
    end)
end

local function effect_name(class)
    local address = class:GetAddress()
    if classEffects[address] ~= nil then return classEffects[address] end
    local result = false
    local name = class:GetFullName()
    if name:lower():find("/items/consumables/", 1, true) then
        local expected, count = name:gsub("/Consumable_", "/Action_Consumable_", 1)
        if count == 1 then
            expected, count = expected:gsub("%.Consumable_", ".Action_Consumable_", 1)
            if count == 1 then result = expected end
        end
    end
    classEffects[address] = result
    return result
end

local function restore_icon(card, old)
    if not valid(card) then return end
    local icon = card.EquippedIcon
    if not valid(icon) or icon:GetAddress() ~= old.icon then return end
    local color = icon.ColorAndOpacity
    color.R, color.G, color.B, color.A = old.r, old.g, old.b, old.a
    icon:SetColorAndOpacity(color)
    local scale = icon.RenderTransform.Scale
    scale.X, scale.Y = old.x, old.y
    icon:SetRenderScale(scale)
end

local function mark_card(widget, card, id)
    local key = widget:GetAddress()
    local icon = card.EquippedIcon
    if not valid(icon) then return end
    local old = marked[key]
    if old and (old.id ~= id or old.card ~= card:GetAddress() or old.icon ~= icon:GetAddress()) then
        if old.card == card:GetAddress() then restore_icon(card, old) end
        old = nil
        marked[key] = nil
    end
    if not old then
        local color = icon.ColorAndOpacity
        local scale = icon.RenderTransform.Scale
        markSerial = markSerial + 1
        old = {
            id = id, card = card:GetAddress(), icon = icon:GetAddress(),
            r = color.R, g = color.G, b = color.B, a = color.A,
            x = scale.X, y = scale.Y, serial = markSerial
        }
        marked[key] = old
    end
    card:SetEquippedBG(true)
    local color = icon.ColorAndOpacity
    color.R, color.G, color.B = 0.1, 1.0, 0.1
    icon:SetColorAndOpacity(color)
    local scale = icon.RenderTransform.Scale
    scale.X, scale.Y = old.x * 1.5, old.y * 1.5
    icon:SetRenderScale(scale)
end

local function register_visuals_hook()
    if hookRegistered or not valid(StaticFindObject(VISUALS_PATH)) then return end
    local ok, err = pcall(function()
        RegisterHook(VISUALS_PATH, function(context)
            local success, detail = pcall(function()
                local widget = context:get()
                if not valid(widget) or not activeIds[widget.ItemID] then return end
                local owner = widget:GetOwningPlayerPawn()
                local card = widget.ItemCard
                if valid(owner) and owner:GetAddress() == lastPawn and valid(card) then
                    mark_card(widget, card, widget.ItemID)
                end
            end)
            if not success then report_error(detail) end
        end)
    end)
    if ok then
        hookRegistered = true
    else
        report_error(err)
    end
end

local function update_cards(scan, index)
    local limit = math.min(index + BATCH_SIZE - 1, #scan.widgets)
    for i = index, limit do
        local widget = scan.widgets[i]
        if valid(widget) then
            local owner = widget:GetOwningPlayerPawn()
            local card = widget.ItemCard
            if valid(owner) and owner:GetAddress() == scan.pawnAddress and valid(card) then
                local id = widget.ItemID
                local key = widget:GetAddress()
                scan.seen[key] = true
                if scan.activeIds[id] then
                    mark_card(widget, card, id)
                else
                    local old = marked[key]
                    if old then
                        if old.card == card:GetAddress() then
                            restore_icon(card, old)
                            if old.id == id then card:SetEquippedBG(false) end
                        end
                        marked[key] = nil
                    end
                end
            end
        end
    end
    if limit < #scan.widgets then
        later(1, function() update_cards(scan, limit + 1) end)
    else
        for key, entry in pairs(marked) do
            if not scan.seen[key] and entry.serial <= scan.startSerial then marked[key] = nil end
        end
        if firstScan then
            local count = 0
            for _ in pairs(marked) do count = count + 1 end
            print("[ActiveConsumableIndicators] first scan marked " .. count .. " cards\n")
            firstScan = false
        end
        lastError = nil
        later(INTERVAL_MS, begin_scan)
    end
end

local function update_items(scan, index)
    local limit = math.min(index + BATCH_SIZE - 1, #scan.items)
    for i = index, limit do
        local item = scan.items[i]
        if valid(item.class) then
            local effect = effect_name(item.class)
            if effect and scan.activeEffects[effect] then
                scan.activeIds[item.id] = true
            end
        end
    end
    if limit < #scan.items then
        later(1, function() update_items(scan, limit + 1) end)
    else
        activeIds = scan.activeIds
        later(1, function() update_cards(scan, 1) end)
    end
end

begin_scan = function()
    local controller = FindFirstOf("RemnantPlayerController")
    local pawn = controller and controller.Pawn
    if not valid(pawn) or not valid(pawn.Inventory) or not valid(pawn.ActionComp) then
        marked = {}
        classEffects = {}
        activeIds = {}
        lastPawn = nil
        later(INTERVAL_MS, begin_scan)
        return
    end
    if pawn:GetAddress() ~= lastPawn then
        marked = {}
        classEffects = {}
        activeIds = {}
        lastPawn = pawn:GetAddress()
    end
    register_visuals_hook()
    local widgets = FindAllOf("Widget_InventoryItem_C")
    if not widgets then
        marked = {}
        later(INTERVAL_MS, begin_scan)
        return
    end
    local scan = {
        pawnAddress = pawn:GetAddress(),
        widgets = widgets,
        items = {},
        activeEffects = {},
        activeIds = {},
        seen = {},
        startSerial = markSerial
    }
    pawn.ActionComp.Actions:ForEach(function(_, element)
        local action = element:get()
        if valid(action) then
            local class = action:GetClass()
            if valid(class) then scan.activeEffects[class:GetFullName()] = true end
        end
    end)
    for _, parameter in pairs(pawn.Inventory:GetItems()) do
        local item = parameter:get()
        local class = item.ItemBP
        if valid(class) then scan.items[#scan.items + 1] = { id = item.ID, class = class } end
    end
    later(1, function() update_items(scan, 1) end)
end

print("[ActiveConsumableIndicators] loaded\n")
later(1000, begin_scan)
