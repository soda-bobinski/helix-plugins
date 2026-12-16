ITEM.name = "SIM Card"
ITEM.description = "A small card that gives a phone its number. Drag it onto a phone to insert it."
ITEM.category = "Electronics"
ITEM.model = "models/zity17/phones/sim_card.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.price = 25

function ITEM:OnEntityCreated(entity)
	ix.phones.SetupDropHitbox(entity)
end

function ITEM:GetDescription()
	local desc = self.description or ""
	local number = self:GetData("simNumber") or ""

	if number ~= "" then
		desc = desc .. "\nNumber: " .. ix.phones.FormatNumber(number)
	end

	return desc
end

ITEM.functions.EditNumber = {
	name = "Edit Number",
	tip = "Set this SIM card's number.",
	icon = "icon16/pencil.png",
	OnClick = function(item)
		local client = LocalPlayer()

		if not IsValid(client) or not client:IsSuperAdmin() then return false end

		Derma_StringRequest("SIM Card Number", "7 digits, not starting with 0 or 1", item:GetData("simNumber") or "", function(text)
			text = string.Trim(tostring(text or ""))

			if not ix.phones.ValidCustomNumber(text) then
				notification.AddLegacy("A number is 7 digits and does not start with 0 or 1", NOTIFY_ERROR, 4)
				return
			end

			net.Start("ixPhoneSetSIMNumber")
				net.WriteUInt(item.id, 32)
				net.WriteString(text)
			net.SendToServer()
		end)

		return false
	end,
	OnCanRun = function(item)
		local client = item.player or (CLIENT and LocalPlayer())
		return IsValid(client) and client:IsSuperAdmin() and not IsValid(item.entity)
	end
}
