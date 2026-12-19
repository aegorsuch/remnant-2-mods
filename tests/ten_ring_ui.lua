local pending
local createCount = 0
local failCreate = false
local names = {"Ring4_5", "Ring4_6", "Ring4_7", "Ring4_8", "Ring4_9", "Ring4_10"}
local amuletNames = {"Amulet_2", "Amulet_3", "Amulet_4", "Amulet_5"}
local slotCount = 29

ExecuteWithDelay = function(_, callback) pending = callback end
ExecuteInGameThread = function(callback) callback() end
FName = function(name) return {ToString = function() return name end} end

local function slot()
    return {
        IsValid = function() return true end,
        GetPosition = function() return {X = 0, Y = 0} end,
        GetAnchors = function() return {} end,
        GetAlignment = function() return {} end,
        SetAnchors = function() end,
        SetAlignment = function() end,
        SetAutoSize = function() end,
        SetPosition = function(self, position) self.position = position end,
    }
end

local widgetClass = {GetFullName = function() return "Widget_EquipmentSlot_C" end}
local function panel()
    local result = {children = {}}
    function result:IsValid() return true end
    function result:GetChildrenCount() return #self.children end
    function result:GetChildAt(index) return self.children[index + 1] end
    function result:AddChild(child)
        self.children[#self.children + 1] = child
        child.parent = self
        child.Slot = slot()
        return child.Slot
    end
    function result:RemoveChild(child)
        for i, existing in ipairs(self.children) do
            if existing == child then
                table.remove(self.children, i)
                child.parent = nil
                return
            end
        end
    end
    return result
end

local widgetLibrary = {IsValid = function() return true end}
function widgetLibrary:Create()
    if failCreate then return nil end
    createCount = createCount + 1
    local tile = {}
    function tile:IsValid() return true end
    function tile:GetClass() return widgetClass end
    function tile:Cache() end
    function tile:SetRenderScale(scale) self.scale = scale end
    function tile:RemoveFromParent()
        if self.parent then self.parent:RemoveChild(self) end
    end
    return tile
end
local canvasClass = {IsValid = function() return true end}
StaticFindObject = function(path)
    if path:find("WidgetBlueprintLibrary", 1, true) then return widgetLibrary end
    if path:find("CanvasPanel", 1, true) then return canvasClass end
end
StaticConstructObject = function() return panel() end

local equipmentSlots = {}
function equipmentSlots:GetArrayNum() return slotCount end
function equipmentSlots:ForEach(callback)
    for i, name in ipairs(names) do
        local entry = {NameID = FName(name)}
        callback(i + 23, {get = function() return entry end})
    end
    if slotCount == 33 then
        for i, name in ipairs(amuletNames) do
            local entry = {NameID = FName(name)}
            callback(i + 29, {get = function() return entry end})
        end
    end
end
local inventory = {EquipmentSlots = equipmentSlots}
function inventory:IsValid() return true end
function inventory:GetEquippedItem() return nil end
local pawn = {Inventory = inventory}
function pawn:IsValid() return true end
local controller = {Pawn = pawn}
function controller:IsValid() return true end
FindFirstOf = function() return controller end
local player = {IsValid = function() return true end}

local function screen()
    local reference = {
        Slot = slot(),
        SlotType = "ring",
        ActionType = "equip",
        EmptyTexture = "empty",
    }
    function reference:IsValid() return true end
    function reference:GetClass() return widgetClass end
    local result = {Ring4Slot = reference, EquipmentPanel = panel(), WidgetTree = {}}
    function result:IsValid() return true end
    function result:GetFullName() return "EquipmentScreen" end
    function result:GetOwningPlayer() return player end
    function result:ParseEquipmentSlots() end
    return result
end
local current = screen()
FindAllOf = function() return {current} end

assert(loadfile("mods\\TenRingSlots\\Scripts\\main.lua"))()
assert(pending, "initial scan was not scheduled")
for _ = 1, 605 do
    local callback = pending
    pending = nil
    assert(callback, "scan stopped after 30 minutes")
    callback()
end
assert(#current.EquipmentPanel.children == 6 and createCount == 6,
       "stable screen gained duplicate tiles")
for i, tile in ipairs(current.EquipmentPanel.children) do
    assert(tile.Slot.position.X == 265 + 115 * ((i - 1) % 2))
    assert(tile.Slot.position.Y == -220 + 110 * math.floor((i - 1) / 2))
end

local callback = pending
current = screen()
callback()
assert(#current.EquipmentPanel.children == 6, "new screen did not receive tiles")

table.remove(current.EquipmentPanel.children, 1)
callback = pending
callback()
assert(#current.EquipmentPanel.children == 6, "missing tile was not restored")

current = screen()
failCreate = true
callback = pending
callback()
assert(#current.EquipmentPanel.children == 0, "failed creation left a tile")
failCreate = false
callback = pending
callback()
assert(#current.EquipmentPanel.children == 6, "failed creation was not retried")

slotCount = 33
current = screen()
callback = pending
callback()
assert(#current.EquipmentPanel.children == 6, "missing amulet reference blocked ring tiles")
local amulet = {
    SlotName = FName("Amulet"),
    SlotType = "amulet",
    ActionType = "equip",
    EmptyTexture = "amulet-empty",
}
function amulet:IsValid() return true end
function amulet:GetClass() return widgetClass end
current.EquipmentPanel:AddChild(amulet)
callback = pending
callback()
assert(#current.EquipmentPanel.children == 11, "expected six rings and four amulets")
for i, name in ipairs(amuletNames) do
    local tile = current.EquipmentPanel.children[i + 7]
    assert(tile.SlotName:ToString() == name and tile.SlotType == "amulet")
    assert(tile.Slot.position.X == 100 * i and tile.Slot.position.Y == 0)
    assert(tile.scale.X == 0.9 and tile.scale.Y == 0.9)
end
callback = pending
callback()
assert(#current.EquipmentPanel.children == 11, "stable screen gained duplicate amulet tiles")
table.remove(current.EquipmentPanel.children, 8)
callback = pending
callback()
assert(#current.EquipmentPanel.children == 11, "missing amulet tile was not restored")

amuletNames[1] = "unexpected"
current = screen()
current.EquipmentPanel:AddChild(amulet)
callback = pending
callback()
assert(#current.EquipmentPanel.children == 1, "invalid amulet layout created tiles")
print("Ten-ring UI lifecycle tests passed")
