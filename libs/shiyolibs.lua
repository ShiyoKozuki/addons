---@diagnostic disable: lowercase-global
local chat = require('chat')
local dats = require('ffxi.dats');
local statusEffect = require('statuseffect')
local zones = require('zones')
local job = require('job')
local mobModel = require('MobModels')

hpTemps = T{ 'Dusty Potion', 'Lucid Potion I', 'Lucid Potion II', 'Lucid Potion III', 'Dusty Elixir', 'Lucid Elixir I', 'Lucid Elixir II', 'Healing Mist', 'Healing Powder', 'Megalixir' }
mpRestoreItems = 
{ 
    'Lucid Ether I', 'Lucid Ether II', 'Lucid Ether III', 'Lucid Elixir I', 'Lucid Elixir II', 'Mana Mist', 'Mana Powder', 'Dusty Elixir', 'Megalixir', 'Hyper Ether', 'Pro-Ether', 'Vile Elixir', 'Vile Elixir +1',
 }
dpsTemps = T{ 'Braver\'s Drink', 'Berserker\'s Tonic', 'Spy\'s Drink', 'Monarch\'s Drink', 'Stalwart\'s Tonic' }
wingTemps = T{ 'Dusty Wing', 'Daedalus Wing', 'Lucid Wings I',  }

skillchainList = {
    'Light',
    'Darkness',
    'Gravitation',
    'Fragmentation',
    'Distortion',
    'Fusion',
    'Compression',
    'Liquefaction',
    'Induration',
    'Reverberation',
    'Transfixion',
    'Scission',
    'Detonation',
    'Impaction',
    'Radiance',
    'Umbra',
}

skillchainElements = {
    Light = { 'Fire', 'Aero', 'Thunder' },
    Darkness = { 'Stone', 'Water', 'Blizzard' },
    Gravitation = { 'Stone' },
    Fragmentation = { 'Aero', 'Thunder' },
    Distortion = { 'Blizzard', 'Water' },
    Fusion = { 'Fire' },
    Compression = {},
    Liquefaction = { 'Fire' },
    Induration = { 'Blizzard' },
    Reverberation = { 'Water' },
    Transfixion = {},
    Scission = { 'Stone' },
    Detonation = { 'Aero' },
    Impaction = { 'Thunder' },
    Radiance = { 'Fire', 'Aero', 'Thunder' },
    Umbra = { 'Stone', 'Water', 'Blizzard' },
}

scMsgData =
{
    [288] = 'Light',
    [289] = 'Darkness',
    [290] = 'Gravitation',
    [291] = 'Fragmentation',
    [292] = 'Distortion',
    [293] = 'Fusion',
    [294] = 'Compression',
    [295] = 'Liquefaction',
    [296] = 'Induration',
    [297] = 'Reverberation',
    [298] = 'Transfixion',
    [299] = 'Scission',
    [300] = 'Detonation',
    [301] = 'Impaction',
    [767] = 'Radiance',
    [768] = 'Umbra',
}

errorMsg =
{
    STUCK = "Help! Im too far away and stuck!",
}

function GetMyIndex()
    return AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0)
end

function GetPet(masterIndex)
    return AshitaCore:GetMemoryManager():GetPetIndex(masterIndex)
end

local function GetShortFlags(entityIndex)
    -- 0x01 - is player
    -- 0x02 - is npc
    -- 0x04 - is party member
    -- 0x08 - is alliance member
    -- 0x10 - is monster
    -- 0x100 - pet
    -- 0x200 - is self (won't show up here since you drop it to 0xFF)
    local fullFlags = AshitaCore:GetMemoryManager():GetEntity():GetSpawnFlags(entityIndex);
    return bit.band(fullFlags, 0x3FF);
end

function GetItemByName(item)
    local itemResource = AshitaCore:GetResourceManager():GetItemByName(item , 0);
    if (itemResource ~= nil) then
        return itemResource.Id
    end
end

function HasItemInEquippableInventory(itemId)
    local containers = {0, 8, 10, 11, 12, 13, 14, 15, 16} -- Containers to iterate through
    for _, containerId in ipairs(containers) do
        for slot = 1, 80 do
            local item = AshitaCore:GetMemoryManager():GetInventory():GetContainerItem(containerId, slot)
            if (item ~= nil) and (item.Id == itemId) then
                return true
            end
        end
    end
    return false
end

function HasItem(itemId)
    for i = 1,80,1 do
        local item = AshitaCore:GetMemoryManager():GetInventory():GetContainerItem(0, i);
        if (item ~= nil) and (item.Id == itemId) then
            return true;
        end
        item = AshitaCore:GetMemoryManager():GetInventory():GetContainerItem(3, i);
        if (item ~= nil) and (item.Id == itemId) then
            return true;
        end
    end
    return false;
end

function HasItemByName(itemName)
    local itemResource = AshitaCore:GetResourceManager():GetItemByName(itemName , 0);
    return HasItem(itemResource.Id) 
end

function TryUseItem(item, target)
    local itemResource = AshitaCore:GetResourceManager():GetItemByName(item , 0);
    if HasItem(itemResource.Id) then
        AshitaCore:GetChatManager():QueueCommand(0, ('/item "%s" %u'):fmt(itemResource.Name[1], AshitaCore:GetMemoryManager():GetEntity():GetServerId(target)));
        mActionTimer = os.time() + (itemResource.CastTime / 4) + 3;
        castFinished = os.time() + (itemResource.CastTime / 4) + 1
        return true;
    end
    return false;
end

function TryUseHealingItem(EntityIndex)
    for _, itemName in pairs(hpTemps) do
        if itemName and HasItemByName(itemName) then
            if TryUseItem(itemName, EntityIndex) then
                return true;
            end
        end
    end
    return false;
end

function TryUseMPRestoreItem(MyIndex, flags)
    local MPP = AshitaCore:GetMemoryManager():GetParty():GetMemberMPPercent(0)

    if flags.AutoEther then
        if (MPP <= 50) then
            for _, itemName in pairs(mpRestoreItems) do
                if itemName and HasItemByName(itemName) then
                    if (CheckIfStand(1)) then
                        return true
                    end

                    if TryUseItem(itemName, MyIndex) then
                        return true
                    end
                end
            end
        end
    end

    return false
end

function TryUseTPRestoreItem(myIndex, settings)
    local tpRestoreItems = 
    {
        'Icarus Wing', 'Dusty Wing', 'Daedalus Wing', 'Lucid Wings I', 'Lucid Wings II'
    }
    local TP = AshitaCore:GetMemoryManager():GetParty():GetMemberTP(0)

    if (TP <= 500) and settings.AutoWing then
        for _, itemName in ipairs(tpRestoreItems) do
            if TryUseItem(itemName, myIndex) then
                return true
            end
        end
    end

    return false
end

function TryUseSelfPoisonItem(MyIndex, flags)
    local poisonItems = { 'Poison Potion', 'El. Pachira Fruit'}
    
    if GetBuffActive(statusEffect.POISON) then return false end

    if flags.PoisonPotion then
        for _, itemName in pairs(poisonItems) do
            if itemName and HasItemByName(itemName) then
                if (CheckIfStand(1)) then
                    return true
                end

                if TryUseItem(itemName, MyIndex) then
                    return true
                end
            end
        end
    end

    return false
end

function GetAbilityRecast(abilityId)
    for i = 0,31,1
    do
        if (AshitaCore:GetMemoryManager():GetRecast():GetAbilityTimerId(i) == abilityId) then
        return AshitaCore:GetMemoryManager():GetRecast():GetAbilityTimer(i);
        end
    end
    return 1;
end

function GetBuffActive(matchBuff)
    local buffs = AshitaCore:GetMemoryManager():GetPlayer():GetBuffs();    
    for _, buff in pairs(buffs) do
        if buff == matchBuff then
        return true;
        end
    end
    return false;
end

function GetAnyBuffActive(buffs)
    for _,buff in pairs(buffs) do
        if (GetBuffActive(buff)) then
        return true;
        end
    end
    return false;
end

function GetTotalSongs()
    local songCount = 0
    local buffs = AshitaCore:GetMemoryManager():GetPlayer():GetBuffs()

    for _, buff in pairs(buffs) do
        if (buff >= statusEffect.PAEON and buff <= statusEffect.CAROL)
            or (buff >= statusEffect.HYMNUS and buff <= statusEffect.NOCTURNE)
        then
            songCount = songCount + 1
        end
    end

    if songCount > 0 then
        -- print(songCount)
    end

    return songCount
end

function GetSongCount(songBuffId)
    if not songBuffId then
        return 0
    end

    local songCount = 0
    local buffs = AshitaCore:GetMemoryManager():GetPlayer():GetBuffs()

    for _, buff in pairs(buffs) do
        if buff == songBuffId then
            songCount = songCount + 1
        end
    end

    return songCount
end

function GetSongCountTarget(songBuffId, targetIndex)
    if not songBuffId then
        return 0
    end

    local songCount = 0
    local buffs = GetBuffsByTargetIndex(targetIndex)

    for _, buff in pairs(buffs) do
        if buff == songBuffId then
            songCount = songCount + 1
        end
    end

    return songCount
end

function GetTotalSongsTarget(targetIndex)
    local songCount = 0
    local targetBuffs = GetBuffsByTargetIndex(targetIndex)

    for _, buff in pairs(targetBuffs) do
        if (buff >= statusEffect.PAEON and buff <= statusEffect.CAROL)
            or (buff >= statusEffect.HYMNUS and buff <= statusEffect.NOCTURNE)
        then
            songCount = songCount + 1
        end
    end

    if songCount > 0 then
        -- print(songCount)
    end

    return songCount
end

local pRealTime = ashita.memory.find('FFXiMain.dll', 0, '8B0D????????8B410C8B49108D04808D04808D04808D04C1C3', 2, 0);
function GetRealTime()
    local ptr = ashita.memory.read_uint32(pRealTime);
    ptr = ashita.memory.read_uint32(ptr);
    return ashita.memory.read_uint32(ptr + 0x0C);
end

local VANA_OFFSET = 0x3C307D70;

function CalculateBuffDuration(value)
    --Get the time since vanadiel epoch
    local offset = GetRealTime() - VANA_OFFSET;

    --Multiply it by 60 to create like terms
    local comparand = offset * 60;

    --Get actual time remaining
    local real_duration = value - comparand;
    
    -- Simulate overflow
    while (real_duration < -2147483648) do
        real_duration = real_duration + 0xFFFFFFFF;
    end
    
    if (real_duration > 0) then
        return real_duration;
    else
        return 0;
    end
end

local partybuffsptr = ashita.memory.find('FFXiMain.dll', 0, 'B93C0000008D7004BF????????F3A5', 9, 0);
partybuffsptr  = ashita.memory.read_uint32(partybuffsptr);

function GetMemberBuffs(memberIndex)
    local party = AshitaCore:GetMemoryManager():GetParty()
    if (memberIndex == AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0)) then
        local buffs = T{};
        local myBuffs = AshitaCore:GetMemoryManager():GetPlayer():GetBuffs();
        for _,buff in pairs(myBuffs) do
            if buff ~= -1 then
                buffs:append(buff);
            end
        end
        return buffs; 
    end

    local memberServerId = AshitaCore:GetMemoryManager():GetParty():GetMemberServerId(memberIndex);
    local memberBuffs = T{};
    if (memberServerId > 0) then
        for memberIndex = 0,4 do
            local memberPtr = partybuffsptr + (0x30 * memberIndex);
            local playerId = ashita.memory.read_uint32(memberPtr);
            if (playerId == memberServerId) then
                for buffIndex = 0,31 do
                    local highBits = ashita.memory.read_uint8(memberPtr + 8 + (math.floor(buffIndex / 4)));
                    local fMod = math.fmod(buffIndex, 4) * 2;
                    highBits = bit.lshift(bit.band(bit.rshift(highBits, fMod), 0x03), 8);
                    local lowBits = ashita.memory.read_uint8(memberPtr + 16 + buffIndex);
                    local buff = highBits + lowBits;
                    if buff ~= 255 then
                        memberBuffs:append(buff);
                    end
                end
            end
        end
    end
    return memberBuffs;
end

function GetSpellNameById(spellId)
    local resMgr = AshitaCore:GetResourceManager();
    local spellName = 'None'
    local res = resMgr:GetSpellById(spellId);

    if res and res.Name[1] then
        spellName = res.Name[1]
    end

    return spellName
end

function HasSpellByName(spell)
    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();
    local hasSpell = false

    for i = 1, 1024 do
        if player:HasSpell(i) then
            local res = resMgr:GetSpellById(i);

            if res and res.Name[1] then
                if spell == res.Name[1] then
                    hasSpell = true
                    break
                end
            end
        end
    end

    return hasSpell
end

function HasCureSpell()
    local cures = {'Cure VI', 'Cure V', 'Cure IV', 'Cure III', 'Cure II', 'Cure'}

    for _, cureSpell in pairs(cures) do
        if CheckJobLevels(cureSpell) then
            return true
        end
    end 

    return false
end

function HasNaSpell()
    local nas = {'Poisona', 'Paralyna', 'Bindna', 'Silena', 'Stona', 'Viruna', 'Cursna' }

    for _, naSpell in pairs(nas) do
        if CheckJobLevels(naSpell) then
            return true
        end
    end 

    return false
end

local function CheckAddendum(resource)
    -- Addendum Spells
    if bit.band(resource.Requirements, 0x04) == 0x04 then
        local buff = (resource.Type == 1) and 401 or 402;
        if (not GetBuffActive(buff)) and (not GetBuffActive(416)) then
            return false;
        end
    end

    -- Kaustra/Embrava
    if bit.band(resource.Requirements, 0x08) == 0x08 then
        if not GetBuffActive(377) then
            return false;
        end
    end

    return true;
end

function IsSpellReady(spell)
    local spellResource = AshitaCore:GetResourceManager():GetSpellByName(spell, 0);

    if not spellResource then
        return false
    end

    if (AshitaCore:GetMemoryManager():GetRecast():GetSpellTimer(spellResource.Index) == 0) then
        return true
    end

    return false
end

function CheckJobLevels(spell)
    local mJob = AshitaCore:GetMemoryManager():GetPlayer():GetMainJob();
    local sJob = AshitaCore:GetMemoryManager():GetPlayer():GetSubJob();
    local mJobLevel = AshitaCore:GetMemoryManager():GetPlayer():GetMainJobLevel();
    local sJobLevel = AshitaCore:GetMemoryManager():GetPlayer():GetSubJobLevel();
    local resource = AshitaCore:GetResourceManager():GetSpellByName(spell, 0);

    if not resource then
        return false
    end

    -- Check if the spell is unlocked via Job Points
    local jobMask = resource.JobPointMask;

    if bit.band(bit.rshift(jobMask, mJob), 1) == 1 then
        local jobPoints = Player.JobPoints[mJob] and Player.JobPoints[mJob].Total or 0

        -- When job point mask is set, the level required changes to number of job points for that job
        if (resource.LevelRequired[mJob + 1] > 0) and (resource.LevelRequired[mJob + 1] <= jobPoints) then
            if HasSpellByName(spell) then
                return true;
            end
            -- print(string.format("Job point total %d", Player.JobPoints[mJob].Total or 0))
        end
    end

    -- Check if the spell is unlocked via normal levels
    if (resource.LevelRequired[mJob + 1] > 0) and (resource.LevelRequired[mJob + 1] <= mJobLevel) then
        if HasSpellByName(spell) then
            if mJob == 20 then
                if CheckAddendum(resource) then
                    return true;
                end
            else
                return true;
            end
        end
    elseif (resource.LevelRequired[sJob + 1] > 0) and (resource.LevelRequired[sJob + 1] <= sJobLevel) then
        if HasSpellByName(spell) then
            if sJob == 20 then
                if CheckAddendum(resource) then
                    return true;
                end
            else
                return true;
            end
        end
    end

    return false
end

Player = {}
Player.JobPoints = T{}

Player.JobPointInit = {}
Player.JobPointInit.Timer = 0
Player.JobPointInit = { Categories = false, Totals = false, Timer = os.clock() + 3 }

function RegisterInjectJobPointsMenu()
    ashita.events.register('packet_out', 'injectJobPointsMenu', function (e)
        if (e.id == 0x61) or (e.id == 0xC0) then
            Player.JobPointInit.Timer = os.clock() + 3;
        end
        
        if (e.id == 0x15) and (os.clock() > Player.JobPointInit.Timer) and (AshitaCore:GetMemoryManager():GetPlayer():GetMainJobLevel() == 99) then
            if (Player.JobPointInit.Totals == false) then
                local packet = { 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00 };
                AshitaCore:GetPacketManager():AddOutgoingPacket(0x61, packet);        
                print('Sending main menu packet to initialize job point totals.');
            end
            if (Player.JobPointInit.Categories == false) then
                local packet = { 0x00, 0x00, 0x00, 0x00 };
                AshitaCore:GetPacketManager():AddOutgoingPacket(0xC0, packet);
                print('Sending job point menu packet to initialize job point categories.');
            end
            Player.JobPointInit.Timer = os.clock() + 15;
        end
    end)
end

function UnRegisterInjectJobPointsMenu()
    ashita.events.unregister('packet_in', 'injectJobPointsMenu');
end

function RegisterJobPointsCheck()
    ashita.events.register('packet_in', 'jp_packet_cb', function(e)
        if e.id == 0x63 then
            local subtype = struct.unpack('B', e.data, 0x04 + 1)

            -- print(string.format('[JP] Received 0x63. Size: %u Subtype: %u', e.size, subtype))

            if subtype == 5 then
                -- print('[JP] Reading Job Point totals...')

                for i = 1, 22 do
                    local total = struct.unpack('H', e.data, 0x0C + 0x04 + (6 * i) + 1)

                    if Player.JobPoints[i] == nil then
                        Player.JobPoints[i] = T{}
                    end

                    Player.JobPoints[i].Total = total

                    -- print(string.format('[JP] Job %u Total: %u', i, total))
                end
            end
            Player.JobPointInit.Totals = true
        elseif e.id == 0x08D then
            -- print(string.format('[JP] Received 0x08D. Size: %u', e.size))

            local jobPointCount = (e.size / 4) - 1

            for i = 1, jobPointCount do
                local offset = i * 4
                local index = ashita.bits.unpack_be(e.data_raw, offset, 0, 5)
                local job = ashita.bits.unpack_be(e.data_raw, offset, 5, 11)
                local count = ashita.bits.unpack_be(e.data_raw, offset + 3, 2, 6)

                -- print(string.format('[JP] Job=%u Category=%u Count=%u', job, index + 1, count))

                if job ~= 0 then
                    if Player.JobPoints[job] == nil then
                        Player.JobPoints[job] = T{}
                    end

                    if Player.JobPoints[job].Categories == nil then
                        Player.JobPoints[job].Categories = T{}
                    end

                    Player.JobPoints[job].Categories[index + 1] = count

                    -- print(string.format('[JP] Stored: Job %u Category %u = %u', job, index + 1, count))
                end
            end
            Player.JobPointInit.Categories = true
        end
    end)
end

function UnregisterJobPointsCheck()
    ashita.events.unregister('packet_in', 'jp_packet_cb');
end

function RegisterRoECheck()
    ashita.events.register('packet_out', 'roe_check', function (e)
        if (e.id == 0x10C) then
            local roe_id = struct.unpack('H', e.data, 0x04+1);
            print("ROE ID: " .. tostring(roe_id))
        end
    end)
end

function GetSpellRange(spell)
    local spellResource = AshitaCore:GetResourceManager():GetSpellByName(spell, 0);

    if not spellResource then
        return 0
    end

    local spellRange = AshitaCore:GetResourceManager():GetSpellRange(spellResource.Index, false)

    return spellRange
end

function IsTargetInSpellRange(spell, target)
    local spellRange = GetSpellRange(spell)

    if spellRange <= 0 or target == 0 then
        return false
    end

    local targetDistance = math.sqrt(AshitaCore:GetMemoryManager():GetEntity():GetDistance(target))

    if not IsEntityRendered(target) or targetDistance > 50 then
        return false
    end

    return targetDistance < (spellRange - 0.2)
end

function IsSpellAoe(spellId)
    local spellResource = AshitaCore:GetResourceManager():GetSpellById(spellId);

    if not spellResource then
        return false
    end

    if spellResource.AreaShapeType > 0 then
        return true
    end

    return false
end

function GetSpellCastTime(spellId)
    local spellResource = AshitaCore:GetResourceManager():GetSpellById(spellId);

    if not spellResource then
        return false
    end

    return spellResource.CastTime
end

function TryCastSpell(spell, target)
    local spellResource = AshitaCore:GetResourceManager():GetSpellByName(spell, 0);

    if not spellResource then
        return false
    end

    if not CheckJobLevels(spell) or not IsTargetInSpellRange(spell, target) then
        return false
    end

    if IsSpellReady(spell) then
        if spell == "Utsusemi: Ichi" then
            CancelUtsu()
        end

        AshitaCore:GetChatManager():QueueCommand(0, ('/ma "%s" %u'):fmt(spellResource.Name[1], AshitaCore:GetMemoryManager():GetEntity():GetServerId(target)));
        mActionTimer = os.time() + (spellResource.CastTime / 4) + 3;
        castFinished = os.time() + (spellResource.CastTime / 4) + 1
        return true;
    end

    return false;
end

local SCH_550_JP_GIFT = false;

