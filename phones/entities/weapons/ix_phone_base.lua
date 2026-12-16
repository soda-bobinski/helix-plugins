AddCSLuaFile()

SWEP.PrintName = "Phone"
SWEP.Category = "qBMRP"
SWEP.Spawnable = false
SWEP.AdminOnly = true
SWEP.IsPhone = true
SWEP.UseHands = true
SWEP.ViewModelFOV = 54
SWEP.WorldModel = ""
SWEP.Slot = 5
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = false
SWEP.HoldType = "normal"
SWEP.PhoneTheme = "colour"
SWEP.Primary = { ClipSize = -1, DefaultClip = -1, Automatic = false, Ammo = "none" }
SWEP.Secondary = { ClipSize = -1, DefaultClip = -1, Automatic = false, Ammo = "none" }

SWEP.LidMode = "hinge"
SWEP.LidOpen = 158
SWEP.LidDelay, SWEP.LidTime = 0.34, 0.22
SWEP.OpenSound, SWEP.OpenPitch = "items/flashlight1.wav", 125
SWEP.CloseSound, SWEP.ClosePitch = "items/flashlight1.wav", 95
SWEP.HolsterTime = 0.48

function SWEP:SetupDataTables()
	self:NetworkVar("Float", 0, "DeployTime")
end

function SWEP:Initialize()
	self:SetHoldType(self.HoldType)
end

function SWEP:GetViewModelSequence(name)
	self.zSeqCache = self.zSeqCache or {}

	if self.zSeqCache[name] ~= nil then
		return self.zSeqCache[name]
	end

	local owner = self:GetOwner()
	if not IsValid(owner) then return nil end

	local vm = owner:GetViewModel()
	if not IsValid(vm) then return nil end

	local seq = vm:LookupSequence(name)
	if not seq or seq < 0 then
		return nil
	end

	local duration = vm:SequenceDuration(seq)
	if not duration or duration <= 0 then return nil end

	local entry = { seq = seq, duration = duration }

	self.zSeqCache[name] = entry
	return entry
end

function SWEP:GetSequenceDuration(name)
	if SERVER then
		local owner = self:GetOwner()
		if not IsValid(owner) then return self.HolsterTime or 0.48 end

		local vm = owner:GetViewModel()
		if not IsValid(vm) then return self.HolsterTime or 0.48 end

		local seq = vm:LookupSequence(name)
		if not seq or seq < 0 then return self.HolsterTime or 0.48 end

		local duration = vm:SequenceDuration(seq)
		return duration > 0 and duration or (self.HolsterTime or 0.48)
	end

	local entry = self:GetViewModelSequence(name)
	return entry and entry.duration or (self.HolsterTime or 0.48)
end

function SWEP:Deploy()
	self:SetDeployTime(CurTime())
	self.zHolstering = nil
	self.zHolsterDone = nil
	self.zDeploySerial = (self.zDeploySerial or 0) + 1

	if CLIENT then
		self:ResetViewModel()
		self.zPendingDraw = true
		self.zAnimState = "draw"
		self.zAnimStart = CurTime()
		self.zAtEar = nil
		self.zDrawSeen = nil
		self.zSeenSerial = self.zDeploySerial
	end

	if SERVER then
		local owner = self:GetOwner()

		if IsValid(owner) then
			ix.phones.OnDeploy(owner)

			timer.Simple(self.LidDelay, function()
				if IsValid(self) and IsValid(self:GetOwner()) and self:GetOwner():GetActiveWeapon() == self then
					self:EmitSound(self.OpenSound, 60, self.OpenPitch, 0.7)
				end
			end)
		end
	end

	return true
end

local function Holster(self, to)
	if not IsValid(to) or not IsValid(self:GetOwner()) then return true end

	if self.zHolsterDone then
		self.zHolsterDone = nil
		return true
	end

	if not self.zHolstering then
		self.zHolstering = to

		if CLIENT then
			self.zAnimState = "holster"
			self.zAnimStart = CurTime()
			self:SetDeployTime(CurTime() + 100000)
		end

		if SERVER then
			self:EmitSound(self.CloseSound, 60, self.ClosePitch, 0.7)

			timer.Simple(self:GetSequenceDuration("holster"), function()
				if not IsValid(self) then return end

				local owner, want = self:GetOwner(), self.zHolstering
				self.zHolstering = nil

				if IsValid(owner) and IsValid(want) and owner:GetActiveWeapon() == self then
					self.zHolsterDone = true
					owner:SelectWeapon(want:GetClass())
				end
			end)
		end
	end

	return false
