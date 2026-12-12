addon.name      = 'LogAction';
addon.author    = 'Thorny';
addon.version   = '1.00';
addon.desc      = 'Logs action packets to readable format.';
addon.link      = 'https://ashitaxi.com/';

require('common')
local serializer = require('serialize')

local log_folder = ("%slogs\\action_packets"):fmt(AshitaCore:GetInstallPath())
local current_log
local function SelectLogPath()
    if current_log == nil then 
        local time = os.date('*t');
        current_log = log_folder ..  ('\\%04d%02d%02d_%02d%02d%02d.log'):format(time.year, time.month, time.day, time.hour, time.min, time.sec);
        if not ashita.fs.exists(log_folder) then
            ashita.fs.create_directory(log_folder)
        end
    end
    return current_log
end

local function GetIndexFromId(serverId)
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

local function ParseActionPacket(e)
    local actionPacket = T{};
    local bitData = e.data_raw;
    local bitOffset = 40;
    local function UnpackBits(length)
        local value = ashita.bits.unpack_be(bitData, 0, bitOffset, length);
        bitOffset = bitOffset + length;
        return value;
    end

    actionPacket.UserId = UnpackBits(32);
    actionPacket.UserIndex = GetIndexFromId(actionPacket.UserId);
    actionPacket.UserName = AshitaCore:GetMemoryManager():GetEntity():GetName(actionPacket.UserIndex)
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
        target.Name = AshitaCore:GetMemoryManager():GetEntity():GetName(target.Index)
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

ashita.events.register('packet_in','packet_in_cb', function(e)
    if e.id == 0x28 then
        local packet = ParseActionPacket(e)
        local log_path = SelectLogPath()
        local output = io.open(log_path, 'a')
        if output then
            local time = os.date('*t');
            output:write(([[
[%02d:%02d:%02d] Incoming Action Packet
%s
            ]]):format(time.hour, time.min, time.sec, serializer(packet, { indent = "  " })))
            output:close()
        end
    end
end)