function GetStratagemCount()
    for x = 0, 31 do
        local id = AshitaCore:GetMemoryManager():GetRecast():GetAbilityTimerId(x);
        local timer = AshitaCore:GetMemoryManager():GetRecast():GetAbilityTimer(x);
        if (id == 231) then
            -- Determine the players SCH level..
            local player = AshitaCore:GetMemoryManager():GetPlayer();
            local lvl = player:GetSubJobLevel();
            if (player:GetMainJob() == 20) then
                lvl = player:GetMainJobLevel();
            end

            -- Adjust the timer offset by the players level..
            local val = 48;
            if (lvl < 30) then
                val = 240;
            elseif (lvl < 50) then
                val = 120;
            elseif (lvl < 70)then
                val = 80;
            elseif (lvl < 90) then
                val = 60;
            end

            -- Calculate the stratagems amount..
            local stratagems = 0;
            if lvl == 99 and SCH_550_JP_GIFT then
                val = 33;
                stratagems = math.floor((165 - (timer / 60)) / val);
            else
                stratagems = math.floor((240 - (timer / 60)) / val);
            end
            return stratagems;
        end
    end
    return 0;
end

function GetAbilityTarget(ability, myIndex, targetIndex)
    local abilityResource = AshitaCore:GetResourceManager():GetAbilityByName(ability, 0);
    if not abilityResource then
        return false
    end

    if bit.band(abilityResource.Targets, 0x20) == 0x20 then
        return targetIndex
    end

    return myIndex
end

function HasJobAbility(ability)
    local abilityResource = AshitaCore:GetResourceManager():GetAbilityByName(ability, 0);
    if not abilityResource then 
        return false
    end

    if not AshitaCore:GetMemoryManager():GetPlayer():HasAbility(abilityResource.Id) then
        return false;
    end

    return true
end

function CanUseAbility(ability)
    local abilityResource = AshitaCore:GetResourceManager():GetAbilityByName(ability, 0);
    if not abilityResource then
        return false
    end

    if not AshitaCore:GetMemoryManager():GetPlayer():HasAbility(abilityResource.Id) then
        return false;
    end

    if GetBuffActive(16) then -- Amnesia
        return false
    end

    local playerTp = AshitaCore:GetMemoryManager():GetParty():GetMemberTP(0)

    if playerTp < abilityResource.TPCost then
        return false
    end

    if (abilityResource.RecastTimerId == 231) then
        if (GetStratagemCount() == 0) then
            return false;
        end
    elseif GetAbilityRecast(abilityResource.RecastTimerId) ~= 0 then
        return false;
    end

    return true
end

function IsJaEnabled(ability, flags)
    return flags.jobAbilities[ability]
end

function TryUseAbility(ability, target)
    local abilityResource = AshitaCore:GetResourceManager():GetAbilityByName(ability, 0);

    if CanUseAbility(ability) then
        AshitaCore:GetChatManager():QueueCommand(0, ('/ja "%s" %u'):fmt(abilityResource.Name[1], AshitaCore:GetMemoryManager():GetEntity():GetServerId(target)));
        return true
    end

    return false
end

function IsAbiityReady(ability)
    local abilityResource = AshitaCore:GetResourceManager():GetAbilityByName(ability, 0);
    if not AshitaCore:GetMemoryManager():GetPlayer():HasAbility(abilityResource.Id) then
        return false;
    end
    if GetBuffActive(16) then -- Amnesia
        return false
    end

    if (abilityResource.RecastTimerId == 231) then
        if (GetStratagemCount() == 0) then
            return false;
        end
    elseif GetAbilityRecast(abilityResource.RecastTimerId) ~= 0 then
        return false;
    end
    return true;
end

function CancelBuff(buffId)
    if GetBuffActive(buffId) then
        local packet = { 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00 };
        packet[5] = buffId % 256;
        packet[6] = math.floor(buffId / 256);
        AshitaCore:GetPacketManager():AddOutgoingPacket(0xF1, packet);
    end
end

function CancelUtsu()
    local buffs = AshitaCore:GetMemoryManager():GetPlayer():GetBuffs();
    for _,buff in pairs(buffs) do
      if (buff == 66) then
        CancelBuff(66);
      elseif (buff == 444) then
        CancelBuff(444);
      elseif (buff == 445) then
        CancelBuff(445);
      elseif (buff == 446) then
        CancelBuff(446);
      end
    end
end

function CheckIfStand(mp)
    local MyIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0);
    local myStatus = AshitaCore:GetMemoryManager():GetEntity():GetStatus(MyIndex);
    local myMp = AshitaCore:GetMemoryManager():GetParty():GetMemberMPPercent(0);
    if (myStatus == 33 and myMp >= mp) then
        AshitaCore:GetChatManager():QueueCommand(1, '/heal');
        return true;
    end
    return false;
end

function GetMemberHpByName(name)
    for i = 0,5,1 do
        local memberIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(i);
        if (memberIndex ~= 0) then
        if (AshitaCore:GetMemoryManager():GetParty():GetMemberName(i) == name) then
            return AshitaCore:GetMemoryManager():GetParty():GetMemberHPPercent(i);
        end
        end
    end
    return 0;
end

function GetMemberHppByName(name)
    for i = 0,5,1
    do
        local memberIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(i);
        if (memberIndex ~= 0) then
            if (AshitaCore:GetMemoryManager():GetParty():GetMemberName(i) == name) then
                return AshitaCore:GetMemoryManager():GetParty():GetMemberHPPercent(i);
            end
        end
    end
    return 0;
end

function GetMemberMpByName(name)
    for i = 0,5,1
    do
        local memberIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(i);
        if (memberIndex ~= 0) then
        if (AshitaCore:GetMemoryManager():GetParty():GetMemberName(i) == name) then
            return AshitaCore:GetMemoryManager():GetParty():GetMemberMPPercent(i);
        end
        end
    end
    return 0;
end

function GetMemberTP(name)
    for i = 0,5,1
    do
        local memberIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(i);
        if (memberIndex ~= 0) then
        if (AshitaCore:GetMemoryManager():GetParty():GetMemberName(i) == name) then
            return AshitaCore:GetMemoryManager():GetParty():GetMemberTP(i)
        end
        end
    end
    return 0;
end

-- Get player index by name
function GetPlayerIndex(name, testIndex)
    local ppEntity = AshitaCore:GetMemoryManager():GetEntity();
    local ppParty = AshitaCore:GetMemoryManager():GetParty();

    --Check stored index first so you don't have to keep searching..
    if testIndex then
        local renderBytes = ppEntity:GetRenderFlags0(testIndex);
        if (bit.band(renderBytes, 0x200) ~= 0) and (bit.band(renderBytes, 0x4000) == 0) then
            if ppEntity:GetName(testIndex) == name then
                return testIndex;
            end
        end
    end

    local myZone = ppParty:GetMemberZone(0);

    --Check party first since it's less calculation..
    for i = 0,5 do
        if ppParty:GetMemberName(i) == name then
            if ppParty:GetMemberZone(i) == myZone then
                local index = ppParty:GetMemberTargetIndex(i);
                local renderBytes = ppEntity:GetRenderFlags0(index);
                if (bit.band(renderBytes, 0x200) ~= 0) and (bit.band(renderBytes, 0x4000) == 0) then
                    return index;
                else
                    return 0;
                end        
            else
                return 0;
            end
        end
    end

    --Check entity array..
    for i = 0x400,0x700 do
        local renderBytes = ppEntity:GetRenderFlags0(i);
        if (bit.band(renderBytes, 0x200) ~= 0) and (bit.band(renderBytes, 0x4000) == 0) then
            if ppEntity:GetName(i) == name then
                return i;
            end
        end
    end

    return 0;
end

function GetPartyMemberIndex(partyIndex)
    local ppParty = AshitaCore:GetMemoryManager():GetParty();
    local myZone = ppParty:GetMemberZone(0);
    if ppParty:GetMemberZone(partyIndex) == myZone then
        local index = ppParty:GetMemberTargetIndex(partyIndex);
        local renderBytes = AshitaCore:GetMemoryManager():GetEntity():GetRenderFlags0(index);
        if (bit.band(renderBytes, 0x200) ~= 0) and (bit.band(renderBytes, 0x4000) == 0) then
            return index;
        end
    end
    return 0;
end

function GetJobByTargetIndex(index)
    local partyMgr = AshitaCore:GetMemoryManager():GetParty();
    for i = 0,17 do
        if (partyMgr:GetMemberTargetIndex(i) == index) then
            return partyMgr:GetMemberMainJob(i)
        end
    end
    return nil
end

local idMap = T{};
function GetNameFromId(id)
    local name = idMap[id];
    if name then
        return name;
    end
    
    local entMgr = AshitaCore:GetMemoryManager():GetEntity();
    
    --Check entity array..
    for i = 0x400,0x700 do
        if entMgr:GetServerId(i) == id then
            local name = entMgr:GetName(i);
            idMap[id] = name;
            return name;
        end
    end
end

function TryKeepUpSSBlink(blinkToggle, ssToggle)
    local MyIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0);
    if not GetBuffActive(statusEffect.BLINK) then
        if blinkToggle then
            if CheckJobLevels('Blink') then
                if (CheckIfStand(100)) then
                    return;
                end
                if (TryCastSpell('Blink', MyIndex)) then
                    return;
                end
            end
        end
    end
    if not GetBuffActive(statusEffect.STONESKIN) then
        if ssToggle then
            if CheckJobLevels('Stoneskin') then
                if (CheckIfStand(100)) then
                    return;
                end
                if (TryCastSpell('Stoneskin', MyIndex)) then
                    return;
                end
            end
        end
    end
end

