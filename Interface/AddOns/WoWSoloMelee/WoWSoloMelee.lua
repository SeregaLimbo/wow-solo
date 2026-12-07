BINDING_HEADER_WOW_SOLO_MELEE = "WoW Solo"
BINDING_NAME_WOW_SOLO_MELEE_SWING = "Manual melee swing"
BINDING_NAME_WOW_SOLO_MELEE_LOOK_TOGGLE = "Боевой обзор"

function WoWSoloMeleeSwing()
  SendChatMessage(".solomelee swing", "SAY")
end

local combatMouseActive = false
local cameraPending = false
local cameraWatcher = CreateFrame("Frame")

function WoWSoloMeleeMouseSwing()
  if combatMouseActive and IsMouselooking() then
    WoWSoloMeleeSwing()
  end
end

function WoWSoloMeleeStopLook()
  local wasEnabled = cameraPending or combatMouseActive
  cameraPending = false
  cameraWatcher:SetScript("OnUpdate", nil)
  if not combatMouseActive then
    return wasEnabled
  end

  combatMouseActive = false
  SetMouselookOverrideBinding("BUTTON1")
  SetMouselookOverrideBinding("BUTTON2")
  SetMouselookOverrideBinding("F6")
  SetMouselookOverrideBinding("F3")
  SetMouselookOverrideBinding("F7")
  if IsMouselooking() then
    MouselookStop()
  end
  return wasEnabled
end

function WoWSoloMeleeStartLook()
  if cameraPending or combatMouseActive then
    return
  end
  local _, class = UnitClass("player")
  if class ~= "WARRIOR" and class ~= "ROGUE" then
    print("Ручной бой доступен воинам и разбойникам.")
    return
  end
  if WoWSoloGodPanel and WoWSoloGodPanel:IsShown() then
    print("Закрой консоль F3, чтобы включить боевой обзор.")
    return
  end

  cameraPending = true
  cameraWatcher:SetScript("OnUpdate", function()
    -- Let the chat box or the console's close button finish handling input.
    if GetCurrentKeyBoardFocus() or IsMouseButtonDown() then
      return
    end
    cameraPending = false
    combatMouseActive = true
    SetMouselookOverrideBinding("BUTTON1", "WOW_SOLO_MELEE_MOUSE_SWING")
    SetMouselookOverrideBinding("BUTTON2", "WOW_SOLO_MELEE_LOOK_EXIT")
    SetMouselookOverrideBinding("F6", "WOW_SOLO_MELEE_LOOK_TOGGLE")
    if WoWSoloGodToggle then SetMouselookOverrideBinding("F3", "WOW_SOLO_GOD_TOGGLE") end
    if WoWSoloGodToggleFlight then SetMouselookOverrideBinding("F7", "WOW_SOLO_GOD_FLIGHT") end
    MouselookStart()

    if not IsMouselooking() then
      WoWSoloMeleeStopLook()
      print("Клиент не включил боевой обзор. Попробуй F6.")
      return
    end
    cameraWatcher:SetScript("OnUpdate", function()
      if not IsMouselooking() then
        WoWSoloMeleeStopLook()
        print("Боевой обзор выключен. F6 вернёт камеру.")
      end
    end)
    SendChatMessage(".solomelee on", "SAY")
    print("Боевой обзор включён. ЛКМ — удар, ПКМ или F6 — вернуть курсор.")
  end)
end

function WoWSoloMeleeToggleLook()
  if cameraPending or combatMouseActive then
    WoWSoloMeleeStopLook()
  else
    WoWSoloMeleeStartLook()
  end
end

SLASH_WOWSOLOMOUSE1 = "/solomouse"
SLASH_WOWSOLOMOUSE2 = "/sololook"
SlashCmdList.WOWSOLOMOUSE = function(message)
  local mode = message:match("^%s*(%S*)"):lower()
  if mode == "" then
    WoWSoloMeleeToggleLook()
  elseif mode == "on" then
    WoWSoloMeleeStartLook()
  elseif mode == "off" then
    WoWSoloMeleeStopLook()
  else
    print("/solomouse on или /solomouse off")
  end
end

local keyboard = CreateFrame("Frame")
keyboard:RegisterEvent("PLAYER_ENTERING_WORLD")
keyboard:RegisterEvent("PLAYER_REGEN_ENABLED")
keyboard:SetScript("OnEvent", function(self)
  if not InCombatLockdown() then
    SetOverrideBinding(self, true, "F6", "WOW_SOLO_MELEE_LOOK_TOGGLE")
    self:UnregisterAllEvents()
  end
end)
