local AddonName, AltwrightNS = ...

local C = AltwrightNS.C

local recipeLib = LibStub("LibRecipes-3.0")

AltwrightNS.AltwrightGameTooltip = {}
local AltwrightGameTooltip = AltwrightNS.AltwrightGameTooltip

local GameTooltipReady = false

local function GetRecipeLevel(link)
    local AltwrightFrame = AltwrightNS.AltwrightAddon:GetMainFrame()
    AltwrightNS.AltwrightTooltip:SetOwner(AltwrightFrame, "ANCHOR_LEFT")
    AltwrightNS.AltwrightTooltip:ClearLines()
    AltwrightNS.AltwrightTooltip:SetHyperlink(link)
	
	local tooltipName = AltwrightNS.AltwrightTooltip:GetName()
	
   for i = 1, select("#", AltwrightNS.AltwrightTooltip:GetRegions()) do
      local region = select(i, AltwrightNS.AltwrightTooltip:GetRegions())
      if region and region:GetObjectType() == "FontString" then
         local tooltipText = region:GetText()
         if tooltipText then
            local _, _, rLevel = string.find(tooltipText, "%((%d+)%)")
            if rLevel then
               AltwrightNS.AltwrightTooltip:Hide()
               --print("Recipe required level: " .. rLevel)
               return tonumber(rLevel)
            end
         end
      end
   end
end

local function CreateCharacterKnownByTooltipLines(chars)
   local knownBy = {
      "Already known by:",
   }
   if chars and #chars > 0 then
      for i, char in ipairs(chars) do
         local cr, cg, cb, web = GetClassColor(char.Class.File)
         table.insert(knownBy, "\124c" .. web .. char.Name .. "\124r")
      end
      return knownBy
   end
   return nil
end

local function CreateCharacterLearnTooltipLines(charsCouldLearn, profId, requiredSkill)
   local learnedBy = {
      "Could be learned by:"
   }
   if charsCouldLearn and #charsCouldLearn > 0 then
      for i, char in ipairs(charsCouldLearn) do
         local cr, cg, cb, web = GetClassColor(char.Class.File)
         local prof = AltwrightNS.AltwrightData:GetCharacterProfession(char, profId)
         --print("prof for " .. char.Name .. ": " .. (prof and prof.Name or "nil") .. ", skill: " .. (prof and prof.Skill or "nil") .. ", requiredSkill: " .. (requiredSkill or "nil"))
         local skill = prof and prof.Skill or 0
         -- an unknown required skill (item not loaded yet) doesn't mark anyone as too low
         if not requiredSkill or skill >= requiredSkill then
            table.insert(learnedBy, "\124c" .. web .. char.Name .. "\124r (" .. skill .. ")")
         else
            table.insert(learnedBy, "\124c" .. web .. char.Name .. "\124r (\124cnIMPOSSIBLE_DIFFICULTY_COLOR:" .. skill .. "\124r)")
         end
         
      end
      return learnedBy
   end
   return nil
end

local function CreateClassBookLearnTooltipLines(charsCouldLearn, requiredLevel)
   local learnedBy = {
      "Could be learned by:"
   }
   if charsCouldLearn and #charsCouldLearn > 0 then
      for i, char in ipairs(charsCouldLearn) do
         local cr, cg, cb, web = GetClassColor(char.Class.File)
         if char.Level >= (requiredLevel or 0) then
            table.insert(learnedBy, "\124c" .. web .. char.Name .. "\124r (" .. char.Level .. ")")
         else
            table.insert(learnedBy, "\124c" .. web .. char.Name .. "\124r (\124cnIMPOSSIBLE_DIFFICULTY_COLOR:" .. char.Level .. "\124r)")
         end
      end
      return learnedBy
   end
   return nil
end

-- adds the header line, followed by the character names 3 per line
local function AddCharacterLines(tooltip, lines)
   tooltip:AddLine(lines[1])
   local tempString = ""
   for i = 2, #lines do
      tempString = tempString .. lines[i]
      if (i-1)%3 == 0 then
         tooltip:AddLine(tempString)
         tempString = ""
      elseif i < #lines then
         tempString = tempString .. ", "
      end
   end
   if tempString ~= "" then
      tooltip:AddLine(tempString)
   end
   tooltip:AddLine(" ")
end

local function GetTooltipLines(link)
   local AltwrightFrame = AltwrightNS.AltwrightAddon:GetMainFrame()
   AltwrightNS.AltwrightTooltip:SetOwner(AltwrightFrame, "ANCHOR_LEFT")
   AltwrightNS.AltwrightTooltip:ClearLines()
   AltwrightNS.AltwrightTooltip:SetHyperlink(link)
   local lines = {}
   for i = 1, select("#", AltwrightNS.AltwrightTooltip:GetRegions()) do
      local region = select(i, AltwrightNS.AltwrightTooltip:GetRegions())
      if region and region:GetObjectType() == "FontString" then
         local text = region:GetText()
         if text then
            table.insert(lines, text)
         end
      end
   end
   AltwrightNS.AltwrightTooltip:Hide()
   return lines