function GetBuffsByPartyIndex(partyIndex)
    if (partyIndex == 0) then
        local buffs = T{};
        local myBuffs = AshitaCore:GetMemoryManager():GetPlayer():GetBuffs();
        for _,buff in pairs(myBuffs) do
            if buff ~= -1 then
                buffs:append(buff);
            end
        end
        return buffs; 
    end

    if (partyIndex < 0) or (partyIndex > 5) then
        return T{};
    end

    local party = AshitaCore:GetMemoryManager():GetParty()
    local memberId = AshitaCore:GetMemoryManager():GetEntity():GetServerId(partyIndex);
    if (memberId == 0) then
        return T{};
    end

    for i = 0,4,1 do
        if (party:GetStatusIconsServerId(i) == memberId) then
            local icons_lo = party:GetStatusIcons(i);
            local icons_hi = party:GetStatusIconsBitMask(i);
            local buffs = T{};

            for j = 0,31,1 do
                local high_bits;
                if j < 16 then
                    high_bits = bit.lshift(bit.band(bit.rshift(icons_hi, 2 * j), 3), 8);
                else
                    local buffer = math.floor(icons_hi / 0xFFFFFFFF);
                    high_bits = bit.lshift(bit.band(bit.rshift(buffer, 2 * (j - 16)), 3), 8);
                end
                local buffId = icons_lo[j+1] + high_bits;
                if (buffId ~= 255) then
                    buffs[#buffs + 1] = buffId;
                end
            end

            return buffs;
        end
    end

    return T{};
end

lastEnemyIndex = 0

function TryClearTargetVars(EnemyIndex)
    if EnemyIndex and EnemyIndex ~= 0 and IsMonster(EnemyIndex) then
        if EnemyIndex ~= lastEnemyIndex then
            lastEnemyIndex = EnemyIndex
            return true
        end
    end

    -- If target is no longer rendered or dead, clear variables
    if not IsEntityRendered(EnemyIndex) or AshitaCore:GetMemoryManager():GetEntity():GetHPPercent(EnemyIndex) == 0 then
        return true
    end

    return false
end

function HasBarEleSpell(flags)
	if GetAnyBuffActive({statusEffect.BARFIRE, statusEffect.BARBLIZZARD, statusEffect.BARAERO, statusEffect.BARSTONE, statusEffect.BARTHUNDER, statusEffect.BARWATER}) then
		return true
	end
	if not CheckJobLevels(flags.bar_ele_active) then
		return true
	end

	return false
end

function HasBarStatusSpell(flags)
	if GetAnyBuffActive({statusEffect.BARSLEEP, statusEffect.BARPOISON, statusEffect.BARPARALYZE, statusEffect.BARBLIND, statusEffect.BARSILENCE, statusEffect.BARPETRIFY, statusEffect.BARVIRUS, statusEffect.BARAMNESIA}) then
		return true
	end
	if not CheckJobLevels(flags.bar_status_active) then
		return true
	end

	return false
end

function HasEnspell(flags)
	if GetAnyBuffActive({statusEffect.ENFIRE, statusEffect.ENBLIZZARD, statusEffect.ENAERO, statusEffect.ENSTONE, statusEffect.ENTHUNDER, statusEffect.ENWATER}) then
		return true
	end
	if not CheckJobLevels(flags.enspell_active) then
		return true
	end

	return false
end

function HasGainSpell(flags)
	if GetAnyBuffActive({statusEffect.STR_BOOST_II, statusEffect.DEX_BOOST_II, statusEffect.VIT_BOOST_II, statusEffect.AGI_BOOST_II, statusEffect.INT_BOOST_II, statusEffect.MND_BOOST_II, statusEffect.CHR_BOOST_II}) then
		return true
	end
	if not CheckJobLevels(flags.gain_active) then
		return true
	end

	return false
end

function HasBoostSpell(flags)
	if GetAnyBuffActive({statusEffect.STR_BOOST_II, statusEffect.DEX_BOOST_II, statusEffect.VIT_BOOST_II, statusEffect.AGI_BOOST_II, statusEffect.INT_BOOST_II, statusEffect.MND_BOOST_II, statusEffect.CHR_BOOST_II}) then
		return true
	end
	if not CheckJobLevels(flags.boost_active) then
		return true
	end

	return false
end

function HasHasteEffect()
	if GetAnyBuffActive({statusEffect.HASTE, statusEffect.SLOW}) then
		return true
	end

    return false
end

function HasStormSpell()
    for storm = statusEffect.FIRESTORM, statusEffect.VOIDSTORM, 1 do
        if GetBuffActive(storm) then
            return true
        end
    end

    for storm = statusEffect.FIRESTORM_II, statusEffect.VOIDSTORM_II, 1 do
        if GetBuffActive(storm) then
            return true
        end
    end

    return false
end

function TargetHasStormSpell(Target, playerName)
    if IsDead(playerName) then
        return false
    end

    local targetBuffs = GetBuffsByTargetIndex(Target)

    for storm = statusEffect.FIRESTORM, statusEffect.VOIDSTORM, 1 do
        if targetBuffs:contains(storm) then
            return true
        end
    end

    for storm = statusEffect.FIRESTORM_II, statusEffect.VOIDSTORM_II, 1 do
        if targetBuffs:contains(storm) then
            return true
        end
    end

    return false
end

function TryUseStatusCureItem(statusCures)
    local consumableEffects = {
        Poison = {
            statusEffect.POISON,
            { 'Antidote', 'Remedy', 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1' },
        },

        Paralysis = {
            statusEffect.PARALYSIS,
            { 'Remedy', 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1' },
        },

        Blindness = {
            statusEffect.BLINDNESS,
            { 'Eye Drops', 'Remedy', 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1' },
        },

        Silence = {
            statusEffect.SILENCE,
            { 'Echo Drops', 'Remedy', 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1' },
        },

        Curse = {
            statusEffect.CURSE_I,
            { 'Holy Water', 'Remedy', 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1' },
        },

        Doom = {
            statusEffect.DOOM,
            { 'Holy Water', 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1' },
        },

        Disease = {
            statusEffect.DISEASE,
            { 'Remedy', 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1' },
        },

        MaxHPDown = {
            statusEffect.MAX_HP_DOWN,
            { 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1', 'Panacea' },
        },

        MaxMPDown = {
            statusEffect.MAX_MP_DOWN,
            { 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1', 'Panacea' },
        },

        MaxTPDown = {
            statusEffect.MAX_TP_DOWN,
            { 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1', 'Panacea' },
        },

        Elegy = {
            statusEffect.ELEGY,
            { 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1', 'Panacea' },
        },

        Slow = {
            statusEffect.SLOW,
            { 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1', 'Panacea' },
        },

        Weight = {
            statusEffect.WEIGHT,
            { 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1', 'Panacea' },
        },

        Bind = {
            statusEffect.BIND,
            { 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1', 'Panacea' },
        },

        AttackDown = {
            statusEffect.ATTACK_DOWN,
            { 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1', 'Panacea' },
        },

        DefenseDown = {
            statusEffect.DEFENSE_DOWN,
            { 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1', 'Panacea' },
        },

        AccuracyDown = {
            statusEffect.ACCURACY_DOWN,
            { 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1', 'Panacea' },
        },

        MagicDefDown = {
            statusEffect.MAGIC_DEF_DOWN,
            { 'Vicar\'s Drink', 'Cleric\'s Drink', 'Catholicon', 'Catholicon +1', 'Panacea' },
        },
    }

    local MyIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0)

    for effectName, cure in pairs(consumableEffects) do
        local effectId = cure[1]
        local items = cure[2]

        -- Is this status enabled in the UI?
        if statusCures[effectName] then
            -- Do we actually have the status?
            if GetBuffActive(effectId) then
                -- Try each item in order
                for _, itemName in ipairs(items) do
                    if itemName and HasItemByName(itemName) then
                        if CheckIfStand(50) then
                            return true
                        end
                        
                        if TryUseItem(itemName, MyIndex) then
                            return true
                        end
                    end
                end
            end
        end
    end

    return false
end

function HasStatusEffectByTargetIndex(target, effect)
    local buffs = GetBuffsByTargetIndex(target)
    if buffs:contains(effect) then
        return true
    end
    return false
end

local log_path = ("%slogs/prints/debug_%s.txt"):fmt(AshitaCore:GetInstallPath(), addon.name)
printTimers = {}
function Printf(text, identifier, cooldown, ...)
    local timer = printTimers[identifier] or 0
    local output = string.format(text, ...)
    local log_file = io.open(log_path, 'a')

    if os.clock() >= timer then
        print(output)
        printTimers[identifier] = os.clock() + (cooldown or 3)
    end

    if log_file then
        local time = os.date('*t');
        local timestamp = ('[%02d:%02d:%02d] '):format(time.hour, time.min, time.sec);
        log_file:write(timestamp .. output .. '\n')
        log_file:close()
    end
end

function SendPartyMessage(targetIndex, msg, timer)
    if (os.time() > mChatTimer) and (IsInVisionRange(targetIndex)) then
        AshitaCore:GetChatManager():QueueCommand(0, ('/p ' .. msg))
        mChatTimer = os.time() + timer;
    end
end

function TooFarAwayMsg(targetIndex, msgName, timer)
    if (os.time() > mChatTimer) and (IsInVisionRange(targetIndex)) then
        local TargetName = AshitaCore:GetMemoryManager():GetEntity():GetName(targetIndex)

        if TargetName then
            AshitaCore:GetChatManager():QueueCommand(0, ('/p %s is too far away to ' .. msgName .. '!'):fmt(TargetName))
            mChatTimer = os.time() + timer;
        end
    end
end

function TryCastUtsusemi(myIndex)
    if GetBuffActive(66) then
        if CheckJobLevels('Utsusemi: Ichi') and TryCastSpell('Utsusemi: Ichi', myIndex) then
            return true
        elseif CheckJobLevels('Utsusemi: Ni') and TryCastSpell('Utsusemi: Ni', myIndex) then
            return true
        end
    end

    if not GetAnyBuffActive({66, 444, 445, 446}) then
        if CheckJobLevels('Utsusemi: San') and TryCastSpell('Utsusemi: San', myIndex) then
            return true
        elseif CheckJobLevels('Utsusemi: Ni') and TryCastSpell('Utsusemi: Ni', myIndex) then
            return true
        elseif CheckJobLevels('Utsusemi: Ichi') and TryCastSpell('Utsusemi: Ichi', myIndex) then
            return true
        end
    end

    return false
end

function TryControlCharmedPlayers()
    local ccSpellList =
    {
        'Horde Lullaby II', 'Horde Lullaby', 'Foe Lullaby II', 'Foe Lullaby', 'Repose', 'Sleepga II', 'Sleepga', 'Sleep II', 'Sleep', 'Breakga', 'Break'
    }
    for i = 1, 4 do
        local targetIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(i);

        if targetIndex > 0
            and IsCharmed(targetIndex)
            and not IsAsleep(targetIndex)
            and not IsPetrified(targetIndex)
        then
            for _, spell in ipairs(ccSpellList) do
                if CheckJobLevels(spell) and TryCastSpell(spell, targetIndex) then
                    return true
                end
            end
        end
    end

    return false
end

local naList = {
    { statusEffect.PETRIFICATION, 'Stona'},
    { statusEffect.DEFENSE_DOWN, 'Erase'},
    { statusEffect.MAGIC_DEF_DOWN, 'Erase'},
    { statusEffect.MAX_HP_DOWN, 'Erase'},
    { statusEffect.MAX_MP_DOWN, 'Erase'},
    { statusEffect.MAX_TP_DOWN, 'Erase'},
    { statusEffect.SLOW, 'Erase'},
    { statusEffect.ELEGY, 'Erase'},
    { statusEffect.PARALYSIS, 'Paralyna'},
    { statusEffect.SILENCE, 'Silena'},
    { statusEffect.CURSE_I, 'Cursna'},
    { statusEffect.DOOM, 'Cursna'},
    { statusEffect.BLINDNESS, 'Blindna'},
    { statusEffect.POISON, 'Poisona'},
    { statusEffect.VIRUS, 'Viruna'},
    { statusEffect.PLAGUE, 'Viruna'},
    { statusEffect.BIO, 'Erase'},
    { statusEffect.WEIGHT, 'Erase'},
    { statusEffect.ATTACK_DOWN, 'Erase'},
    { statusEffect.SLEEP_I, 'Cure'},
    { statusEffect.SLEEP_II, 'Cure'},
    { statusEffect.LULLABY, 'Cure'},
    { statusEffect.ACCURACY_DOWN, 'Erase'},
    { statusEffect.MAGIC_EVASION_DOWN, 'Erase'},
    { statusEffect.REQUIEM, 'Erase'},
}

function TryCastNa(assistName)
    for i = 0, 5 do
		local targetIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(i);
		if (targetIndex ~= 0) and not IsCharmed(targetIndex) then
			local playerName = AshitaCore:GetMemoryManager():GetParty():GetMemberName(i)
			if not assistName or playerName ~= assistName then
                local spell = ''
                -- Use -na spell for corresponding status effect
                for v,effect in pairs(naList) do
                    if HasStatusEffectByTargetIndex(targetIndex,effect[1]) then
                        spell = effect[2]

                        if CheckJobLevels(spell) then
                            if not IsTargetInSpellRange(spell, targetIndex) then
                                if HasNaSpell() then
                                    TooFarAwayMsg(targetIndex, spell, 15)
                                end
                            else
                                if (CheckIfStand(50)) then
                                    return true
                                end

                                local myIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0)

                                if not IsParalyzed() and TryUseAbility('Divine Caress', myIndex) then
                                    return true
                                end

                                if TryCastSpell(spell, targetIndex) then
                                    return true
                                end
                            end
                        end
                    end
                end
			end
		end
	end

    return false
end

function TryCastNaTank(tankName)
    local assistIndex = GetPlayerIndex(tankName)
    -- Use -na spell for corresponding status effect
	local spell = ''
    for i,effect in pairs(naList) do
        if (assistIndex ~= 0) and not IsCharmed(assistIndex) then
            if HasStatusEffectByTargetIndex(assistIndex,effect[1]) then
                spell = effect[2]

                if CheckJobLevels(spell) then
                    if not IsTargetInSpellRange(spell, assistIndex) then
                        if HasNaSpell() then
                            TooFarAwayMsg(assistIndex, spell, 15)
                        end
                    else
                        if (CheckIfStand(50)) then
                            return true
                        end

                        local myIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0)

                        if not IsParalyzed() and TryUseAbility('Divine Caress', myIndex) then
                            return true
                        end

                        if TryCastSpell(spell, assistIndex) then
                            return true
                        end
                    end
                end
            end
        end
    end

	return false
end

function GetBestMBSpell(skillchain, flags, ui)
    local elementSettings = {
        Stone = 'stone_active',
        Water = 'water_active',
        Aero = 'aero_active',
        Fire = 'fire_active',
        Blizzard = 'blizzard_active',
        Thunder = 'thunder_active',
    }

    local elements = skillchainElements[skillchain]

    if elements then
        for _, element in ipairs(elements) do
            local setting = elementSettings[element]

            if setting then
                local spellList = ui[setting]
                local selectedSpell = flags[setting]

                if spellList and selectedSpell then
                    local selectedIndex

                    for i, spell in ipairs(spellList) do
                        if spell == selectedSpell then
                            selectedIndex = i
                            break
                        end
                    end

                    if selectedIndex then
                        for i = selectedIndex, 1, -1 do
                            local spell = spellList[i]

                            if spell and spell ~= 'None' and IsSpellReady(spell) then
                                return spell
                            end
                        end
                    end
                end
            end
        end
    end

    return 'None'
end

function TryMagicBurst(EnemyIndex, data, flags, ui)
    if not data then
        return false
    end

    if data.mbEnabled and (os.time() >= data.mbWindowOpen) and (os.time() <= data.mbWindowClosed) then
        local mbSpell = GetBestMBSpell(data.skillchain, flags, ui)

        if not mbSpell or mbSpell == 'None' then
            return false
        end

        if TryCastSpell(mbSpell, EnemyIndex) then
            return true
        end
    end

    return false
end

function TryConvert(myIndex, hpp, mpp, currentlyHealing)
    if (mpp < 15) and not HasDot() and not currentlyHealing then
        if GetAbilityRecast(49) == 0 then
            if hpp > 50 then
                if TryUseAbility('Convert', myIndex) then
                    return true
                end
            end
        end
    end

    return false
end

function GetTargetValue(index)
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    if ent:GetRawEntity(index) == nil then
      return 0;
    end
    local renderflags = ent:GetRenderFlags0(index);
    if bit.band(renderflags, 0x200) ~= 0x200 or bit.band(renderflags, 0x4000) ~= 0 then
      return 0;
    end
    local value = 1;
    if ent:GetStatus(index) == 1 then
      value = value + 20;
    end
    local nameValue = mobValues[ent:GetName(index)];
    if nameValue == nil then
      nameValue = 0;
    end
value = value + nameValue;
   local distance = GetDistanceToIndex(index);
   if (distance > 20.5) then
    return 0;
   else
    value = value + ((40 - distance) * 1);
   end
    return value;
end

function IsEntityRendered(index)
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    local renderflags = ent:GetRenderFlags0(index)

    return bit.band(renderflags, 0x200) == 0x200
        and bit.band(renderflags, 0x4000) == 0
end

function ValidateEntity(index, checkEngaged)
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    if ent:GetRawEntity(index) == nil then
        return false;
    end
    
    if not IsEntityRendered(index) then
        return false;
    end
    
    -- Make sure target is engaged
    if checkEngaged then
        if ent:GetStatus(index) ~= 1 then
            return false;
        end
    end

    --Cheaper to use the squared value already in memory(20 yalms squared = 400.  adjust if needed.)
    if ent:GetDistance(index) > 400.0 then
        return false;
    end

    return true;
end

function GetNumberOfEntities()
    local count = 0;
    for i = 1,1023,1 do
        if ValidateEntity(i) then
            count = count + 1;
        end
    end
    return count;
end

function GetAdditonalEntities(entityIndex)
    for i = 1,1023,1 do
        if ValidateEntity(i) and (entityIndex ~= i) then
            return i
        end
    end
    return false
end

mobValues = {
    ['Greater Colibri'] = 8,
    ['Wivre'] = 4,
}

local function GetTargetValue(index)
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    if ent:GetRawEntity(index) == nil then
        return 0;
    end
    local renderflags = ent:GetRenderFlags0(index);
    if bit.band(renderflags, 0x200) ~= 0x200 or bit.band(renderflags, 0x4000) ~= 0 then
        return 0;
    end
    local value = 1;
    if ent:GetStatus(index) == 1 then
        value = value + 20;
    end
    local nameValue = mobValues[ent:GetName(index)];
    if nameValue == nil then
        nameValue = 0;
    end
    value = value + nameValue;
    local distance = GetDistanceToIndex(index);
    if distance > 40 then
        return 0;
    else
        value = value + ((40 - distance) * 1);
    end
    return value;
  end

function FindEntity()
    local BestEntity = {
      index = 0;
      value = 0;
    };
    for i = 1,1023,1 do
        local value = GetTargetValue(i);
        if value > BestEntity.value then
            BestEntity.value = value;
            BestEntity.index = i;
            return BestEntity.index;
        end
    end
end

function GetModelID(entityIndex)
    local modelId = AshitaCore:GetMemoryManager():GetEntity():GetLookHair(entityIndex) 
    return modelId
end

function GetMobEcoSystem(modelId)
    return mobModel[modelId] or 'None'
end

local thTable = {};

function GetTHLevel(entityIndex)
    local val = thTable[entityIndex];
    if val == nil then
        return 0
    end
    return val
end

local printBuffsCustomPacketTimer = os.time()
function PrintBuffs(entityIndex)
    local buffs = GetEntitiesBuffs(entityIndex)

    if next(buffs) == nil then
        -- print("No buffs found for this entity.")
        return
    end

    if (os.time() > printBuffsCustomPacketTimer) then
        for index, buff in ipairs(buffs) do
            print(string.format("Buff #%d - Id: %u, Power: %u, Expiration: %.2f seconds", 
                index, buff.Id, buff.Power, buff.Expiration - os.clock()))
                printBuffsCustomPacketTimer = os.time() + 10
        end
    end
end

buffTable = {};
function GetEntitiesBuffs(entityIndex)
    local buffs = buffTable[entityIndex];
    if buffs == nil then
        return T{};  -- Return an empty table if no buffs are found
    end
    return buffs;
end

-- Accepts a single buffId or a table of buffIds
function GetEntitiesBuffsById(entityIndex, buffIds)
    local buffs = GetEntitiesBuffs(entityIndex)
    if not buffs then
        return false
    end

    -- Normalize to table
    if type(buffIds) ~= 'table' then
        buffIds = { buffIds }
    end

    for _, buff in ipairs(buffs) do
        for _, id in ipairs(buffIds) do
            if buff.Id == id then
                return true
            end
        end
    end

    return false
end

function HandleStatusEffectsPacket(e)
    -- Parse Subtype
    local subType = struct.unpack('L', e.data, 0x04 + 1) -- Subtype
    if subType ~= 1 then
        --print("Unexpected Subtype:", subType)
        return
    end

    -- Parse Entity Information
    local mobId = struct.unpack('L', e.data, 0x08 + 1)    -- Entity ID (uint32)
    local mobIndex = struct.unpack('H', e.data, 0x0C + 1) -- Entity targid (uint16)
    local thLevel = struct.unpack('H', e.data, 0x0E + 1)  -- Treasure Hunter Level (uint16)

    -- Store TH Level
    thTable[mobIndex] = thLevel
    --print(string.format("Mob ID: %d, Mob Index: %d, TH Level: %d", mobId, mobIndex, thLevel))

    -- Parse Status Effects
    local offset = 0x10 -- Start of status effects
    local buffs = {}

    while offset + 8 <= e.size do
        local statusId = struct.unpack('H', e.data, offset + 1)         -- Status ID (uint16)
        local power = struct.unpack('H', e.data, offset + 3)            -- Power (uint16)
        local remainingTimeMs = struct.unpack('L', e.data, offset + 5)  -- Remaining Time (uint32)
        local expiration = os.clock() + (remainingTimeMs / 1000)        -- Convert to seconds
        
        -- Add the parsed buff to the list
        table.insert(buffs, {
            Id = statusId,
            Power = power,
            Expiration = expiration
        })

        -- Print debug information
        --print(string.format("Buff ID: %d, Power: %d, Remaining Time (s): %.2f", statusId, power, remainingTimeMs / 1000))

        -- Move to the next buff (8 bytes per entry)
        offset = offset + 8
    end

    -- Store Buffs
    buffTable[mobIndex] = buffs
    --print(string.format("Stored %d buffs for mob index %d", #buffs, mobIndex))
end

local trustProgression = {
    melee = 0,
    ranged = 0,
    tank = 0,
    caster = 0,
    healer = 0,
    support = 0
}

openTrustProgressionUI = false
function HandleTrustProgressionPacket(e)
    local zone = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0);

    trustProgression.melee = struct.unpack('!L', e.data, 0x08)
    trustProgression.ranged = struct.unpack('!L', e.data, 0x0C)
    trustProgression.tank = struct.unpack('!L', e.data, 0x10)
    trustProgression.caster = struct.unpack('!L', e.data, 0x14)
    trustProgression.healer = struct.unpack('!L', e.data, 0x18)
    trustProgression.support = struct.unpack('!L', e.data, 0x1C)

    if (zone == 244) then -- Upper Jeuno
        openTrustProgressionUI = true
    end

    -- print(string.format('Melee: %d', trustProgression.melee))
    -- print(string.format('Ranged: %d', trustProgression.ranged))
    -- print(string.format('Tank: %d', trustProgression.tank))
    -- print(string.format('Caster: %d', trustProgression.caster))
    -- print(string.format('Healer: %d', trustProgression.healer))
    -- print(string.format('Support: %d', trustProgression.support))
    -- print("Incoming trust progression packet - edit HandleTrustProgressionPacket in shiyolibs to remove this message!")

    -- Block the packet as it's not used by the client.
    e.blocked = true
end

function HandleAnotherNewPacket(e)
end

local packetHandlers = { -- Should be global? (remove local)
    [1] = HandleStatusEffectsPacket,
    [2] = HandleTrustProgressionPacket,
    [3] = HandleAnotherNewPacket,
};

ashita.events.register('packet_in', 'custom_packet_cb', function(e)
    if (e.id == 0xFF) then
        local subType = struct.unpack('L', e.data, 0x04+1);
        local handler = packetHandlers[subType];
        if type(handler) == 'function' then
            handler(e);
        end
        e.blocked = true;
    end
end);

-- For Flags
-- local offset = 0x0C;
-- local buffs = T{};
-- while (offset < e.size) do
--     buffs:append({
--         Id = struct.unpack('H', e.data, offset+1),
--         Power = struct.unpack('H', e.data, offset+3),
--         Expiration = os.clock() + (struct.unpack('L', e.data, offset+5) / 1000),
--         Flags = struct.unpack('L', e.data, offset+9),
--     });
--     offset = offset + 12;
-- end

function GetTrustProgressionData()
    return trustProgression
end

function GetWeaponStyle()
    local twoHandedSkills = T{ 4, 6, 7, 8, 10, 12 };
    local oneHandedSkills = T{ 2, 3, 5, 9, 11 };
    local equip = gData.GetEquipment()
    local mainHandSkill = 0;
    if equip.Main and equip.Main.Resource then
        mainHandSkill = equip.Main.Resource.Skill;
    end
    if mainHandSkill == 1 then
        return 'H2H';
    elseif twoHandedSkills:contains(mainHandSkill) then
        return '2H';
    elseif oneHandedSkills:contains(mainHandSkill) then
        local offHandSkill = 0;
        if equip.Sub and equip.Sub.Resource then
            offHandSkill = equip.Sub.Resource.Skill;
        end
        if oneHandedSkills:contains(offHandSkill) then
            return 'DW'
        else
            return 'SHIELD'
        end
    else
        return 'Unknown';
    end
end

function GetWeaponType()
    local equip = gData.GetEquipment()
    local mainHandSkill = 0;
    if equip.Main and equip.Main.Resource then
        mainHandSkill = equip.Main.Resource.Skill;
    end
    local skills = T{
        {2, 'DAGGER'},
        {3, 'SWORD'},
        {4, 'GREAT SWORD'},
        {5, 'AXE'},
        {6, 'GREAT AXE'},
        {7, 'SCYTHE'},
        {8, 'POLEARM'},
        {9, 'KATANA'},
        {10, 'GREAT KATANA'},
        {11, 'CLUB'},
        {12, 'STAFF'},
    }
    for _, combatSkills in pairs (skills) do
        if (mainHandSkill == combatSkills[1]) then
            return combatSkills[2]
        end
    end
end

function GetRangedWeaponType()
    local skills = T{
        [25] = 'ARCHERY',
        [26] = 'MARKSMANSHIP',
        [27] = 'THROWING'
    };
    local equip = gData.GetEquipment()
    if equip.Range and equip.Range.Resource then
        return skills[equip.Range.Resource.Skill];
    end
end

-- Daytime: 6:00 - 18:00
-- Nighttime: 18:00 - 6:00
-- Dusk to Dawn: 17:00 - 7:00
function IsDayTime()
    local environment = gData.GetEnvironment()
    if (environment.Time >= 6) or (environment.Time <= 18) then
        return true
    end
    return false
end

function IsNightTime()
    local environment = gData.GetEnvironment()
    if (environment.Time >= 18) or (environment.Time <= 6) then
        return true
    end
    return false
end

function IsDuskToDawn()
    local environment = gData.GetEnvironment()
    if (environment.Time >= 17) or (environment.Time <= 7) then
        return true
    end
    return false
end

function GetRegion()
    local zone = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0);
    if zone > 45 and zone < 80 then
      return 'ToAU'
    elseif zone > 79 and zone < 100 then
      return 'WoTG'
    elseif T{136, 137, 138, 164, 171, 175}:contains(zone) then
      return 'WoTG'
    elseif zone > 184 and zone < 189 then
      return 'Dynamis'
    elseif zone > 38 and zone < 43 then
      return 'Dynamis'
    elseif zone > 133 and zone < 136 then
      return 'Dynamis'
    elseif T{177, 178, 180, 181, 130}:contains(zone) then
      return 'Sky'
    elseif zone > 32 and zone < 39 then
      return 'Sea'
    else
      return 'Zilart'
    end
end

function HasTwoHourActive()
    if GetAnyBuffActive({44, 46, 47, 48, 49, 50, 51, 52, 54, 55, 126, 163, 166, 376, 377, 490, 491, 494, 496, 497, 498, 499, 500, 501, 502, 503, 504, 505, 507, 508, 509, 513, 522  }) then
        return true
    end

    return false
end

function IsInAssault()
    local zoneId = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0);
    local assaultZone = {
        [55] = true,
        [56] = true,
        [60] = true,
        [63] = true,
        [64] = true,
        [66] = true,
        [67] = true,
        [69] = true,
        [73] = true,
        [74] = true,
        [75] = true,
        [76] = true,
        [77] = true,
        [78] = true,
    }

    return assaultZone[zoneId]
end

local zonesWithMounts = {
    [2] = true,
    [4] = true,
    [5] = true,
    [7] = true,
    [24] = true,
    [25] = true,
    [51] = true,
    [52] = true,
    [61] = true,
    [70] = true,
    [79] = true,
    [81] = true,
    [82] = true,
    [83] = true,
    [84] = true,
    [88] = true,
    [89] = true,
    [90] = true,
    [91] = true,
    [95] = true,
    [96] = true,
    [97] = true,
    [98] = true,
    [100] = true,
    [101] = true,
    [102] = true,
    [103] = true,
    [104] = true,
    [105] = true,
    [106] = true,
    [107] = true,
    [108] = true,
    [109] = true,
    [110] = true,
    [111] = true,
    [112] = true,
    [113] = true,
    [114] = true,
    [115] = true,
    [116] = true,
    [117] = true,
    [118] = true,
    [119] = true,
    [120] = true,
    [121] = true,
    [123] = true,
    [124] = true,
    [125] = true,
    [126] = true,
    [127] = true,
    [128] = true,
    [136] = true,
    [137] = true,
    [182] = true,
    [260] = true,
    [261] = true,
    [262] = true,
    [263] = true,
    [265] = true,
    [266] = true,
    [267] = true
}

function canUseMount(zoneId)
    return zonesWithMounts[zoneId]
end

local weaponSkillBeltAndNecks =
T{
    [1] = T{ Gorget = 'Flame Gorget', Belt = 'Flame Belt', Weaponskills = T{
        'Arching Arrow', 'Ascetic\'s Fury', 'Asuran Fists', 'Atonement', 'Blade: Shun', 'Burning Blade', 'Camlan\'s Torment', 'Decimation', 'Detonator', 
        'Drakesbane', 'Dulling Arrow', 'Empyreal Arrow', 'Final Heaven', 'Flaming Arrow', 'Full Swing', 'Garland of Bliss', 'Heavy Shot', 
        'Hexa Strike', 'Hot Shot', 'Insurgency', 'Knight\'s of Round', 'Last Stand', 'Mandalic Stab', 'Mistral Axe', 'Metatron Torment', 'Realmrazer', 
        'Red Lotus Blade', 'Scourge', 'Shijin Spiral', 'Sniper Shot', 'Spinning Attack', 'Spinning Axe', 'Tachi: Kagero', 'Tachi: Kasha', 'Upheaval', 
        'Wheeling Thrust', 'Jishnu\'s Radiance' }
    },
    [2] = T{ Gorget = 'Soil Gorget', Belt = 'Soil Belt', Weaponskills = T{
        'Aeolian Edge', 'Asuran Fists', 'Avalanche Axe', 'Blade: Ei', 'Blade: Ku', 'Blade: Retsu', 'Blade: Ten', 'Calamity', 'Catastrophe', 
        'Crescent Moon', 'Dancing Edge', 'Entropy', 'Evisceration', 'Exenterator', 'Expiacion', 'Fast Blade', 'Hard Slash', 'Impulse Drive', 
        'Iron Tempest', 'King\'s Justice', 'Leaden Salute', 'Mercy Stroke', 'Nightmare Scythe', 'Omniscience', 'Primal Rend', 'Pyrrhic Kleos', 
        'Rampage', 'Requiescat', 'Resolution', 'Retribution', 'Savage Blade', 'Seraph Blade', 'Shattersoul', 'Shining Blade', 'Sickle Moon', 
        'Slice', 'Spinning Axe', 'Spinning Scythe', 'Spiral Hell', 'Stardiver', 'Stringing Pummel', 'Sturmwind', 'Swift Blade', 'Tachi: Enpi', 
        'Tachi: Jinpu', 'Tachi: Rana', 'Trueflight', 'Viper Bite', 'Vorpal Blade', 'Vorpal Scythe', 'Wasp Sting', 'Blade: Hi', 'Wildfire', 
        'Onslaught' }
    },
    [3] = T{ Gorget = 'Aqua Gorget', Belt = 'Aqua Belt', Weaponskills = T{
        'Atonement', 'Blade: Teki', 'Brainshaker', 'Circle Blade', 'Cross Reaper', 'Dark Harvest', 'Entropy', 'Quietus', 'Death Blossom', 
        'Decimation', 'Expiacion', 'Full Break', 'Garland of Bliss', 'Gate of Tartarus', 'Gust Slash', 'Ground Strike', 'Last Stand', 
        'Mordant Rime', 'Namas Arrow', 'Piercing Arrow', 'Pyrrhic Kleos', 'Rudra\'s Storm', 'Primal Rend', 'Raging Rush', 'Retribution', 
        'Ruinator', 'Shadow of Death', 'Shadowstitch', 'Shadowstrike', 'Shark Bite', 'Shattersoul', 'Shoulder Tackle', 'Sidewinder', 
        'Smash Axe', 'Spinning Slash', 'Spinning Scythe', 'Spiral Hell', 'Split Shot', 'Starburst', 'Steel Cyclone', 'Sturmwind',
        'Tachi: Koki', 'Tachi: Rana', 'Trueflight', 'Vidofnir', 'Vorpal Thrust', 'Tachi: Fudo', 'Chant du Cygne', 'Torcleaver', 
        'Slug Shot', 'Sunburst', 'Geirskogul' }
    },
    [4] = T{ Gorget = 'Breeze Gorget', Belt = 'Breeze Belt', Weaponskills = T{
        'Aeolian Edge', 'Asuran Fists', 'Avalanche Axe', 'Blade: Jin', 'Blade: Kamu', 'Blade: Metsu', 'Blade: To', 'Camlan\'s Torment', 'Corona', 
        'Cyclone', 'Dancing Edge', 'Death Blossom', 'Dragon Kick', 'Earth Crusher', 'Exenterator', 'Expiacion', 'Gale Axe', 'Ground Strike', 
        'Gust Slash', 'King\'s Justice', 'Mordant Rime', 'Raging Axe', 'Randgrith', 'Red Lotus Blade', 'Resolution', 'Ruinator', 'Savage Blade', 
        'Shark Bite', 'Shell Crusher', 'Sidewinder', 'Slug Shot', 'Spinning Slash', 'Steel Cyclone', 'Stingray', 'Tachi: Jinpu', 'Tachi: Kasha', 
        'Tachi: Yukikaze', 'Tornado Kick', 'True Strike', 'Victory Smite', 'Vidofnir', 'Dimidiation', 'Cloudsplitter', 'Ukko\'s Fury', 'Exudation', 
        'Tachi: Kaiten', 'Coronach' }
    },
    [5] = T{ Gorget = 'Snow Gorget', Belt = 'Snow Belt', Weaponskills = T{
        'Blade: To', 'Blast Arrow', 'Blast Shot', 'Cross Reaper', 'Death Blossom', 'Expiacion', 'Freezebite', 'Frostbite', 'Full Break', 
        'Gate of Tartarus', 'Ginsenk', 'Guillotine', 'Quietus', 'Impulse Drive', 'Last Stand', 'Mordant Rime', 'Namas Arrow', 'Piercing Arrow', 
        'Raging Rush', 'Shadow of Death', 'Shattersoul', 'Skullbreaker', 'Smash Axe', 'Spiral Hell', 'Steel Cyclone', 'Tachi: Gekko', 
        'Tachi: Hobaku', 'Tachi: Jinpu', 'Tachi: Koki', 'Tachi: Rana', 'Tachi: Yukikaze', 'Tornado Kick', 'Vidofnir', 'Tachi: Fudo', 'Chant du Cygne', 
        'Torcleaver', 'Geirskogul' }
    },
    [6] = T{ Gorget = 'Thunder Gorget', Belt = 'Thunder Belt', Weaponskills = T{
        'Aeolian Edge', 'Apex Arrow', 'Armor Break', 'Avalanche Axe', 'Black Halo', 'Blade: Chi', 'Blade: Jin', 'Blade: Ku', 'Blade: Metsu', 
        'Blast Shot', 'Camlan\'s Torment', 'Circle Blade', 'Corona', 'Cyclone', 'Death Blossom', 'Dragon Kick', 'Earth Crusher', 'Exenterator', 
        'Freezebite', 'Gale Axe', 'Ground Strike', 'Gust Slash', 'King\'s Justice', 'Mordant Rime', 'Raging Axe', 'Randgrith', 'Resolution', 
        'Ruinator', 'Savage Blade', 'Shark Bite', 'Shining Blade', 'Shoulder Tackle', 'Sidewinder', 'Sickle Moon', 'Slice', 'Spinning Attack', 
        'Spinning Axe', 'Spinning Scythe', 'Stingray', 'Swift Blade', 'Tachi: Gotetsu', 'Tachi: Goten', 'Tachi: Hobaku', 'Tachi: Koki', 
        'Tachi: Shoha', 'Thunder Thrust', 'Tornado Kick', 'True Strike', 'Victory Smite', 'Vidofnir', 'Vorpal Blade', 'Vorpal Scythe', 
        'Weapon Break', 'Dimidiation', 'Cloudsplitter', 'Ukko\'s Fury', 'Exudation', 'Tachi: Kaiten', 'Coronach' }
    },
    [7] = T{ Gorget = 'Light Gorget', Belt = 'Light Belt', Weaponskills = T{
        'Apex Arrow', 'Arching Arrow', 'Ascetic\'s Fury', 'Atonement', 'Blade: Chi', 'Blade: Ku', 'Blade: Retsu', 'Blade: Ten', 'Blast Shot', 
        'Camlan\'s Torment', 'Decimation', 'Detonator', 'Double Thrust', 'Drakesbane', 'Dulling Arrow', 'Empyreal Arrow', 'Evisceration', 'Final Heaven', 
        'Flaming Arrow', 'Garland of Bliss', 'Heavy Shot', 'Hexa Strike', 'Hot Shot', 'Howling Fist', 'Insurgency', 'Knight\'s of Round', 'Leaden Salute', 
        'Last Stand', 'Mandalic Stab', 'Mistral Axe', 'Omniscience', 'Piercing Arrow', 'Power Slash', 'Realmrazer', 'Red Lotus Blade', 'Requiescat', 
        'Resolution', 'Seraph Blade', 'Shadow of Death', 'Shark Bite', 'Shattersoul', 'Sidewinder', 'Slav Shot', 'Spiral Hell', 'Spinning Slash', 
        'Spinning Scythe', 'Stardiver', 'Tachi: Enpi', 'Tachi: Gekko', 'Tachi: Hobaku', 'Tachi: Jinpu', 'Tachi: Kasha', 'Tachi: Rana', 
        'Tachi: Shoha', 'Trueflight', 'Vorpal Thrust', 'Wheeling Thrust', 'Tachi: Kaiten', 'Tachi: Fudo', 'Chant du Cygne', 'Torcleaver', 'Dimidiation', 
        'Ukko\'s Fury', 'Jishnu\'s Radiance', 'Victory Smite', 'Scourge', 'Metatron Torment', 'Geirskogul', 'Namas Arrow', }
    },
    [8] = T{ Gorget = 'Shadow Gorget', Belt = 'Shadow Belt', Weaponskills = T{
        'Asuran Fists', 'Black Halo', 'Blade: Ei', 'Blade: Hi', 'Blade: Kamu', 'Blade: Ku', 'Blade: Ten', 'Catastrophe', 'Quietus', 'Entropy', 'Evisceration', 
        'Impulse Drive', 'Insurgency', 'Keen Edge', 'Primal Rend', 'Retribution', 'Shattersoul', 'Exudation', 'Wildfire', 'Upheaval', 'Cloudsplitter', 
        'Leaden Salute', 'Mandalic Stab', 'Mercy Stroke', 'Requiescat', 'Rudra\'s Storm', 'Nightmare Scythe', 'Omniscience', 'One Inch Punch', 'Penta Thrust', 
        'Starburst', 'Stardiver', 'Stringing Pummel', 'Sunburst', 'Swift Blade', 'Tachi: Kasha', 'Tachi: Rana', 'Tachi: Shoha', 'Onslaught', 'Blade: Metsu',
        'Gate of Tartarus', 'Coronach' }
    }
}

for _,entry in ipairs(weaponSkillBeltAndNecks) do
    local newTable = {};
    for _,ws in ipairs(entry.Weaponskills) do
        newTable[ws] = true;
    end
    entry.Weaponskills = newTable;
end

local SEARCHABLE_INVENTORY = {}
function UpdateInventory()
    local containers = {0, 8, 10, 11, 12, 13, 14, 15, 16} -- Containers to iterate through
    local output = {}
    for _, containerId in ipairs(containers) do
        for slot = 1, 80 do
            local item = AshitaCore:GetMemoryManager():GetInventory():GetContainerItem(containerId, slot)
            if (item ~= nil) and (item.Id > 0) then
                output[item.Id] = true;
            end
        end
    end
    SEARCHABLE_INVENTORY = output;
end

local gorgetByWeaponskill = {};
local beltByWeaponskill = {};

function GetMatchingGorget(weaponskillName)
    if gorgetByWeaponskill[weaponskillName] then
        return gorgetByWeaponskill[weaponskillName]
    end

    for _,v in pairs(weaponSkillBeltAndNecks) do
        if v.Weaponskills[weaponskillName] then
            if (v.Gorget ~= nil) then
                if SEARCHABLE_INVENTORY[GetItemByName(v.Gorget)] then
                    gorgetByWeaponskill[weaponskillName] = v.Gorget;
                    return v.Gorget;
                end
            end
        end
    end

    return 'Unknown'
end

function GetMatchingBelt(weaponskillName)
    if beltByWeaponskill[weaponskillName] then
        return beltByWeaponskill[weaponskillName]
    end

    for _,v in pairs(weaponSkillBeltAndNecks) do
        if v.Weaponskills[weaponskillName] then
            if (v.Belt ~= nil) then
                if SEARCHABLE_INVENTORY[GetItemByName(v.Belt)] then
                    beltByWeaponskill[weaponskillName] = v.Belt;
                    return v.Belt;
                end
            end
        end
    end

    return 'Unknown'
end

function CheckWSGorget()
    local action = gData.GetAction()
    local matchingGorget = GetMatchingGorget(action.Name);
    local matchingBelt = GetMatchingBelt(action.Name);

    if matchingGorget ~= "Unknown" then
        gFunc.Equip('Neck', matchingGorget)
    end
    if matchingBelt ~= "Unknown" then
        gFunc.Equip('Waist', matchingBelt)
    end

    YgnasResolveCheck()
end

function YgnasResolveCheck()
	if GetBuffActive(statusEffect.REIVE_MARK) then
		gFunc.Equip('Neck', 'Ygnas\'s Resolve +1')
	end
end

function JseEarringCheck()
    local earringData =
    {
        { Job = job.SMN, Earring = 'Conjurer\'s Earring' },
        { Job = job.DRG, Earring = 'Drake Earring' },
        { Job = job.PLD, Earring = 'Guardian Earring' },
        { Job = job.MNK, Earring = 'Kampfer Earring' },
        { Job = job.WHM, Earring = 'Medicine Earring' },
        { Job = job.BRD, Earring = 'Minstrel\'s Earring' },
        { Job = job.THF, Earring = 'Rogue\'s Earring' },
        { Job = job.SAM, Earring = 'Ronin Earring' },
        { Job = job.NIN, Earring = 'Shinobi Earring' },
        { Job = job.DRK, Earring = 'Slayer\'s Earring' },
        { Job = job.WAR, Earring = 'Soldier\'s Earring' },
        { Job = job.BLM, Earring = 'Sorcerer\'s Earring' },
    }

    local mJob = AshitaCore:GetMemoryManager():GetPlayer():GetMainJob()
    local HPP = AshitaCore:GetMemoryManager():GetParty():GetMemberHPPercent(0)
    local TP = AshitaCore:GetMemoryManager():GetParty():GetMemberTP(0)

    for _, jse in ipairs(earringData) do
        if
            (HPP <= 25) and
            (TP <= 1000) and
            (mJob == jse.Job)
        then
            if HasItemInEquippableInventory(GetItemByName(jse.Earring)) then
                gFunc.Equip('Ear2', jse.Earring)
            end
        end
    end
end

function BatEarringsCheck()
	if GetBuffActive(5) then 
		gFunc.Equip('Ear1', 'Bat Earring')
		gFunc.Equip('Ear2', 'Bat Earring')
	end
end

function TempestBeltCheck()
    local environment = gData.GetEnvironment()
    if (environment.WeatherElement == 'Wind') and HasItemInEquippableInventory(GetItemByName('Tempest Belt')) then
        gFunc.Equip('Waist', 'Tempest Belt')
    end
end

function FatalityBeltCheck()
    if HasTwoHourActive() and HasItemInEquippableInventory(GetItemByName('Fatality Belt')) then
        gFunc.Equip('Waist', 'Tempest Belt')
    end
end

local ElementalObiTable = 
{
    Fire    = 'Karin Obi',
    Ice     = 'Hyorin Obi',
    Wind    = 'Furin Obi',
    Earth   = 'Dorin Obi',
    Thunder = 'Rairin Obi',
    Water   = 'Suirin Obi',
    Light   = 'Korin Obi',
    Dark    = 'Anrin Obi'
}

function EquipElementalObi(element)
    local obi = ElementalObiTable[element]
    if (obi ~= nil) then
        local environment = gData.GetEnvironment()
        if (environment.WeatherElement == element) or (environment.DayElement == element) then
            if HasItemInEquippableInventory(GetItemByName(obi)) then
                gFunc.Equip('Waist', obi)
            end
        end
    end
end

local weaponskillElements = T{
    ['Burning Blade'] = 'Fire',
    ['Red Lotus Blade'] = 'Fire',
    ['Tachi: Kagero'] = 'Fire',
    ['Flaming Arrow'] = 'Fire',
    ['Hot Shot'] = 'Fire',
    ['Wildfire'] = 'Fire',
    ['Frostbite'] = 'Ice',
    ['Freezebite'] = 'Ice',
    ['Herculean Slash'] = 'Ice',
    ['Blade: To'] = 'Ice',
    ['Gust Slash'] = 'Wind',
    ['Cyclone'] = 'Wind',
    ['Aeolian Edge'] = 'Wind',
    ['Rock Crusher'] = 'Earth',
    ['Earth Crusher'] = 'Earth',
    ['Cloudsplitter'] = 'Lightning',
    ['Thunder Thrust'] = 'Lightning',
    ['Raiden Thrust'] = 'Lightning',
    ['Tachi: Goten'] = 'Lightning',
    ['Blade: Teki'] = 'Water',
    ['Blade: Yu'] = 'Water',
    ['Shining Blade'] = 'Light',
    ['Seraph Blade'] = 'Light',
    ['Shining Strike'] = 'Light',
    ['Seraph Strike'] = 'Light',
    ['Flash Nova'] = 'Light',
    ['Primal Rend'] = 'Light',
    ['Tachi: Koki'] = 'Light',
    ['Starburst'] = 'Light',
    ['Sunburst'] = 'Light',
    ['Garland of Bliss'] = 'Light',
    ['Trueflight'] = 'Light',
    ['Blade: Ei'] = 'Dark',
    ['Sanguine Blade'] = 'Dark',
    ['Dark Harvest'] = 'Dark',
    ['Shadow of Death'] = 'Dark',
    ['Infernal Scythe'] = 'Dark',
    ['Cataclysm'] = 'Dark',
    ['Vidohunir'] = 'Dark',
    ['Omniscience'] = 'Dark',
    ['Leaden Salute'] = 'Dark',
}

function ObiCheck()
    local action = gData.GetAction();
    local environment = gData.GetEnvironment()

    if (action.ActionType == 'Weaponskill') then
        action.Element = weaponskillElements[action.Name]
    end
    if (environment.WeatherElement == action.Element) or (environment.DayElement == action.Element) then
        if HasItemInEquippableInventory(GetItemByName('Hachirin-no-Obi')) then
            gFunc.Equip('Waist', 'Hachirin-no-Obi');
        else
            EquipElementalObi(action.Element)
        end
    end
end

function FuchoObiCheck()
    local myMpp = AshitaCore:GetMemoryManager():GetParty():GetMemberMPPercent(0)

    if myMpp < 50 then
        if HasItemInEquippableInventory(GetItemByName('Hachirin-no-Obi')) then
            gFunc.Equip('Waist', 'Fucho-no-Obi')
        end
    end
end

function SandstormCheck()
    local environment = gData.GetEnvironment()
    if (environment.WeatherElement == 'Earth') and HasItemInEquippableInventory(GetItemByName('Desert Boots')) then
        gFunc.Equip('Feet', 'Desert Boots')
    end
end

function ParadeGorgetCheck()
    local zone = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0);
    local hpp = AshitaCore:GetMemoryManager():GetParty():GetMemberHPPercent(0);
    local mpp = AshitaCore:GetMemoryManager():GetParty():GetMemberMPPercent(0)

    if not canUseMount(zone) then
        if (hpp > 85) and (mpp <= 75) then
            gFunc.Equip('Neck', 'Parade Gorget')
        end
    end
end

function HerculesRingCheck()
    local hpp = AshitaCore:GetMemoryManager():GetParty():GetMemberHPPercent(0);

    if (hpp <= 50) then
        gFunc.Equip('Ring2', 'Hercules\' Ring')
    end
end

function EarthRingCheck(ring)
    -- Unused now that I have Nasatya's
    -- local action = gData.GetAction()
    -- if (ring == nil) then
    --     ring = 'Ring1'
    -- end
    -- if
    --     (getDayElement() ~= 'Earth')
    --     and HasItemInEquippableInventory(GetItemByName('Earth Ring'))
    -- then
    --     gFunc.Equip(ring, 'Earth Ring')
    -- end
end

function WaterRingCheck(ring)
    local action = gData.GetAction()
    if (ring == nil) then
        ring = 'Ring1'
    end
    if
        (getDayElement() ~= 'Water')
        and (action.Skill == 'Healing Magic')
        and HasItemInEquippableInventory(GetItemByName('Water Ring'))
    then
        gFunc.Equip(ring, 'Water Ring')
    end
end

function UggyPendantCheck()
    local myMpp = AshitaCore:GetMemoryManager():GetParty():GetMemberMPPercent(0)
    if (myMpp <= 50) and HasItemInEquippableInventory(GetItemByName('Uggalepih Pendant')) then
        gFunc.Equip('Neck', 'Uggalepih Pendant')
    end
end

function FenrirsEarringCheck(isRanged)
    if isRanged then
        if IsNightTime() and HasItemInEquippableInventory(GetItemByName('Fenrir\'s Earring')) then
            gFunc.Equip('Ear1', 'Fenrir\'s Earring')
        end
    else
        if not IsNightTime() and HasItemInEquippableInventory(GetItemByName('Fenrir\'s Earring')) then
            gFunc.Equip('Ear1', 'Fenrir\'s Earring')
        end
    end
end

function AketonCheck()
    local currentZone = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0);
    if (currentZone >= 238 and currentZone <= 242) and HasItemInEquippableInventory(GetItemByName('Federation Aketon')) then
        gFunc.Equip('Body', 'Federation Aketon')
    end
end

function FlagellantCheck()
    if GetBuffActive(statusEffect.PARALYSIS) and HasItemInEquippableInventory(GetItemByName('Flagellant\'s Rope')) then
		gFunc.Equip('Waist', 'Flagellant\'s Rope')
	end
end

function OpoNeckCheck()
    if GetBuffActive(statusEffect.SLEEP_I) and HasItemInEquippableInventory(GetItemByName('Opo-Opo Necklace')) then
		gFunc.Equip('Neck', 'Opo-Opo Necklace')
	end
end

function RacingSilksCheck()
    if GetBuffActive(statusEffect.MOUNTED) and HasItemInEquippableInventory(GetItemByName('Purple Race Silks')) then
        gFunc.Equip('Body', 'Purple Race Silks')
    end
end

function ArguteLoafersCheck()
    local action = gData.GetAction();
    local environment = gData.GetEnvironment()
    if (environment.WeatherElement == action.Element) and
     GetAnyBuffActive({statusEffect.CELERITY, statusEffect.ALACRITY})
     and HasItemInEquippableInventory(GetItemByName('Argute Loafers')) then
        gFunc.Equip('Feet', 'Argute Loafers');
    end
end

function BrachyuraCheck()
    if (os.clock() < proShellIncoming) and HasItemInEquippableInventory(GetItemByName('Brachyura Earring')) then
        gFunc.Equip('Ear1', 'Brachyura Earring')
    end
end

function RepublicCircletCheck()
    local region = GetRegion()
    if (region == 'Zilart') then
        gFunc.Equip('Head', 'Republic Circlet')
    end
end

function ResentmentCapeCheck()
    if (region == 'Zilart') then
        gFunc.Equip('Back', 'Resentment Cape');
    end
end

function ImperialRingCheck(ring)
    if (ring == nil) then
        ring = 'Ring2'
    end
    if IsInAssault() then
        gFunc.Equip(ring, 'Imperial Ring');
    end
end

function StormRingCheck(ring)
    if (ring == nil) then
        ring = 'Ring2'
    end
    if IsInAssault() then
        gFunc.Equip(ring, 'Storm Ring');
    end
end

function MinuetEarringCheck()
    if GetBuffActive(statusEffect.MINUET) then
        gFunc.Equip('Ear1', 'Minuet Earring')
    end
end

function DiabolosEarringCheck()
    local environment = gData.GetEnvironment()
    if (environment.WeatherElement ~= 'Dark') and HasItemInEquippableInventory(GetItemByName('Diabolos\'s Earring')) then
        gFunc.Equip('Ear2', 'Diabolos\'s Earring')
    end
end

function IsHighMPCostSpell(action)
    return string.match(action.Name, 'Protect') or string.match(action.Name, 'Shell') or string.match(action.Name, 'Reraise')
end

function IsPartyMemberInRange(index)
    local ptMgr = AshitaCore:GetMemoryManager():GetParty();
    for i = 0,5 do
        if (ptMgr:GetMemberIsActive(i)) then
            local memberIndex = ptMgr:GetMemberTargetIndex(i);
            if (index == memberIndex) then
                local distance = AshitaCore:GetMemoryManager():GetEntity():GetDistance(index);
                return math.sqrt(distance) < 10;
            end
       end
   end
   return false;
 end

proShellIncoming = 0;
function RegisterBrachyuraCheck()
    ashita.events.register('packet_in', 'brachyura_packet_cb', function (e)
        if (e.id == 0x028) then
            local packet = ParseActionPacket(e);
            local myId = AshitaCore:GetMemoryManager():GetParty():GetMemberServerId(0);

            -- Check for Prot / Shell being cast on me
            for _,target in pairs(packet.Targets) do
                if (target.Id == myId) then
                    for _,action in pairs(target.Actions) do
                        if (packet.Type == 8) then
                            for v = 43, 52 do -- Prot and Shell
                                if (action.Param == v) then
                                    proShellIncoming = os.clock() + 8; -- How long to keep the earring equipped for
                                end
                            end
                        end
                    end
                end

                -- Check for allies casting Protectra / Shellra
                if (packet.Type == 8) then
                    if IsPartyMemberInRange(packet.UserIndex) then
                        for _,action in pairs(target.Actions) do
                            for v = 125, 134 do -- Protectra and Shellra
                                if (action.Param == v) then
                                    proShellIncoming = os.clock() + 8; -- How long to keep the earring equipped for
                                end
                            end
                        end
                    end
                end     
            end
        end
    end);
end

function UnregisterBrachryuaCheck()
    ashita.events.unregister('packet_in', 'brachyura_packet_cb');
end

function CheckCurrentMP(mp)
    local myMp = AshitaCore:GetMemoryManager():GetParty():GetMemberMP(0);
    if myMp > mp then
      return true
    end
    return false
end

function GetGrimoireType()
	local action = gData.GetAction();
  if GetBuffActive(statusEffect.LIGHT_ARTS) or GetBuffActive(statusEffect.ADDENDUM_WHITE) then
    return 'White Magic';
  elseif GetBuffActive(statusEffect.DARK_ARTS) or GetBuffActive(statusEffect.ADDENDUM_BLACK) then
    return 'Black Magic';
  else
    return 'None';
  end
end


function LightArts()
    if GetAnyBuffActive({358, 401}) then
        return true
    end
    return false
end

function DarkArts()
    if GetAnyBuffActive({359, 402}) then
        return true
    end
    return false
end

function HasSublimation()
  local level = AshitaCore:GetMemoryManager():GetPlayer():GetMainJobLevel()
  if (level < 59) then -- So Helm isn't constantly displaced
    return false
  end
	if GetBuffActive(187) == false or GetBuffActive(188) == true then -- Sublimation not ticking or Sublimation fully charged 
		return true
	else
		return false
	end
end

function getDayElement()
    local environment = gData.GetEnvironment()
    return environment.DayElement
end

function BroadcastToggles()
end

function IsCCed()
    local ccEffects = T{ statusEffect.TERROR, statusEffect.STUN, statusEffect.PETRIFICATION }
    return GetAnyBuffActive(ccEffects)
end

pos = {}
pos.x = 0
pos.y = 0

stuckCheckTimer = os.time()

function IsStuck(myIndex)
    if os.time() < stuckCheckTimer then
        return false
    end

    local myPosX = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionX(myIndex)
    local myPosY = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionY(myIndex)

    local dx = math.abs(myPosX - pos.x)
    local dy = math.abs(myPosY - pos.y)

    local stuck = (dx < 0.1 and dy < 0.1)

    pos.x = myPosX
    pos.y = myPosY

    stuckCheckTimer = os.time() + 2

    return stuck
end

stuckRepositionUntil = 0
stuckDirection = 1

function TryReposition(myIndex, targetIndex, distance)
    local engaged = (AshitaCore:GetMemoryManager():GetEntity():GetStatus(myIndex) == 1);
    local isMounted = GetBuffActive(statusEffect.MOUNTED)
    local now = os.time()

    if engaged then
        stuckRepositionUntil = os.time() + 3
    end

    -- In combat or not moving, reset timer
    if engaged or distance < 8 then
        stuckRepositionUntil = 0
        return false
    end

    -- Already repositioning
    if now < stuckRepositionUntil then
        return true
    end

    if not IsStuck(myIndex) then
        return false
    end

    -- Alternate left/right when stuck
    stuckDirection = stuckDirection * -1

    local entity = AshitaCore:GetMemoryManager():GetEntity()

    local myX = entity:GetLocalPositionX(myIndex)
    local myY = entity:GetLocalPositionY(myIndex)

    local targetX = entity:GetLocalPositionX(targetIndex)
    local targetY = entity:GetLocalPositionY(targetIndex)

    local dx = targetX - myX
    local dy = targetY - myY

    -- Normalize direction toward target
    local length = math.sqrt((dx * dx) + (dy * dy))

    if length == 0 then
        return false
    end

    dx = dx / length
    dy = dy / length

    -- Rotate 90 degrees to move sideways
    local sideX = -dy * stuckDirection
    local sideY = dx * stuckDirection

    -- Move sideways ~3 yalms
    local repositionDistance = 2.0
    local repositionX = myX + (sideX * repositionDistance)
    local repositionY = myY + (sideY * repositionDistance)

    print(string.format("repositionX %f, repositionY %f", repositionX, repositionY))

    RunToPoint(repositionX, repositionY, 0.2)

    stuckRepositionUntil = now + 1
    print('Stuck! Repositioning')

    return true
end

function FaceEntity(entityIndex)
    local entMgr = AshitaCore:GetMemoryManager():GetEntity()
    local MyIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0)

    local entityPosX = entMgr:GetLocalPositionX(entityIndex)
    local entityPosY = entMgr:GetLocalPositionY(entityIndex)

    local myPosX = entMgr:GetLocalPositionX(MyIndex)
    local myPosY = entMgr:GetLocalPositionY(MyIndex)

    local xDiff = entityPosX - myPosX
    local yDiff = entityPosY - myPosY

    local direction = math.atan2(xDiff, yDiff) - (math.pi / 2)

    local actPtr = entMgr:GetActorPointer(MyIndex)

    if actPtr ~= 0 then
        ashita.memory.write_float(actPtr + 72, direction)
    end
end

function RunTowardEntity(index)
    local MyIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0);
    local entityPosX = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionX(index);
    local entityPosY = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionY(index);
    local myPosX = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionX(MyIndex);
    local myPosY = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionY(MyIndex);
    local xDiff = entityPosX - myPosX;
    local yDiff = entityPosY - myPosY;
    if (CheckIfStand(50)) then
        return true
    end

    FaceEntity(index)
    AshitaCore:GetMemoryManager():GetAutoFollow():SetFollowDeltaX(xDiff);
    AshitaCore:GetMemoryManager():GetAutoFollow():SetFollowDeltaY(yDiff);
    AshitaCore:GetMemoryManager():GetAutoFollow():SetIsAutoRunning(1);
end

function RunAwayFromEntity(index)
    local MyIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0);
    local entityPosX = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionX(index);
    local entityPosY = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionY(index);
    local myPosX = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionX(MyIndex);
    local myPosY = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionY(MyIndex);
    local xDiff = myPosX - entityPosX;
    local yDiff = myPosY - entityPosY;
    if (CheckIfStand(50)) then
        return true
    end

    FaceEntity(index)
    AshitaCore:GetMemoryManager():GetAutoFollow():SetFollowDeltaX(xDiff);
    AshitaCore:GetMemoryManager():GetAutoFollow():SetFollowDeltaY(yDiff);
    AshitaCore:GetMemoryManager():GetAutoFollow():SetIsAutoRunning(1);
end

function DistanceEntityToPoint(index, x, y)
    local entityPosX = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionX(index);
    local entityPosY = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionY(index);
    local squared = ((entityPosX - x) ^ 2) + ((entityPosY - y) ^ 2);
    return math.sqrt(squared);
end

function RunToPoint(x, y, distance)
    local MyIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0);
    local myPosX = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionX(MyIndex);
    local myPosY = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionY(MyIndex);
    local xDiff = x - myPosX;
    local yDiff = y - myPosY;
    local ptDistance = math.sqrt((xDiff ^ 2) + (yDiff ^ 2));
    if (ptDistance > distance) then
        if (CheckIfStand(50)) then
			return true
		end
    AshitaCore:GetMemoryManager():GetAutoFollow():SetFollowDeltaX(xDiff);
    AshitaCore:GetMemoryManager():GetAutoFollow():SetFollowDeltaY(yDiff);
    AshitaCore:GetMemoryManager():GetAutoFollow():SetIsAutoRunning(1);
    else
    AshitaCore:GetMemoryManager():GetAutoFollow():SetIsAutoRunning(0);
    end
end

function GetClaimStatus(EntityIndex)
    if AshitaCore:GetMemoryManager():GetEntity():GetClaimStatus(EntityIndex) == 0 then
       return false
   else
       return true
   end
end

function GetDistanceSquared(pt1, pt2)
   local xDiff = pt2.x - pt1.x;
   local yDiff = pt2.y - pt1.y;
   return (xDiff ^ 2) + (yDiff ^ 2);
end

function GetDistanceBetweenIndices(index, index2)
    local pt1 = {
        x = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionX(index);
        y = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionY(index);
    };
    local pt2 = {
        x = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionX(index2);
        y = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionY(index2);
    };
    return math.sqrt(GetDistanceSquared(pt1, pt2));
end

function GetDistanceToPlayer(playerName)
    local targetIndex = GetPlayerIndex(playerName);
    return math.sqrt(AshitaCore:GetMemoryManager():GetEntity():GetDistance(targetIndex));
end

function GetDistanceToIndex(index)
    local myIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0)
    return GetDistanceBetweenIndices(index, myIndex);
end

function StopRunning()
	return AshitaCore:GetMemoryManager():GetAutoFollow():SetIsAutoRunning(0);
end

function GetCampPos()
    local MyIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0);
    CampX = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionX(MyIndex)
    CampY = AshitaCore:GetMemoryManager():GetEntity():GetLocalPositionY(MyIndex)
    return CampX, CampY
end

function TryPathCamp(MyIndex, EntityIndex, engaged)
    if (CampX == 0) and (CampY == 0) then
        StopRunning();
        return false
    end

    if engaged then
        if EntityIndex == 0 or EntityIndex > 0x3FF or AshitaCore:GetMemoryManager():GetEntity():GetHPPercent(EntityIndex) == 0 then
            RunToPoint(CampX, CampY, 0.2)
            return true
        elseif DistanceEntityToPoint(EntityIndex, CampX, CampY) > 15 then -- How far to chase mob from camp
            RunToPoint(CampX, CampY, 0.2)
            return true
        end

        MoveIntoMeleeRange(MyIndex, EntityIndex)
    elseif not engaged then
        if EntityIndex == 0 or EntityIndex > 0x3FF or AshitaCore:GetMemoryManager():GetEntity():GetHPPercent(EntityIndex) == 0 then
            RunToPoint(CampX, CampY, 0.2)
            return true
        elseif DistanceEntityToPoint(EntityIndex, CampX, CampY) > 0.2 then
            RunToPoint(CampX, CampY, 0.2)
            return true
        end

        MoveIntoMeleeRange(MyIndex, EntityIndex)
    end

    return true
end

function FollowEnemy(MyIndex, assistIndex, EntityIndex, distance, followData)
    if (distance > 45)  then
        if assistIndex and (IsInVisionRange(assistIndex)) then
            SendPartyMessage(assistIndex, errorMsg.STUCK, 15)
        end
    elseif (distance > followData.followMaxDistance) then -- Max distance to stay at
        if TryReposition(MyIndex, assistIndex, distance) then
            return
        end

        AshitaCore:GetMemoryManager():GetAutoFollow():SetFollowDeltaX(followData.xDiff);
        AshitaCore:GetMemoryManager():GetAutoFollow():SetFollowDeltaY(followData.yDiff);
        AshitaCore:GetMemoryManager():GetAutoFollow():SetIsAutoRunning(1);
    elseif (distance < followData.followMinDistance) then -- Min distance to stay at
        if TryReposition(MyIndex, assistIndex, distance) then
            return
        end

        AshitaCore:GetMemoryManager():GetAutoFollow():SetFollowDeltaX(followData.xDiffTwo);
        AshitaCore:GetMemoryManager():GetAutoFollow():SetFollowDeltaY(followData.yDiffTwo);
        AshitaCore:GetMemoryManager():GetAutoFollow():SetIsAutoRunning(1);
    else
        FaceEntity(EntityIndex)
        AshitaCore:GetMemoryManager():GetAutoFollow():SetIsAutoRunning(0);
    end
end

function TryFollowAssist(MyIndex, assistIndex, distance, followData)
    if assistIndex == 0 or AshitaCore:GetMemoryManager():GetEntity():GetHPPercent(assistIndex) == 0 then
        StopRunning()
        return false
    end

    if (distance > 45)  then
        if assistIndex and (IsInVisionRange(assistIndex)) then
            SendPartyMessage(assistIndex, errorMsg.STUCK, 15)
        end
    elseif (distance > followData.followMaxDistance) then
        if TryReposition(MyIndex, assistIndex, distance) then
            return false
        end

        AshitaCore:GetMemoryManager():GetAutoFollow():SetFollowDeltaX(followData.xDiff);
        AshitaCore:GetMemoryManager():GetAutoFollow():SetFollowDeltaY(followData.yDiff);
        AshitaCore:GetMemoryManager():GetAutoFollow():SetIsAutoRunning(1);
    elseif (distance < followData.followMinDistance) then
        if TryReposition(MyIndex, assistIndex, distance) then
            return false
        end

        AshitaCore:GetMemoryManager():GetAutoFollow():SetFollowDeltaX(followData.xDiffTwo);
        AshitaCore:GetMemoryManager():GetAutoFollow():SetFollowDeltaY(followData.yDiffTwo);
        AshitaCore:GetMemoryManager():GetAutoFollow():SetIsAutoRunning(1);
    else
        AshitaCore:GetMemoryManager():GetAutoFollow():SetIsAutoRunning(0);
    end

    return true
end

function MoveIntoMeleeRange(MyIndex, EntityIndex)
    if not IsMonster(EntityIndex) then
        return
    end

    local distance = math.sqrt(AshitaCore:GetMemoryManager():GetEntity():GetDistance(EntityIndex));

    if distance <= 25 then
        local minRange, maxRange = GetMeleeRange(MyIndex, EntityIndex)

        if distance > maxRange then -- Max distance to stay away from mob while engaged
            RunTowardEntity(EntityIndex);
        elseif distance < minRange then -- Min distance to stay away from mob while engaged
            RunAwayFromEntity(EntityIndex);
        else
            FaceEntity(EntityIndex)
            StopRunning();
        end
    end
end

local function GetWSTarget(myIndex, targetIndex, ws)
    if not ws then return end

    local resource = AshitaCore:GetResourceManager():GetAbilityByName(ws, 0);

    if not resource then return end

    if bit.band(resource.Targets, 0x20) == 0x20 then
        return targetIndex
    end

    return myIndex
end

function DoWeaponSkill(ws, myIndex, targetIndex)
    local target = GetWSTarget(myIndex, targetIndex, ws)

    if target then
        AshitaCore:GetChatManager():QueueCommand(0, ('/ws "%s" %u'):fmt(ws, AshitaCore:GetMemoryManager():GetEntity():GetServerId(target)));
        return true
    end

    return false
end

function AutoRAToggle(toggle)
    if not autoRa and toggle then
        AshitaCore:GetChatManager():QueueCommand(-1, ('/addon load autora'));
        autoRa = true
    elseif autoRa and not toggle then
        AshitaCore:GetChatManager():QueueCommand(-1, ('/addon unload autora'));
        autoRa = false
    end
end

function IsPetAlive()
    local myIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0);
    local petIndex = AshitaCore:GetMemoryManager():GetEntity():GetPetTargetIndex(myIndex);
    if (petIndex == 0) or AshitaCore:GetMemoryManager():GetEntity():GetHPPercent(petIndex) == 0 then
        return false
    end
    return true
end
-- TODO: Return true and fix bots with this function
function KeepUpJuice()
    local MyIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0)
    if GetBuffActive(statusEffect.REFRESH) == false then
        if TryUseItem('Pineapple Juice', MyIndex) then
            return -- add true
        end
    end
    -- return false
end

function KeepUpEnspell()
    local MyIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0)
    if GetAnyBuffActive({94, 95, 96, 97, 98, 99}) == false then
        if CheckJobLevels('Enblizzard') and (TryCastSpell('Enblizzard', MyIndex)) then
            return;
        elseif CheckJobLevels('Enthunder') and (TryCastSpell('Enthunder', MyIndex)) then
            return;
        elseif CheckJobLevels('Enfire') and (TryCastSpell('Enfire', MyIndex)) then
            return;
        elseif CheckJobLevels('Enaero') and (TryCastSpell('Enaero', MyIndex)) then
            return;
        elseif CheckJobLevels('Enwater') and (TryCastSpell('Enwater', MyIndex)) then
            return;
        elseif CheckJobLevels('Enstone') and (TryCastSpell('Enstone', MyIndex)) then
            return;
        end
    end
end

function IsPlayerLoaded(MyIndex)
    for i = 1,4,1 do
        local memberName = GetPartyMemberIndex(i)
        if (os.time() > mChatTimer) and (IsInVisionRange(memberName) == false) then
            AshitaCore:GetChatManager():QueueCommand(0, ('/p A player is not loaded or in another zone.'))
            mChatTimer = os.time() + 90;
            return true
        end
    end
    return false
end

function SendSpellMsg(target, spell)
    AshitaCore:GetChatManager():QueueCommand(-1, ('/ms sendto %s /ma "%s" Kitori'):fmt(target, spell));
end

function IsInCastRange(target)
    local TargetDistance = math.sqrt(AshitaCore:GetMemoryManager():GetEntity():GetDistance(target))

    return TargetDistance <= 20.4
end

function IsInVisionRange(target)
    local TargetDistance = math.sqrt(AshitaCore:GetMemoryManager():GetEntity():GetDistance(target))

    if not IsEntityRendered(target) or target == 0 then
        return false
    end

    if TargetDistance < 50 then
        return true
    end

    return false
end

function HasDot()
	if GetAnyBuffActive({3, 23, 128, 129, 130, 131, 132, 133, 134, 135, 186, 187, 192, 540}) then
		return true
	end
	return false
end

function IsCharmed(targetIndex)

    if (IsTrust(targetIndex)) then
        return false
    end

    local RenderFlag = AshitaCore:GetMemoryManager():GetEntity():GetRenderFlags3(targetIndex)
    if (bit.band(RenderFlag, 0x2000) ~= 0) then
        return true
    end

    return false
end

function IsDead(name)
    if (name ~= nil) then
        local hpp = GetMemberHppByName(name)
        if (hpp < 1) then
            return true
        end
    else
        local myHP = AshitaCore:GetMemoryManager():GetParty():GetMemberHP(0);
        if (myHP < 1) then
            return true
        end
    end
    return false
end

function UtsusemiActive(entityIndex)
    if (HasStatusEffectByTargetIndex(entityIndex,statusEffect.COPY_IMAGE) == false) and (HasStatusEffectByTargetIndex(entityIndex,statusEffect.COPY_IMAGE_2) == false) and
    (HasStatusEffectByTargetIndex(entityIndex,statusEffect.COPY_IMAGE_3) == false) and (HasStatusEffectByTargetIndex(entityIndex,statusEffect.COPY_IMAGE_4) == false) then
        return false
    end
    return true
end

function IsAsleep(entityIndex)
    if HasStatusEffectByTargetIndex(entityIndex, statusEffect.SLEEP_I) or HasStatusEffectByTargetIndex(entityIndex, statusEffect.SLEEP_II) or
    HasStatusEffectByTargetIndex(entityIndex, statusEffect.LULLABY) then
        return true
    end
    return false
end

function IsPetrified(entityIndex)
    return HasStatusEffectByTargetIndex(entityIndex, statusEffect.PETRIFICATION) or HasStatusEffectByTargetIndex(entityIndex, statusEffect.GRADUAL_PETRIFICATION)
end

function IsZombie(entityIndex)
    if IsTrust(entityIndex) then
        return false
    end
    if HasStatusEffectByTargetIndex(entityIndex, statusEffect.CURSE_II) then
        return true
    end
    return false
end

function IsParalyzed()
    return GetBuffActive(statusEffect.PARALYSIS)
end

-- 0x01 - is player
-- 0x02 - is npc
-- 0x04 - is party member
-- 0x08 - is alliance member
-- 0x10 - is monster
-- 0x200 - is self (won't show up here since you drop it to 0xFF)

function IsSelf(entityIndex)
    return (bit.band(GetShortFlags(entityIndex), 0x200) == 0x200);
end

function IsPlayer(entityIndex)
    local flags = GetShortFlags(entityIndex)
    return (bit.band(GetShortFlags(entityIndex), 0x01) == 0x01);
end

function IsPartyMember(entityIndex)
    return (bit.band(GetShortFlags(entityIndex), 0x04) == 0x04);
end

function IsAllianceMember(entityIndex)
    return (bit.band(GetShortFlags(entityIndex), 0x08) == 0x08);
end

function IsPet(entityIndex)
    return (bit.band(GetShortFlags(entityIndex), 0x100) == 0x100);
end

function IsTrust(entityIndex)
    local fullFlags = AshitaCore:GetMemoryManager():GetEntity():GetSpawnFlags(entityIndex);
    return fullFlags == 4366
end

function IsMonster(entityIndex)
    return (bit.band(GetShortFlags(entityIndex), 0x10) == 0x10);
end

function ParamToName(param)
    local weaponskill = AshitaCore:GetResourceManager():GetAbilityById(param);
    if weaponskill then
      return weaponskill.Name[1];
    else
      return 'Unknown';
    end
end
-- i.e: if (ParamToName(actionParam) == 'Swift Blade') then

function ResolveIndex(valueTable)
  if (valueTable.Index == nil) or (AshitaCore:GetMemoryManager():GetEntity():GetName(valueTable.Index) ~= valueTable.name) then
    valueTable.Index = GetPlayerIndex(valueTable.name);
  end
  return valueTable.Index;
end

function GetIndexFromId(serverId)
    local index = bit.band(serverId, 0x7FF);
    local entMgr = AshitaCore:GetMemoryManager():GetEntity();
    if (entMgr:GetServerId(index) == serverId) then
        return index;
    end
    for i = 1,2303 do
        if entMgr:GetServerId(i) == serverId then
            return i;
        end
    end
    return 0;
end

-- 0x00 - talk to npc
-- 0x02 - engage
-- 0x03 - magic
-- 0x04 - disengage
-- 0x05 - cfh
-- 0x07 - ws
-- 0x09 - ja
-- 0x0C - assist
-- 0x0D - reraise
-- 0x0E - fish
-- 0x0F - change targets
-- 0x10 - ranged
-- 0x11 - chocobo dig
-- 0x12 - dismount
-- 0x13 - accept tractor
-- 0x1A - mount

local bitData;
local bitOffset;
local function UnpackBits(length)
    local value = ashita.bits.unpack_be(bitData, 0, bitOffset, length);
    bitOffset = bitOffset + length;
    return value;
end

function ParseActionPacket(e)
    local actionPacket = T{};
    bitData = e.data_raw;
    bitOffset = 40;
    actionPacket.UserId = UnpackBits(32);
    actionPacket.UserIndex = GetIndexFromId(actionPacket.UserId);
    local targetCount = UnpackBits(6);
    --Unknown 4 bits
    bitOffset = bitOffset + 4;
    actionPacket.Type = UnpackBits(4);
    actionPacket.Id = UnpackBits(32);
    --Unknown 32 bits
    bitOffset = bitOffset + 32;

    actionPacket.Targets = T{};
    for i = 1,targetCount do
        local target = T{};
        target.Id = UnpackBits(32);
        target.Index = GetIndexFromId(target.Id);
        local actionCount = UnpackBits(4);
        target.Actions = T{};
        for j = 1,actionCount do
            local action = {};
            action.Reaction = UnpackBits(5);
            action.Animation = UnpackBits(12);
            action.SpecialEffect = UnpackBits(7);
            action.Knockback = UnpackBits(3);
            action.Param = UnpackBits(17);
            action.Message = UnpackBits(10);
            action.Flags = UnpackBits(31);

            local hasAdditionalEffect = (UnpackBits(1) == 1);
            if hasAdditionalEffect then
                local additionalEffect = {};
                additionalEffect.Damage = UnpackBits(10);
                additionalEffect.Param = UnpackBits(17);
                additionalEffect.Message = UnpackBits(10);
                action.AdditionalEffect = additionalEffect;
            end

            local hasSpikesEffect = (UnpackBits(1) == 1);
            if hasSpikesEffect then
                local spikesEffect = {};
                spikesEffect.Damage = UnpackBits(10);
                spikesEffect.Param = UnpackBits(14);
                spikesEffect.Message = UnpackBits(10);
                action.SpikesEffect = spikesEffect;
            end

            target.Actions:append(action);
        end
        actionPacket.Targets:append(target);
    end
    
    return actionPacket;
end

function GetEvent(e)
    local eventId, eventParams, eventType;
    if (e.id == 0x32) or (e.id == 0x33) then
        eventId = struct.unpack('H', e.data, 0x0C + 1);
        eventType = 'Start'
        if (e.id == 0x33) then        
            eventParams = T{};
            for i = 1,8 do
                eventParams[i] = struct.unpack('L', e.data, 0x4C + (i * 4) + 1);
            end
        end
    elseif (e.id == 0x34) then
        eventId = struct.unpack('H', e.data, 0x2C + 1);
        eventType = 'Start'
        eventParams = T{};
        for i = 1,8 do
            eventParams[i] = struct.unpack('L', e.data, 0x04 + (i * 4) + 1);
        end
    elseif (e.id == 0x00A) and (struct.unpack('H', e.data, 0x64 + 1) ~= 0) then
        eventId = struct.unpack('H', e.data, 0x64 + 1);
        eventType = 'Start'
    elseif (e.id == 0x5C) then -- Event update
        eventId = 0
        eventType = 'Update'
        eventParams = T{};
        for i = 1,8 do
            eventParams[i] = struct.unpack('I', e.data, (0x04 * i) + 1);
        end
    elseif (e.id == 0x2A) then -- Zone text msgID
        eventId = bit.band(struct.unpack('H', e.data, 0x1A + 1), 0x7FFF);
        eventType = 'MsgID'
        eventParams = T{};
        for i = 1,4 do
            eventParams[i] = struct.unpack('L', e.data, (i * 4) + 0x04 + 0x01);
        end
    end
    return eventId, eventParams, eventType;
end

function InjectRangedAttackPacket()
    local targetIndex;
    local targetId = AshitaCore:GetMemoryManager():GetEntity():GetServerId(targetIndex);
    if (targetIndex > 0) and (targetId > 0) then
        local packet = struct.pack('LLHHHHLLL', 0, targetId, targetIndex, 0x10, 0, 0, 0, 0, 0);
        AshitaCore:GetPacketManager():AddOutgoingPacket(0x1A, packet:totable());
    end
end

function ResistSetCheck()
    if (varhelper.GetCycle('Resist') ~= 'None') then
        gFunc.EquipSet(varhelper.GetCycle('Resist'))
    end
end

--[[ 
Unsure if I broke this. Before changing this is how it was for PLD
function ResistSetCheck()
    if (varhelper.GetCycle('Resist') ~= 'None') then
        gFunc.EquipSet('Resist_' .. varhelper.GetCycle('Resist'))
    end
end
]]

-- Global Commands
function CheckGlobalCommands(args)
    if (args[1] == 'disable') then
        local isDisabled = false;
        for i = 1,16 do
            if gState.Disabled[i] == true then
                isDisabled = true;
            end
        end
        if isDisabled then
            AshitaCore:GetChatManager():QueueCommand(-1, '/lac enable')
        else
            AshitaCore:GetChatManager():QueueCommand(-1, '/lac disable')
        end
    end

	if (args[1] == 'tp') then
		varhelper.AdvanceCycle('TP')
		gFunc.Message('TP Set: ' .. varhelper.GetCycle('TP'))
	end

	if (args[1] == 'idle') then
		varhelper.AdvanceCycle('IdleVariant')
		gFunc.Message('Idle Set: ' .. varhelper.GetCycle('IdleVariant'))
	end

	if (args[1] == 'pdt') then
		varhelper.AdvanceToggle('PDT')
        if varhelper.GetToggle('PDT') then
            gFunc.LockSet(sets.PDT, 3)
            gFunc.Message('PDT Set enabled!')
        else
            gFunc.Message('PDT Set disabled!')
        end
	end
	if (args[1] == 'mdt') then
		varhelper.AdvanceToggle('MDT')
        if varhelper.GetToggle('MDT') then
            gFunc.LockSet(sets.MDT, 3)
            gFunc.Message('MDT Set enabled!')
        else
            gFunc.Message('MDT Set disabled!')
        end
	end
	if (args[1] == 'eva') then
		varhelper.AdvanceToggle('EVA')
        if varhelper.GetToggle('EVA') then
            gFunc.LockSet(sets.EVA, 3)
            gFunc.Message('EVA Set enabled!')
        else
            gFunc.Message('EVA Set disabled!')
        end
	end
end

-- Interface / Menu checks to hide addons
local pGameMenu = ashita.memory.find('FFXiMain.dll', 0, "8B480C85C974??8B510885D274??3B05", 16, 0);
local pEventSystem = ashita.memory.find('FFXiMain.dll', 0, "A0????????84C0741AA1????????85C0741166A1????????663B05????????0F94C0C3", 0, 0);
local pInterfaceHidden = ashita.memory.find('FFXiMain.dll', 0, "8B4424046A016A0050B9????????E8????????F6D81BC040C3", 0, 0);
local function GetMenuName()
    local subPointer = ashita.memory.read_uint32(pGameMenu);
    local subValue = ashita.memory.read_uint32(subPointer);
    if (subValue == 0) then
        return '';
    end
    local menuHeader = ashita.memory.read_uint32(subValue + 4);
    local menuName = ashita.memory.read_string(menuHeader + 0x46, 16);
    return string.gsub(menuName, '\x00', '');
end

local function GetEventSystemActive()
    if (pEventSystem == 0) then
        return false;
    end
    local ptr = ashita.memory.read_uint32(pEventSystem + 1);
    if (ptr == 0) then
        return false;
    end

    return (ashita.memory.read_uint8(ptr) == 1);

end

local function GetInterfaceHidden()
    if (pEventSystem == 0) then
        return false;
    end
    local ptr = ashita.memory.read_uint32(pInterfaceHidden + 10);
    if (ptr == 0) then
        return false;
    end

    return (ashita.memory.read_uint8(ptr + 0xB4) == 1);
end

local hideMenus = T{
    ['menu    map0    '] = true,
    ['menu    mapv2   '] = true,
    ['menu    mapv3   '] = true,
    ['menu    mapframe'] = true,
    ['menu    scanlist'] = true,
    ['menu    maplist '] = true,
    ['menu    pupequip'] = true,
    ['menu    equip   '] = true,
    ['menu    automato'] = true,
    ['menu    inventor'] = true,
    ['menu    mnstorag'] = true,
    ['menu    itemctrl'] = true,
    ['menu    magic   '] = true,
    ['menu    magselec'] = true,
    ['menu    abiselec'] = true,
    ['menu    ability '] = true,
    ['menu    mount   '] = true,
    ['menu    menuwind'] = true,
    ['menu    cmbmenu '] = true,
    ['menu    cmbhlst '] = true,
    ['menu    mgcmenu '] = true,
    ['menu    link5   '] = true,
    ['menu    cnqfram '] = true,
    ['menu    socialme'] = true,
    ['menu    missionm'] = true,
    ['menu    miss00  '] = true,
    ['menu    quest00 '] = true,
    ['menu    quest01 '] = true,
    ['menu    evitem  '] = true,
    ['menu    mogcont '] = true,
    ['menu    bank    '] = true,
    ['menu    itmsortw'] = true,
    ['menu    itmsort2'] = true,
    ['menu    bazaar  '] = true,
    ['menu    shop    '] = true,
    ['menu    shopbuy '] = true,
    ['menu    shopsell'] = true,
    ['menu    comment '] = true,
    ['menu    mcrmenu '] = true,
    ['menu    mcrselec'] = true,
    ['menu    mcrselop'] = true,
    ['menu    mcres20 '] = true,
    ['menu    mcresmn '] = true,
    ['menu    statcom2'] = true,
    ['menu    inspect '] = true,
    ['menu    fulllog '] = true,
    ['menu    loot    '] = true,
    ['menu    lootope '] = true,
    ['menu    mogdoor '] = true,
    ['menu    myroom  '] = true,
    ['menu    mogext  '] = true,
    ['menu    storage '] = true,
    ['menu    storage2'] = true,
    ['menu    mogpost '] = true,
    ['menu    jobchang'] = true,
    ['menu    jobcselu'] = true,
    ['menu    post1   '] = true,
    ['menu    stringdl'] = true,
    ['menu    delivery'] = true,
    ['menu    auc1    '] = true,
    ['menu    auc2    '] = true,
    ['menu    auc3    '] = true,
    ['menu    auchisto'] = true,
    ['menu    moneyctr'] = true,
    ['menu    aucweapo'] = true,
    ['menu    aucarmor'] = true,
    ['menu    aucmagic'] = true,
    ['menu    aucmater'] = true,
    ['menu    aucfood '] = true,
    ['menu    aucmeals'] = true,
    ['menu    auclist '] = true,
    ['menu    aucitem '] = true,
    ['menu    aucammo '] = true,
    ['menu    comyn   '] = true,
    ['menu    trade   '] = true,
    ['menu    handover'] = true,
    ['menu    iuse    '] = true,
    ['menu    sortyn  '] = true,
    ['menu    scresult'] = true,
    ['menu    scoption'] = true,
    ['menu    party2  '] = true,
    ['menu    party3  '] = true,
    ['menu    partywin'] = true,
    ['menu    fulllog' ] = true,
    ['menu    cnqframe'] = true,
    ['menu    configwi'] = true,
    ['menu    conf2win'] = true,
    ['menu    cfilter'] = true,
    ['menu    conftxtc'] = true,
    ['menu    cconf5m'] = true,
    ['menu    conf3win'] = true,
    ['menu    conf6win'] = true,
    ['menu    conf12wi'] = true,
    ['menu    conf13wi'] = true,
    ['menu    fxfilter'] = true,
    ['menu    conf7   '] = true,
    ['menu    conf4   '] = true,
    ['menu    merit1  '] = true,
    ['menu    merit2  '] = true,
    ['menu    merit3  '] = true,
    ['menu    merityn '] = true,
    ['menu    meritcat'] = true,
    ['menu    merit2ca'] = true,
    ['menu    jbpcat  '] = true,
    ['menu    inline  '] = true,
    -- Spaces after name then before ] where the ' is is intended. PAY ATTENTION! i.e. ['menu    inline  ']
};

isZoning = (AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0) == 0);

ashita.events.register('packet_in', 'zoning_packet_cb', function (e)
   if e.id == 0x00B then
       isZoning = true;
   elseif e.id == 0x00A then
       isZoning = false;
   end
end);

function ShouldHideUI(cutsceneOnly)

    -- Only hide during Cutscenes
    if cutsceneOnly then
        return ShouldHideUICutscene()
    end

    -- Not logged in
    if (AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0) == 0) then
        return true;
    end

    if (GetEventSystemActive()) then
        return true;
    end

    if hideMenus[GetMenuName()] then
        return true;
    end

    if (GetInterfaceHidden()) then
        return true;
    end

    if (isZoning) then
        return true
    end

    return false;
end

function ShouldHideUICutscene()
        -- Not logged in
    if (AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0) == 0) then
        return true;
    end

    if (GetEventSystemActive()) then
        return true;
    end

    if (GetInterfaceHidden()) then
        return true;
    end

    if (isZoning) then
        return true
    end

    return false;
