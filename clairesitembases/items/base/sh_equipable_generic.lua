
ITEM.isEquippable = true
ITEM.equipableClass = ITEM.class

if CLIENT then
	function ITEM:PaintOver(item, w, h)
		if item:GetData("equip") then
			-- Inward 2px green border
			surface.SetDrawColor(110, 255, 110, 200)
			surface.DrawOutlinedRect(1, 1, w - 2, h - 2)
			surface.DrawOutlinedRect(2, 2, w - 4, h - 4)
		end
	end

	-- function ITEM:PopulateTooltip(tooltip)
	-- 	if self.rarity then
	-- 		local tip = tooltip:AddRow("Rarity")
	-- 		tip:SetBackgroundColor(Color(99,99,99,20))
	-- 		tip:SetText(self.rarity)
	-- 		tip:SetFont("DermaDefault")
	-- 		tip:SizeToContents()
	-- 	end
	-- end
end

----------------------------------------------------------------------
-- Equip / Unequip buttons
----------------------------------------------------------------------
ITEM.functions.Equip = {
	name = "equip",
	tip = "equipTip",
	icon = "icon16/tick.png",
	OnRun = function(item)
		item:Equip(item.player)
		return false
	end,
	OnCanRun = function(item)
		local client = item.player
		return !IsValid(item.entity) and IsValid(client) and item:GetData("equip") != true and
			hook.Run("CanPlayerEquipItem", client, item) != false
	end
}

ITEM.functions.EquipUn = {
	name = "unequip",
	tip = "unequipTip",
	icon = "icon16/cross.png",
	OnRun = function(item)
		item:Unequip(item.player, true)
		return false
	end,
	OnCanRun = function(item)
		local client = item.player
		return !IsValid(item.entity) and IsValid(client) and item:GetData("equip") == true and
			hook.Run("CanPlayerUnequipItem", client, item) != false
	end
}

ITEM.functions.destroy = {
	name = "Destroy",
	tip = "destroyTip",
	icon = "icon16/delete.png",
	OnRun = function(item)
		local client = item.player
		if (!IsValid(client)) then return false end

		if (item:GetData("equip") == true) then
			item:Unequip(client, true)
		end

		client:EmitSound("physics/metal/metal_box_break1.wav", 75, math.random(90, 110), 1)
		return true
	end,
	OnCanRun = function(item)
		local client = item.player or (CLIENT and LocalPlayer())
		return !IsValid(item.entity) and IsValid(client)
	end
}

----------------------------------------------------------------------
-- Utility: PAC helpers (only active if pacData is set)
----------------------------------------------------------------------
function ITEM:WearPAC(client)
	if ix.pac and self.pacData then
		client:AddPart(self.uniqueID, self)
	end
end

function ITEM:RemovePAC(client)
	if ix.pac and self.pacData then
		client:RemovePart(self.uniqueID)
	end
end

----------------------------------------------------------------------
-- Generic SWEP reference helpers (used by non‑weapon equippables)
----------------------------------------------------------------------
function ITEM:SetSWEP(swep)
	self:SetData("swep_ent", swep:EntIndex())
end

function ITEM:GetSWEP()
	local idx = self:GetData("swep_ent")
	if idx then
		local ent = Entity(idx)
		if IsValid(ent) and ent.ixItem == self then return ent end
	end
	return nil
end

----------------------------------------------------------------------
-- Equip the item (weapon or generic)
----------------------------------------------------------------------
function ITEM:Equip(client, bNoSelect, bNoSound)
	if self:GetData("equip") then return false end

	client.carryWeapons = client.carryWeapons or {}
	local category = self.weaponCategory or "other"

	-- Prevent slot conflict
	if client.carryWeapons[category] then
		client:NotifyLocalized("weaponSlotFilled", category)
		return false
	end

	local class = self.equipableClass or self.class

	if self.isWeapon then
		-- Weapon‑specific equip
		if client:HasWeapon(class) then client:StripWeapon(class) end

		local weapon = client:Give(class, !self.isGrenade)
		if IsValid(weapon) then
			local ammoType = weapon:GetPrimaryAmmoType()

			-- Remove the default clip given by the engine if we have no saved ammo
			if client:GetAmmoCount(ammoType) == weapon:Clip1() and self:GetData("ammo", 0) == 0 then
				client:RemoveAmmo(weapon:Clip1(), ammoType)
			end

			-- Fix throwable weapons (HL2 grenades): give one grenade if none exists
			if weapon:GetMaxClip1() == -1 and weapon:GetMaxClip2() == -1 and client:GetAmmoCount(ammoType) == 0 then
				client:SetAmmo(1, ammoType)
			end

			weapon.ixItem = self
			client.carryWeapons[category] = weapon
			self:SetData("equip", true)

			if self.isGrenade then
				weapon:SetClip1(1)
				client:SetAmmo(6, ammoType)
			else
				weapon:SetClip1(self:GetData("ammo", 0))
			end

			if not bNoSelect then client:SelectWeapon(class) end
			if not bNoSound and self.useSound then client:EmitSound(self.useSound, 80) end

			self:WearPAC(client)

			if self.OnEquipped then self:OnEquipped(client, weapon) end
			return true
		end
	else
		-- Generic equip (non‑weapon SWEP)
		if client:HasWeapon(class) then client:StripWeapon(class) end

		local weapon = client:Give(class, true)
		if IsValid(weapon) then
			weapon.ixItem = self
			client.carryWeapons[category] = weapon
			self:SetData("equip", true)

			if not bNoSelect then client:SelectWeapon(class) end
			if not bNoSound and self.useSound then client:EmitSound(self.useSound, 80) end
			self:SetSWEP(weapon)
			if self.OnEquipped then self:OnEquipped(client, weapon) end
			return true
		end
	end

	print("[Helix] Cannot equip item - SWEP does not exist:", class)
	return false
