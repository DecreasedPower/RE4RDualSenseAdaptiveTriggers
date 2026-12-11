-- Experimental native weapon trigger feedback for Steam build 22377325.
local prefix = "[RE4-DualSense/Prototype] "
if reframework:get_game_name() ~= "re4" or sdk.get_tdb_version() ~= 71 then
    log.warn(prefix .. "inactive: unsupported game or TDB")
    return
end

local function method(type_name, signature)
    local definition = assert(sdk.find_type_definition(type_name), type_name)
    local resolved = assert(definition:get_method(signature), type_name .. "." .. signature)
    return resolved
end

local function enum_value(type_name, name)
    local definition = assert(sdk.find_type_definition(type_name), type_name)
    local field = assert(definition:get_field(name), name)
    local value = assert(field:get_data(nil), name)
    return value
end

local count = method("via.hid.GamePad", "getConnectingDevicesCount()")
local device_at = method("via.hid.GamePad", "getConnectingDevices(System.UInt32)")
local read_analog = {
    method("via.hid.GamePadDevice", "get_AnalogL()"),
    method("via.hid.GamePadDevice", "get_AnalogR()"),
}
local parameter_type = "share.hid.Device.AdaptiveTriggerFeedbackParameter"
local set_trigger = method("share.hid.Device",
    "setAdaptiveTriggerFeedback(via.hid.AdaptiveTriggerMotor, " .. parameter_type .. ")")
local get_trigger = method("share.hid.Device", "getAdaptiveTriggerFeedbackParameter(via.hid.AdaptiveTriggerMotor)")
local motors = {
    enum_value("via.hid.AdaptiveTriggerMotor", "LAnalogTriggerMotor"),
    enum_value("via.hid.AdaptiveTriggerMotor", "RAnalogTriggerMotor"),
}
-- Equipment IDs linked to wp5000WeaponAdaptiveFeedBackUserData.
local knife_equipment = {
    [5000] = true, [5001] = true, [5002] = true, [5003] = true,
    [5006] = true, [6107] = true, [6108] = true, [6305] = true,
}
local player_mode = enum_value("chainsaw.PlayerDefine.AdaptiveFeedBackControlMode", "Player")
local calculate = method("chainsaw.PlayerManager", "updatePlayerAdaptiveFeedBackParam(chainsaw.PlayerBaseContext)")
local calculate_mercenaries = method("chainsaw.PlayerManager",
    "updatePlayerAdaptiveFeedBackParamMcPlus(chainsaw.PlayerBaseContext)")

local armed = false
local key_was_down = false
local active_input
local active_device_address
local applied = {}
local last_status

local function set_armed(enabled)
    if armed == enabled then return end
    armed = enabled
    last_status = nil
    log.info(prefix .. (armed and "armed" or "disarmed"))
end

local function connected_dualsense()
    local devices = count:call(nil)
    if type(devices) ~= "number" or devices < 1 or devices > 8 then
        return nil
    end
    local found
    for index = 0, devices - 1 do
        local device = device_at:call(nil, index)
        if device then
            local name = device:get_type_definition():get_full_name()
            if name == "via.hid.VendorNativeDualSenseDevice" or name == "via.hid.DualSenseDevice" then
                if found then
                    return nil
                end
                found = device
            end
        end
    end
    return found
end

local function profile_values(parameter)
    if parameter then
        return {parameter:call("get_Power()"), parameter:call("get_Frequency()"),
            parameter:call("get_StartPos()"), parameter:call("get_EndPos()")}
    end
end

local function same_profile(a, b)
    return a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3] and a[4] == b[4]
end

local function owns_motor(input, motor)
    return same_profile(applied[motor], profile_values(get_trigger:call(input, motor)))
end

local function clear_motor(input, motor)
    if applied[motor] then
        if owns_motor(input, motor) and not set_trigger:call(input, motor, nil) then
            log.warn(prefix .. "profile reset rejected for motor " .. motor)
        end
        applied[motor] = nil
    end
end

local function reset(reason, connected)
    if not active_input then return end
    local device = active_input:call("get_NativeDevice()")
    if connected and device and connected:get_address() == active_device_address
        and device:get_address() == active_device_address then
        for _, motor in ipairs(motors) do
            clear_motor(active_input, motor)
        end
    end
    applied = {}
    active_input = nil
    active_device_address = nil
    log.info(prefix .. "profiles released: " .. reason)
end

