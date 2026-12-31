-- ItemRack (Forever): "Bug" button. The game can't open links, so the Discord invite is shown
-- selected, ready for Ctrl+C.
local _, ns = ...
local S = ns.Skin or ItemRack.Skin

local DISCORD = "https://discord.gg/SdFjskmcKp"

local TEXTS = {
  enUS = { bug = "Bug", report = "Report a bug", copy = "Copy the link of the Discord server",
    hint = "Report a bug on Discord: press Ctrl+C to copy the link." },
  frFR = { bug = "Bug", report = "Signaler un bug", copy = "Copier le lien du serveur Discord",
    hint = "Signalez un bug sur Discord : Ctrl+C pour copier le lien." },
}
local ALIASES = { enGB = "enUS", esMX = "esES", ptPT = "ptBR" }

-- the addon's language; for a text drawn in the game's own fonts (popup, tooltip), the client's
-- when the chosen one needs an alphabet those fonts may not have
local OWN_ALPHABET = { ruRU = true, koKR = true, zhCN = true, zhTW = true }
local function text(key, gameFont)
  local lang = ns.GetLanguage()
  lang = ALIASES[lang] or lang
  local client = ALIASES[GetLocale()] or GetLocale()
  if gameFont and OWN_ALPHABET[lang] and lang ~= client then lang = client end
  return (TEXTS[lang] or TEXTS.enUS)[key]
end

-- typing can't change the link
local function keepLink(box)
  if box:GetText() ~= DISCORD then
    box:SetText(DISCORD)
    box:HighlightText()
  end
end

StaticPopupDialogs.ITEMRACKFOREVER_BUG = {
  text = "", button1 = CLOSE,
  hasEditBox = true, editBoxWidth = 260,
  OnShow = function(self)
    local box = self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
    box:SetText(DISCORD)
    box:HighlightText()
    box:SetFocus()
  end,
  EditBoxOnTextChanged = keepLink,
  EditBoxOnEnterPressed = function(self) self:GetParent():Hide() end,
  EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

function ItemRack.ReportBug()
  StaticPopupDialogs.ITEMRACKFOREVER_BUG.text = text("hint", true)
  StaticPopup_Show("ITEMRACKFOREVER_BUG")
end

-- small button of the title row
function ItemRack.BugButton(parent)
  local b = S.Button(parent, text("bug"), 28, 16, function() ItemRack.ReportBug() end)
  b:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(text("report", true), 1, 1, 1)
    GameTooltip:AddLine(text("copy", true), 1, 0.82, 0)
    GameTooltip:Show()
  end)
  b:HookScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

function ItemRack.BugText(key) return text(key, true) end