end

----------------------------------------------------------------------
-- Unequip the item
----------------------------------------------------------------------
function ITEM:Unequip(client, bPlaySound, bRemoveItem)
	if not self:GetData("equip") then return false end

	client.carryWeapons = client.carryWeapons or {}
	local category = self.weaponCategory or "other"
	local weapon

	if self.isWeapon then
		weapon = client.carryWeapons[category]
		if not IsValid(weapon) then weapon = client:GetWeapon(self.class) end

		if IsValid(weapon) then
			weapon.ixItem = nil
			self:SetData("ammo", weapon:Clip1())
			client:StripWeapon(self.class)
		end
	else
		weapon = self:GetSWEP()
		if IsValid(weapon) then
			if weapon.OnSave then weapon:OnSave() end
			weapon.ixItem = nil
			client:StripWeapon(weapon:GetClass())
		end
	end

	if bPlaySound and self.useSound then client:EmitSound(self.useSound, 80) end

	client.carryWeapons[category] = nil
	self:SetData("equip", nil)
	self:SetData("swep_ent", nil)
	-- self:RemovePAC(client)

	if self.OnUnequipped then self:OnUnequipped(client, weapon) end
	if bRemoveItem then self:Remove() end
	return true
end

----------------------------------------------------------------------
-- Drop hook: unequip and save ammo before dropping
----------------------------------------------------------------------
ITEM:Hook("drop", function(item)
	local client = item:GetOwner()
	if IsValid(client) and item:GetData("equip") then
		if item.isWeapon and client.carryWeapons then
			-- Save the current ammo into the item before removing the weapon
			local weapon = client.carryWeapons[item.weaponCategory]
			if IsValid(weapon) then item:SetData("ammo", weapon:Clip1()) end
		end
		item:Unequip(client, false)
	end
end)

----------------------------------------------------------------------
-- CanTransfer: block inventory moves while equipped
----------------------------------------------------------------------
function ITEM:CanTransfer(oldInventory, newInventory)
	if newInventory and self:GetData("equip") then
		local owner = self:GetOwner()
		if IsValid(owner) then owner:NotifyLocalized("equippedWeapon") end
		return false
	end
	return true
end

----------------------------------------------------------------------
-- OnLoadout: re‑equip after character load (respawning, etc.)
----------------------------------------------------------------------
function ITEM:OnLoadout()
	if not self:GetData("equip") then return end
	local client = self.player
	if not IsValid(client) then return end

	if self.isWeapon then
		client.carryWeapons = client.carryWeapons or {}
		local weapon = client:Give(self.class, true)
		if IsValid(weapon) then
			client:RemoveAmmo(weapon:Clip1(), weapon:GetPrimaryAmmoType())
			client.carryWeapons[self.weaponCategory] = weapon
			weapon.ixItem = self
			weapon:SetClip1(self:GetData("ammo", 0))
			if self.OnEquipped then self:OnEquipped(client, weapon) end
		else
			print(Format("[Helix] Cannot give weapon - %s does not exist!", self.class))
		end
	else
		self:Equip(client, true, true)
	end
end

----------------------------------------------------------------------
-- OnSave: update ammo before character save
----------------------------------------------------------------------
function ITEM:OnSave()
	if not self.isWeapon then return end
	if not self:GetData("equip") then return end

	local weapon = self.player:GetWeapon(self.class)
	if IsValid(weapon) and weapon.ixItem == self then
		self:SetData("ammo", weapon:Clip1())
	end
end

----------------------------------------------------------------------
-- OnRemoved: clean up weapon/PAC when the item is deleted
----------------------------------------------------------------------
function ITEM:OnRemoved()
	local client = self:GetOwner()
	if not IsValid(client) then return end

	if self.isWeapon then
		local weapon = client:GetWeapon(self.class)
		if IsValid(weapon) then weapon:Remove() end
	else
		local weapon = self:GetSWEP()
		if IsValid(weapon) then weapon:Remove() end
	end
	-- self:RemovePAC(client)
end

----------------------------------------------------------------------
-- Global hooks
----------------------------------------------------------------------

-- Death: unequip all items, clear weapon ammo so it isn't carried over
hook.Add("PlayerDeath", "ixEquippableDeath", function(client)
	client.carryWeapons = client.carryWeapons or {}
	local inv = client:GetCharacter() and client:GetCharacter():GetInventory()
	if not inv then return end
	for _, item in pairs(inv:GetItems()) do
		if item.isEquippable and item:GetData("equip") then
			if item.isWeapon then
				item:SetData("ammo", nil)
			end
			item:SetData("equip", nil)
			-- item:RemovePAC(client)
		end
	end
end)

hook.Add("EntityRemoved", "ixRemoveGrenade", function(entity)
	if entity:GetClass() == "weapon_frag" then
		local client = entity:GetOwner()
		if IsValid(client) and client:IsPlayer() and client:GetCharacter() then
			local ammoName = game.GetAmmoName(entity:GetPrimaryAmmoType())
			if isstring(ammoName) and ammoName:lower() == "grenade" and client:GetAmmoCount(ammoName) < 1
			and entity.ixItem and entity.ixItem.Unequip then
				entity.ixItem:Unequip(client, false, true)
			end
		end
	end
end)

hook.Add("PrePlayerLoadedCharacter", "ixEquippableCharSwitch", function(client, newChar, oldChar)
    if not oldChar then return end

    for _, wep in ipairs(client:GetWeapons()) do
        if IsValid(wep) and wep.ixItem then
            wep.ixItem = nil
        end
        client:StripWeapon(wep:GetClass())
    end

    client.carryWeapons = {}
end)