end

SWEP.Holster = Holster

function SWEP:ResetViewModel()
	if not CLIENT then return end

	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	owner:DrawViewModel(true)

	local hands = owner:GetHands()
	if IsValid(hands) then
		hands:SetNoDraw(false)
	end

	local vm = owner:GetViewModel()
	if not IsValid(vm) then return end

	vm:SetNoDraw(false)
	vm:DrawShadow(true)
	vm:SetColor(Color(255, 255, 255, 255))
	vm:SetRenderMode(RENDERMODE_NORMAL)
	vm:SetMaterial("")
	vm:SetPlaybackRate(1)
	vm:SetModelScale(1, 0)
	vm:SetSkin(0)

	for i = 0, 16 do
		vm:SetBodygroup(i, 0)
	end

	if self.ViewModel and vm:GetModel() ~= self.ViewModel then
		vm:SetModel(self.ViewModel)
	end

	vm:SetupBones()

	for i = 0, vm:GetBoneCount() - 1 do
		vm:ManipulateBoneScale(i, Vector(1, 1, 1))
		vm:ManipulateBonePosition(i, Vector(0, 0, 0))
		vm:ManipulateBoneAngles(i, Angle(0, 0, 0))
	end

	for i = 0, 31 do
		vm:SetSubMaterial(i, "")
	end

	self.zSeqCache = nil
	self.zVmModel = nil
end

function SWEP:OnRemove()
	self.zHolstering = nil
end

function SWEP:Think()
	if not CLIENT then return end

	local owner = self:GetOwner()

	if not IsValid(owner) or owner ~= LocalPlayer() or owner:GetActiveWeapon() ~= self then
		self.zWasActive = false
		return
	end

	owner:DrawViewModel(true)

	local vm = owner:GetViewModel()

	if IsValid(vm) then
		vm:SetNoDraw(false)
		vm:SetModelScale(1, 0)
		self:DriveViewModel(vm)
	end
end

