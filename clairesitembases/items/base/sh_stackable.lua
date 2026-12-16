ITEM.name = "Stackable Item"
ITEM.description = "An item that can be stacked."
ITEM.stackable = true
ITEM.maxStack = 10
ITEM.PersistentData = ITEM.PersistentData or {}

if CLIENT then
	function ITEM:PaintOver(item, w, h)
		local quantity = item:GetData("stackQuantity", 1)
		if quantity > 1 then
			local text = tostring(quantity)
			surface.SetFont("ixSmallFont")
			local tw, th = surface.GetTextSize(text)
			local x = w - tw - 4
			local y = h - th - 2
			draw.SimpleText(text, "ixSmallFont", x + 1, y + 1, Color(0, 0, 0, 200))
			draw.SimpleText(text, "ixSmallFont", x, y, Color(255, 255, 255, 255))
		end
	end
end

ITEM.functions.combine = {
    name = "stack",
    tip = "Combine stacks",
    icon = "icon16/add.png",
    OnCanRun = function(item, data)
        if not data or not data[1] then return false end
        local otherID = data[1]
        local other = ix.item.instances[otherID]
        if not other or other.uniqueID ~= item.uniqueID then return false end
        if not other.stackable then return false end

        -- Quantities must fit within max stack
        local qty1 = item:GetData("stackQuantity", 1)
        local qty2 = other:GetData("stackQuantity", 1)
        local total = qty1 + qty2
        local max = item.maxStack or 10
        if total > max then return false end

        -- Persistent data must match
        for _, key in ipairs(item.PersistentData or {}) do
            local val1 = item:GetData(key)
            local val2 = other:GetData(key)
            if val1 ~= val2 then return false end
        end

        return true
    end,
    OnRun = function(item, data)
        local otherID = data[1]
        local other = ix.item.instances[otherID]
        if not other then return false end

        local qty1 = item:GetData("stackQuantity", 1)
        local qty2 = other:GetData("stackQuantity", 1)
        local total = qty1 + qty2

        item:SetData("stackQuantity", total)
        other:Remove()

        return false
    end
}

ITEM.functions.Stack = {
    name = "Stack with other",
    tip = "Combine with another stack in your inventory",
    icon = "icon16/add.png",
    OnCanRun = function(item)
        local invID = item.invID or 0
        if invID <= 0 or not ix.item.inventories[invID] then return false end
        local client = item.player or LocalPlayer()
        if not IsValid(client) then return false end
        local inv = client:GetCharacter():GetInventory()
        if not inv then return false end

        for _, v in pairs(inv:GetItems()) do
            if v.uniqueID == item.uniqueID and v.id ~= item.id and v.stackable then
                local total = item:GetData("stackQuantity", 1) + v:GetData("stackQuantity", 1)
                if total <= (item.maxStack or 10) then
                    -- Check persistent data match
                    local match = true
                    for _, key in ipairs(item.PersistentData or {}) do
                        if item:GetData(key) ~= v:GetData(key) then
                            match = false
                            break
                        end
                    end
                    if match then return true end
                end
            end
        end
        return false
    end,
    OnRun = function(item)
        local client = item.player
        local inv = client:GetCharacter():GetInventory()

        for _, v in pairs(inv:GetItems()) do
            if v.uniqueID == item.uniqueID and v.id ~= item.id and v.stackable then
                local qty1 = item:GetData("stackQuantity", 1)
                local qty2 = v:GetData("stackQuantity", 1)
                local total = qty1 + qty2
                if total <= (item.maxStack or 10) then
                    -- Double-check persistent data (should always match here)
                    local match = true
                    for _, key in ipairs(item.PersistentData or {}) do
                        if item:GetData(key) ~= v:GetData(key) then
                            match = false
                            break
                        end
                    end
                    if not match then continue end

                    item:SetData("stackQuantity", total)
                    v:Remove()
                    break
                end
            end
        end

        return false
    end
}

