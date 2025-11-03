local NumericDescriptions = GameMain:GetMod("NumericDescriptions")

NumericDescriptions.propMods = {
	AddP = { isBase = false, isPercentage = true },
	AddV = { isBase = false, isPercentage = false },
	BAddP = { isBase = true, isPercentage = true },
	BAddV = { isBase = true, isPercentage = false }
}

local function round(n, prec)
	local m = 10 ^ prec
	local r = math.floor(n * m + 0.5) / m
	local rFloor = math.floor(r)
	if r == rFloor then
		return rFloor
	else
		return r
	end
end

function NumericDescriptions:ExtendedPropDescription(propName, propValue, percentageFlag, baseFlag)
	local PropertyMgr = CS.XiaWorld.PropertyMgr.Instance

	local propDisplayName = PropertyMgr:GetDef(propName).DisplayName
	if propName == 'LingAbsorbSpeed' then
		-- by default it's Qi Absorption Speed, which is way too similar to Qi Absorption Efficiency (which is pretty useless)
		propDisplayName = 'Qi Recovery Rate'
	end
	
	local propValueRounded = round(propValue, 5)
	local propValueStr = propValueRounded
	local isPercentage = percentageFlag or propName:find('AddP')
		-- hardcode because many properties are inconsistently labeled
		-- unsure about: FatigueConsumeConstant FatigueRecoveryConstant HappyConsumeConstant HappyRecoveryConstant
		or propName == 'NpcFight_FabaoRepelDistanceAddV'
		or propName == 'NpcFight_FabaoRepelResistanceAddV'
		or propName == 'DanMake_SpeedAddV'
		or propName == 'DanMake_SuccessRateAddV'
		or propName == 'FabaoMake_SpeedAddV'
		or propName == 'FabaoMake_SuccessRateAddV'
		or propName == 'FabaoMake_LingInheritRateAddV'
		or propName == 'FabaoMake_QualityAddV'
		or propName == 'PainTolerance'
	if isPercentage then
		-- addp, baddp
		propValueStr = (propValueRounded * 100) .. '%'
	end
	local basePrefix = ''
	local isBase = baseFlag or propName:find('BAdd')
	if isBase then
		-- baddp, baddv
		basePrefix = 'Base '
	end
	local sign = ''
	if propValueRounded > 0 then
		sign = '+'
	end
	return '[size=10][color=#0189AA]' 
		.. basePrefix .. propDisplayName .. ' ' .. sign .. propValueStr
		-- UNCOMMENT THIS TO DISPLAY SYSTEM PROP NAMES
		-- .. '\n' .. propName
		.. '[/color][/size]'
end

