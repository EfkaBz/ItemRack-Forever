-- ItemRack Forever: sharing sets. A set becomes one line of text to copy (export), and a
-- line pasted in becomes a set again (import), on another character or for another player.
-- Format: IRF1;n=name;i=icon;s=spec;<slot>=<item>... Values are %XX-escaped (; = % | and
-- line breaks); a value starting with # was a number.
local _, ns = ...
local L = ns.L
local S = ns.Skin
local C = S.C

local PREFIX = "IRF1"
local Share = {}
ns.Share = Share
ItemRack.Share = Share

local function escape(v)
  local s = type(v) == "number" and ("#" .. v) or tostring(v)
  return (s:gsub("[%%;=|\r\n]", function(c) return string.format("%%%02X", c:byte()) end))
end

local function unescape(s)
  s = s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
  local n = s:match("^#(%-?[%d%.]+)$")
  return n and tonumber(n) or s
end

local function trim(s) return ((s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- the text of a saved set (nil if there's no such set)
function Share.Encode(setname)
  local set = setname and ItemRackUser.Sets[setname]
  if not set or not set.equip or setname:match("^~") then return end
  local parts = { PREFIX, "n=" .. escape(setname) }
  if set.icon then parts[#parts + 1] = "i=" .. escape(set.icon) end
  if tonumber(set.spec) then parts[#parts + 1] = "s=" .. tonumber(set.spec) end
  for slot = 0, 19 do
    if set.equip[slot] then parts[#parts + 1] = slot .. "=" .. escape(set.equip[slot]) end
  end
  return table.concat(parts, ";")
end

-- a set's text back to { name, icon, spec, equip } (nil if it isn't one)
function Share.Decode(str)
  str = trim((str or ""):gsub("[\r\n]", "")) -- real line breaks are escaped: these came from the paste
  if str:sub(1, #PREFIX + 1) ~= PREFIX .. ";" then return end
  local data = { equip = {} }
  for field in str:sub(#PREFIX + 2):gmatch("[^;]+") do
    local k, v = field:match("^([^=]+)=(.*)$")
    if k then
      v = unescape(v)
      if k == "n" then
        data.name = trim(tostring(v))
      elseif k == "i" then
        data.icon = v
      elseif k == "s" then
        data.spec = tonumber(v)
      else
        local slot = tonumber(k)
        if slot and slot >= 0 and slot <= 19 and slot == math.floor(slot) then data.equip[slot] = v end
      end
    end
  end
  if not next(data.equip) then return end
  return data
end

-- why a name can't be used (nil if it can)
local function badName(name)
  if name == "" then return L["Choose a name for the set."] end
  if name:match("^~") or ItemRack.SetnameBlacklist[name] then return L["This name is reserved by ItemRack."] end
end

-- items of the set that aren't on the character or in the bags
local function countMissing(equip)
  local missing = 0
  for _, id in pairs(equip) do
    if id ~= 0 then
      local inv, bag = ItemRack.FindItem(id)
      if not (inv or bag) then missing = missing + 1 end
    end
  end
  return missing
end

function Share.Import(data, name)
  ItemRackUser.Sets[name] = ItemRackUser.Sets[name] or {}
  local set = ItemRackUser.Sets[name]
  set.icon = data.icon or "Interface\\Icons\\INV_Misc_QuestionMark"
  set.oldset = nil
  set.old = {}
  set.equip = {}
  for slot, id in pairs(data.equip) do set.equip[slot] = id end
  set.spec = (data.spec and data.spec > 0) and data.spec or nil

  ItemRack.UpdateCurrentSet()
  ItemRack:FireItemRackEvent("ITEMRACK_SET_SAVED", name)
  local Opt = ns.Opt
  if Opt and ItemRackOptSetsName then -- the options window is built: show the new set there
    Opt.PopulateSetList()
    ItemRackOptSetsName:SetText(name)
    Opt.LoadSet()
    Opt.ValidateSetButtons()
  end

  ItemRack.Print(L["Set \"%s\" imported."]:format(name))
  local missing = countMissing(set.equip)
  if missing > 0 then
    ItemRack.Print(L["%d item(s) of this set are not on you or in your bags."]:format(missing))
  end
end

-- The window -----------------------------------------------------------------------------

local frame

local function setStatus(msg, col)
  frame.status:SetText(msg or "")
  frame.status:SetTextColor(S.Color(col or C.muted))
end

-- re-reads the text box: is it a set to import?
local function refresh()
  local str = trim(frame.edit:GetText())
  frame.data = nil
  frame.import:Disable()
  if str == "" then
    setStatus(L["Paste the text of a set here (Ctrl+V) to import it."])
  elseif frame.exported and str == frame.exported then
    setStatus(L["Copy this text (Ctrl+C) and send it to share the set."], C.gold)
  else
    local data = Share.Decode(str)
    if not data then
      setStatus(L["This is not the text of an ItemRack set."], C.bad)
    else
      frame.data = data
      if str ~= frame.decoded then -- new text pasted: its name goes in the name box
        frame.decoded = str
        frame.name:SetText(data.name or "")
      end
      local n = 0
      for _ in pairs(data.equip) do n = n + 1 end
      setStatus(L["Set with %d item(s), ready to import."]:format(n), C.good)
      frame.import:SetEnabled(not badName(trim(frame.name:GetText())))
    end
  end
end

local function doImport()
  local data = frame.data
  local name = trim(frame.name:GetText())
  if not data then return end
  local problem = badName(name)
  if problem then
    setStatus(problem, C.bad)
    return
  end
  local function go()
    Share.Import(data, name)
    frame:Hide()
  end
  if ItemRackUser.Sets[name] then
    S.Confirm(L["A set named \"%s\" already exists. Replace it?"]:format(name),
      { { L["Replace"], go }, { L["Cancel"] } })
  else
    go()
  end
end

local function build()
  frame = CreateFrame("Frame", "ItemRackForeverShareFrame", UIParent)
  frame:SetSize(340, 268)
  frame:SetPoint("CENTER", 0, 80)
  frame:SetFrameStrata("DIALOG")
  frame:SetToplevel(true)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:Hide()
  S.Backdrop(frame, "popup")
  tinsert(UISpecialFrames, "ItemRackForeverShareFrame")

  local icon = frame:CreateTexture(nil, "ARTWORK")
  icon:SetSize(20, 20)
  icon:SetPoint("TOPLEFT", 18, -16)
  icon:SetTexture(ItemRack.ICON)
  local title = S.Text(frame, 13, "title")
  title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
  title:SetText(L["Share a set"])
  local close = S.CloseButton(frame)
  close:SetPoint("TOPRIGHT", -14, -14)

  local holder, edit = S.MultiEdit(frame)
  holder:SetPoint("TOPLEFT", 16, -44)
  holder:SetPoint("TOPRIGHT", -16, -44)
  holder:SetHeight(112)
  edit:SetFontObject(GameFontHighlightSmall)
  edit.onChange = refresh
  edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  frame.edit = edit

  local status = S.Text(frame, 10, "muted")
  status:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 2, -6)
  status:SetPoint("TOPRIGHT", holder, "BOTTOMRIGHT", -2, -6)
  status:SetJustifyH("LEFT")
  frame.status = status

  local nameLabel = S.Text(frame, 11, "gold")
  nameLabel:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 2, -34)
  nameLabel:SetText(L["Name of the set:"])
  local name = S.EditBox(frame, 180, 20)
  name:SetPoint("LEFT", nameLabel, "RIGHT", 14, 0)
  name:SetMaxLetters(64)
  name:SetScript("OnTextChanged", function()
    if frame.data then frame.import:SetEnabled(not badName(trim(frame.name:GetText()))) end
  end)
  name:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
    if frame.import:IsEnabled() then doImport() end
  end)
  frame.name = name

  local cancel = S.Button(frame, L["Close"], 90, 22, function() frame:Hide() end)
  cancel:SetPoint("BOTTOMRIGHT", -18, 16)
  local import = S.Button(frame, L["Import"], 90, 22, doImport, true)
  import:SetPoint("RIGHT", cancel, "LEFT", -8, 0)
  S.Tooltip(import, L["Import"], L["Add the pasted set to your sets."])
  frame.import = import

  frame:SetScript("OnHide", function()
    frame.edit:ClearFocus()
    frame.name:ClearFocus()
  end)
end

-- opens the window: with the text of that set to copy, or empty to paste one in
function Share.Open(setname)
  if not frame then build() end
  local exported = Share.Encode(setname)
  frame.exported = exported
  frame.decoded = nil
  frame.data = nil
  frame.name:SetText(exported and setname or "")
  frame.edit:SetText(exported or "")
  frame:Show()
  frame:Raise()
  refresh()
  frame.edit:SetFocus()
  frame.edit:HighlightText()
  PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN or 850)
end

-- /itemrack share [set name]
function Share.Command(setname)
  setname = trim(setname)
  if setname ~= "" and not Share.Encode(setname) then
    ItemRack.Print(L["Set \"%s\" doesn't exist."]:format(setname))
    return
  end
  Share.Open(setname ~= "" and setname or nil)
end
