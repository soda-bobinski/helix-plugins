ITEM.base = "base_equipable_generic"
ITEM.isPhone = true
ITEM.simCardID = "sim_card"

function ITEM:IsPhoneItem()
	return true
end

function ITEM:GetSIMNumber()
	return self:GetData("simNumber") or ""
end

function ITEM:HasSIM()
	return self:GetSIMNumber() ~= ""
end

function ITEM:SetSIMNumber(number)
	self:SetData("simNumber", number ~= "" and number or nil)
end

function ITEM:OnEntityCreated(entity)
	ix.phones.SetupDropHitbox(entity)
end

if CLIENT then
	function ITEM:PopulateTooltip(tooltip)
		if self:GetData("equip") then
			local nameRow = tooltip:GetRow("name")

			if nameRow then
				nameRow:SetBackgroundColor(derma.GetColor("Success", tooltip))
			end
		end

		local number = self:GetSIMNumber()
		local row = tooltip:AddRow("sim")
		row:SetBackgroundColor(Color(99, 99, 99, 20))
		row:SetText(number ~= "" and ("Number: " .. ix.phones.FormatNumber(number)) or "No SIM card inserted")
		row:SetFont("DermaDefault")
		row:SizeToContents()
	end
end

ITEM.functions.combine = {
	name = "Insert SIM Card",
	tip = "Insert the SIM card into this phone.",
	icon = "icon16/add.png",
	OnCanRun = function(item, data)
		if not data or not data[1] then return false end

		local dragged = ix.item.instances[data[1]]
		if not dragged or dragged.uniqueID ~= item.simCardID then return false end
		if item:GetSIMNumber() ~= "" then return false end

		return true
	end,
	OnRun = function(item, data)
		local dragged = ix.item.instances[data[1]]
		if not dragged then return false end

		local client = item.player
		if not IsValid(client) then client = dragged.player end
		if not IsValid(client) then return false end

		if item:GetSIMNumber() ~= "" then
			client:Notify("This phone already has a SIM card.")
			return false
		end

		local number = dragged:GetData("simNumber") or ""

		if number ~= "" and ix.phones.PlayerByNumber(number, client, item) then
			client:Notify("That SIM card's number is in use by another phone.")
			return false
		end

		if number == "" then
			number = ix.phones.GiveNewNumber(client, item)
			if not number then return false end
		else
			item:SetSIMNumber(number)
		end

		dragged:Remove()

		client:EmitSound("buttons/lightswitch2.wav", 60, 120)
		ix.phones.RefreshPhone(client, item)

		return false
	end
}

ITEM.functions.EjectSIM = {
	name = "Eject SIM Card",
	tip = "Eject the SIM card from this phone.",
	icon = "icon16/drive_cd_empty.png",
	OnRun = function(item)
		local client = item.player
		if not IsValid(client) then return false end

		if item:GetSIMNumber() == "" then
			client:Notify("No SIM card is inserted.")
			return false
		end

		ix.phones.EjectSIM(client, item)
		return false
	end,
	OnCanRun = function(item)
		local client = item.player or (CLIENT and LocalPlayer())
		return IsValid(client) and not IsValid(item.entity) and item:GetSIMNumber() ~= ""
	end
}
