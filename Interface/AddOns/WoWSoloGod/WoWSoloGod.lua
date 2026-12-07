BINDING_HEADER_WOW_SOLO_GOD = "WoW Solo"
BINDING_NAME_WOW_SOLO_GOD_TOGGLE = "Консоль бога"
BINDING_NAME_WOW_SOLO_GOD_FLIGHT = "Полёт ×20"

local panel = CreateFrame("Frame", "WoWSoloGodPanel", UIParent)
panel:SetSize(680, 440)
panel:SetPoint("CENTER")
panel:SetFrameStrata("DIALOG")
panel:SetClampedToScreen(true)
panel:SetMovable(true)
panel:EnableMouse(true)
panel:RegisterForDrag("LeftButton")
panel:SetScript("OnDragStart", panel.StartMoving)
panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
panel:SetBackdrop({
  bgFile = "Interface\\Buttons\\WHITE8X8",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  edgeSize = 14,
  insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
panel:SetBackdropColor(0.055, 0.075, 0.10, 0.98)
panel:SetBackdropBorderColor(0.70, 0.52, 0.28)
panel:Hide()
table.insert(UISpecialFrames, panel:GetName())

local function Label(parent, x, y, value, font)
  local label = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
  label:SetPoint("TOPLEFT", x, -y)
  label:SetText(value)
  return label
end

Label(panel, 22, 18, "Консоль бога", "GameFontNormalLarge")
Label(panel, 22, 40, "F3  •  AzerothCore", "GameFontHighlightSmall")
local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -7, -7)

local notice = Label(panel, 22, 408, "", "GameFontHighlightSmall")
notice:SetWidth(630)
notice:SetJustifyH("LEFT")

local function Send(command)
  if #command > 255 then
    notice:SetText("Слишком длинная команда.")
    return
  end
  SendChatMessage(command, "SAY")
  notice:SetText("Команда отправлена. Ответ сервера появится в чате.")
end

function WoWSoloGodToggleFlight()
  Send(".sologod fly")
end

local function SelfCommand(command)
  if UnitExists("target") and not UnitIsUnit("target", "player") then
    notice:SetText("Выберите себя клавишей F1 или снимите цель.")
    return
  end
  Send(command)
end

local function Button(parent, x, y, width, title, action)
  local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  button:SetSize(width, 25)
  button:SetPoint("TOPLEFT", x, -y)
  button:SetText(title)
  button:SetScript("OnClick", action)
  return button
end

local function Field(parent, x, y, width, title, value)
  Label(parent, x, y, title)
  local field = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  field:SetSize(width, 24)
  field:SetPoint("TOPLEFT", x + 5, -(y + 18))
  field:SetAutoFocus(false)
  field:SetMaxLetters(100)
  field:SetText(value or "")
  field:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  field:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  return field
end

local function Text(field)
  return field:GetText():gsub("[%c]", " "):match("^%s*(.-)%s*$")
end

local function Number(field, minimum, maximum, whole)
  local value = tonumber((Text(field):gsub(",", ".")))
  if value and value >= minimum and value <= maximum and (not whole or value % 1 == 0) then
    return value
  end
  notice:SetText("Введите число от " .. minimum .. " до " .. maximum .. ".")
end

local function ID(field, kind)
  local value = Text(field)
  local id = tonumber(value:match("|H" .. kind .. ":(%d+)") or value:match("^(%d+)$"))
  if id and id > 0 and id <= 4294967295 then
    return id
  end
  notice:SetText("Введите ID из поиска или вставьте игровую ссылку.")
end

local function Search(field, kind)
  local query = Text(field)
  if query == "" then
    notice:SetText("Введите название для поиска.")
    return
  end
  Send(".lookup " .. kind .. " " .. query)
end

local pages, tabs = {}, {}
local function Section(index, title)
  local page = CreateFrame("Frame", nil, panel)
  page:SetPoint("TOPLEFT", 176, -68)
  page:SetSize(476, 328)
  page:Hide()
  pages[index] = page
  Label(page, 0, 0, title, "GameFontNormalLarge")
  tabs[index] = Button(panel, 20, 70 + (index - 1) * 38, 135, title, function()
    for tabIndex, tab in ipairs(tabs) do
      if tabIndex == index then
        pages[tabIndex]:Show()
        tab:Disable()
      else
        pages[tabIndex]:Hide()
        tab:Enable()
      end
    end
    notice:SetText("")
  end)
  return page
end

do
  local page = Section(1, "Предметы")
  local name = Field(page, 0, 44, 248, "Название предмета")
  Button(page, 270, 61, 110, "Найти", function() Search(name, "item") end)
  local item = Field(page, 0, 108, 225, "ID или ссылка")
  local count = Field(page, 242, 108, 72, "Количество", "1")
  Button(page, 334, 125, 130, "Выдать себе", function()
    local id = ID(item, "item")
    local amount = Number(count, 1, 1000, true)
    if id and amount then
      Send(".additem " .. UnitName("player") .. " " .. id .. " " .. amount)
    end
  end)
  local gold = Field(page, 0, 178, 130, "Золото", "100")
  Button(page, 150, 195, 141, "Добавить золото", function()
    local amount = Number(gold, 1, 100000, true)
    if amount then SelfCommand(".modify money " .. amount .. "g") end
  end)
end

do
  local page = Section(2, "GM и читы")
  local options = {
    { "Режим GM", ".gm" },
    { "Бессмертие", ".cheat god" },
    { "Без перезарядки", ".cheat cooldown" },
    { "Мгновенные заклинания", ".cheat casttime" },
    { "Без расхода ресурсов", ".cheat power" },
    { "Ходьба по воде", ".cheat waterwalk" },
  }
  for index, option in ipairs(options) do
    local y = 41 + (index - 1) * 35
    Label(page, 0, y + 5, option[1])
    local execute = option[3] and SelfCommand or Send
    Button(page, 215, y, 80, "Вкл", function() execute(option[2] .. " on") end)
    Button(page, 305, y, 80, "Выкл", function() execute(option[2] .. " off") end)
  end
  Label(page, 0, 256, "Обычный полёт")
  Button(page, 215, 251, 80, "Вкл", function() SelfCommand(".gm fly on") end)
  Button(page, 305, 251, 80, "Выкл", function() Send(".sologod fly off") end)
  Button(page, 0, 293, 149, "Текущие читы", function() Send(".cheat status") end)
end

do
  local page = Section(3, "Телепорт")
  local location = Field(page, 0, 44, 248, "Название или ID места")
  Button(page, 265, 61, 82, "Найти", function() Search(location, "teleport") end)
  Button(page, 354, 61, 112, "Перенестись", function()
    local destination = Text(location)
    if destination == "" then notice:SetText("Введите место назначения."); return end
    local id = destination:match("^%d+$")
    if id then
      destination = "|cffffffff|Htele:" .. id .. "|h[" .. id .. "]|h|r"
    else
      local firstWord = destination:lower():match("^([a-z]+)")
      for _, subcommand in ipairs({ "add", "del", "name", "group" }) do
        if firstWord and subcommand:sub(1, #firstWord) == firstWord then
          notice:SetText("Укажите ID места из поиска.")
          return
        end
      end
    end
    Send(".teleport " .. destination)
  end)
  Button(page, 0, 118, 142, "Мёртвые копи", function() Send(".teleport Deadmines") end)
  Button(page, 154, 118, 142, "Вернуться", function() SelfCommand(".recall") end)
end

do
  local page = Section(4, "Опыт")
  local quests = Field(page, 0, 44, 128, "Обычные квесты ×", "3")
  local kills = Field(page, 153, 44, 128, "Убийства ×", "1")
  local function ApplyXP()
    local questRate = Number(quests, 0, 100)
    local killRate = Number(kills, 0, 100)
    if questRate and killRate then Send(".sologod xp " .. questRate .. " " .. killRate) end
  end
  Button(page, 306, 61, 110, "Применить", ApplyXP)
  Button(page, 0, 118, 135, "Соло ×3 / ×1", function()
    quests:SetText("3"); kills:SetText("1"); ApplyXP()
  end)
  Button(page, 146, 118, 135, "Обычно ×1 / ×1", function()
    quests:SetText("1"); kills:SetText("1"); ApplyXP()
  end)
  Button(page, 292, 118, 124, "Текущие", function() Send(".sologod rates") end)
  Label(page, 0, 170, "До перезапуска или команды .reload config.", "GameFontHighlightSmall")
end

do
  local page = Section(5, "Способности")
  local name = Field(page, 0, 44, 248, "Название способности")
  Button(page, 270, 61, 112, "Найти", function() Search(name, "spell") end)
  local spell = Field(page, 0, 104, 220, "ID или ссылка")
  local function SpellCommand(command, selfOnly)
    local id = ID(spell, "spell")
    if id and selfOnly then
      SelfCommand(command .. " " .. id)
    elseif id then
      Send(command .. " " .. id)
    end
  end
  Button(page, 240, 121, 104, "Выучить", function() SpellCommand(".learn", true) end)
  Button(page, 356, 121, 104, "Забыть", function() SpellCommand(".unlearn", true) end)
  local multiplier = Field(page, 0, 162, 128, "Прямой урон ×", "1")
  Button(page, 148, 179, 123, "Применить", function()
    local id = ID(spell, "spell")
    local value = Number(multiplier, 0, 100)
    if id and value then Send(".sologod spell " .. id .. " " .. value) end
  end)
  Button(page, 282, 179, 178, "Сбросить перезарядку", function() SpellCommand(".cooldown", true) end)
  local outgoing = Field(page, 0, 227, 155, "Весь исходящий урон ×", "1")
  local function ApplyDamage()
    local amount = Number(outgoing, 0, 100)
    if amount then Send(".sologod damage " .. amount) end
  end
  Button(page, 171, 244, 110, "Применить", ApplyDamage)
  Button(page, 292, 244, 66, "×1", function()
    outgoing:SetText("1")
    ApplyDamage()
  end)
  Label(page, 0, 282, "Множители урона действуют до выхода персонажа.", "GameFontHighlightSmall")
end

do
  local page = Section(6, "Характеристики")
  local bonuses = { "Сила", "Ловкость", "Выносливость", "Интеллект", "Дух" }
  for index, title in ipairs(bonuses) do
    local y = 34 + (index - 1) * 46
    local field = Field(page, 0, y, 97, title .. " +", "0")
    Button(page, 116, y + 17, 100, "Применить", function()
      local amount = Number(field, 0, 10000, true)
      if amount then Send(".sologod stat " .. (index - 1) .. " " .. amount) end
    end)
  end
  local stock = {
    { "Уровень", "15", 1, 80, true, ".character level" },
    { "Здоровье", "500", 1, 1000000, true, ".modify hp" },
    { "Мана", "500", 1, 1000000, true, ".modify mana" },
    { "Размер ×", "1", 0.1, 10, false, ".modify scale" },
  }
  for index, option in ipairs(stock) do
    local y = 34 + (index - 1) * 46
    local field = Field(page, 235, y, 97, option[1], option[2])
    Button(page, 351, y + 17, 100, "Применить", function()
      local amount = Number(field, option[3], option[4], option[5])
      if amount then SelfCommand(option[6] .. " " .. amount) end
    end)
  end
  Label(page, 0, 285, "Бонусы к пяти характеристикам действуют до выхода. 0 — сброс.", "GameFontHighlightSmall")
end

do
  local page = Section(7, "Движение")
  local speed = Field(page, 0, 44, 180, "Скорость передвижения ×", "1")
  local function ApplySpeed()
    local amount = Number(speed, 0.1, 50)
    if amount then Send(".sologod speed " .. amount) end
  end
  speed:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
    ApplySpeed()
  end)
  Button(page, 201, 61, 110, "Применить", ApplySpeed)
  Button(page, 321, 61, 69, "×1", function()
    speed:SetText("1")
    ApplySpeed()
  end)
  Label(page, 0, 98, "Бег, ходьба, плавание и полёт · от ×0,1 до ×50", "GameFontHighlightSmall")
  Button(page, 0, 146, 156, "Полёт ×20 (F7)", WoWSoloGodToggleFlight)
  Button(page, 166, 146, 155, "Выключить полёт", function() Send(".sologod fly off") end)
  Label(page, 0, 191, "Пробел — взлёт. Повторное F7 возвращает гравитацию и скорость ×1.", "GameFontHighlightSmall")
end

pages[1]:Show()
tabs[1]:Disable()

local resumeLook
panel:HookScript("OnHide", function()
  if resumeLook then
    resumeLook = nil
    WoWSoloMeleeStartLook()
  end
end)

function WoWSoloGodToggle()
  if panel:IsShown() then
    panel:Hide()
    return
  end
  resumeLook = WoWSoloMeleeStopLook and WoWSoloMeleeStopLook()
  panel:Show()
end

SLASH_WOWSOLOGOD1 = "/sologod"
SlashCmdList.WOWSOLOGOD = WoWSoloGodToggle

local keyboard = CreateFrame("Frame")
keyboard:RegisterEvent("PLAYER_ENTERING_WORLD")
keyboard:RegisterEvent("PLAYER_REGEN_ENABLED")
keyboard:SetScript("OnEvent", function(self)
  if not InCombatLockdown() then
    SetOverrideBinding(self, true, "F3", "WOW_SOLO_GOD_TOGGLE")
    SetOverrideBinding(self, true, "F7", "WOW_SOLO_GOD_FLIGHT")
    self:UnregisterAllEvents()
  end
end)