end

function RegisterPacker(inputTable)
    ValidatePackerTable(inputTable)
    AshitaCore:GetChatManager():QueueCommand(1, '/lac gear');
end

function ValidatePackerTable(inputTable)
    local sJob = AshitaCore:GetMemoryManager():GetPlayer():GetSubJob()
    local NIN = 13

    if sJob == NIN then
        table.insert(inputTable, { Name='Shihei', Quantity = 99 })
        table.insert(inputTable, { Name='Sanjaku-Tenugui', Quantity = 99 })
        table.insert(inputTable, { Name='Shinobi-Tabi', Quantity = 99 })
        table.insert(inputTable, { Name='Echo Drops', Quantity = 12 })
    end
end

-- Mob DAT look up
-- TODO: Doesn't work, need to change lib to use where my actuall custommob dats are and not install, etc
-- TODO: Can hardcode path here: dats.path = ashita.fs.get_install_dir(lang, 1); line 68
function GetZoneIds()
    local zonePtr = ashita.memory.find(0, 0, 'A1????????668B88????????668B90????????5152E8????????A3', 0x00, 0x00);
    local offset1 = ashita.memory.read_uint32(zonePtr + 0x08);
    local offset2 = ashita.memory.read_uint32(zonePtr + 0x0F);
    local pointer = ashita.memory.read_uint32(zonePtr + 0x01);
    pointer = ashita.memory.read_uint32(pointer);
    local zone = ashita.memory.read_uint16(pointer + offset2);
    local subZone = ashita.memory.read_uint16(pointer + offset1);
    return zone, subZone;
