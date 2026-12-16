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
    util.AddNetworkString("ixHL1GibHideRagdoll")

    local function IsGibDeath(ply, dmginfo)
        local cvGib = GetConVar("sv_hl1_playergib")
        if not cvGib or not cvGib:GetBool() then return false end

        local fallEnabled = GetConVar("sv_hl1_playergib_fall"):GetBool()
        local bulletEnabled = GetConVar("sv_hl1_playergib_bullet"):GetBool()
        local threshold = math.abs(GetConVar("sv_hl1_playergib_threshold"):GetFloat())

        if dmginfo:IsDamageType(DMG_NEVERGIB) then return false end

        local damageEnough = (ply:Health() <= -threshold) or dmginfo:IsDamageType(DMG_ALWAYSGIB)
        if not damageEnough then return false end

        if dmginfo:IsBulletDamage() and not bulletEnabled then return false end
        if dmginfo:IsFallDamage() and not fallEnabled then return false end

        return true
    end

    hook.Add("OnPlayerCorpseCreated", "ixHL1GibsCorpseCleanup", function(ply, corpse)
        if ply.ixShouldGibRagdoll and IsValid(corpse) then
            corpse.ixNoReset = true
            corpse.ixIgnoreDelete = true
            corpse:Remove()
        end
    end)

    hook.Add("DoPlayerDeath", "ixHL1GibsRagdollCleanup", function(ply, attacker, dmginfo)
        if not IsGibDeath(ply, dmginfo) then
            ply.ixShouldGibRagdoll = false
            return
        end

        ply.ixShouldGibRagdoll = true

        net.Start("ixHL1GibHideRagdoll")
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
        timer.Simple(0.05, killRagdoll)
    end)

    hook.Add("PlayerSpawn", "ixHL1GibsResetFlag", function(ply)
        ply.ixShouldGibRagdoll = false
    end)
end