ITEM.functions.Split = {
    name = "Split",
    tip = "Split stack in half",
    icon = "icon16/cut.png",
    OnCanRun = function(item)
        local invID = item.invID or 0
        if invID <= 0 or not ix.item.inventories[invID] then return false end
        return item:GetData("stackQuantity", 1) > 1
    end,
    OnRun = function(item)
        local client = item.player
        local qty = item:GetData("stackQuantity", 1)
        local half = math.floor(qty / 2)
        if half <= 0 then return false end

        local inventory = ix.item.inventories[item.invID]
        if not inventory then return false end

        local x, y = inventory:FindEmptySlot(item.width, item.height)
        if not x then
            if IsValid(client) then client:Notify("No space in inventory.") end
            return false
        end

        -- Build data for the new half, copying persistent keys
        local newData = { stackQuantity = half }
        for _, key in ipairs(item.PersistentData or {}) do
            newData[key] = item:GetData(key)
        end

        local ok, err = inventory:Add(item.uniqueID, 1, newData, x, y)
        if not ok then
            if IsValid(client) then client:Notify("Could not split: " .. (err or "unknown")) end
            return false
        end

        local remaining = qty - half
        item:SetData("stackQuantity", remaining)
        if remaining <= 0 then
            item:Remove()
        end

        return false
    end
}

// Helix overwrites drop and take functions after registering (understandably so)
// Over-overwriting this way is probably risky but I don't really care
function ITEM:OnRegistered()
	self.functions.drop = {
		name = "drop",
		tip = "Drop the item",
		icon = "icon16/brick_go.png",
		OnCanRun = function(item)
			local invID = item.invID or 0
			if invID <= 0 or not ix.item.inventories[invID] then return false end
			local client = item.player or LocalPlayer()
			return IsValid(client)
		end,
		OnRun = function(item)
			local client = item.player
			if not IsValid(client) then return false end
			local qty = item:GetData("stackQuantity", 1)

			if qty > 1 then
				local inventory = ix.item.inventories[item.invID]
				if not inventory then return false end

				local x, y = inventory:FindEmptySlot(item.width, item.height)
				if not x then
					client:Notify("No space to split a unit.")
					return false
				end

				local ok, err = inventory:Add(item.uniqueID, 1, {stackQuantity = 1}, x, y)
				if not ok then
					client:Notify("Could not create drop item: " .. (err or "unknown"))
					return false
				end

				local newItem = inventory:GetItemAt(x, y)
				if not newItem then return false end

				local bSuccess, error = newItem:Transfer(nil, nil, nil, client)
				if not bSuccess then
					client:NotifyLocalized(error or "unknownError")
					return false
				end

				item:SetData("stackQuantity", qty - 1)
				client:EmitSound("npc/zombie/foot_slide" .. math.random(1, 3) .. ".wav", 75, math.random(90, 120), 1)
				return false
			else
				local bSuccess, error = item:Transfer(nil, nil, nil, client)
				if not bSuccess and isstring(error) then
					client:NotifyLocalized(error)
				else
					client:EmitSound("npc/zombie/foot_slide" .. math.random(1, 3) .. ".wav", 75, math.random(90, 120), 1)
				end
				return false
			end
		end
	}

	self.functions.take = {
		name = "take",
		tip = "takeTip",
		icon = "icon16/box.png",
		OnCanRun = function(item)
			return IsValid(item.entity)
		end,
		OnRun = function(item)
			local client = item.player
			if not IsValid(client) then return false end
			local inv = client:GetCharacter():GetInventory()

			-- Try to find a non‑full stack of the same item
			for _, v in pairs(inv:GetItems()) do
				if v.uniqueID == item.uniqueID and v.stackable then
					local currentQty = v:GetData("stackQuantity", 1)
					local max = v.maxStack or 10
					if currentQty < max then
						v:SetData("stackQuantity", currentQty + 1)
						item:Remove()
						client:EmitSound("npc/zombie/foot_slide" .. math.random(1, 3) .. ".wav", 75, math.random(90, 120), 1)
						return false
					end
				end
			end

			-- No existing stack can take it – use the default behaviour
			local bSuccess, error = item:Transfer(inv:GetID(), nil, nil, client)
			if not bSuccess then
				client:NotifyLocalized(error or "unknownError")
				return false
			else
				client:EmitSound("npc/zombie/foot_slide" .. math.random(1, 3) .. ".wav", 75, math.random(90, 120), 1)

				if item.data then
					for k, v in pairs(item.data) do
						item:SetData(k, v)
					end
				end
			end

			return true
		end
	}
end

-- Ensure new items start with a quantity of 1
function ITEM:OnInstanced(invID, x, y)
	self:SetData("stackQuantity", self:GetData("stackQuantity", 1))
end