end

local lastZone, lastSubZone;
local activeEntities;
function GetZoneEntities()
    local zone, subZone = GetZoneIds();
    if (lastZone == zone) and (subZone == lastSubZone) then
        return;
    end

    local file = dats.get_zone_npclist(zone, subZone);

    local f = io.open(file, 'rb');
    if (f == nil) then
        print(chat.header(addon.name):append(chat.error('Failed to access zone entity DAT file for current zone. [%s]'):fmt(file)));
        return T{};
    end

    local size = f:seek('end');
    f:seek('set', 0);

    if (size == 0 or ((size - math.floor(size / 0x20) * 0x20) ~= 0)) then
        f:close();
        print(chat.header(addon.name):append(chat.error('Failed to validate zone entity DAT file for current zone. [%s]'):fmt(file)));
        return T{};
    end

    local entities = T{};

    for _ = 0, ((size / 0x20) - 0x01) do
        local data = f:read(0x20);
        local name, id = struct.unpack('c28L', data);
        entities[id] = T{ Id=id, Index=bit.band(id, 0x0FFF), Name=name:trimend('\0') };
    end

    f:close();

    activeEntities = entities;
    lastZone = zone;
    lastSubZone = subZone;
end

function getNameByDAT(entityId)
    -- For lookup...
    GetZoneEntities();
    local name
    local datEntry = activeEntities[entityId];
    if datEntry then
        name = datEntry.Name;
    end

    return name