end

local classesPattern = "^" .. ITEM_CLASSES_ALLOWED:gsub("%%s", "(.+)") .. "$"
local levelPattern = "^" .. ITEM_MIN_LEVEL:gsub("%%d", "(%%d+)") .. "$"

local function ClassBookTooltip_Add(tooltip, itemLink, itemName)
   local classNames, requiredLevel
   for _, line in ipairs(GetTooltipLines(itemLink)) do
      local classes = line:match(classesPattern)
      if classes then
         classNames = { strsplit(",", classes) }
         for i, className in ipairs(classNames) do
            classNames[i] = strtrim(className)
         end
      end
      local level = line:match(levelPattern)
      if level then
         requiredLevel = tonumber(level)
      end
   end
   -- books without a class restriction aren't class skill books
   if not classNames then
      return
   end

   local knownChars, couldLearnChars = AltwrightNS.AltwrightData:ClassBookKnownOrLearnable(itemName, classNames)
   local knownText = CreateCharacterKnownByTooltipLines(knownChars)
   local learnText = CreateClassBookLearnTooltipLines(couldLearnChars, requiredLevel)
   if not knownText and not learnText then
      return
   end
   tooltip:AddLine(" ")
   if knownText then
      AddCharacterLines(tooltip, knownText)
   end
   if learnText then
      AddCharacterLines(tooltip, learnText)
   end
end

local function GameTooltip_Add(tooltip, itemLink)

   if AltwrightNS.AltwrightDB.profile.settings.hideRecipeTooltips then
      return
   end

	local itemString = itemLink:match("item[%-?%d:]+")
	local _, itemId = strsplit(":", itemString)

   if not itemId or itemId == "" or itemId == "0" then
      return
   end

   local name, _, _, _, _, _, _, _, _, _, _, classId, subclassID = GetItemInfo(tonumber(itemId))
   if classId ~= C["RecipeClassId"] then
      return
   end
   if subclassID == C["BookSubclassId"] then
      ClassBookTooltip_Add(tooltip, itemLink, name)
      return
   end
   local profId = C["ProfessionSubclassIdToProfessionId"][subclassID]
   local success, spellId, createdItemId = pcall(function()
      return recipeLib:GetRecipeInfo(tonumber(itemId))
   end)
   local requiredSkill = GetRecipeLevel(itemLink)
   if success then
      if spellId or itemId then
         -- one cache entry per recipe item, cleared whenever a scan may have changed what's known
         AltwrightNS.AltwrightCache.Recipes = AltwrightNS.AltwrightCache.Recipes or {}
         local cache = AltwrightNS.AltwrightCache.Recipes
         local entry = cache[itemId]
         if not entry then
            local knownChars, couldLearnChars = AltwrightNS.AltwrightData:CharacterProfessionRecipeKnownOrLearnable(profId, spellId, createdItemId)
            entry = {
               knownText = CreateCharacterKnownByTooltipLines(knownChars),
               learnText = CreateCharacterLearnTooltipLines(couldLearnChars, profId, requiredSkill),
            }
            -- the required skill colours the learn lines, it can't be read until the item is loaded, so try again next time
            if requiredSkill then
               cache[itemId] = entry
            end
         end
         local knownText, learnText = entry.knownText, entry.learnText

         if not knownText and not learnText then
            return
         end
         tooltip:AddLine(" ")
         if knownText then
            AddCharacterLines(tooltip, knownText)
         end
         if learnText then
            AddCharacterLines(tooltip, learnText)
         end
      end
   end
end

local function GameTooltip_OnTooltipSetItem(tooltip)
   if not GameTooltipReady then
      return
   end
   GameTooltipReady = false
	local _, link = tooltip:GetItem()
	if not link then return; end
	
	GameTooltip_Add(tooltip, link)
end

local function GameTooltip_OnTooltipCleared(tooltip)
   GameTooltipReady = true
end

local function GameTooltip_SetCraftItem(tooltip, recipeIndex, reagentIndex)
	local link = GetCraftReagentItemLink(recipeIndex, reagentIndex)
	if not link then return; end
	GameTooltip_Add(tooltip, link)
end

function AltwrightGameTooltip:Initialize()
   GameTooltip:HookScript("OnTooltipSetItem", GameTooltip_OnTooltipSetItem)
   GameTooltip:HookScript("OnTooltipCleared", GameTooltip_OnTooltipCleared)
   hooksecurefunc(GameTooltip, "SetCraftItem", GameTooltip_SetCraftItem)
   GameTooltipReady = true
end