if CLIENT then
    local gibbedPlayers = {}
    local hiddenByGib = {}
    local transferredParts = {}
    local gibTimers = {}

    local function SafeCall(obj, fnName, ...)
        if not obj or not fnName then return nil end
        local fn = obj[fnName]
        if not isfunction(fn) then return nil end
        local ok, result = pcall(fn, obj, ...)
        if ok then return result end
        return nil
    end

    local function PartIsValid(part)
        return part ~= nil and (not part.IsValid or part:IsValid())
    end

    local function PartPlayerOwner(part)
        local owner = SafeCall(part, "GetPlayerOwner")
        if IsValid(owner) then return owner end
        return nil
    end

    local function PartRenderOwner(part)
        local owner = SafeCall(part, "GetOwner")
        if IsValid(owner) then return owner end
        return PartPlayerOwner(part)
    end

    local function IsSelfOwnedRoot(part)
        local ownerName = part.OwnerName
        if isstring(ownerName) and ownerName ~= "" then
            local lower = ownerName:lower()
            if lower == "viewmodel" or lower == "hands"
                or lower == "active weapon" or lower == "active vehicle"
                or lower == "world" or lower == "worldspawn" then
                return false
            end
        end
        return true
    end

    local function AddRoot(set, part)
        if not PartIsValid(part) then return end
        if part.HasParent and part:HasParent() then return end
        set[part] = true
    end

    local function AddFromOutfits(set, ent)
        if not IsValid(ent) or not istable(ent.pac_outfits) then return end
        for _, part in pairs(ent.pac_outfits) do
            AddRoot(set, part)
        end
    end

    local function AddFromRenderBucket(set, ent, ply)
        if not IsValid(ent) then return end
        local buckets = _G.pac_local_parts
        if not istable(buckets) or not istable(buckets[ent]) then return end
        for _, part in pairs(buckets[ent]) do
            if not PartIsValid(part) then continue end
            if part.HasParent and part:HasParent() then continue end
            local pOwner = PartPlayerOwner(part)
            if pOwner == nil or pOwner == ply then
                set[part] = true
            end
        end
    end

    local function AddFromUIDRegistry(set, ply)
        local uidParts = _G.pac_uid_parts
        if not istable(uidParts) or not pac or not isfunction(pac.Hash) then return end
        local bucket = uidParts[pac.Hash(ply)]
        if not istable(bucket) then return end
        for _, part in pairs(bucket) do
            AddRoot(set, part)
        end
    end

    local function AddFromGlobalParts(set, ply)
        local allParts = _G.pac_all_parts
        if not istable(allParts) then return end
        for _, part in pairs(allParts) do
            if not PartIsValid(part) then continue end
            if part.HasParent and part:HasParent() then continue end
            if PartPlayerOwner(part) == ply then
                set[part] = true
            end
        end
    end

    local function AddFromLocalParts(set, ply)
        if ply ~= LocalPlayer() or not pac or not isfunction(pac.GetLocalParts) then return end
        local ok, parts = pcall(pac.GetLocalParts)
        if not ok or not istable(parts) then return end
        for _, part in pairs(parts) do
            AddRoot(set, part)
        end
    end

    local function CollectRootsForPlayer(ply, rag)
        local set = {}
        if not IsValid(ply) then return set end

        AddFromUIDRegistry(set, ply)
        AddFromGlobalParts(set, ply)
        AddFromOutfits(set, ply)
        AddFromRenderBucket(set, ply, ply)
        AddFromLocalParts(set, ply)

        if IsValid(rag) then
            AddFromOutfits(set, rag)
            AddFromRenderBucket(set, rag, ply)
        end

        return set
    end

    local function HideEntityPartsSafe(ent)
        if IsValid(ent) and pac and isfunction(pac.HideEntityParts) then
            pcall(pac.HideEntityParts, ent)
        end
        if IsValid(ent) and pac and isfunction(pac.HideEntity) then
            pcall(pac.HideEntity, ent, true)
        end
    end

    local function ShowEntityPartsSafe(ent)
        if IsValid(ent) and pac and isfunction(pac.ShowEntityParts) then
            pcall(pac.ShowEntityParts, ent)
        end
        if IsValid(ent) and pac and isfunction(pac.HideEntity) then
            pcall(pac.HideEntity, ent, false)
        end
    end

    local function HidePlayerPAC3ForGib(ply)
        if not IsValid(ply) then return end

        hiddenByGib[ply] = hiddenByGib[ply] or {}

        local rag = nil
        if ply.GetRagdollEntity then
            local ok, r = pcall(ply.GetRagdollEntity, ply)
            if ok and IsValid(r) then rag = r end
        end

        for part, _ in pairs(CollectRootsForPlayer(ply, rag)) do
            local wasHidden = SafeCall(part, "GetHide") or false
            if not wasHidden then
                hiddenByGib[ply][part] = true
                if isfunction(part.SetHide) then
                    pcall(part.SetHide, part, true)
                end
            end
        end

        HideEntityPartsSafe(ply)
        if rag then HideEntityPartsSafe(rag) end
        if pac and isfunction(pac.TogglePartDrawing) then
            pcall(pac.TogglePartDrawing, ply, false)
        end
    end

    local function StopGibReconcile(ply)
        local name = gibTimers[ply]
        if name then
            timer.Remove(name)
            gibTimers[ply] = nil
        end
    end

    local function StartGibReconcile(ply)
        StopGibReconcile(ply)
        local name = "ixHL1GibsReconcile_" .. tostring(ply:EntIndex())
        gibTimers[ply] = name

        local ticks = 0
        timer.Create(name, 0.25, 0, function()
            ticks = ticks + 1
            if not IsValid(ply) or not gibbedPlayers[ply] or ticks > 40 then
                timer.Remove(name)
                gibTimers[ply] = nil
                return
            end
            HidePlayerPAC3ForGib(ply)
        end)
    end

    local function RestorePlayerPAC3AfterGib(ply)
        if not IsValid(ply) then return end

        gibbedPlayers[ply] = nil
        StopGibReconcile(ply)

        if pac and isfunction(pac.TogglePartDrawing) then
            pcall(pac.TogglePartDrawing, ply, true)
        end

        if hiddenByGib[ply] then
            for part, _ in pairs(hiddenByGib[ply]) do
                if PartIsValid(part) and isfunction(part.SetHide) then
                    pcall(part.SetHide, part, false)
                end
            end
            hiddenByGib[ply] = nil
        end

        ShowEntityPartsSafe(ply)
    end

    local function TransferRootsToEntity(ply, targetEnt)
        if not IsValid(ply) or not IsValid(targetEnt) then return end
        if gibbedPlayers[ply] then return end

        if pac and isfunction(pac.SetupENT) and not targetEnt.AttachPACPart then
            pcall(pac.SetupENT, targetEnt)
        end

        transferredParts[targetEnt] = transferredParts[targetEnt] or {}
        local mine = transferredParts[targetEnt]

        local rag = targetEnt
        local moving = {}
        for part, _ in pairs(CollectRootsForPlayer(ply, rag)) do
            if not IsSelfOwnedRoot(part) then continue end
            if PartRenderOwner(part) == targetEnt then
                mine[part] = true
                continue
            end
            mine[part] = true
            moving[#moving + 1] = part
        end

        if pac and isfunction(pac.HideEntityParts) then
            pcall(pac.HideEntityParts, ply)
        end

        for _, part in ipairs(moving) do
            if isfunction(part.SetOwner) then
                pcall(part.SetOwner, part, targetEnt)
            end
        end

        if pac and isfunction(pac.ShowEntityParts) then
            pcall(pac.ShowEntityParts, targetEnt)
        end

        for part, _ in pairs(mine) do
            if PartRenderOwner(part) ~= targetEnt and PartRenderOwner(part) ~= ply then continue end
            if not PartIsValid(part) or not isfunction(part.HideFromRendering) then continue end
            if PartRenderOwner(part) == targetEnt and isfunction(part.ShowFromRendering) then
                pcall(part.HideFromRendering, part)
                pcall(part.ShowFromRendering, part)
            end
        end

        if pac and isfunction(pac.ShowEntityParts) then
            pcall(pac.ShowEntityParts, targetEnt)
        end
    end

    local function RestoreRootsFromEntity(ply, rag)
        if not IsValid(rag) then return end
        local mine = transferredParts[rag]
        transferredParts[rag] = nil
        if not mine then return end

        if pac and isfunction(pac.HideEntityParts) then
            pcall(pac.HideEntityParts, rag)
        end

        if IsValid(ply) then
            for part, _ in pairs(mine) do
                if PartIsValid(part) and isfunction(part.SetOwner) then
                    pcall(part.SetOwner, part, ply)
                end
            end
            if pac and isfunction(pac.ShowEntityParts) then
                pcall(pac.ShowEntityParts, ply)
            end
        end
    end

    local function ResolveRagdollOwner(ent)
        if not IsValid(ent) then return nil end

        local owner = ent.GetNetVar and ent:GetNetVar("player")
        if IsValid(owner) and owner:IsPlayer() then
            return owner
        end

        if ent.GetRagdollOwner then
            local ok, o = pcall(ent.GetRagdollOwner, ent)
            if ok and IsValid(o) and o:IsPlayer() then
                return o
            end
        end

        if ent.pac_ragdoll_owner and IsValid(ent.pac_ragdoll_owner) then
            return ent.pac_ragdoll_owner
        end

        return nil
    end

    local function StartRagdollReconcile(ent, ply)
        if ent.ixPAC3Reconcile then return end
        ent.ixPAC3Reconcile = true

        local name = "ixHL1GibsRagReconcile_" .. tostring(ent:EntIndex())
        local ticks = 0
        timer.Create(name, 0.1, 0, function()
            ticks = ticks + 1
            if not IsValid(ent) or not IsValid(ply) or ticks > 5 then
                timer.Remove(name)
                ent.ixPAC3Reconcile = nil
                return
            end
            if gibbedPlayers[ply] then
                HidePlayerPAC3ForGib(ply)
                return
            end
            TransferRootsToEntity(ply, ent)
        end)
    end

    local function HandleRagdollClient(ent)
        if not IsValid(ent) then return end

        local class = ent:GetClass()
        if class ~= "class C_HL2MPRagdoll" and class ~= "prop_ragdoll" then return end

        local owner = ResolveRagdollOwner(ent)
        if not IsValid(owner) then return end

        if gibbedPlayers[owner] then
            ent.ixPACPendingHide = nil
            ent:SetNoDraw(true)
            HidePlayerPAC3ForGib(owner)
            return
        end

        if not ent.ixPAC3Applied then
            ent.ixPAC3Applied = true
            ent.ixPAC3Owner = owner

            TransferRootsToEntity(owner, ent)

            ent.ixPACPendingHide = nil
            ent:SetNoDraw(false)

            StartRagdollReconcile(ent, owner)

            ent:CallOnRemove("ixRestorePAC3ToPlayer", function(removedEnt)
                RestoreRootsFromEntity(removedEnt.ixPAC3Owner, removedEnt)
            end)
        end
    end

    net.Receive("ixHL1GibHideRagdoll", function()
        local ply = net.ReadEntity()
        if not IsValid(ply) then return end

        gibbedPlayers[ply] = true
        HidePlayerPAC3ForGib(ply)
        StartGibReconcile(ply)

        local rag = nil
        if ply.GetRagdollEntity then
            local ok, r = pcall(ply.GetRagdollEntity, ply)
            if ok and IsValid(r) then rag = r end
        end
        if IsValid(rag) then
            rag:SetNoDraw(true)
        end

        for _, ent in ipairs(ents.FindByClass("prop_ragdoll")) do
            if ResolveRagdollOwner(ent) == ply then
                ent:SetNoDraw(true)
            end
        end

        for _, ent in ipairs(ents.FindByClass("class C_HL2MPRagdoll")) do
            if ResolveRagdollOwner(ent) == ply then
                ent:SetNoDraw(true)
            end
        end
    end)

    hook.Add("OnEntityCreated", "ixHL1GibsClientRagdollCleanup", function(ent)
        if not IsValid(ent) then return end

        local class = ent:GetClass()
        if class == "class C_HL2MPRagdoll" or class == "prop_ragdoll" then
            ent.ixPACPendingHide = true
            ent:SetNoDraw(true)

            timer.Create("ixHL1GibsRagdollPendingHide_" .. ent:EntIndex(), 1, 1, function()
                if IsValid(ent) and ent.ixPACPendingHide then
                    ent.ixPACPendingHide = nil
                    ent:SetNoDraw(false)
                end
            end)

            timer.Simple(0, function()
                HandleRagdollClient(ent)
            end)
        end
    end)

    hook.Add("OnEntityNetVarChanged", "ixHL1GibsRagdollNetVar", function(ent, key, oldVal, newVal)
        if key == "player" and IsValid(ent) and IsValid(newVal) then
            timer.Simple(0, function()
                HandleRagdollClient(ent)
            end)
        end
    end)

    hook.Add("Think", "ixHL1GibsReconcileSweep", function()
        for ply, _ in pairs(gibbedPlayers) do
            if IsValid(ply) then
                HidePlayerPAC3ForGib(ply)
            end
        end
    end)

    gameevent.Listen("player_spawn")
    hook.Add("player_spawn", "ixHL1GibsRestorePAC3OnSpawn", function(data)
        local ply = Player(data.userid)
        if IsValid(ply) and gibbedPlayers[ply] then
            RestorePlayerPAC3AfterGib(ply)
            TransferRootsToEntity(ply, ply)
        end
    end)
end