end

function BuildPartyMemberList(excludeTrusts)
    local partyMemberName = T{};
    local party = AshitaCore:GetMemoryManager():GetParty();
    local myName = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0);

    for i = 0, 5 do
        if party:GetMemberIsActive(i) == 1 then
            local name = party:GetMemberName(i);
            if name and name ~= myName then
                if excludeTrusts then
                    if not IsTrust(GetPlayerIndex(name)) then
                        partyMemberName:append(name);
                    end
                else
                    partyMemberName:append(name);
                end
            end
        end
    end

    if #partyMemberName == 0 then
        partyMemberName:append('None');
    end

    return partyMemberName;
end

function BuildWeaponSkillList()
    local ws = T{};
    local playMgr = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();

    for i = 1, 0x200 do
        local res = resMgr:GetAbilityById(i);

        if res and playMgr:HasAbility(res.Id) then
            ws:append(res.Name[1]);
        end
    end

    if #ws == 0 then
        ws:append('None');
    end

    return ws;
end

availableJAs = {}
function RebuildJobAbilityList(flags, jaTable)
    if type(jaTable) ~= 'table' then
        return
    end

    availableJAs = {}

    for _, jobAbility in ipairs(jaTable) do
        if HasJobAbility(jobAbility.Name) then
            availableJAs[#availableJAs + 1] = jobAbility

            if flags.jobAbilities[jobAbility.Name] == nil then
                flags.jobAbilities[jobAbility.Name] = false
            end
        end
    end
end


availableDebuffs = {}
function RebuildDebuffSpellList(flags, debuffTable)
    if type(debuffTable) ~= 'table' then
        return
    end

    availableDebuffs = {}

    flags.activeDebuffs = flags.activeDebuffs or T{}

    for _, debuff in ipairs(debuffTable) do
        if CheckJobLevels(debuff.name) then
            availableDebuffs[#availableDebuffs + 1] = debuff

            if flags.activeDebuffs[debuff.name] == nil then
                flags.activeDebuffs[debuff.name] = false
            end

            debuff.active = flags.activeDebuffs[debuff.name]
        end
    end
end

availableBuffs = {}
function RebuildBuffSpellList(flags, ui, buffTable)
    if type(buffTable) ~= 'table' then
        return
    end

    availableBuffs = {}

    flags.selfBuffs = flags.selfBuffs or T{}

    for _, buff in ipairs(buffTable) do
        local displayName = buff[1]
        local settingName = buff[2]

        local available = false

        if settingName == 'Enspell' then
            local spell = ui.enspell[flags.enspell_index[1]]
            available = spell ~= nil and spell ~= 'None'

        elseif settingName == 'Gain' then
            local spell = ui.gain[flags.gain_index[1]]
            available = spell ~= nil and spell ~= 'None'

        elseif settingName == 'BarEle' then
            local spell = ui.bar_ele_spell[flags.bar_ele_index[1]]
            available = spell ~= nil and spell ~= 'None'

        elseif settingName == 'BarStatus' then
            local spell = ui.bar_status_spell[flags.bar_status_index[1]]
            available = spell ~= nil and spell ~= 'None'

        else
            available = CheckJobLevels(displayName)
        end

        if available then
            availableBuffs[#availableBuffs + 1] = buff

            if flags.selfBuffs[settingName] == nil then
                flags.selfBuffs[settingName] = false
            end
        end
    end
end

availableAoeBuffs = {}
function RebuildAoeBuffSpellList(flags, ui, buffTable)
    if type(buffTable) ~= 'table' then
        return
    end

    availableAoeBuffs = {}

    flags.aoeBuffs = flags.aoeBuffs or T{}

    for _, buff in ipairs(buffTable) do
        local displayName = buff[1]
        local settingName = buff[2]

        local available = false

        if settingName == 'Boost' then
            local spell = ui.boost_spell[flags.boost_index[1]]
            available = spell ~= nil and spell ~= 'None'

        elseif settingName == 'BarEle' then
            local spell = ui.bar_ele_spell[flags.bar_ele_index[1]]
            available = spell ~= nil and spell ~= 'None'

        elseif settingName == 'BarStatus' then
            local spell = ui.bar_status_spell[flags.bar_status_index[1]]
            available = spell ~= nil and spell ~= 'None'

        else
            available = CheckJobLevels(displayName)
        end

        if available then
            availableAoeBuffs[#availableAoeBuffs + 1] = buff

            if flags.aoeBuffs[settingName] == nil then
                flags.aoeBuffs[settingName] = false
            end
        end
    end
end

function BuildCorsairRollList()
    local roll = T{};
    local playMgr = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();

    for i = 1, 1792 do
        local res = resMgr:GetAbilityById(i);

        if res and playMgr:HasAbility(res.Id) then
            local name = res.Name[1];

            if name and string.find(name, 'Roll') and not string.find(name, 'Phantom Roll') then
                if CanUseAbility(name) then
                    roll:append(name);
                end
            end
        end
    end

    if #roll == 0 then
        roll:append('None');
    end

    return roll;
end

function BuildSpellList(spellName, includeNone)
    local spellList = T{};
    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();

    if includeNone then
        spellList:append('None');
    end

    for i = 1, 1024 do
        if player:HasSpell(i) then
            local res = resMgr:GetSpellById(i);

            if res and res.Name[1] then
                local name = res.Name[1];

            if name:sub(1, #spellName) == spellName
                and (name:sub(#spellName + 1, #spellName + 1) == ' ' or #name == #spellName)
                and CheckJobLevels(name) 
            then
                spellList:append(name);
                end
            end
        end
    end

    if #spellList == 0 then
        spellList:append('None');
    end

    return spellList;
end

function BuildNukeSpellList(spellName, ui, flags)
    ui = BuildSpellList(spellName, true)

    local found = false

    for i, name in ipairs(ui) do
        if name == flags.active then
            flags.index[1] = i
            found = true
            break
        end
    end

    if not found and #ui > 0 then
        flags.index[1] = 1
        flags.active = ui[1]
    end

    return ui
end

function BuildAllNukeSpellLists(ui, flags)
    ui.stone_active    = BuildNukeSpellList('Stone', ui.stone_active, { active = flags.stone_active, index = flags.stone_index })
    ui.water_active    = BuildNukeSpellList('Water', ui.water_active, { active = flags.water_active, index = flags.water_index })
    ui.aero_active     = BuildNukeSpellList('Aero', ui.aero_active, { active = flags.aero_active, index = flags.aero_index })
    ui.fire_active     = BuildNukeSpellList('Fire', ui.fire_active, { active = flags.fire_active, index = flags.fire_index })
    ui.blizzard_active = BuildNukeSpellList('Blizzard', ui.blizzard_active, { active = flags.blizzard_active, index = flags.blizzard_index })
    ui.thunder_active  = BuildNukeSpellList('Thunder', ui.thunder_active, { active = flags.thunder_active, index = flags.thunder_index })
end

function BuildSongSpellList()
    local song = T{};
    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();

    for i = 1, 1024 do
        if player:HasSpell(i) then
            local res = resMgr:GetSpellById(i);

            if res and res.Skill then
                local skill = res.Skill;
                local name = res.Name[1];

                if (skill == 40) then -- Singing
                    if name and CheckJobLevels(name) then
                        song:append(name);
                    end
                end
            end
        end
    end

    if #song == 0 then
        song:append('None');
    end

    return song;
end

function BuildBuffSongSpellList()
    local song = T{};
    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();

    song:append('None');

    for i = 1, 1024 do
        if player:HasSpell(i) then
            local res = resMgr:GetSpellById(i);

            if res and res.Skill then
                local skill = res.Skill;
                local name = res.Name[1];

                if (skill == 40) then -- Singing
                    if bit.band(res.Targets, 0x20) ~= 0x20 then -- Non-enemy target songs
                        if name and CheckJobLevels(name) then
                            song:append(name);
                        end
                    end
                end
            end
        end
    end

    return song;
end

function BuildIndiSpellList()
    local indi = T{};
    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();

    indi:append('None')

    for i = 1, 1024 do
        if player:HasSpell(i) then
            local res = resMgr:GetSpellById(i);

            if res and res.Name[1] then
                local name = res.Name[1];

                if string.find(name, 'Indi') and CheckJobLevels(name) then
                    indi:append(name);
                end
            end
        end
    end

    return indi;
end

function BuildGeoSpellList()
    local geo = T{};
    local resMgr = AshitaCore:GetResourceManager();

    geo:append('None')

    for i = 1, 1024 do
        if AshitaCore:GetMemoryManager():GetPlayer():HasSpell(i) then
            local res = resMgr:GetSpellById(i);

            if res and res.Name[1] then
                local name = res.Name[1];

                if string.sub(name, 1, 4) == 'Geo-' and CheckJobLevels(name) then
                    geo:append(name);
                end
            end
        end
    end

    return geo;
end

function BuildEnspellList()
    local enspell = T{};
    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();

    for i = 1, 1024 do
        if player:HasSpell(i) then
            local res = resMgr:GetSpellById(i);

            if res and res.Name[1] then
                local name = res.Name[1];

                if string.find(name, '^En') and CheckJobLevels(name) then
                    enspell:append(name);
                end
            end
        end
    end

    if #enspell == 0 then
        enspell:append('None');
    end

    return enspell;
end

function BuildGainSpellList()
    local gain = T{};
    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();

    for i = 1, 1024 do
        if player:HasSpell(i) then
            local res = resMgr:GetSpellById(i);

            if res and res.Name[1] then
                local name = res.Name[1];

                if string.find(name, 'Gain') and CheckJobLevels(name) then
                    gain:append(name);
                end
            end
        end
    end

    if #gain == 0 then
        gain:append('None');
    end

    return gain;
end

function BuildBoostSpellList()
    local boost = T{};
    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();

    for i = 1, 1024 do
        if player:HasSpell(i) then
            local res = resMgr:GetSpellById(i);

            if res and res.Name[1] then
                local name = res.Name[1];

                if string.find(name, 'Boost') and CheckJobLevels(name) then
                    boost:append(name);
                end
            end
        end
    end

    if #boost == 0 then
        boost:append('None');
    end

    return boost;
end

function BuildBarEleSpellList()
    local barEle = T{};
    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();

    for i = 60, 71 do -- Ids of bar element spells
        if player:HasSpell(i) then
            local res = resMgr:GetSpellById(i);

            if res and res.Name[1] then
                local name = res.Name[1];

                if CheckJobLevels(name) then
                    barEle:append(name);
                end
            end
        end
    end

    if #barEle == 0 then
        barEle:append('None');
    end

    return barEle;
end

function BuildBarStatusSpellList()
    local barStatus = T{};
    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();

    for i = 72, 92 do -- Ids of bar status spells (some non-status inbetween)
        if player:HasSpell(i) then
            local res = resMgr:GetSpellById(i);

            if res and res.Name[1] then
                local name = res.Name[1];

                if string.find(name, '^Bar') and CheckJobLevels(name) then -- ^ matches beginning of string (name starts with bar)
                    barStatus:append(name);
                end
            end
        end
    end

    if #barStatus == 0 then
        barStatus:append('None');
    end

    return barStatus;
end

function BuildThrenodySpellList()
    local threnody = T{};
    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();

    for i = 1, 1024 do
        if player:HasSpell(i) then
            local res = resMgr:GetSpellById(i);

            if res and res.Name[1] then
                local name = res.Name[1];

                if string.find(name, 'Threnody') and CheckJobLevels(name) then
                    threnody:append(name);
                end
            end
        end
    end

    if #threnody == 0 then
        threnody:append('None');
    end

    return threnody;
end

function BuildStormSpellList()
    local storm = T{};
    local player = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();

    for i = 1, 1024 do
        if player:HasSpell(i) then
            local res = resMgr:GetSpellById(i);

            if res and res.Name[1] then
                local spellName = res.Name[1];

                if string.find(spellName, 'storm$') or string.find(spellName, 'storm II$') then -- $ matches ending of string (name ends with storm or storm II)
                    storm:append(spellName);
                end
            end
        end
    end

    if #storm == 0 then
        storm:append('None');
    end

    return storm;
end

function GetAbilityIdByName(Name)
    local abilityId = nil
    local playMgr = AshitaCore:GetMemoryManager():GetPlayer();
    local resMgr = AshitaCore:GetResourceManager();

    for i = 1, 1792 do
        local res = resMgr:GetAbilityById(i);

        if res and playMgr:HasAbility(res.Id) then
            if res.Name[1] == Name then
                abilityId = res.Id
                break
            end
        end
    end


    return abilityId;
end

function GetBestAbility(abilityTable)
    for _, ability in ipairs(abilityTable) do
        if CanUseAbility(ability) then
            return ability
        end
    end

    return 'None'
end

cureWaltzList = T{};
for _,entry in ipairs(T{'Curing Waltz VI', 'Curing Waltz V', 'Curing Waltz IV', 'Curing Waltz III', 'Curing Waltz II', 'Curing Waltz'}) do
    cureWaltzList:append(AshitaCore:GetResourceManager():GetAbilityByName(entry, 0));
end

function GetBestCureWaltz()
    local playMgr = AshitaCore:GetMemoryManager():GetPlayer()
    local playerTp = AshitaCore:GetMemoryManager():GetParty():GetMemberTP(0)

    for _, waltz in ipairs(cureWaltzList) do
        if waltz and playMgr:HasAbility(waltz.Id) and playerTp >= waltz.TPCost then
            return waltz.Name[1]
        end
    end
end

-- Returns the first result found, thus table given should be sorted highest to lowest
function GetBestSpell(spellTable)
    for _, spell in ipairs(spellTable) do
        if CheckJobLevels(spell) then
            return spell
        end
    end

    return 'None'
end

function GetHitboxSize(myIndex, enemyIndex)
    local eMgr = AshitaCore:GetMemoryManager():GetEntity()

    if not myIndex or not enemyIndex then 
        return 0
    end
    local myHitBox = eMgr:GetModelHitboxSize(myIndex)
    local enemyHitBox = eMgr:GetModelHitboxSize(enemyIndex)
    return myHitBox + enemyHitBox
end

function GetMeleeRange(myIndex, enemyIndex)
    local eMgr = AshitaCore:GetMemoryManager():GetEntity()

    if not myIndex or not enemyIndex then
        return 0
    end

    local myHitBox = eMgr:GetModelHitboxSize(myIndex)
    local enemyHitBox = eMgr:GetModelHitboxSize(enemyIndex)
    local minimum = myHitBox + enemyHitBox
    local maximum = minimum + 1.0
    return minimum, maximum
end

function ShouldDispel(actionPacket, enemyIndex)
    if IsMonster(actionPacket.UserIndex) and (enemyIndex == actionPacket.UserIndex) then
        local skillId = actionPacket.Id
        local actionMessage = actionPacket.Targets[1].Actions[1].Message
        local mobSkill = AshitaCore:GetResourceManager():GetString('monsters.abilities', skillId - 256);

        -- Check ones without a message
        if type(mobSkill) == 'string' then
            mobSkill = mobSkill:trimend('\x00');

            -- TODO: List to ignore i.e dhalmel/bomb and wivre zerks
            -- if not T{'Berserk'}:contains(mobSkill) then 
            if T{'Water Wall', 'Water Shield', 'Infernal Bulwark'}:contains(mobSkill) then
                return true
            end
        end

        -- Check message (Buffs)
        if actionMessage == 194 then
            return true
        end
    end

    return false
end

function ShouldStun(actionPacket, enemyIndex)
    if IsMonster(actionPacket.UserIndex) and (enemyIndex == actionPacket.UserIndex) then
        local skillId = actionPacket.Id
        local actionMessage = actionPacket.Targets[1].Actions[1].Message
        local mobSkill = AshitaCore:GetResourceManager():GetString('monsters.abilities', skillId - 256);

        -- Check ones without a message
        if type(mobSkill) == 'string' then
            mobSkill = mobSkill:trimend('\x00');

            if T{'Self-Destruct', 'Hypothermal Combustion ', 'Nocturnal Combustion ', 'Meltdown',  'Core Meltdown ', 'Fulmination ' ..
            'Raksha: Vengeance', 'Yaksha: Oblivion', 'Typhoean Rage', 'Kaleidoscopic Fury', 'Keraunos Quill', 'Ballistic Kick', 'Eradicator' }:contains(mobSkill) then
                return true
            end
        end
    end

    return false
end

function IsSelfDispelTPMove(actionPacket, enemyIndex)
    if IsMonster(actionPacket.UserIndex) and (enemyIndex == actionPacket.UserIndex) then
        local skillId = actionPacket.Id
        local actionMessage = actionPacket.Targets[1].Actions[1].Message
        local mobSkill = AshitaCore:GetResourceManager():GetString('monsters.abilities', skillId - 256);

        -- Check message
        if actionMessage == 231 then -- (<num> of <target>'s effects disappear!)
            return true
        end

        -- Check ones without a message
        if type(mobSkill) == 'string' then
            mobSkill = mobSkill:trimend('\x00');

            -- TODO: List to ighnore i.e dhalmel/bomb and wivre zerks
            -- if not T{'Berserk'}:contains(mobSkill) then 
            if T{ 
                'Benediction', 'Exuviation', 'Summer Breeze', 'Uproot', 'Yaksha Stance', 'Damsel Memento', 'Divine Favor', 'Stgian Sphere', 
                'Rapid Molt', 'Hellborn Yawp', 'Carcharian Verve', 'Depuration' 
            }:contains(mobSkill) then
                return true
            end
        end
    end

    return false
end

function ResetDebuffTimers(debuffTable)
     if type(debuffTable) ~= 'table' then
        return
     end

    for key, value in ipairs(debuffTable) do
        value.timer = os.time() - 1
    end
end

--[[
Creates a table of entity name then x, y, z positions. example:
positionsById =
{
    [17522734] =
    {
        Name = "Myrmeleontide",
        X = 198.66,
        Y = 18.00,
        Z = 545.92,
    },

    [17522735] =
    {
        Name = "Saltopus",
        X = 189.17,
        Y = 54.00,
        Z = 680.51,
    },
}
]]
local positionsById = {};
function RegisterEntitySpawnPositions()
    ashita.events.register('packet_in', 'EntitySpawnPosPacket', function (e)
        if (e.id == 0x00E) then

            -- Filter out trusts
            local index = struct.unpack('H', e.data,0x08+1)
            if index > 0x3FF then return end

            -- Filter out invisible mobs
            local mask = struct.unpack('B', e.data, 0x0A+1);
            if (bit.band(mask, 0x07) ~= 0) then
                local flags1 = struct.unpack('L', e.data, 0x20+1);
                if bit.band(flags1, 0x02) == 2 then return end
            end

            local entityId = struct.unpack('L', e.data, 0x04 + 1);
            -- If this bit isn't set, position bytes don't mean anything and will be garbage data
            if (positionsById[entityId] == nil) and (bit.band(struct.unpack('B', e.data, 0x0A + 1), 0x01) == 0x01) then
                local name = struct.unpack('s', e.data, 0x034+1)
                local position = {
                    Name = name,
                    X = struct.unpack('f', e.data, 0x0C+1),
                    Y = struct.unpack('f', e.data, 0x10+1),
                    Z = struct.unpack('f', e.data, 0x14+1),
                };
                positionsById[entityId] = position;
            end
        end
    end);
end

function UnregisterEntitySpawnPositions()
    ashita.events.unregister('packet_in', 'EntitySpawnPosPacket');
end

function GetEntitySpawnPositions()
    return positionsById
end

local function GetCurrentTargetIndex()
    local targetMgr = AshitaCore:GetMemoryManager():GetTarget();
    return targetMgr:GetTargetIndex(targetMgr:GetIsSubTargetActive());
end

local mules = T { "Kaeren", "Faeyris", "Raenko" }

local function AllTalk()
    local target = GetCurrentTargetIndex();
    local myName = AshitaCore:GetMemoryManager():GetParty():GetMemberName(0);
    local first = true;

    if string.find(myName, 'town') then
        mules = { "Mootowncow", "Meowtowncat", "Quacktownduck" } -- Moo's mules
    end

    for _,mule in ipairs(mules) do
        if (mule ~= myName) then
            if not first then
                coroutine.sleep(2);
            end
            first = false;
            -- print(string.format(myName .. " sending alltalk command to " .. mule))
            AshitaCore:GetChatManager():QueueCommand(-1, string.format("/mst %s /global talk %u", mule, target));
        end
    end
end

local function MountCommand(mount)
    if GetBuffActive(statusEffect.MOUNTED) then
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /dismount");
    else
        AshitaCore:GetChatManager():QueueCommand(-1, string.format("/ms send /mount %s", mount));
    end
end

followMe = false
local function FollowMeCommand()
    if followMe then
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms followme off");
        followMe = false
    else
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms followme on");
        followMe = true
    end
end

volumeMuted = false
local function VolumeMuteMeCommand()
    if followMe then
        AshitaCore:GetChatManager():QueueCommand(-1, "/vol unmute");
        volumeMuted = false
    else
        AshitaCore:GetChatManager():QueueCommand(-1, "/vol mute");
        volumeMuted = true
    end
end

botsEnabled = false
local function ToggleBotsCommand()

    if botsEnabled then
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /meleebot enabled off");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /blmbot enabled off");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /rdmbot enabled off");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /kozumibot enabled off");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /yukibot enabled off");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /bubblebot enabled off");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /rollbot enable off");
        botsEnabled = false
    else
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /meleebot enabled on");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /blmbot enabled on");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /rdmbot enabled on");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /kozumibot enabled on");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /yukibot enabled on");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /bubblebot enabled on");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /rollbot enabled on");
        botsEnabled = true
    end
end

followAndBotsDualCommand = false
local function ToggleFollowAndBotsCommand()

    if followAndBotsDualCommand then
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /meleebot enabled off");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /blmbot enabled off");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /rdmbot enabled off");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /kozumibot enabled off");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /yukibot enabled off");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /bubblebot enabled off");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /rollbot enable off");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms followme on");
        followAndBotsDualCommand = false
    else
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /meleebot enabled on");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /blmbot enabled on");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /rdmbot enabled on");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /kozumibot enabled on");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /yukibot enabled on");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /bubblebot enabled on");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms send /rollbot enabled on");
        AshitaCore:GetChatManager():QueueCommand(-1, "/ms followme off");
        followAndBotsDualCommand = true
    end
