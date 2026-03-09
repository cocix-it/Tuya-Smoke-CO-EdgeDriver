local capabilities = require "st.capabilities"
local ZigbeeDriver = require "st.zigbee"
local defaults     = require "st.zigbee.defaults"
local zcl_clusters = require "st.zigbee.zcl.clusters"
local data_types   = require "st.zigbee.data_types"
local log          = require "log"

local TUYA_CLUSTER   = 0xEF00
local DP_SMOKE       = 0x11
local DP_SMOKE_STATE = 0x01
local DP_CO          = 0x13
local DP_SILENCE     = 0x12
local DP_BATTERY     = 0x0F

local function parse_tuya_report(driver, device, zb_rx)
  if not zb_rx or not zb_rx.body or not zb_rx.body.zcl_body then return end
  local raw = zb_rx.body.zcl_body.body_bytes
  if not raw then return end
  local i = 3  -- skip 2-byte transid
  while i <= #raw do
    local dp    = raw:byte(i)
    local dtype = raw:byte(i + 1)
    local len   = raw:byte(i + 2) * 256 + raw:byte(i + 3)
    i = i + 4
    if i + len - 1 > #raw then break end

    log.debug(string.format("DP=0x%02X dtype=0x%02X len=%d val=0x%02X", dp, dtype, len, raw:byte(i)))

    if dp == DP_SMOKE then
      local detected = raw:byte(i) ~= 0
      log.info("Smoke:\t" .. (detected and "detected" or "clear"))
      device:emit_event(capabilities.smokeDetector.smoke(detected and "detected" or "clear"))

    elseif dp == DP_SMOKE_STATE then
      local val = raw:byte(i)
      local state = (val == 0) and "clear" or "detected"
      log.info("Smoke state ->\t" .. state)
      device:emit_event(capabilities.smokeDetector.smoke(state))

    elseif dp == DP_CO then
      local detected = raw:byte(i) ~= 0
      log.info("CO:\t" .. (detected and "detected" or "clear"))
      device:emit_event(capabilities.carbonMonoxideDetector.carbonMonoxide(detected and "detected" or "clear"))

    elseif dp == DP_SILENCE then
      local val = raw:byte(i)
      if val == 0x00 then
        -- Sirena spenta: il dispositivo è tornato in stato normale
        log.info("Silence OFF → reset smoke and CO to clear")
        device:emit_event(capabilities.smokeDetector.smoke("clear"))
        device:emit_event(capabilities.carbonMonoxideDetector.carbonMonoxide("clear"))
      else
        log.info("Silence state:\t" .. val)
      end

    elseif dp == DP_BATTERY then
      local value = 0
      for j = 0, len - 1 do value = value * 256 + raw:byte(i + j) end
      local pct = math.min(100, math.max(0, value))
      log.info("Battery:\t" .. pct .. "%")
      device:emit_event(capabilities.battery.battery(pct))
    end

    i = i + len
  end
end

-- Invio comando silence: DP 0x12, Enum, valore 0x00
local function send_tuya_enum(device, dp, value)
  device:send(zcl_clusters.TuyaEF00.commands.DataRequest(device, {{dp, data_types.Enum8(value)}}))
end

local function handle_silence(driver, device, command)
  log.info("Pausa premuta → invio DP_SILENCE OFF")
  send_tuya_enum(device, DP_SILENCE, 0x00)
end

local function can_handle(opts, driver, device)
  return device:get_manufacturer() == "_TZE284_6ycgarab"
     and device:get_model() == "TS0601"
end

local tuya_smoke_co = {
  NAME = "tuya-smoke-co",
  can_handle = can_handle,
  zigbee_handlers = {
    cluster = {
      [TUYA_CLUSTER] = {
        [0x01] = parse_tuya_report,
        [0x02] = parse_tuya_report,
      }
    }
  },
  capability_handlers = {
    [capabilities.momentary.ID] = {
      [capabilities.momentary.commands.push.NAME] = handle_silence,
    }
  },
}

local driver = ZigbeeDriver("tuya-smoke-co-driver", {
  supported_capabilities = {
    capabilities.smokeDetector,
    capabilities.carbonMonoxideDetector,
    capabilities.battery,
    capabilities.momentary,
  },
  sub_drivers = { tuya_smoke_co },
  health_check = false,
})

driver:run()