function NumericDescriptions:GetPropsDesc(esotericaDef)
	local propsDesc = ''
	local ModifierMgr = CS.XiaWorld.ModifierMgr.Instance
	local modifierName = esotericaDef.Modifier
	-- use the color to detect if description is already changed to avoid duplication on lua reload (esoterica dict isn't reloaded)
	local propsAdded = esotericaDef.EffectDesc:find("[color=#0189AA]", 1, true)

	if modifierName ~= nil and propsAdded == nil then
		local modifier = ModifierMgr:GetDef(modifierName)
		-- this mod only show numeric values of Properties, but they aren't everything,
		-- for example skills (qi sense) and stats (CON, INT etc) are in other fields
		if modifier.Properties ~= nil then
			for key,prop in pairs(modifier.Properties) do
				for propMod, propModFlags in pairs(self.propMods) do
					if prop[propMod] ~= nil and prop[propMod] ~= 0.0 then
						propsDesc = propsDesc .. '\n' .. self:ExtendedPropDescription(prop.Name, prop[propMod], propModFlags.isPercentage, propModFlags.isBase)
					end
				end
			end
		end
	end
	return propsDesc
end

-- adds mutually exclusive descriptions where relevant (Cannot coexist:...)
function NumericDescriptions:GetMutexDesc(esotericaDef)
	local mutexDesc = ''
	local mutexPrefix = XT("\n[color=#9e6404]不能共存：[/color]")
	local mutexAdded = esotericaDef.EffectDesc:find(mutexPrefix, 1, true)
	if esotericaDef.Mutex ~= nil and mutexAdded == nil then
		local isMutexEmpty = true
		mutexDesc = mutexPrefix
        for key, id in pairs(esotericaDef.Mutex) do
			if key > 0 then
				mutexDesc = mutexDesc .. ", "
			end
			mutexDesc = mutexDesc .. EsotericaMgr:GetEsotericaTemplate(id).DisplayName;
			isMutexEmpty = false
		end
		mutexDesc = mutexDesc .. "\n"

		if isMutexEmpty then
			mutexDesc = ''
		end
	end
	return mutexDesc
end

-- relation of esoterica types to sub-spirit attachment requirements
function NumericDescriptions:InitFabaoHeLianMap()
	self.fhlEsotericaMap = {}
	for hType, hTypeTitle in pairs(CS.XiaWorld.FabaoHeLianMgr.HelianTypeStrDic) do
		for i, fhl in pairs(CS.XiaWorld.FabaoHeLianMgr.GetFabaoHeliansForType(hType)) do
			if fhl.kind == CS.XiaWorld.HelianKind.Esoterica then
				local esotericaType = CS.XiaWorld.g_emEsotericaType[fhl.name]

				if (self.fhlEsotericaMap[esotericaType] == nil) then
					self.fhlEsotericaMap[esotericaType] = {}
				end
				table.insert(self.fhlEsotericaMap[esotericaType], {
					lv = fhl.lv,
					min = fhl.fParam,
					max = fhl.fParam2,
					hTypeTitle = hTypeTitle
				})
			end
		end
	end
end

function NumericDescriptions:GetFabaoHeLianData(esotericaDef)
	if self.fhlEsotericaMap == nil or self.fhlEsotericaMap[esotericaDef.Type] == nil then
		return nil
	end
	for i, fhl in pairs(self.fhlEsotericaMap[esotericaDef.Type]) do
		if fhl.min <= esotericaDef.Difficulty and esotericaDef.Difficulty <= fhl.max then
			return fhl
		end
	end
end

function NumericDescriptions:GetFabaoHeLianDesc(esotericaDef)
	local fhl = self:GetFabaoHeLianData(esotericaDef)
	-- use the color to detect if description is already changed to avoid duplication on lua reload (esoterica dict isn't reloaded)
	local fhlAdded = esotericaDef.EffectDesc:find("[color=#0189AA]", 1, true)
	if fhl ~= nil and fhlAdded == nil then
		return "[color=#0189AA]" .. fhl.hTypeTitle .. " " .. CS.XiaWorld.FabaoHeLianMgr.GetHelianLvStr(fhl.lv) .. "[/color]\n"
	else
		return ''
	end
end

function NumericDescriptions:ParseOrthodoxEsotericas()
	local esotericaMap = CS.XiaWorld.EsotericaMgr.m_mapSysEsoterica
	for esotericaKey, esotericaDef in pairs(esotericaMap) do
		if esotericaDef.EffectDesc == nil then
			esotericaDef.EffectDesc = ''
		end

		local propsDesc = self:GetPropsDesc(esotericaDef)
		local mutexDesc = self:GetMutexDesc(esotericaDef)
		local fhlDesc = self:GetFabaoHeLianDesc(esotericaDef)

		esotericaDef.EffectDesc = mutexDesc .. fhlDesc .. esotericaDef.EffectDesc .. propsDesc
	end
end

function NumericDescriptions:ParseUnorthodoxEsotericas(esotericaMap)
	xlua.private_accessible(CS.XiaWorld.EsotericaTemplateData)
	local valueDescDict = {}
	-- xlua throws error instead of returning nil for absent keys in this case, copying the dict circumvents it
	for key, val in pairs(CS.XiaWorld.EsotericaTemplateData.ValueDesc) do
		valueDescDict[key] = val
	end
	
	for i, esotericas in pairs(CS.CangJingGeMgr.Instance.esodic) do
		for j, esotericaName in pairs(esotericas) do
			local sysEsoterica = EsotericaMgr:GetSysEsoterica(esotericaName)
			local esotericaTemplate = EsotericaMgr:GetEsotericaTemplate(sysEsoterica.TID);
			if sysEsoterica.IsSys == false and esotericaTemplate.Kind == CS.XiaWorld.g_emEsotericaUnitKind.Property then
				local alreadyAdded = esotericaTemplate.Desc:find("%[color=#0189AA%]")
				if alreadyAdded == nil then
					-- effectDesc cannot be changed directly, but valueDesc can (it's the Slightly,Greatly etc prefix)
					-- read decompiled EsotericaTemplateData:GetEffectDesc to see how that works
					local valueDesc = valueDescDict[sysEsoterica.LvL]
					if valueDesc == nil then
						valueDesc = ''
					end
					
					local isPercentage = not esotericaTemplate.IsAddv
					local extendedDescription = self:ExtendedPropDescription(esotericaTemplate.PName, sysEsoterica.Value, isPercentage, false)
					sysEsoterica.ValueDesc = extendedDescription .. '\n' .. valueDesc
				end
			end
		end
	end
end

function NumericDescriptions:OnInit()
	self:InitFabaoHeLianMap()
	-- predefined esotericas
	self:ParseOrthodoxEsotericas()

	-- random (unorthodox) esotericas
	-- they're like a Property pretending to be an EsotericaDef,
	-- they're constructed from 2 objects: EsotericaData with dynamic values, and EsotericaTemplateData with predefined stuff,
	-- EsotericaTemplateData can have only 1 property because while it extends EsotericaDef, instead of using Modifers it has some Property-like fields hardcoded into it
	self:ParseUnorthodoxEsotericas()
end

local function loadDll()
	local dllFile = CS.ModsMgr.Instance:GetFilePath('cs-source/bin/NumericDescriptions.dll', 'NumericDescriptions')
	if dllFile ~= nil then
		local assembly = CS.System.Reflection.Assembly.LoadFrom(dllFile)
		assembly:GetType('NumericDescriptions'):GetMethod('DoPatching'):Invoke()
	else
		print("NumericDescriptions.dll NOT FOUND!")
	end
end
--loadDll()