end

-- TODO: Check if in trade, if so then trade player then return
-- TODO: Move player trade ABOVE zone trades
-- TODO: Ore logic for Faeyris
local function AllTrade()
    local zone = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0)

    local tradeData =
    {
        [zones.DAVOI] =
        {
            Target = 'Lootblox',
            TradeType = 'tradenpc',
            Items =
            {
                ['O. Bronzepiece'] = 100,
            }
        },

        [zones.BEADEAUX] =
        {
            Target = 'Haggleblix',
            TradeType = 'tradenpc',
            Items =
            {
                ['1 Byne Bill'] = 100,
            }
        },

        [zones.CASTLE_OZTROJA] =
        {
            Target = 'Antiqix',
            TradeType = 'tradenpc',
            Items =
            {
                ['T. Whiteshell'] = 100,
            }
        },

        [zones.WINDURST_WATERS] =
        {
            Target = 'Ephemeral Moogle',
            TradeType = 'tradenpcall',
            Items =
            {
                ['"*Crystal *Cluster"'] = '',
            }
        },

        -- Non-Zone specific trades
        ['Kaeren'] =
        {
            Items =
            {
                ['"Moat Carp" "Barnacle" "Eastern Ginger Root" "King Truffle" "Adoulinian Kelp" "Felicifruit" "Kitron"'] = '',
            }
        },

        ['Faeyris'] =
        {
            Items =
            {
                ['"* ore" "* ingot"'] = '',
            }
        },

        ['Raenko'] =
        {
            Items =
            {
                ['"Riftborn Boulder" "Boulder Case" "Boulder Box" "Rift boulder coffer" "Beitetsu" "Beitetsu Parcel" "Beitetsu Box" "Beitetsu coffer" "Pluton" ' ..
                '"Pluton Case" "Pluton Box" "Pluton Coffer" "*Bronzepiece" "*Byne*" "*Whiteshell"'] = '',
            }
        },

        ['Quacktownduck'] =
        {
            Items =
            {
                ['"H-P Bayld"'] = '',
            }
        },
    }

    -- Name based trades to player
    local targetIndex = GetCurrentTargetIndex()
    local targetName = AshitaCore:GetMemoryManager():GetEntity():GetName(targetIndex)
    local currentTarget = tradeData[targetName]

    if currentTarget then
        -- Trade items
        local tradeItems = currentTarget.Items

        if not tradeItems then
            return
        end

        for itemName, _ in pairs(tradeItems) do
            AshitaCore:GetChatManager():QueueCommand(-1, '/bh tradeplayerall ' .. itemName)
        end

        return -- Don't attept to do NPC trades if did a player trade
    end

    -- Zone based trades to NPCs
    local currentZone = tradeData[zone]

    if currentZone then
        -- Target NPC
        if currentZone.Target and currentZone.Target ~= '' then
            AshitaCore:GetChatManager():QueueCommand(-1, '/mss /ta ' .. currentZone.Target .. ' <wait 0.1>')
        end

        -- Trade items
        local tradeType = currentZone.TradeType
        local tradeItems = currentZone.Items

        if not tradeItems then
            return
        end

        coroutine.sleep(0.1)

        for itemName, amount in pairs(tradeItems) do
            local text

            if tradeType == 'tradenpcall' then
                text = '/mss /bh ' .. tradeType .. ' "' .. itemName .. '"'
            else
                text = '/mss /bh ' .. tradeType .. ' "' .. itemName .. '" ' .. amount
            end

            AshitaCore:GetChatManager():QueueCommand(-1, text)
        end
    end