if CLIENT then
	SWEP.ViewDipDown = 7

	function SWEP:PreDrawViewModel(vm, weapon, ply)
		if not IsValid(vm) then return end
		if not IsValid(ply) or ply ~= LocalPlayer() then return end

		ply:DrawViewModel(true)
		vm:SetNoDraw(false)
		vm:SetModelScale(1, 0)
		vm:SetColor(Color(255, 255, 255, 255))
		vm:SetRenderMode(RENDERMODE_NORMAL)
		vm:SetMaterial("")

		if self.ViewModel and vm:GetModel() ~= self.ViewModel then
			vm:SetModel(self.ViewModel)
			self.zSeqCache = nil
			self.zVmModel = nil
		end

		if self.zPendingDraw then
			self.zPendingDraw = nil
			self.zAnimState = "draw"
			self.zAnimStart = CurTime()
			self.zDrawSeen = nil
			render.SetBlend(1)
			render.MaterialOverride(nil)
			self:ResetViewModel()
		end
	end

	local BOB_CYCLE_MAX = 0.45
	local BOB_UP = 0.5

	local function BobCycle(bobTime, period)
		local cycle = bobTime - math.floor(bobTime / period) * period
		cycle = cycle / period

		if cycle < BOB_UP then
			return math.pi * cycle / BOB_UP
		end

		return math.pi + math.pi * (cycle - BOB_UP) / (1 - BOB_UP)
	end

	function SWEP:CalcBob()
		local owner = self:GetOwner()

		if not IsValid(owner) then
			self.zVerticalBob, self.zLateralBob = 0, 0
			return 0, 0
		end

		local now = CurTime()
		local speed = math.Clamp(owner:GetVelocity():Length2D(), 0, 320)
		local bobOffset = speed / 320

		self.zBobTime = (self.zBobTime or 0) + ((now - (self.zLastBobTime or now)) * bobOffset)
		self.zLastBobTime = now

		local verticalCycle = BobCycle(self.zBobTime, BOB_CYCLE_MAX)
		local lateralCycle = BobCycle(self.zBobTime, BOB_CYCLE_MAX * 2)

		local vertical = speed * 0.005
		vertical = vertical * 0.3 + vertical * 0.7 * math.sin(verticalCycle)
		vertical = math.Clamp(vertical, -7, 4)

		local lateral = speed * 0.005
		lateral = lateral * 0.3 + lateral * 0.7 * math.sin(lateralCycle)
		lateral = math.Clamp(lateral, -7, 4)

		self.zVerticalBob, self.zLateralBob = vertical, lateral
		return vertical, lateral
	end

	function SWEP:DriveViewModel(vm)
		if not IsValid(vm) then return end

		local owner = self:GetOwner()
		if not IsValid(owner) then return end

		if self.zVmModel ~= vm:GetModel() then
			self.zVmModel = vm:GetModel()
			self.zSeqCache = nil
			self.zAnimState = nil
			self.zAnimStart = nil
			self.zAtEar = nil
			self.zDrawSeen = nil
			self.zSeenSerial = nil
		end

		local serial = self.zDeploySerial or 0

		if self.zSeenSerial ~= serial then
			self.zSeenSerial = serial
			self.zAnimState = "draw"
			self.zAnimStart = CurTime()
			self.zDrawSeen = nil
		end

		if not self.zAnimState then
			self.zAnimState = "draw"
			self.zAnimStart = CurTime()
		end

		local active = owner:GetActiveWeapon() == self

		if active and not self.zWasActive then
			self.zPendingDraw = true
			self.zAnimState = "draw"
			self.zAnimStart = CurTime()
			self.zDrawSeen = nil
			self.zAtEar = owner:GetNWBool("ixphone_atear") == true
		end

		self.zWasActive = active

		if not active then return end

		vm:SetNoDraw(false)

		local atEar = owner:GetNWBool("ixphone_atear") == true
		local state = self.zAnimState or "draw"

		if self.zAtEar == nil then
			self.zAtEar = atEar
		end

		if atEar ~= self.zAtEar then
			self.zAtEar = atEar
			state = atEar and "call_up" or "call_down"
			self.zAnimState = state
			self.zAnimStart = CurTime()
		end

		if state == "draw" then
			local entry = self:GetViewModelSequence("holster")

			if entry then
				if not self.zDrawSeen then
					self.zDrawSeen = true
					self.zAnimStart = CurTime()
				end

				local t = math.Clamp((CurTime() - (self.zAnimStart or CurTime())) / entry.duration, 0, 1)

				vm:SetSequence(entry.seq)
				vm:SetCycle(1 - t)

				if t >= 1 then
					self.zAnimState = atEar and "call_up" or "hold"
					self.zAnimStart = CurTime()
				end

				return
			elseif (CurTime() - (self.zAnimStart or CurTime())) > 2 then
				self.zAnimState = atEar and "call_up" or "idle"
				self.zAnimStart = CurTime()
				state = self.zAnimState
			else
				return
			end
		end

		if state == "call_up" or state == "call_down" then
			local entry = self:GetViewModelSequence(state)

			if entry then
				local t = math.Clamp((CurTime() - (self.zAnimStart or CurTime())) / entry.duration, 0, 1)

				vm:SetSequence(entry.seq)
				vm:SetCycle(t)
				return
			end

			state = "idle"
			self.zAnimState = state
		end

		if state == "hold" then
			local entry = self:GetViewModelSequence("holster")

			if entry then
				vm:SetSequence(entry.seq)
				vm:SetCycle(0)
			end

			return
		end

		if state == "holster" then
			local entry = self:GetViewModelSequence("holster")

			if entry then
				local t = math.Clamp((CurTime() - (self.zAnimStart or CurTime())) / entry.duration, 0, 1)

				vm:SetSequence(entry.seq)
				vm:SetCycle(t)
			end

			return
		end

		local idleEntry = self:GetViewModelSequence("idle")

		if idleEntry then
			vm:SetSequence(idleEntry.seq)
		end
	end

	function SWEP:CalcViewModelView(vm, oldPos, oldAng, pos, ang)
		self:DriveViewModel(vm)

		local frame = FrameNumber()

		if self.zViewFrame ~= frame then
			self.zViewFrame = frame

			local owner = self:GetOwner()
			local out = CurTime() - self:GetDeployTime() >= 0.05
			local ear = IsValid(owner) and owner:GetNWBool("ixphone_atear")

			self.zDown = math.Approach(self.zDown or 0, (out and not ear) and 1 or 0, FrameTime() * 2.6)
			self.zEar = math.Approach(self.zEar or 0, (out and ear) and 1 or 0, FrameTime() * 2.6)
		end

		local down = self.zDown or 0
		local ear = self.zEar or 0
		local smoothDown = down * down * (3 - 2 * down)
		local smoothEar = ear * ear * (3 - 2 * ear)

		local verticalBob, lateralBob = self:CalcBob()
		local forward = ang:Forward()
		local right = ang:Right()

		local newPos = oldPos + forward * (verticalBob * 0.1) + Vector(0, 0, verticalBob * 0.1) + right * (lateralBob * 0.8)

		local pitch = oldAng.p + smoothDown * self.ViewDipDown - verticalBob * 0.4
		local yaw = oldAng.y - lateralBob * 0.3
		local roll = oldAng.r - 5 * smoothEar + verticalBob * 0.5

		local newAng = Angle(math.Clamp(pitch, -60, 89), yaw, roll)

		return newPos, newAng
	end

	function SWEP:TPModel()
		if not IsValid(self.zTP) then
			self.zTP = ClientsideModel(self.WorldModel, RENDERGROUP_OPAQUE)
			if not IsValid(self.zTP) then return end

			self.zTP:SetNoDraw(true)
			self.zTP:ResetSequence(self.zTP:LookupSequence("open"))
		end

		return self.zTP
	end

	function SWEP:LidFraction()
		local t = math.Clamp((CurTime() - self:GetDeployTime() - self.LidDelay) / self.LidTime, 0, 1)
		return t * t * (3 - 2 * t)
	end

	local function Frame(x, y, z)
		local m = Matrix()
		m:SetForward(x)
		m:SetRight(-y)
		m:SetUp(z)
		return m:GetAngles()
	end

	function SWEP:TPTarget(owner)
		local T = ix.phones.TP
		local st = ix.phones.HoldState(owner) or { ear = 0 }
		local e = st.ear * st.ear * (3 - 2 * st.ear)

		local hb = owner:LookupBone("ValveBiped.Bip01_Head1")
		local head = hb and owner:GetBoneMatrix(hb)
		if not head then return end

		local base = head:GetTranslation()
		local a = Angle(0, owner:EyeAngles().y, 0)
		local F, R, U = a:Forward(), a:Right(), a:Up()
		local L, TB = self.PhoneLength or 4.5, self.PhoneThickness or 0.72

		local s, c = math.sin(math.rad(T.tilt)), math.cos(math.rad(T.tilt))
		local y1, z1 = F * s + U * c, F * c - U * s
		local centre = base + F * T.front.x + R * T.front.y + U * T.front.z
		local p1 = centre + y1 * (L / 2) - z1 * (TB / 2)
		local a1 = Frame(-R, y1, z1)

		local earPt = base + F * T.ear.x + R * T.ear.y + U * T.ear.z
		local s2, c2 = math.sin(math.rad(T.earTilt)), math.cos(math.rad(T.earTilt))
		local y2, z2 = U * c2 - F * s2, R
		local p2 = earPt - y2 * (self.EarpieceY or 3.9) + z2 * 0.3
		local a2 = Frame(y2:Cross(z2), y2, z2)

		local m = Matrix()
		m:SetTranslation(LerpVector(e, p1, p2))
		m:SetAngles(LerpAngle(e, a1, a2))

		local pf, pe = T.poleFront, T.poleEar
		local pole = LerpVector(e, F * pf.x + R * pf.y + U * pf.z, F * pe.x + R * pe.y + U * pe.z)

		return m, pole
	end

	function SWEP:DrawWorldModel()
		local owner = self:GetOwner()

		if not IsValid(owner) then
			self:DrawModel()
			return
		end

		local hand = owner:LookupBone("ValveBiped.Bip01_R_Hand")
		local m = hand and owner:GetBoneMatrix(hand)
		local mdl = self:TPModel()

		if not m or not self.HandOffset or not IsValid(mdl) then return end

		local w = m * self.HandOffset
		mdl:SetPos(w:GetTranslation())
		mdl:SetAngles(w:GetAngles())
		mdl:SetSequence(mdl:LookupSequence("open"))
		mdl:SetCycle(self:LidFraction())
		mdl:SetupBones()
		mdl:DrawModel()
	end

	function SWEP:OnRemove()
		self.zHolstering = nil
		if IsValid(self.zTP) then self.zTP:Remove() end
	end
end

local function Press(self, key)
	if game.SinglePlayer() then
		if SERVER then self:CallOnClient("ZPress", key) end
	elseif CLIENT and IsFirstTimePredicted() then
		ix.phones.Press(key)
	end
end

function SWEP:ZPress(key)
	if CLIENT then ix.phones.Press(key) end
end

function SWEP:PrimaryAttack()
	self:SetNextPrimaryFire(CurTime() + 0.15)
	Press(self, "ok")
end

function SWEP:SecondaryAttack()
	self:SetNextSecondaryFire(CurTime() + 0.15)
	Press(self, "back")
end

