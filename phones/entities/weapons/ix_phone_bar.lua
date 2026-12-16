AddCSLuaFile()

SWEP.Base = "ix_phone_base"
SWEP.PrintName = "Candybar Phone"
SWEP.Spawnable = true
SWEP.ViewModel = "models/weapons/zity17/c_bar_a.mdl"
SWEP.WorldModel = "models/weapons/zity17/w_bar_a.mdl"
SWEP.ScreenMaterial = "models/zity17/phones/bar_screen"
SWEP.PhoneTheme = "mono"
SWEP.LidMode = "none"
SWEP.LidOpen = 0
SWEP.OpenSound, SWEP.OpenPitch = "zity17/phone/key.wav", 100
SWEP.CloseSound, SWEP.ClosePitch = "zity17/phone/key.wav", 80
SWEP.PhoneLength, SWEP.PhoneThickness, SWEP.EarpieceY = 5.0, 0.9, -0.3
SWEP.HandOffset = Matrix({{0.97798, 0.20794, 0.01806, 4.02837}, {-0.01631, -0.01010, 0.99982, -2.49912}, {0.20808, -0.97809, -0.00648, -4.00234}, {0, 0, 0, 1}})
SWEP.GripAngles = {
	["ValveBiped.Bip01_R_Finger1"] = Angle(6.51, -17.87, -0.22),
	["ValveBiped.Bip01_R_Finger11"] = Angle(5.69, -17.03, -2.46),
	["ValveBiped.Bip01_R_Finger12"] = Angle(3.14, -10.38, -2.17),
	["ValveBiped.Bip01_R_Finger2"] = Angle(1.68, -22.74, -0.86),
	["ValveBiped.Bip01_R_Finger21"] = Angle(1.18, -21.53, -1.49),
	["ValveBiped.Bip01_R_Finger22"] = Angle(0.58, -13.15, -1.07),
	["ValveBiped.Bip01_R_Finger3"] = Angle(-3.09, -18.70, -0.92),
	["ValveBiped.Bip01_R_Finger31"] = Angle(-3.05, -17.74, -0.15),
	["ValveBiped.Bip01_R_Finger32"] = Angle(-1.78, -10.85, 0.59),
	["ValveBiped.Bip01_R_Finger4"] = Angle(-36.94, -113.14, 29.03),
	["ValveBiped.Bip01_R_Finger41"] = Angle(-23.42, -105.50, 38.27),
	["ValveBiped.Bip01_R_Finger42"] = Angle(-18.47, -61.22, 22.71),
	["ValveBiped.Bip01_R_Finger0"] = Angle(-31.53, 36.96, -9.20),
	["ValveBiped.Bip01_R_Finger01"] = Angle(0.00, 0.00, 0.00),
	["ValveBiped.Bip01_R_Finger02"] = Angle(-0.00, 0.00, 0.00),
}