end

-- Global in game slash (/) commands
local function BoundCall(inputFunction, args)
    inputFunction(table.unpack(args, 3))
end

function RegisterGlobalCommands()
    ashita.events.register('command', 'command_cb', function (e)
        local args = e.command:args()

        if (#args == 0 or args[1] ~= '/global') then
            return
        end

        e.blocked = true

        local commands =
        {
            ['alltalk']              = AllTalk,
            ['followme']             = FollowMeCommand,
            ['volume']               = VolumeMuteMeCommand,
            ['mount']                = MountCommand,
            ['togglebots']           = ToggleBotsCommand,
            ['followAndBotsEnabled'] = ToggleFollowAndBotsCommand,
            ['alltrade']             = AllTrade,
        }

        local command = commands[args[2]]

        if command then
            BoundCall:bind1(command):bind1(args):oncef(1);
            return
        end

        if args[2] == 'talk' then
            local NpcIndex = tonumber(args[3])

            if ValidateEntity(NpcIndex, false) and GetDistanceToIndex(NpcIndex) <= 6 then
                local id = AshitaCore:GetMemoryManager():GetEntity():GetServerId(NpcIndex);
                local talkPacket = struct.pack('LLHHHHLLL', 0, id, NpcIndex, 0, 0, 0, 0, 0, 0);
                AshitaCore:GetPacketManager():AddOutgoingPacket(0x1A, talkPacket:totable());
            end
        end
    end)
end

function TryEngage(engageData)
    if (engageData.TankEngaged) and (engageData.TargetDistance <= 25) then
        -- Swap targets if I'm not on the tanks target
        if (engageData.meEngaged) then
            if (IsMonster(engageData.EnemyIndex) and engageData.myTarget ~= engageData.EnemyIndex and engageData.assistTargetDistance <= 25) then
                if (engageData.checkIfStand and CheckIfStand(engageData.checkIfStandPct)) then
                    return true
                end

                AshitaCore:GetChatManager():QueueCommand(0, ('/attack %u'):fmt(AshitaCore:GetMemoryManager():GetEntity():GetServerId(engageData.EnemyIndex)));
                return true
            end
        else
            AshitaCore:GetChatManager():QueueCommand(0, ('/attack %u'):fmt(AshitaCore:GetMemoryManager():GetEntity():GetServerId(engageData.EnemyIndex)));
            return true
        end
    end

    return false
end

local function TryCastCure(memberID, memberMissingHp)
    local cureThresholds =
    {
        { Threshold = 0,  Cure = 'Cure III' },
        { Threshold = 500,  Cure = 'Cure IV' },
        { Threshold = 900, Cure = 'Cure V' },
        { Threshold = 1200, Cure = 'Cure VI' },
    }

    local selectedCure = nil
    -- Find the strongest suitable cure that is learned and available.
    for _, entry in ipairs(cureThresholds) do
        if memberMissingHp >= entry.Threshold then
            if CheckJobLevels(entry.Cure) then
                selectedCure = entry.Cure
                -- print(string.format("MememberMissingHp: %d, Selected Cure %s", memberMissingHp, selectedCure))
            end
        end
    end

    local cures = {
        'Cure VI',
        'Cure V',
        'Cure IV',
        'Cure III',
        'Cure II',
        'Cure'
    }

    -- Try the selected cure first, then fall back to weaker cures.
    if not selectedCure then
        selectedCure = GetBestSpell(cures)
    end

    if selectedCure ~= 'None' then
        local startIndex = 1

        -- Find the selected cure's position in the list.
        for i, cure in ipairs(cures) do
            if cure == selectedCure then
                startIndex = i
                break
            end
        end

        -- Try the selected cure and every weaker cure until one succeeds.
        for i = startIndex, #cures do
            local cure = cures[i]

            if CheckJobLevels(cure) and TryCastSpell(cure, memberID) then
                return true
            end
        end
    end

    return false
end

local function CanCurePartyMembers(hpthreshold, highestcure, memberHpPercent, memberMissingHp, memberID)
    if memberHpPercent > hpthreshold or memberHpPercent <= 0 then
        return false
    end

    -- Make sure target is in cure range
    if not IsTargetInSpellRange('Cure', memberID) then
        local targetName = AshitaCore:GetMemoryManager():GetEntity():GetName(memberID)

        if targetName and os.time() > mChatTimer and IsInVisionRange(memberID) then
            if HasCureSpell() then
                AshitaCore:GetChatManager():QueueCommand(0, ('/p %s is too far away to Cure!'):fmt(targetName))
                mChatTimer = os.time() + 15
            end
        end

        return false
    end

    if CheckIfStand(25) then
        return true
    end

    return TryCastCure(memberID, memberMissingHp)
end

function TryCurePartyMembers(cureThreshold, cure, cureTarget)
    for i = 0, 5 do
        local memberIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(i)
        local memberName = AshitaCore:GetMemoryManager():GetParty():GetMemberName(i)
        local memberHpPercent = AshitaCore:GetMemoryManager():GetParty():GetMemberHPPercent(i)
        local memberHp = AshitaCore:GetMemoryManager():GetParty():GetMemberHP(i)
		local memberMaxHp = (100 / memberHpPercent) * memberHp;
		local memberMissingHp = memberMaxHp - memberHp;
        local buffs = GetBuffsByPartyIndex(memberIndex)


        if memberIndex ~= 0
            and (not cureTarget or cureTarget == memberName)
            and not IsCharmed(memberIndex)
            and not buffs:contains(statusEffect.CURSE_II) then

            if CanCurePartyMembers(cureThreshold, cure, memberHpPercent, memberMissingHp, memberIndex) then
                return true
            end
        end
    end

    return false
end

function TryCureWaltzPartyMembers(cureThreshold)
    for i = 0,5,1 do
		local memberIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(i);
		local memberHpPercent = AshitaCore:GetMemoryManager():GetParty():GetMemberHPPercent(i);
		local buffs = GetBuffsByPartyIndex(memberIndex)

		if (memberIndex ~= 0) and not IsCharmed(memberIndex) and not buffs:contains(statusEffect.CURSE_II) then

			if CanCureWaltzPartyMembers((cureThreshold), memberHpPercent, memberIndex) then
				return true
			end
		end
	end

    return false
end

function CanCureWaltzPartyMembers(hpthreshold, memberhpp, memberID)
    if memberhpp > hpthreshold or memberhpp <= 0 then
        return false
    end

    local curingWaltz = GetBestCureWaltz()

    -- Make sure target is in Curing Waltz range
    if not IsInCastRange(memberID) then
        local targetName = AshitaCore:GetMemoryManager():GetEntity():GetName(memberID)

        if targetName and os.time() > mChatTimer and IsInVisionRange(memberID) then
            if curingWaltz then
                AshitaCore:GetChatManager():QueueCommand(0, ('/p %s is too far away to Curing Waltz!'):fmt(targetName))
                mChatTimer = os.time() + 15
            end
        end

        return false
    end

    if TryUseAbility(curingWaltz, memberID) then
        return true
    end

    return false
end

local waltzableList = {
    { statusEffect.DEFENSE_DOWN },
    { statusEffect.MAGIC_DEF_DOWN },
    { statusEffect.MAX_HP_DOWN },
    { statusEffect.SLOW },
    { statusEffect.PARALYSIS },
    { statusEffect.SILENCE },
    { statusEffect.CURSE_I },
    { statusEffect.BLINDNESS },
    { statusEffect.POISON },
    { statusEffect.VIRUS },
    { statusEffect.PLAGUE },
    { statusEffect.BIO },
    { statusEffect.WEIGHT },
    { statusEffect.ATTACK_DOWN },
    { statusEffect.MAX_MP_DOWN },
    { statusEffect.ACCURACY_DOWN },
    { statusEffect.MAGIC_ACC_DOWN },
    { statusEffect.MAGIC_ATK_DOWN },
    { statusEffect.MAX_TP_DOWN },
    { statusEffect.MAGIC_EVASION_DOWN },
}

function TryHealingWaltz(assistName)
    for i = 0, 5 do
		local targetIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(i);
		if (targetIndex ~= 0) and not IsCharmed(targetIndex) then
			local playerName = AshitaCore:GetMemoryManager():GetParty():GetMemberName(i)
			if not assistName or playerName ~= assistName then
                for v,effect in pairs(waltzableList) do
                    if HasStatusEffectByTargetIndex(targetIndex, effect[1]) then
                        if TryUseWaltz('Healing Waltz', targetIndex) then
                            return true
                        end
                    end
                end
			end
		end
	end

    return false
end

function TryHealingWaltzTank(assistName)
    local assistIndex = GetPlayerIndex(assistName)
    
    for i,effect in pairs(waltzableList) do
        if (assistIndex ~= 0) and not IsCharmed(assistIndex) then
            if HasStatusEffectByTargetIndex(assistIndex, effect[1]) then
                if TryUseWaltz('Healing Waltz', assistIndex) then
                    return true
                end
            end
        end
    end

	return false
end

local sleepEffects = {
    statusEffect.SLEEP_I,
    statusEffect.SLEEP_II,
    statusEffect.LULLABY
}

function TryWakeSleptWithWaltz()
    local partyMembersSlept = 0
    local sleepingTargetIndex = 0

    for i = 0, 5 do
        local targetIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(i)

        if targetIndex ~= 0 and not IsCharmed(targetIndex) then
            local isSleeping = false

            for _, effect in pairs(sleepEffects) do
                if HasStatusEffectByTargetIndex(targetIndex, effect) then
                    isSleeping = true
                    break
                end
            end

            if isSleeping then
                partyMembersSlept = partyMembersSlept + 1
                sleepingTargetIndex = targetIndex
            end
        end
    end

    if partyMembersSlept > 1 then
        local myIndex = AshitaCore:GetMemoryManager():GetParty():GetMemberTargetIndex(0)
        return TryUseWaltz('Divine Waltz', myIndex)
    elseif partyMembersSlept == 1 then
        return TryUseWaltz('Curing Waltz', sleepingTargetIndex)
    end

    return false
end

function TryUseWaltz(waltz, targetIndex)
    if CanUseAbility(waltz) then
        if not IsInCastRange(targetIndex) then
            TooFarAwayMsg(targetIndex, waltz, 15)
        else
            if TryUseAbility(waltz, targetIndex) then
                return true
            end
        end
    end

    return false
end

partyBuffTable = {};
do
    partyBuffTable = {};
    local basePtr = ashita.memory.find('FFXiMain.dll', 0, 'B93C0000008D7004BF????????F3A5', 9, 0);
    if basePtr then
        basePtr = ashita.memory.read_uint32(basePtr)
        for memberIndex = 0,4 do
            local memberPtr = basePtr + (0x30 * memberIndex);
            local playerIndex = ashita.memory.read_uint16(memberPtr + 4);
            local buffs = T{};
            local empty = false;
            for buffIndex = 0,31 do
                if empty then
                    buffs[buffIndex + 1] = -1;
                else
                    local highBits = ashita.memory.read_uint8(memberPtr + 8 + (math.floor(buffIndex / 4)));
                    local fMod = math.fmod(buffIndex, 4) * 2;
                    highBits = bit.lshift(bit.band(bit.rshift(highBits, fMod), 0x03), 8);
                    local lowBits = ashita.memory.read_uint8(memberPtr + 16 + buffIndex);
                    local buff = highBits + lowBits;
                    if buff == 255 then
                        empty = true;
                        buffs[buffIndex + 1] = -1;
                    else
                        buffs[buffIndex + 1] = buff;
                    end
                end
            end
            partyBuffTable[playerIndex] = buffs;
        end
    end
end
 
function GetBuffsByTargetIndex(index)
    local match = partyBuffTable[index];
    if match then return match end

    local buffs = T{};
    local pMgr = AshitaCore:GetMemoryManager():GetParty();
    local myIndex = pMgr:GetMemberTargetIndex(0);
    if myIndex == index then
        for _,buff in pairs(AshitaCore:GetMemoryManager():GetPlayer():GetBuffs()) do
            if buff ~= -1 then
                buffs:append(buff);
            end
        end       
    end
    return buffs;
end

function RegisterPartyBuffsPacket()
    ashita.events.register('packet_in', 'Update_Party_Buffs', function (e)
        if (e.id == 0x076) then
            partyBuffTable = {};
            for i = 0,4 do
                local memberOffset = 0x04 + (0x30 * i) + 1;
                local memberIndex = struct.unpack('H', e.data, memberOffset + 4);
                if memberIndex > 0 then
                    local buffs = T{};
                    local empty = false;
                    for j = 0,31 do
                        if empty then
                            buffs[j + 1] = -1;
                        else
                            local highBits = bit.lshift(ashita.bits.unpack_be(e.data_raw, memberOffset + 7, j * 2, 2), 8);
                            local lowBits = struct.unpack('B', e.data, memberOffset + 0x10 + j);
                            local buff = highBits + lowBits;
                            if (buff == 255) then
                                buffs[j + 1] = -1;
                                empty = true;
                            else
                                buffs[j + 1] = buff;
                            end
                        end
                    end
                    partyBuffTable[memberIndex] = buffs;
                end
            end
        end
    end);
end

function TryRefreshCycle(flags)
    for playerName, enabled in pairs(flags.refreshCycle) do
        if enabled then
            local Target = GetPlayerIndex(playerName)

            if Target and Target > 0 then
                local targetBuffs = GetBuffsByTargetIndex(Target)

                if not IsDead(playerName) and not targetBuffs:contains(statusEffect.REFRESH) and not targetBuffs:contains(statusEffect.SUBLIMATION_ACTIVATED) and not targetBuffs:contains(statusEffect.SUBLIMATION_COMPLETE) then
                    local refresh = GetBestSpell({'Refresh III', 'Refresh II', 'Refresh'})

                    if refresh == 'None' then
                        return false
                    end

                    if not IsTargetInSpellRange(refresh, Target) then
                        if os.time() > mChatTimer and IsInVisionRange(Target) then
                            AshitaCore:GetChatManager():QueueCommand(0, ('/p %s is too far away to Refresh!'):fmt(playerName))
                            mChatTimer = os.time() + 15
                        end
                    else
                        if CheckIfStand(33) then
                            return true
                        end

                        if CheckJobLevels(refresh) and TryCastSpell(refresh, Target) then
                            return true
                        end
                    end
                end
            end
        end
    end

    return false
end

function TryHasteCycle(flags)
    for playerName, enabled in pairs(flags.hasteCycle) do
        if enabled then
            local Target = GetPlayerIndex(playerName)

            if Target and Target > 0 then
                local targetBuffs = GetBuffsByTargetIndex(Target)

                if not IsDead(playerName) and not targetBuffs:contains(statusEffect.HASTE) and not targetBuffs:contains(statusEffect.SLOW) then
                    local haste = GetBestSpell({'Haste II', 'Haste'})

                    if haste == 'None' then
                        return false
                    end

                    if not IsTargetInSpellRange(haste, Target) then
                        if (os.time() > mChatTimer) and IsInVisionRange(Target) then
                            AshitaCore:GetChatManager():QueueCommand(0, ('/p %s is too far away to Haste!'):fmt(playerName))
                            mChatTimer = os.time() + 15;
                        end
                    else
                        if (CheckIfStand(33)) then
                            return true
                        end

                        if CheckJobLevels(haste) and (TryCastSpell(haste, Target)) then
                            return true;
                        end
                    end
                end
            end
        end
    end

    return false
end

function TryPhalanxCycle(flags)
    for playerName, enabled in pairs(flags.phalanxCycle) do
        if enabled then
            local Target = GetPlayerIndex(playerName)

            if Target and Target > 0 then
            local targetBuffs = GetBuffsByTargetIndex(Target)

                if not IsDead(playerName) and not targetBuffs:contains(statusEffect.PHALANX) then

                    if not CheckJobLevels('Phalanx II') then
                        return false
                    end

                    if not IsTargetInSpellRange('Phalanx II', Target) then
                        if (os.time() > mChatTimer) and IsInVisionRange(Target) then
                            AshitaCore:GetChatManager():QueueCommand(0, ('/p %s is too far away to Phalanx!'):fmt(playerName))
                            mChatTimer = os.time() + 15;
                        end
                    else
                        if (CheckIfStand(33)) then
                            return true
                        end

                        if CheckJobLevels('Phalanx II') and (TryCastSpell('Phalanx II', Target)) then
                            return true;
                        end
                    end
                end
            end
        end
    end

    return false
end

function TryStormCycle(flags)
    for playerName, enabled in pairs(flags.stormCycle) do
        if enabled then
            local Target = GetPlayerIndex(playerName)

            if Target and Target > 0 then
                if not IsDead(playerName) and not TargetHasStormSpell(Target, playerName) then
                    local storm = flags.storm_active

                    if not CheckJobLevels(storm) then
                        return false
                    end

                    if not IsTargetInSpellRange(storm, Target) then
                        if (os.time() > mChatTimer) and IsInVisionRange(Target) then
                            AshitaCore:GetChatManager():QueueCommand(0, ('/p %s is too far away to %s!'):fmt(playerName, storm))
                            mChatTimer = os.time() + 15;
                        end
                    else
                        if (CheckIfStand(33)) then
                            return true
                        end

                        if CheckJobLevels(storm) and (TryCastSpell(storm, Target)) then
                            return true;
                        end
                    end
                end
            end
        end
    end

    return false
end

-- Draw Status icons. Unused, untested
-- local statusCache = {};
-- local function GetStatusIcon(id)
--     local status = statusCache[id];
--     if status then
--         return status;
--     end

--     status = AshitaCore:GetResourceManager():GetStatusIconByIndex(statusId);
--     if (status == nil) then
--         return;
--     end


--     local dx_texture_ptr = ffi.new('IDirect3DTexture8*[1]');
--     local size = -1;
--     if (ashita.interface_version == nil) then
--         size = status.ImageSize;
--     end
--     if (ffi.C.D3DXCreateTextureFromFileInMemoryEx(d3d8_device, status.Bitmap, size, 0xFFFFFFFF, 0xFFFFFFFF, 1, 0, ffi.C.D3DFMT_A8R8G8B8, ffi.C.D3DPOOL_MANAGED, ffi.C.D3DX_DEFAULT, ffi.C.D3DX_DEFAULT, 0xFF000000, nil, nil, dx_texture_ptr) == ffi.C.S_OK) then
--         local texture = d3d8.gc_safe_release(ffi.cast('IDirect3DTexture8*', dx_texture_ptr[0]));
--         local result, desc = texture:GetLevelDesc(0);
--         if result == 0 then
--             statusCache[id] = texture;
--             return texture;
--         end
--     end
-- end

-- local function DrawStatusIcon(id, size)
--     texture = GetStatusIcon(id);
--     imgui.Image(tonumber(ffi.cast("uint32_t", texture)),
--             { size, size }, { 0, 0 }, { 1, 1 }, { 1, 1, 1, 1 }, { 0, 0, 0, 0 });
-- end

-- DrawStatusIcon(4, 20)

-- Item bitmap icon. Untested, unused
    -- local item = AshitaCore:GetResourceManager():GetItemById(itemId);
    -- if (item == nil) then
    --     return;
    -- end

    -- local dx_texture_ptr = ffi.new('IDirect3DTexture8*[1]');
    -- local size = -1;
    -- if (ashita.interface_version == nil) then
    --     size = item.ImageSize;
    -- end
    -- if (ffi.C.D3DXCreateTextureFromFileInMemoryEx(d3d8_device, item.Bitmap, size, 0xFFFFFFFF, 0xFFFFFFFF, 1, 0, ffi.C.D3DFMT_A8R8G8B8, ffi.C.D3DPOOL_MANAGED, ffi.C.D3DX_DEFAULT, ffi.C.D3DX_DEFAULT, 0xFF000000, nil, nil, dx_texture_ptr) == ffi.C.S_OK) then
    --     local texture = d3d8.gc_safe_release(ffi.cast('IDirect3DTexture8*', dx_texture_ptr[0]));
    --     local result, desc = texture:GetLevelDesc(0);

-- Moves items around inventory, unused, untested
local function MoveItem(originContainer, originIndex, destinationContainer, count, destinationIndex)
    if not count then
        count = 1;
    end
    if not destinationIndex then
        destinationIndex = 81;
    end

    local packet = struct.pack('LLBBBB', 0, count, originContainer, destinationContainer, originIndex, destinationIndex);
    AshitaCore:GetPacketManager():AddOutgoingPacket(0x29, packet:totable());
end