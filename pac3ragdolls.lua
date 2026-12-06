local PLUGIN = PLUGIN

--[[ 
//
//  This plugin parents your loaded PAC3 to your ragdoll, whether it be the Helix ragdoll or the vanilla gmod one
//  that appears when you die. Initially made for quark Black Mesa Roleplay, which uses an HL1 Gib addon alongside itself, so 
//  you can hide the death ragdoll altogether using the few remnants of that code in this plugin (i.e. the ixShouldGibRagdoll property)
//
]]

PLUGIN.name        = "Ragdoll PAC3 Fix"
PLUGIN.author      = "claire"
PLUGIN.description = "welcome to ragdoll bradar"

if SERVER then
    util.AddNetworkString("ixRagdollPAC3FixHide")

    hook.Add("OnPlayerCorpseCreated", "ixRagdollPAC3FixCorpseCleanup", function(ply, corpse)
        if ply.ixShouldGibRagdoll and IsValid(corpse) then
            corpse.ixNoReset = true
            corpse.ixIgnoreDelete = true
            corpse:Remove()
        end
    end)

    hook.Add("DoPlayerDeath", "ixRagdollPAC3FixRagdollCleanup", function(ply)
        if not ply.ixShouldGibRagdoll then return end

        net.Start("ixRagdollPAC3FixHide")
            net.WriteEntity(ply)
        net.Broadcast()

        local function killRagdoll()
            if not IsValid(ply) then return end

            local rag = ply:GetRagdollEntity()
            if IsValid(rag) then
                rag.ixNoReset = true
                rag.ixIgnoreDelete = true
                rag:Remove()
            end

            if IsValid(ply.ixRagdoll) then
                ply.ixRagdoll.ixNoReset = true
                ply.ixRagdoll.ixIgnoreDelete = true
                ply.ixRagdoll:Remove()
            end
        end

        killRagdoll()
        timer.Simple(0, killRagdoll)
        timer.Simple(0.01, killRagdoll)
    end)

    hook.Add("PlayerSpawn", "ixRagdollPAC3FixResetFlag", function(ply)
        ply.ixShouldGibRagdoll = false
    end)
end

if CLIENT then
    local gibbedPlayers = {}
    local hiddenByGib = {}

    local function HidePlayerPAC3ForGib(ply)
        if not pac or not IsValid(ply) then return end

        hiddenByGib[ply] = hiddenByGib[ply] or {}

        if pac.HideEntity then
            pac.HideEntity(ply, true)
        end

        if pac.GetLocalParts then
            for _, part in pairs(pac.GetLocalParts()) do
                if part.GetPlayerOwner and part:GetPlayerOwner() == ply and not part:HasParent() then
                    local wasHidden = part.GetHide and part:GetHide() or false
                    if not wasHidden then
                        hiddenByGib[ply][part] = true
                        if part.SetHide then
                            part:SetHide(true)
                        end
                    end
                end
            end
        end
    end

    local function RestorePlayerPAC3AfterGib(ply)
        if not pac or not IsValid(ply) then return end

        gibbedPlayers[ply] = nil

        if pac.HideEntity then
            pac.HideEntity(ply, false)
        end

        if hiddenByGib[ply] then
            for part, _ in pairs(hiddenByGib[ply]) do
                if part and part.SetHide and (not part.IsValid or part:IsValid()) then
                    part:SetHide(false)
                end
            end
            hiddenByGib[ply] = nil
        end
    end

    local function ApplyPlayerPAC3ToEntity(ply, targetEnt)
        if not pac or not IsValid(ply) or not IsValid(targetEnt) then return end
        if gibbedPlayers[ply] then return end

        if pac.SetupENT then
            pac.SetupENT(targetEnt)
        end

        if pac.GetLocalParts then
            for _, part in pairs(pac.GetLocalParts()) do
                if part.GetPlayerOwner and part:GetPlayerOwner() == ply and not part:HasParent() then
                    part:SetOwner(targetEnt)
                end
            end
        end
    end

    local function HandleRagdollClient(ent)
        if not IsValid(ent) then return end

        local class = ent:GetClass()
        if class ~= "class C_HL2MPRagdoll" and class ~= "prop_ragdoll" then return end

        local owner = ent.GetNetVar and ent:GetNetVar("player")
        if not IsValid(owner) and ent.GetRagdollOwner then
            owner = ent:GetRagdollOwner()
        end

        if not IsValid(owner) or not owner:IsPlayer() then return end

        if gibbedPlayers[owner] then
            ent:SetNoDraw(true)
            HidePlayerPAC3ForGib(owner)
            return
        end

        if not ent.ixPAC3Applied then
            ent.ixPAC3Applied = true
            ent.ixPAC3Owner = owner

            ApplyPlayerPAC3ToEntity(owner, ent)

            ent:CallOnRemove("ixRagdollPAC3FixRestore", function(removedEnt)
                if IsValid(removedEnt.ixPAC3Owner) then
                    ApplyPlayerPAC3ToEntity(removedEnt.ixPAC3Owner, removedEnt.ixPAC3Owner)
                end
            end)
        end
    end

    net.Receive("ixRagdollPAC3FixHide", function()
        local ply = net.ReadEntity()
        if IsValid(ply) then
            gibbedPlayers[ply] = true
            HidePlayerPAC3ForGib(ply)

            local rag = ply:GetRagdollEntity()
            if IsValid(rag) then
                rag:SetNoDraw(true)
                rag:Remove()
            end
        end
    end)

    hook.Add("OnEntityCreated", "ixRagdollPAC3FixClientRagdollCleanup", function(ent)
        if not IsValid(ent) then return end

        local class = ent:GetClass()
        if class == "class C_HL2MPRagdoll" or class == "prop_ragdoll" then
            timer.Simple(0.01, function()
                HandleRagdollClient(ent)
            end)
        end
    end)

    hook.Add("OnEntityNetVarChanged", "ixRagdollPAC3FixRagdollNetVar", function(ent, key, newVal)
        if key == "player" and IsValid(ent) and IsValid(newVal) then
            timer.Simple(0, function()
                HandleRagdollClient(ent)
            end)
        end
    end)

    gameevent.Listen("player_spawn")
    hook.Add("player_spawn", "ixRagdollPAC3FixRestoreOnSpawn", function(data)
        local ply = Player(data.userid)
        if IsValid(ply) and gibbedPlayers[ply] then
            RestorePlayerPAC3AfterGib(ply)
            ApplyPlayerPAC3ToEntity(ply, ply)
        end
    end)
end