local function player_state(connected)
    local pause = sdk.get_managed_singleton("share.PauseManager")
    if not pause or pause:call("isPaused()") then
        return nil, "paused or loading"
    end
    local manager = sdk.get_managed_singleton("chainsaw.CharacterManager")
    local context = manager and manager:call("getPlayerContextRef()")
    if not context or not context:call("get_Valid()") or not context:call("get_OperationEnable()")
        or context:call("get_IsProcessedCharacterOnDead()") then
        return nil, "player unavailable"
    end
    local head = context:call("get_HeadUpdater()")
    if not head or not head:call("get_EnableOperation()") then
        return nil, "weapon unavailable"
    end
    if context:call("get_IsWeaponChanging()") then
        return nil, "weapon changing"
    end
    local device_system = sdk.get_managed_singleton("share.hid.DeviceSystem")
    local input = device_system and device_system:call("getGamePadDevice(share.hid.User)", context:call("get_DeviceUser()"))
    local native = input and input:call("get_NativeDevice()")
    if not connected or not native or native:get_address() ~= connected:get_address() then
        return nil, "DualSense is not the active player pad"
    end
    local weapon_id = head:call("get_EquipWeaponID()")
    return input, "weapon " .. tostring(weapon_id), context, manager:call("get_PlayerManager()"), weapon_id
end

local function apply_motor(input, motor, parameter, analog, status)
    local values = profile_values(parameter)
    if not values or values[1] == 0 then
        clear_motor(input, motor)
        return
    end
    for i = 1, 4 do
        local value = values[i]
        assert(type(value) == "number" and value >= 0 and value <= 1, "invalid native trigger profile")
    end
    local current = profile_values(get_trigger:call(input, motor))
    local owned = same_profile(applied[motor], current)
    if not owned then
        applied[motor] = nil
        if current then return end
    end
    -- The native dispatcher suppresses pulses before the configured start position.
    if analog < values[3] then values[2] = 0 end
    if same_profile(applied[motor], values) then return end
    local output = parameter
    if values[2] ~= parameter:call("get_Frequency()") then
        output = assert(sdk.create_instance(parameter_type), parameter_type)
        output:call("set_Power(System.Single)", values[1])
        output:call("set_Frequency(System.Single)", values[2])
        output:call("set_StartPos(System.Single)", values[3])
        output:call("set_EndPos(System.Single)", values[4])
    end
    if set_trigger:call(input, motor, output) then
        applied[motor] = values
        log.info(prefix .. string.format("%s motor=%d profile=%.6f %.6f %.6f %.6f",
            status, motor, values[1], values[2], values[3], values[4]))
    end
end

local function tick()
    local key_down = reframework:is_key_down(0x79) -- F10; F8 belongs to the DLSS mod.
    if key_down and not key_was_down then
        set_armed(not armed)
    end
    key_was_down = key_down
    if not armed and not active_input then
        return
    end

    local device = connected_dualsense()
    local input, status, context, manager, weapon_id = player_state(device)
    if not armed then
        input, status = nil, "disarmed"
    elseif reframework:is_drawing_ui() then
        input, status = nil, "REFramework menu open"
    elseif input and not manager then
        input, status = nil, "player manager unavailable"
    elseif input and manager:call("get_AdaptiveFeedBackControlMode()") ~= player_mode then
        input, status = nil, "not in player feedback mode"
    end
    if status ~= last_status then
        log.info(prefix .. "state: " .. status)
        last_status = status
    end
    if active_input and (not input or input:get_address() ~= active_input:get_address()
        or device:get_address() ~= active_device_address) then
        reset(status, device)
    end
    if not input then return end
    local selector = manager:call("EnableAdaptiveFeedBackControlMcPlus()") and calculate_mercenaries or calculate
    if not selector:call(manager, context) then
        reset("no native weapon profile", device)
        return
    end
    active_input = input
    active_device_address = device:get_address()
    local params = manager:get_field("AdaptiveTriggerFeedbackParams")
    for side, motor in ipairs(motors) do
        if side == 1 and knife_equipment[weapon_id] then
            -- The knife profiles leave L2 free. The manager can still supply the slung gun's L2.
            clear_motor(input, motor)
        else
            apply_motor(input, motor, params:get_element(motor), read_analog[side]:call(device), status)
        end
    end
end

re.on_frame(function()
    local ok, err = pcall(tick)
    if not ok then
        set_armed(false)
        pcall(function() reset("script error", connected_dualsense()) end)
        log.error(prefix .. "disabled: " .. tostring(err))
    end
end)

re.on_draw_ui(function()
    if imgui.tree_node("RE4 DualSense") then
        local changed, enabled = imgui.checkbox("Adaptive weapon triggers (F10)", armed)
        if changed then
            set_armed(enabled)
        end
        imgui.text("Close the REFramework menu to test the triggers.")
        imgui.tree_pop()
    end
end)

re.on_script_reset(function()
    pcall(function() reset("script reset", connected_dualsense()) end)
end)
log.info(prefix .. "ready; F10 or Script Generated UI > RE4 DualSense toggles native weapon feedback")
