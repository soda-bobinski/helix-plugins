AddCSLuaFile()

SWEP.Base = "ix_phone_base"
SWEP.PrintName = "Slider Phone"
SWEP.Spawnable = true
SWEP.ViewModel = "models/weapons/zity17/c_slide_a.mdl"
SWEP.WorldModel = "models/weapons/zity17/w_slide_a.mdl"
SWEP.ScreenMaterial = "models/zity17/phones/slide_screen"
SWEP.PhoneTheme = "amber"
SWEP.LidMode = "slide"
SWEP.LidOpen = 1.75
SWEP.LidDelay, SWEP.LidTime = 0.42, 0.24
SWEP.OpenSound, SWEP.OpenPitch = "buttons/lightswitch2.wav", 90
SWEP.CloseSound, SWEP.ClosePitch = "buttons/lightswitch2.wav", 75
SWEP.PhoneLength, SWEP.PhoneThickness, SWEP.EarpieceY = 4.4, 1.03, 1.55
SWEP.HandOffset = Matrix({{0.97583, 0.20794, -0.06725, 4.05564}, {0.07089, -0.01010, 0.99743, -2.06956}, {0.20672, -0.97809, -0.02459, -3.18920}, {0, 0, 0, 1}})
SWEP.GripAngles = {
	["ValveBiped.Bip01_R_Finger1"] = Angle(3.92, -10.70, 0.11),
	["ValveBiped.Bip01_R_Finger11"] = Angle(3.51, -10.18, -1.27),
	["ValveBiped.Bip01_R_Finger12"] = Angle(1.93, -6.21, -1.23),
	["ValveBiped.Bip01_R_Finger2"] = Angle(0.89, -11.36, -0.35),
	["ValveBiped.Bip01_R_Finger21"] = Angle(0.66, -10.76, -0.69),
	["ValveBiped.Bip01_R_Finger22"] = Angle(0.32, -6.57, -0.52),
	["ValveBiped.Bip01_R_Finger3"] = Angle(-1.82, -11.22, -0.67),
	["ValveBiped.Bip01_R_Finger31"] = Angle(-1.83, -10.64, -0.20),
	["ValveBiped.Bip01_R_Finger32"] = Angle(-1.08, -6.51, 0.32),
	["ValveBiped.Bip01_R_Finger4"] = Angle(-8.81, -16.65, -1.63),
	["ValveBiped.Bip01_R_Finger41"] = Angle(-8.22, -16.04, 2.12),
	["ValveBiped.Bip01_R_Finger42"] = Angle(-4.70, -9.79, 2.22),
	["ValveBiped.Bip01_R_Finger0"] = Angle(-21.63, 34.78, 18.17),
	["ValveBiped.Bip01_R_Finger01"] = Angle(0.00, 0.00, 0.00),
	["ValveBiped.Bip01_R_Finger02"] = Angle(-0.00, 0.00, 0.00),
}
