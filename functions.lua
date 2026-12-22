local const = require("constants");
require('common');
local chat = require('chat');
local imgui = require('imgui');
local func = T{};
local defaultFont = imgui.GetFont();
local defaultFontSize = imgui.GetFontSize();

local getStartingBucketSize = function()
	if (Config.clammingSkill[1] >= 20) then
		return 150;
	elseif (Config.clammingSkill[1] >= 10) then
		return 100;
	end
	return 50;
end

func.syncStartingBucketSize = function(clammy)
	if (not clammy.hasBucket) then
		clammy.bucketSize = getStartingBucketSize();
		clammy.relativeWeight = clammy.bucketSize - clammy.weight;
	end
	return clammy;
end

local openLogFile = function(clammy, notBroken)
	if (ashita.fs.create_directory(clammy.fileDir) ~= false) then
        local file;
		local headers = 'Date, Item, Gil, Vendor, BucketsPurchased, BucketsReceived, WearingHQGear, VanaHour\n';
		if notBroken == false then
			local fileExists = io.open(clammy.filePathBroken, 'r');
			if (fileExists == nil) then
				file = io.open(clammy.filePathBroken, 'a');
				if (file ~= nil) then
					file:write(headers);
					io.close(file);
				end
			else
				local existingHeaders = fileExists:read('*l');
				io.close(fileExists);
				if (existingHeaders ~= headers:sub(1, -2)) then
					print('Clammy: Cannot append to a log with a different header.');
					return;
				end
			end
			file = io.open(clammy.filePathBroken, 'a');
		else
			local fileExists = io.open(clammy.filePath, 'r');
			if (fileExists == nil) then
				file = io.open(clammy.filePath, 'a');
				if (file ~= nil) then
					file:write(headers);
					io.close(file);
				end
			else
				local existingHeaders = fileExists:read('*l');
				io.close(fileExists);
				if (existingHeaders ~= headers:sub(1, -2)) then
					print('Clammy: Cannot append to a log with a different header.');
					return;
				end
			end
			file = io.open(clammy.filePath, 'a');
		end

		if (file == nil) then
			print("Clammy: Could not open log file.")
		else
			return file;
		end
	else
		print("Clammy: Could not create log directory.");
	end
end

local closeLogFile = function(file)
	if (file ~= nil) then
		io.close(file)
	end
end

local writeLogFile = function(clammy, item)
	local file = openLogFile(clammy, true);

	if (file ~= nil) then
		local fdata = ('%s, %s %s\n'):fmt(os.date('%Y-%m-%d %H:%M:%S'), item.item, item.gil[1]);
		file:write(fdata);
	end

	closeLogFile(file);
end

local updateGilPerHour = function(clammy)
	local now = os.clock();
	if ((now - clammy.startingTime) > 0) then
		clammy.gilPerHourMinusBucket = math.floor(clammy.trueSessionValue / ((now - clammy.startingTime) / 3600));
		clammy.gilPerHour = math.floor(clammy.sessionValue / ((now - clammy.startingTime) / 3600));
		clammy.gilPerHourNPC = math.floor(clammy.trueSessionValueNPC / ((now - clammy.startingTime) / 3600));
		clammy.gilPerHourAH = math.floor(clammy.trueSessionValueAH / ((now - clammy.startingTime) / 3600));
	end
	return clammy;
end

local calcRarityDifference = function()
	local rarityHQ = T{
		threeWeightPercent = 0,
		sixWeightPercent = 0,
		sevenWeightPercent = 0,
		elevenWeightPercent = 0,
		twentyWeightPercent = 0,
	};
	local rarityNoHQ = T{
		threeWeightPercent = 0,
		sixWeightPercent = 0,
		sevenWeightPercent = 0,
		elevenWeightPercent = 0,
		twentyWeightPercent = 0,
	};

	local tableToUse = Config.items;
	for _, item in ipairs(tableToUse) do
		if (item.weight == 20) then
			rarityHQ.twentyWeightPercent = rarityHQ.twentyWeightPercent + item.rarity[1];
		elseif (item.weight == 11) then
			rarityHQ.elevenWeightPercent = rarityHQ.elevenWeightPercent + item.rarity[1];
		elseif (item.weight == 7) then
			rarityHQ.sevenWeightPercent = rarityHQ.sevenWeightPercent + item.rarity[1];
		elseif (item.weight == 6) then
			rarityHQ.sixWeightPercent = rarityHQ.sixWeightPercent + item.rarity[1];
		elseif (item.weight == 3) then
			rarityHQ.threeWeightPercent = rarityHQ.threeWeightPercent + item.rarity[1];
		end
	end

	tableToUse = const.clammingRarityNoHQGear;
	for _, item in ipairs(tableToUse) do
		if (item.weight == 20) then
			rarityNoHQ.twentyWeightPercent = rarityNoHQ.twentyWeightPercent + item.rarity[1];
		elseif (item.weight == 11) then
			rarityNoHQ.elevenWeightPercent = rarityNoHQ.elevenWeightPercent + item.rarity[1];
		elseif (item.weight == 7) then
			rarityNoHQ.sevenWeightPercent = rarityNoHQ.sevenWeightPercent + item.rarity[1];
		elseif (item.weight == 6) then
			rarityNoHQ.sixWeightPercent = rarityNoHQ.sixWeightPercent + item.rarity[1];
		elseif (item.weight == 3) then
			rarityNoHQ.threeWeightPercent = rarityNoHQ.threeWeightPercent + item.rarity[1];
		end
	end

	local rarityDifference = T{
		threeWeightPercent = rarityNoHQ.threeWeightPercent - rarityHQ.threeWeightPercent,
		sixWeightPercent = rarityNoHQ.sixWeightPercent - rarityHQ.sixWeightPercent,
		sevenWeightPercent = rarityNoHQ.sevenWeightPercent - rarityHQ.sevenWeightPercent,
		elevenWeightPercent = rarityNoHQ.elevenWeightPercent - rarityHQ.elevenWeightPercent,
		twentyWeightPercent = rarityNoHQ.twentyWeightPercent - rarityHQ.twentyWeightPercent,
	};
	return rarityDifference;
end

local calculateTimePerBucket = function(clammy)
	local now = os.clock();
	local thisBucketTime = now - clammy.bucketStartTime;
	clammy.bucketTimeWith = clammy.bucketTimeWith + thisBucketTime;
	if clammy.bucketAverageTime == 0 then
		clammy.bucketAverageTime = thisBucketTime;
	else
		clammy.bucketAverageTime = (clammy.bucketTimeWith / clammy.bucketsReceived);
	end
	return clammy
end

local calcRedBucket = function(clammy)
	local rarityModifiers = 1;
	if (clammy.hasHQLegs == false) then
		rarityModifiers = calcRarityDifference();
	end
	if  (clammy.relativeWeight < 6) or
		(clammy.money >= Config.lowValue[1] and clammy.relativeWeight < 7) or
		(clammy.money >= Config.midValue[1] and clammy.relativeWeight < 11) or
		(clammy.money >= Config.highValue[1] and clammy.relativeWeight < 20) or
		(clammy.weight > 130) then
		if (Config.alwaysStopAtThirdBucket[1] == true) then
			clammy.bucketColor = {1.0, 0.1, 0.0, 1.0};
			clammy.bucketShouldBeTurnedIn = true;
			if (Config.useStopTone[1] == true) then
				clammy.stopSound = true;
			end
		elseif (Config.alwaysStopAtThirdBucket[1] == false) then
			local clammingIncidentModifier = 1;
			if (Config.clammingSkill[1] < 10) then
				clammingIncidentModifier = 0.9;
				if (clammy.hasHQBody == true) then
					clammingIncidentModifier = 0.95;
				end
			end
			local modifiedLowValue = math.floor(Config.lowValue[1] * clammingIncidentModifier);
			local modifiedMidValue = math.floor(Config.midValue[1] * clammingIncidentModifier);
			local modifiedHighValue = math.floor(Config.highValue[1] * clammingIncidentModifier);
			if (clammy.relativeWeight < 6) or
				(clammy.money >= modifiedLowValue and clammy.relativeWeight < 7) or
				(clammy.money >= modifiedMidValue and clammy.relativeWeight < 11) or
				(clammy.money >= modifiedHighValue and clammy.relativeWeight < 20) or
				(clammy.money >=  Config.highValue[1] and clammy.bucketSize == 200) then
				clammy.bucketColor = {1.0, 0.1, 0.0, 1.0};
				clammy.bucketShouldBeTurnedIn = true;
				if (Config.useStopTone[1] == true) then
					clammy.stopSound = true;
				end
			else
				clammy.bucketColor = {1.0, 1.0, 1.0, 1.0};
				clammy.bucketShouldBeTurnedIn = false;
			end
		end
	else
		clammy.bucketColor = {1.0, 1.0, 1.0, 1.0};
		clammy.bucketShouldBeTurnedIn = false;
	end
	return clammy;
end

local getVanaHour = function()
	local pVanaTime = ashita.memory.find('FFXiMain.dll', 0, 'B0015EC390518B4C24088D4424005068', 0, 0);
	local pointer = ashita.memory.read_uint32(pVanaTime + 0x34);
	local rawTime = ashita.memory.read_uint32(pointer + 0x0C) + 92514960;
	return math.floor(rawTime / 144) % 24;
end

local writeBucket = function(clammy, item)
	local fdata = {
		datetime = os.date('%Y-%m-%d %H:%M:%S'),
		item = item.item,
		gil = item.gil[1],
		vendor = item.vendor[1],
		bucketsPurchased = clammy.bucketsPurchased,
		bucketsReceived = clammy.bucketsReceived,
		hasHQLegs = clammy.hasHQLegs,
		currentHour = clammy.vanaHour,
	}
	table.insert(clammy.trackingBucket, fdata);
	return clammy;
end

local playSound = function(clammy)
	local waveFile = 'clam.wav';
	if (clammy.stopSound == true) then
		waveFile = 'stop.wav';
		clammy.stopSound = false;
	end
	if (Config.tone[1] == true) and (clammy.playTone == true) then
		ashita.misc.play_sound(addon.path:append(waveFile));
		clammy.playTone = false;
	end
    return clammy;
end

local getClammingBucket = function(clammy)
	clammy.bucketSize = getStartingBucketSize();
	clammy.relativeWeight = clammy.bucketSize - clammy.weight;
	clammy.bucketsPurchased = clammy.bucketsPurchased + 1;
	clammy.bucketsReceived = clammy.bucketsReceived + 1;
	clammy.percentRemaining = 1;
	clammy.hasBucket = true;
	clammy.bucketIsBroke = false;
	clammy.bucketStartTime = os.clock();
    return clammy;
end

local sessionTimeout = function(clammy)
	if(Config.resetFullSession[1] == true) then
		if clammy.hasBucket == true then
			clammy.bucketsPurchased = 1;
			clammy.bucketsReceived = 1;
		else
			clammy.bucketsPurchased = 0;
			clammy.bucketsReceived = 0;
		end
		clammy.sessionValue = 0;
		clammy.sessionValueAH = 0;
		clammy.sessionValueNPC = 0;
		clammy.trueSessionValue = 0;
		clammy.trueSessionValueNPC = 0;
		clammy.trueSessionValueAH = 0;
	end
	clammy.startingTime = os.clock();
	clammy.lastClammingAction = os.clock();
	clammy.fileName = ('log_%s.txt'):fmt(os.date('%Y_%m_%d__%H_%M_%S'));
	clammy.filePathBroken =('log_broken_%s.txt'):fmt(os.date('%Y_%m_%d__%H_%M_%S'));
	clammy.filePath = clammy.fileDir .. clammy.fileName;
	clammy.gilPerHour = 0;
	clammy.gilPerHourMinusBucket = 0;
	clammy.clammingAttemptsPerHour = 0;
	clammy.clammingAttempts = 0;
	clammy.gilPerHourAH = 0;
	clammy.gilPerHourNPC = 0;
	clammy.bucketAverageTime = 0;
	clammy.bucketTimeWith = 0;
	clammy.sessionWasReset = false;
	return clammy;
end

local updateLastClammingAction = function(clammy)
	clammy.lastClammingAction = os.clock();
	if (clammy.sessionWasReset == true) then
		clammy = sessionTimeout(clammy);
	end
	return clammy;
end

local calculateChanceOfBreak = function(clammy, remainingWeight)
	local sixWeightPercent = 0;
	local sevenWeightPercent = 0;
	local elevenWeightPercent = 0;
	local twentyWeightPercent = 0;
	local tableToUse = Config.items;
	if (clammy.hasHQLegs == false) then
		tableToUse = const.clammingRarityNoHQGear;
	end
	for _, item in ipairs(tableToUse) do
		if (item.weight == 20) then
			twentyWeightPercent = twentyWeightPercent + item.rarity[1];
		elseif (item.weight == 11) then
			elevenWeightPercent = elevenWeightPercent + item.rarity[1];
		elseif (item.weight == 7) then
			sevenWeightPercent = sevenWeightPercent + item.rarity[1];
		elseif (item.weight == 6) then
			sixWeightPercent = sixWeightPercent + item.rarity[1];
		end
	end
	local returnData = T{ };
	if remainingWeight < 3 then
	returnData = T {
			color = {1.0, 0.0, 0.0, 1.0},
			percentWeight = 100,
		}
	elseif remainingWeight < 6 then
		returnData = T {
			color = {1.0, 0.05, 0.0, 1.0},
			percentWeight = (twentyWeightPercent + elevenWeightPercent + sevenWeightPercent + sixWeightPercent),
		};
	elseif remainingWeight < 7 then
		returnData = T {
			color = {1.0, 0.32, 0.0, 1.0},
			percentWeight = (twentyWeightPercent + elevenWeightPercent + sevenWeightPercent),
		};
	elseif remainingWeight < 11 then
		returnData = T {
			color = {1.0, 0.98, 0.0, 1.0},
			percentWeight = (twentyWeightPercent + elevenWeightPercent),
		};
	elseif remainingWeight < 20 then
		returnData = T {
			color = {0.0, 1.0, 0.098, 1.0},
			percentWeight = twentyWeightPercent,
		};
	else
		returnData = T {
			color = {1.0, 1.0, 1.0, 1.0},
			percentWeight = 0,
		};
	end
	if (clammy.bucketSize == 200 and Config.clammingSkill[1] < 10) then
		local clammingIncidentModifier = 0.9;
		if (clammy.hasHQBody == true) then
			clammingIncidentModifier = 0.95;
		end
		if (returnData.percentWeight == 100) then
			returnData.percentWeight = 100;
		else
			returnData.percentWeight = 1 - ((1 - returnData.percentWeight) * clammingIncidentModifier);
		end
	end
	return returnData;
end

local formatChanceBreak = function(percentWeight)
	if (percentWeight == 0) or (percentWeight == 100) then
		percentWeight = ("%0.0f"):fmt(percentWeight);
	else
		percentWeight = ("%.2f"):fmt(percentWeight * 100);
	end
	return percentWeight;
end

local renderGeneralConfig = function(settingsTabHeight, clammy)
    imgui.Text('General Settings');
    imgui.BeginChild('settings_general', { 0, settingsTabHeight, }, ImGuiChildFlags_Borders);
		imgui.SetNextItemWidth(100);
		if (imgui.InputFloat('Clamming Skill', Config.clammingSkill, 0.1, 0.1, '%.1f')) then
			Config.clammingSkill[1] = math.floor(math.max(0, math.min(60, Config.clammingSkill[1])) * 10 + 0.5) / 10;
			func.syncStartingBucketSize(clammy);
		end
		imgui.ShowHelp('Set your current clamming skill from 0.0 to 60.0. Skill-ups update it automatically.');
		imgui.Checkbox('Show Clamming Skill', Config.showClammingSkill);
		imgui.ShowHelp('Show clamming skill in the main window.');
		imgui.SliderFloat('Window Scale', Config.windowScaling, 0.1, 2.0, '%.2f');
		imgui.ShowHelp('Scale the window bigger/smaller.');
        imgui.Checkbox('Items in Bucket', Config.showItems);
        imgui.ShowHelp('Toggles whether items in current bucket should be shown.');
        imgui.Checkbox('Show Session Info', Config.showSessionInfo);
        imgui.ShowHelp('Toggles whether total clamming value, gil earned per hour, and buckets purchased should be shown.');
		imgui.Checkbox('Split gil/hr and total session value by Vendor/AH', Config.splitItemsBySellType);
		imgui.ShowHelp('Toggles whether session info should show split between items sold to vendor and items sold to AH.');
        imgui.Checkbox('Set Weight Color Based On Value', Config.colorWeightBasedOnValue);
        imgui.ShowHelp('Toggles if the weight in the window should be based on value of the bucket.');
		imgui.Checkbox('Show Profit', Config.subtractBucketCostFromGilEarned);
		imgui.ShowHelp('Subtract cost of buckets from total clamming value amount.');
		imgui.Checkbox('Show Time per Bucket', Config.showAverageTimePerBucket);
		imgui.ShowHelp('Calculate and show average time per bucket received.');
		imgui.Checkbox('Show # of clamming tries', Config.showClammingAttempts);
		imgui.ShowHelp('Show how many times you\'ve dug and digs per minute.');
		imgui.Checkbox('Show % chance bucket break', Config.showPercentChanceToBreak);
		imgui.ShowHelp('Calculates the chance that the next clamming attempt will break your bucket.');
		imgui.Checkbox('Show Bucket Health', Config.showClammyHealth);
		imgui.ShowHelp('Show bar representing how much weight remains before your bucket breaks');
		imgui.Checkbox('Show equipment status', Config.checkEquippedItem);
		imgui.ShowHelp('Shows whether you are wearing the HQ clamming set.');
		imgui.Checkbox('No clammy outside the bay', Config.hideInDifferentZone);
        imgui.ShowHelp('What happens in Bibiki Bay stays in Bibiki Bay?');
		imgui.Checkbox('Always Stop After 3rd Bucket', Config.alwaysStopAtThirdBucket);
		imgui.ShowHelp('Always turns the bucket color red at 131 or more weight, regardless of skill.');
		imgui.Checkbox('Log Results', Config.log);
        imgui.ShowHelp('Toggles if Clammy should create a log file.');
		if (Config.log[1] == true) then
			imgui.SetCursorPosX(20); imgui.Checkbox('Legacy logging', Config.legacyLog);
        	imgui.ShowHelp('Use if you want to maintain consistent logging with 0.4 version or earlier.');
		end
        imgui.Checkbox('Play Tone', Config.tone);
        imgui.ShowHelp('Toggles if Clammy should play a tone when you can clam again.');
		if (Config.tone[1] == true) then
			imgui.SetCursorPosX(20); imgui.Checkbox('Stop Tone', Config.useStopTone);
			imgui.ShowHelp('Play separate tone when at recommended turn in weight.')
		end
		imgui.Checkbox('Auto Reset Log', Config.autoResetLog);
		imgui.ShowHelp('Automatically resets log file after no clamming actions are taken for some time.');
		if (Config.autoResetLog[1] == true) then
			imgui.SetCursorPosX(20); imgui.Checkbox('Reset Session', Config.resetFullSession);
			imgui.ShowHelp('Reset just log file or full session.');
			imgui.SetCursorPosX(20); imgui.SetNextItemWidth(100); imgui.InputInt('Minutes Before Reset', Config.minutesBeforeAutoReset);
			imgui.ShowHelp('Time in minutes before automatically resetting log file.');
		end
		imgui.SetNextItemWidth(100);
		imgui.InputInt('High value amount', Config.highValue);
		imgui.ShowHelp('Indicates when bucket weight turns red at less than 20 ponze of space remaining.');
		imgui.SetNextItemWidth(100);
		imgui.InputInt('Medium value amount', Config.midValue);
		imgui.ShowHelp('Indicates when bucket weight turns red at less than 11 ponze of space remaining.');
		imgui.SetNextItemWidth(100);
		imgui.InputInt('Low value amount', Config.lowValue);
		imgui.ShowHelp('Indicates when bucket weight turns red at less than 7 ponze of space remaining.');
    imgui.EndChild();
end

local renderItemListConfig = function(settingsTabHeight)
    imgui.BeginChild("settings_items", {0, settingsTabHeight, }, ImGuiChildFlags_Borders);
		imgui.Text('    Item Value:');
		imgui.ShowHelp('Set sale price of item.');
		imgui.SameLine();
		imgui.Text('                Vendor:')
		imgui.ShowHelp('Check whether to sell to a vendor or the AH.');
		imgui.Separator();
		imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[1].item .. '      ', Config.items[1].gil); -- Bibiki slug      -- 17
		imgui.SameLine();
		imgui.Checkbox(Config.items[1].item, Config.items[1].vendor);
		imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[2].item .. '    ', Config.items[2].gil); -- Bibiki urchin
		imgui.SameLine();
		imgui.Checkbox(Config.items[2].item, Config.items[2].vendor);
		imgui.SetNextItemWidth(100);
        imgui.InputInt('Bkn. willow rod  ', Config.items[3].gil); -- Broken willow fishing rod
		imgui.SameLine();
		imgui.Checkbox('Bkn. willow rod', Config.items[3].vendor, 'Bkn. willow rod');
		imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[4].item .. '   ', Config.items[4].gil); -- Coral fragment
		imgui.SameLine();
		imgui.Checkbox(Config.items[4].item, Config.items[4].vendor, Config.items[4].item);
		imgui.SetNextItemWidth(100);
        imgui.InputInt('H.Q. crab shell  ', Config.items[5].gil); -- Quality crab shell
        imgui.SameLine();
		imgui.Checkbox(Config.items[5].item, Config.items[5].vendor, 'H.Q. crab shell');
		imgui.SetNextItemWidth(100);
		imgui.InputInt(Config.items[6].item .. '       ', Config.items[6].gil); -- Crab shell
		imgui.SameLine();
		imgui.Checkbox(Config.items[6].item, Config.items[6].vendor, Config.items[6].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[7].item .. '  ', Config.items[7].gil); -- Elshimo coconut (Not in Horizon)
		imgui.SameLine();
		imgui.Checkbox(Config.items[7].item, Config.items[7].vendor, Config.items[7].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[8].item .. '          ', Config.items[8].gil); -- Elm log
		imgui.SameLine();
		imgui.Checkbox(Config.items[8].item, Config.items[8].vendor, Config.items[8].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[9].item .. '      ', Config.items[9].gil); -- Fish scales
		imgui.SameLine();
		imgui.Checkbox(Config.items[9].item, Config.items[9].vendor, Config.items[9].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[10].item .. '     ', Config.items[10].gil); -- Goblin armor
		imgui.SameLine();
		imgui.Checkbox(Config.items[10].item, Config.items[10].vendor, Config.items[10].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[11].item .. '      ', Config.items[11].gil); -- Goblin mail
		imgui.SameLine();
		imgui.Checkbox(Config.items[11].item, Config.items[11].vendor, Config.items[11].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[12].item .. '      ', Config.items[12].gil); -- Goblin mask
		imgui.SameLine();
		imgui.Checkbox(Config.items[12].item, Config.items[12].vendor, Config.items[12].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[13].item .. '  ', Config.items[13].gil); -- Hobgoblin bread
		imgui.SameLine();
		imgui.Checkbox(Config.items[13].item, Config.items[13].vendor, Config.items[13].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[14].item .. '    ', Config.items[14].gil); -- Hobgoblin pie
		imgui.SameLine();
		imgui.Checkbox(Config.items[14].item, Config.items[14].vendor, Config.items[14].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[15].item .. '     ', Config.items[15].gil); -- Igneous rock (Not on Horizon)
		imgui.SameLine();
		imgui.Checkbox(Config.items[15].item, Config.items[15].vendor, Config.items[15].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[16].item .. '         ', Config.items[16].gil); -- Jacknife
		imgui.SameLine();
		imgui.Checkbox(Config.items[16].item, Config.items[16].vendor, Config.items[16].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[17].item .. ' ', Config.items[17].gil); -- Lacquer tree log
		imgui.SameLine();
		imgui.Checkbox(Config.items[17].item, Config.items[17].vendor, Config.items[17].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[18].item .. '        ', Config.items[18].gil); -- Maple log
		imgui.SameLine();
		imgui.Checkbox(Config.items[18].item, Config.items[18].vendor, Config.items[18].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[19].item .. '       ', Config.items[19].gil); -- Nebimonite
		imgui.SameLine();
		imgui.Checkbox(Config.items[19].item, Config.items[19].vendor, Config.items[19].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[20].item .. '          ', Config.items[20].gil); -- Oxblood
		imgui.SameLine();
		imgui.Checkbox(Config.items[20].item, Config.items[20].vendor, Config.items[20].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[21].item .. '          ', Config.items[21].gil); -- Pamamas
		imgui.SameLine();
		imgui.Checkbox(Config.items[21].item, Config.items[21].vendor, Config.items[21].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[22].item .. '      ', Config.items[22].gil); -- Pamtam kelp
		imgui.SameLine();
		imgui.Checkbox(Config.items[22].item, Config.items[22].vendor, Config.items[22].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[23].item .. '           ', Config.items[23].gil); -- Pebble
		imgui.SameLine();
		imgui.Checkbox(Config.items[23].item, Config.items[23].vendor, Config.items[23].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[24].item .. '    ', Config.items[24].gil); -- Petrified log
		imgui.SameLine();
		imgui.Checkbox(Config.items[24].item, Config.items[24].vendor, Config.items[24].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt('H.Q. pugil Scls. ', Config.items[25].gil); -- Quality pugil scales
		imgui.SameLine();
		imgui.Checkbox('H.Q. pugil Scls.', Config.items[25].vendor, Config.items[25].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[26].item .. '     ', Config.items[26].gil); -- Pugil scales
		imgui.SameLine();
		imgui.Checkbox(Config.items[26].item, Config.items[26].vendor, Config.items[26].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[27].item .. '        ', Config.items[27].gil); -- Rock salt (Not on Horizon)
		imgui.SameLine();
		imgui.Checkbox(Config.items[27].item, Config.items[27].vendor, Config.items[27].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[28].item .. '         ', Config.items[28].gil); -- Seashell
		imgui.SameLine();
		imgui.Checkbox(Config.items[28].item, Config.items[28].vendor, Config.items[28].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[29].item .. '      ', Config.items[29].gil); -- Shall shell
		imgui.SameLine();
		imgui.Checkbox(Config.items[29].item, Config.items[29].vendor, Config.items[29].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[30].item .. ' ', Config.items[30].gil); -- Titanictus shell
		imgui.SameLine();
		imgui.Checkbox(Config.items[30].item, Config.items[30].vendor, Config.items[30].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[31].item .. '    ', Config.items[31].gil); -- Tropical clam
		imgui.SameLine();
		imgui.Checkbox(Config.items[31].item, Config.items[31].vendor, Config.items[31].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[32].item .. '     ', Config.items[32].gil); -- Turtle shell
		imgui.SameLine();
		imgui.Checkbox(Config.items[32].item, Config.items[32].vendor, Config.items[32].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[33].item .. '   ', Config.items[33].gil); -- Uragnite shell
		imgui.SameLine();
		imgui.Checkbox(Config.items[33].item, Config.items[33].vendor, Config.items[33].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[34].item .. '     ', Config.items[34].gil); -- Vongola clam
		imgui.SameLine();
		imgui.Checkbox(Config.items[34].item, Config.items[34].vendor, Config.items[34].item);
        imgui.SetNextItemWidth(100);
        imgui.InputInt(Config.items[35].item .. '       ', Config.items[35].gil); -- White sand
		imgui.SameLine();
		imgui.Checkbox(Config.items[35].item, Config.items[35].vendor, Config.items[35].item);
    imgui.EndChild();
end

local resetSession = function(clammy)
	local hasBucket = clammy.hasBucket;

	clammy.startingTime = os.clock();
	clammy = updateLastClammingAction(clammy);
	clammy.bucketStartTime = hasBucket and os.clock() or 0;
	clammy.bucketTimeWith = 0;
	clammy.fileName = ('log_%s.txt'):fmt(os.date('%Y_%m_%d__%H_%M_%S'));
	clammy.filePathBroken =('log_broken_%s.txt'):fmt(os.date('%Y_%m_%d__%H_%M_%S'));
	clammy.filePath = clammy.fileDir .. clammy.fileName;
	clammy = func.emptyBucket(clammy, false, true);
	clammy.hasBucket = hasBucket;
	if (hasBucket) then
		clammy.percentRemaining = 1;
	end
	clammy.gilPerHour = 0;
	clammy.gilPerHourMinusBucket = 0;
	clammy.gilPerHourAH = 0;
	clammy.gilPerHourNPC = 0;
	clammy.clammingAttemptsPerHour = 0;
	clammy.clammingAttempts = 0;
	if hasBucket == true then
		clammy.bucketsPurchased = 1;
		clammy.bucketsReceived = 1;
	else
		clammy.bucketsPurchased = 0;
		clammy.bucketsReceived = 0;
	end
	clammy.sessionValue = 0;
	clammy.sessionValueAH = 0;
	clammy.sessionValueNPC = 0;
	clammy.bucketIsBroke = false;
	clammy.sessionWasReset = false;
	return clammy;
end

local getCurrentEquip = function(clammy)
    local inv = AshitaCore:GetMemoryManager():GetInventory();
    local bodyEquip = inv:GetEquippedItem(5);
	if (bodyEquip == nil) then
		return clammy;
	end
    local bodyIndex = bit.band(bodyEquip.Index, 0x00FF);
    local bodyContainer = bit.band(bodyEquip.Index, 0xFF00) / 256;
    local bodyItem = inv:GetContainerItem(bodyContainer, bodyIndex);
	local bodyItemId = bodyItem.Id;

	clammy.hasHQBody = false;
	clammy.bodyItemId = bodyItemId;

	local legEquip = inv:GetEquippedItem(7);
	local legIndex = bit.band(legEquip.Index, 0x00FF);
	local legContainer = bit.band(legEquip.Index, 0xFF00) / 256;
	local legItem = inv:GetContainerItem(legContainer, legIndex);
	local legItemId = legItem.Id;

	clammy.hasHQLegs = false;
	clammy.legItemId = legItemId;

	for _, item in ipairs(const.hqGearIndexes) do
		if item.id == bodyItemId then
			clammy.hasHQBody = true;
		end
		if item.id == legItemId then
			clammy.hasHQLegs = true;
		end
	end
	return clammy;
end

local formatInt = function(number)
    if (string.len(number) < 4) then
        return number
    end
    if (number ~= nil and number ~= '' and type(number) == 'number') then
        local i, j, minus, int, fraction = tostring(number):find('([-]?)(%d+)([.]?%d*)');

        -- we sometimes get a nil int from the above tostring, just return number in those cases
        if (int == nil) then
            return number
        end

        -- reverse the int-string and append a comma to all blocks of 3 digits
        int = int:reverse():gsub("(%d%d%d)", "%1,");
  
        -- reverse the int-string back remove an optional comma and put the 
        -- optional minus and fractional part back
        return minus .. int:reverse():gsub("^,", "") .. fraction;
    else
        return 'NaN';
    end
end

local formatTimestamp = function(timer)
    local hours = math.floor(timer / 3600);
    local minutes = math.floor((timer / 60) - (hours * 60));
    local seconds = math.floor(timer - (hours * 3600) - (minutes * 60));

    return ('%0.2i:%0.2i:%0.2i'):fmt(hours, minutes, seconds);
end

local toggleShowValue = function(shouldShowValue)
	if (shouldShowValue == "true") or (shouldShowValue == nil and Config.showValue[1] == false) then
		Config.showValue[1] = true;
		print(chat.header(addon.name):append(chat.message('Show value turned on.')));
	else
		Config.showValue[1] = false;
		print(chat.header(addon.name):append(chat.message('Show value turned off.')));
	end
	Settings.save();
end

local toggleLogAllResults = function(shouldLogAllResults)
	if (shouldLogAllResults == "true") or
        (shouldLogAllResults == nil and Config.legacyLog[1] == false) then
		Config.legacyLog[1] = true;
		print(chat.header(addon.name):append(chat.message('Logging all items.')));
	elseif(shouldLogAllResults == "false") or
        (shouldLogAllResults == nil and Config.legacyLog[1] == true) then
		Config.legacyLog[1] = false;
		print(chat.header(addon.name):append(chat.message('Logging only items actually received.')));
	end

	Settings.save();
end

local toggleShowSessionInfo = function(shouldShowSessionInfo)
	if (shouldShowSessionInfo == "true") or (shouldShowSessionInfo == nil and Config.showSessionInfo[1] == false) then
		Config.showSessionInfo[1] = true;
		print(chat.header(addon.name):append(chat.message('Showing gil earned and gil per hour.')));
	elseif(shouldShowSessionInfo == "false") or (shouldShowSessionInfo == nil and Config.showSessionInfo[1] == true) then
		Config.showSessionInfo[1] = false;
		print(chat.header(addon.name):append(chat.message('Not showing gil earned and gil per hour.')));
	end

	Settings.save();
end

local toggleUseBucketValueForWeightColor = function(shouldUseBucketValueForWeightColor)
	if (shouldUseBucketValueForWeightColor == 'true') or
        (shouldUseBucketValueForWeightColor == nil and Config.colorWeightBasedOnValue[1] == false) then
		Config.colorWeightBasedOnValue[1] = true;
		print(chat.header(addon.name):append(chat.message('Bucket weight color based on value of items in bucket.')));

	elseif (shouldUseBucketValueForWeightColor == 'false') or
         (shouldUseBucketValueForWeightColor == nil and Config.colorWeightBasedOnValue[1] == true) then
		Config.colorWeightBasedOnValue[1] = false;
		print(chat.header(addon.name):append(chat.message('Bucket weight color based on odds of breaking bucket.')));
	end

	Settings.save();
end

local setWeightValues = function(weightLevel, value)
	if(weightLevel == 'highvalue') then
		Config.highValue[1] = tonumber(value);
		HighValue = tonumber(value);
		print(chat.header(addon.name):append(chat.message(('highvalue setweightvalues set to %s.'):fmt(Config.highValue[1]))));
	elseif (weightLevel == 'midvalue') then
		Config.midValue[1] = tonumber(value);
		MidValue = tonumber(value);
		print(chat.header(addon.name):append(chat.message(('midvalue setweightvalues set to %s.'):fmt(Config.midValue[1]))));
	elseif (weightLevel == 'lowvalue') then
		Config.lowValue[1] = tonumber(value);
		LowValue = tonumber(value);
		print(chat.header(addon.name):append(chat.message(('lowvalue setweightvalues set to %s.'):fmt(Config.lowValue[1]))));
	elseif (weightLevel == 'showvalues') then
		print(chat.header(addon.name):append(chat.message(('Low value is set to %s.'):fmt(Config.lowValue[1]))));
		print(chat.header(addon.name):append(chat.message(('Mid value is set to %s.'):fmt(Config.midValue[1]))));
		print(chat.header(addon.name):append(chat.message(('High value is set to %s.'):fmt(Config.highValue[1]))));
	else
		print(chat.header(addon.name):append(chat.message('Invalid setweightvalues parameter passed.')));
	end

	Settings.save();
end

local toggleShowItems = function(shouldShowItems)
	if (shouldShowItems == "true") or
        (shouldShowItems == nil and Config.showItems[1] == false) then
		Config.showItems[1] = true;
		print(chat.header(addon.name):append(chat.message('Show items turned on.')));
	elseif (shouldShowItems == "false") or
        (shouldShowItems == nil and Config.showItems[1] == true) then
		Config.showItems[1] = false;
		print(chat.header(addon.name):append(chat.message('Show items turned off.')));
	end

	Settings.save();
end

local toggleLogItems = function(shouldLogItems)
	if (shouldLogItems == "true") or (shouldLogItems == nil and Config.log[1] == false) then
		Config.log[1] = true;
		print(chat.header(addon.name):append(chat.message('Logging items turned on.')));
	elseif (shouldLogItems == "false") or (shouldLogItems == nil and Config.log[1] == true) then
		Config.log[1] = false;
		print(chat.header(addon.name):append(chat.message('Logging items turned off.')));
	end

	Settings.save();
end

local togglePlayTone = function(shouldPlayTone)
	if (shouldPlayTone == "true") or (shouldPlayTone == nil and Config.tone[1] == false) then
		Config.tone[1] = true;
		print(chat.header(addon.name):append(chat.message('Play tone turned on.')));
	elseif (shouldPlayTone == "false") or (shouldPlayTone == nil and Config.tone[1] == true) then
		Config.tone[1] = false;
		print(chat.header(addon.name):append(chat.message('Play tone turned off.')));
	end

	Settings.save();
end

func.emptyBucket = function(clammy, turnedIn, isReset)
    clammy.bucketSize = getStartingBucketSize();
	clammy.weight = 0;
	clammy.relativeWeight = clammy.bucketSize;
	clammy.percentRemaining = 0;
	clammy.money = 0;
	clammy.hasBucket = false;
	clammy.showItemSeparator = false;

	for idx,citem in ipairs(clammy.items) do
		clammy.bucket[idx] = 0;
	end
	if (isReset == false) then
		local file;
		if (Config.log[1] == true) and (Config.legacyLog[1] == false) then
			file = openLogFile(clammy, turnedIn);
		end
		for _,row in ipairs(clammy.trackingBucket) do
			if (turnedIn == true) then
				clammy.sessionValue = clammy.sessionValue + row.gil;
				if (row.vendor == true) then
					clammy.sessionValueNPC = clammy.sessionValueNPC + row.gil;
				else
					clammy.sessionValueAH = clammy.sessionValueAH + row.gil;
				end
			end
			if (file ~= nil) then
                local fdata = ('%s, %s, %s, %s, %s, %s, %s, %s\n'):fmt(
                    row.datetime,
                    row.item,
                    row.gil,
                    row.vendor,
                    row.bucketsPurchased,
					row.bucketsReceived,
					row.hasHQLegs,
					row.currentHour
                );
				file:write(fdata);
			end
		end
		closeLogFile(file);
	end

	clammy.trackingBucket = {};
	if Config.subtractBucketCostFromGilEarned[1] == true then
		clammy.trueSessionValue = clammy.sessionValue - (clammy.bucketsPurchased * 500);
	else
		clammy.trueSessionValue = clammy.sessionValue;
	end
	clammy.trueSessionValueNPC = clammy.sessionValueNPC;
	clammy.trueSessionValueAH = clammy.sessionValueAH;
	clammy = updateGilPerHour(clammy);
	if isReset == true then
		clammy.bucketAverageTime = 0;
	end
	return clammy;
end

func.handleChatCommands = function(args, clammy)
    if (#args == 1) then
		if (clammy.editorIsOpen[1] == false) then
			clammy.editorIsOpen[1] = true;
		else
			clammy.editorIsOpen[1] = false;
		end
        return clammy;
	end

    if (#args == 2 and args[2]:any('reset')) then --manually empty the bucket
		clammy = func.emptyBucket(clammy, false, true);
		print(chat.header(addon.name):append(chat.message('Bucket reset.')));
        return clammy;
    end

	if (#args == 2 and args[2]:any('resetsession')) then
		clammy = resetSession(clammy);
		print(chat.header(addon.name):append(chat.message('Session reset.')));
		return clammy;
	end

    if (#args == 3 and args[2]:any('weight')) then --manually overide the bucket's weight
        clammy.weight = tonumber(args[3]);
		print(chat.header(addon.name):append(chat.message(('Weight manually set to %s.'):fmt(clammy.weight))));
        return clammy;
    end

	if (args[2]:any('debug')) then
		if(args[3]:any('additem')) then
			
		elseif (args[3]:any('setbucketsize')) then
			clammy.bucketSize = tonumber(args[4]);

		elseif (args[3]:any('breakbucket')) then
			clammy.bucketIsBroke = true;
		end
		return clammy;
	end

    if (args[2]:any('showvalue')) then --turns loggin on/off
        toggleShowValue(args[3])
        return clammy;
    end

	if(args[2]:any('logbrokenbucketitems')) then
		toggleLogAllResults(args[3]);
        return clammy;
	end

	if(args[2]:any('showsessioninfo')) then
		toggleShowSessionInfo(args[3]);
        return clammy;
	end

	if(args[2]:any('usebucketvalueforweightcolor')) then
		toggleUseBucketValueForWeightColor(args[3]);
		return clammy;
	end

	if(args[2]:any('setweightvalues')) then
		setWeightValues(args[3], args[4]);
		return clammy;
	end

	if (#args == 3 and args[2]:any('showitems')) then --turns loggin on/off
        toggleShowItems(args[3]);
        return clammy;
    end

	if (#args == 3 and args[2]:any('log')) then --turns loggin on/off
    	toggleLogItems(args[3]);
        return clammy;
    end

	if (#args == 3 and args[2]:any('tone')) then --turns ready tone on/off
        togglePlayTone(args[3]);
        return clammy;
    end

    print(chat.header(addon.name):append(chat.message('Invalid command passed, try /clammy for config menu.')));
    return clammy;
end

func.handleTextIn = function(e, clammy)

	local areaId = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0);
	if (areaId ~= 4) then
		return clammy;
	end

	local message = e.message:strip_colors();
	local skill = message:match('Your clamming skill has increased by %d+%.?%d* raising it to (%d+%.?%d*)%.');
	if (skill ~= nil and (skill:match('^%d+$') or skill:match('^%d+%.%d$'))) then
		local value = tonumber(skill);
		if (value >= 0 and value <= 60 and Config.clammingSkill[1] ~= value) then
			Config.clammingSkill[1] = value;
			func.syncStartingBucketSize(clammy);
			if (not Settings.save()) then
				print(chat.header(addon.name):append(chat.error('Failed to save clamming skill.')));
			end
		end
	end

	local mode = bit.band(e.mode, 0xFF);
	if (mode ~= 142 and mode ~= 150 and mode ~= 151) then
		return clammy;
	end

	local lowerMessage = message:lower();
	if (lowerMessage:find('obtained key item: clamming kit', 1, true)) then
		if (not clammy.hasBucket) then
			clammy = getClammingBucket(clammy);
		end
		return clammy;
	end

	if (lowerMessage:find('you return the clamming kit', 1, true)) then
		if (clammy.hasBucket) then
			clammy = func.emptyBucket(clammy, not clammy.bucketIsBroke, false);
			clammy = calculateTimePerBucket(clammy);
			clammy = updateLastClammingAction(clammy);
		end
		clammy.bucketIsBroke = false;
		return clammy;
	end

	if (lowerMessage:find('dropped the clamming kit', 1, true)) then
		if (clammy.hasBucket) then
			clammy = func.emptyBucket(clammy, false, false);
			clammy = calculateTimePerBucket(clammy);
		end
		clammy.bucketIsBroke = false;
		return clammy;
	end

    local weightColor = {
        {diff=200, color={1.0, 1.0, 1.0, 1.0}},
        {diff=35, color={1.0, 1.0, 0.8, 1.0}},
        {diff=20, color={1.0, 1.0, 0.4, 1.0}},
        {diff=11, color={1.0, 1.0, 0.0, 1.0}},
        {diff=7, color={1.0, 0.6, 0.0, 1.0}},
        {diff=6, color={1.0, 0.4, 0.0, 1.0}},
        {diff=3, color={1.0, 0.3, 0.0, 1.0}},
    }

	--Your clamming capacity has increased to XXX ponzes!
	local capacity = lowerMessage:match('your clamming capacity has increased to (%d+) ponzes');
	if (capacity ~= nil) then
		if (not clammy.hasBucket) then
			clammy = getClammingBucket(clammy);
		end
		clammy.bucketSize = tonumber(capacity);
		clammy.percentRemaining = 1;
		clammy.bucketsReceived = clammy.bucketsReceived + 1;
		clammy.bucketColor = {1.0, 1.0, 1.0, 1.0};
		clammy.bucketShouldBeTurnedIn = false;
		clammy = calculateTimePerBucket(clammy);
		clammy.bucketStartTime = os.clock();
		clammy.relativeWeight = clammy.bucketSize - clammy.weight;
		clammy = updateLastClammingAction(clammy);
		return clammy;
	end

	local foundItem = lowerMessage:match('you find an? (.-) and toss it into your bucket');
	local broke = lowerMessage:find('too much for the bucket', 1, true)
		or lowerMessage:find('something jumps into your bucket and breaks through the bottom', 1, true)
		or lowerMessage:find('all your shellfish are washed back into the sea', 1, true);
	if (foundItem ~= nil) then
		if (not clammy.hasBucket) then
			clammy = getClammingBucket(clammy);
		end
		local matched = false;
		for idx,citem in ipairs(clammy.items) do
			if (foundItem:find(citem.item:lower(), 1, true) ~= nil) then
				matched = true;
				clammy = writeBucket(clammy, citem);
				clammy = updateLastClammingAction(clammy);
				clammy.weight = clammy.weight + citem.weight;
				clammy.money = clammy.money + citem.gil[1];
				clammy.bucket[idx] = clammy.bucket[idx] + 1;
				clammy.cooldown =  os.clock() + 10.5;
				clammy.clammingAttempts = clammy.clammingAttempts + 1;
				if Config.colorWeightBasedOnValue[1] == false then
					for _, item in ipairs(weightColor) do
						if ((clammy.bucketSize - clammy.weight) < item.diff) then
							clammy.bucketColor = item.color;
						end
					end
				end
				clammy.relativeWeight = clammy.bucketSize - clammy.weight;
				local bucketScalar = clammy.bucketSize / 50;
				local relativeBucketSize = clammy.bucketSize / bucketScalar;
				if (clammy.relativeWeight > 50) then
					clammy.percentRemaining = 1;
				else
					clammy.percentRemaining = (clammy.relativeWeight % 50) / relativeBucketSize;
				end
				clammy.hasBucket = true;
				clammy.playTone = true;

				if (Config.log[1] == true) and (Config.legacyLog[1] == true) then
					writeLogFile(clammy, citem);
				end
				break;
			end
		end
		if (not matched) then
			print(chat.header(addon.name):append(chat.warning('Unrecognized clamming item: ' .. foundItem)));
		end
	end
	if (broke and not clammy.bucketIsBroke) then
		if (clammy.hasBucket) then
			clammy = func.emptyBucket(clammy, false, false);
			clammy = calculateTimePerBucket(clammy);
		end
		clammy.bucketIsBroke = true;
		clammy.playTone = true;
		clammy.stopSound = true;
	end
    return clammy;
end

func.renderEditor = function(clammy)
    if (not clammy.editorIsOpen[1]) then
        return clammy;
    end
	local settingsTabHeight = 520;
	local settingsWindowHeight = 645;
	if (Config.log[1] == true) then
		settingsTabHeight = settingsTabHeight + 25;
		settingsWindowHeight = settingsWindowHeight + 25;
	end
	if (Config.tone[1] == true) then
		settingsTabHeight = settingsTabHeight + 25;
		settingsWindowHeight = settingsWindowHeight + 25;
	end
	if (Config.autoResetLog[1] == true) then
		settingsTabHeight = settingsTabHeight + 50;
		settingsWindowHeight = settingsWindowHeight + 50;
	end
    imgui.SetNextWindowSize({ 500, settingsWindowHeight, });
    imgui.SetNextWindowSizeConstraints({ 0, 0, }, { FLT_MAX, FLT_MAX, });
    if (imgui.Begin('Clammy##Config', clammy.editorIsOpen)) then

        if (imgui.Button('Save Settings')) then
            Settings.save();
            print(chat.header(addon.name):append(chat.message('Settings saved.')));
        end
        imgui.SameLine();
        if (imgui.Button('Reset Settings')) then
            Settings.reset();
            print(chat.header(addon.name):append(chat.message('Settings reset to defaults.')));
        end
        imgui.SameLine();
        if (imgui.Button('Reset Session')) then
            clammy = resetSession(clammy);
            print(chat.header(addon.name):append(chat.message('Reset session.')));
        end

        imgui.Separator();

        if (imgui.BeginTabBar('##clammy_tabbar', ImGuiTabBarFlags_NoCloseWithMiddleMouseButton)) then
            if (imgui.BeginTabItem('General', nil)) then
                renderGeneralConfig(settingsTabHeight, clammy);
                imgui.EndTabItem();
            end
            if (imgui.BeginTabItem('Items', nil)) then
                renderItemListConfig(settingsTabHeight);
                imgui.EndTabItem();
            end
            imgui.EndTabBar();
        end

    end
    imgui.End();
    return clammy;
end

func.renderClammy = function(clammy)
	-- handling if player is nil zoning
	local player = GetPlayerEntity();
	local areaId = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0);
	if (areaId ~= 0 and areaId ~= 4 and clammy.hasBucket) then
		clammy = func.emptyBucket(clammy, false, false);
		clammy = calculateTimePerBucket(clammy);
		clammy.bucketIsBroke = false;
	end
	if ((areaId ~= 4) and (Config.hideInDifferentZone[1] == true)) then -- when zoning or outside Bibiki Bay
		return clammy;
	end
	if (player ~= nil) then
		clammy = getCurrentEquip(clammy);
	end

	clammy.vanaHour = getVanaHour();
	local bucketBreakChance = calculateChanceOfBreak(clammy, (clammy.bucketSize - clammy.weight));

	-- Handling auto reset of session
	local now = os.clock();
	local timeBeforeReset = now - (Config.minutesBeforeAutoReset[1] * 60);
	if (clammy.lastClammingAction < timeBeforeReset) and
		(Config.autoResetLog[1] == true) and
		(clammy.hasBucket == false) then
		clammy.lastClammingAction = now;
		clammy.sessionWasReset = true;
	end
	clammy.clammingAttemptsPerHour = (clammy.clammingAttempts / ((now - clammy.startingTime) / 60));

	local windowSize = (300 * Config.windowScaling[1]);
    imgui.SetNextWindowBgAlpha(0.8);
    imgui.SetNextWindowSize({ windowSize, -1, }, ImGuiCond_Always);
	if (imgui.Begin('Clammy', true, bit.bor(ImGuiWindowFlags_NoDecoration))) then

		local normalFontSize = 1 * Config.windowScaling[1] * defaultFontSize;
		local enlargedFontSize = 1.3 * Config.windowScaling[1] * defaultFontSize;
		imgui.Text('Bucket Status: ');
		imgui.SameLine();
		if (clammy.hasBucket == true) then
			imgui.TextColored({0.0, 1.0, 0.0, 1.0}, "[Has Bucket]");
		elseif(clammy.bucketIsBroke == true) then
			imgui.TextColored({0.5, 0.0, 0.0, 1.0}, "[Broken]");
		else
			imgui.TextColored({0.5, 0.8, 0.8, 1.0}, "[No Bucket]");
		end
		imgui.SameLine();
		imgui.SetCursorPosX(imgui.GetCursorPosX() + imgui.GetColumnWidth() - imgui.GetStyle().FramePadding.x - imgui.CalcTextSize("[999]"));
		local cdTime = math.floor(clammy.cooldown - os.clock());
		if (Config.useStopTone[1] == true and (clammy.stopSound == true or clammy.bucketIsBroke == true)) then
			cdTime = cdTime - 9;
		end
		if (cdTime <= 0) then
			imgui.TextColored({ 0.5, 1.0, 0.5, 1.0 }, "  [*]");
			clammy = playSound(clammy);
		else
			imgui.TextColored({ 1.0, 1.0, 0.5, 1.0 }, "  [" .. cdTime .. "]");
		end

		clammy = calcRedBucket(clammy);
		imgui.Text("Bucket Weight: ");
		imgui.SameLine();
		imgui.PushFont(defaultFont, enlargedFontSize);
		imgui.SetCursorPosY(imgui.GetCursorPosY() - (2 * Config.windowScaling[1]));
		imgui.TextColored(clammy.bucketColor, tostring(clammy.weight) .. "/" .. tostring(clammy.bucketSize));
		imgui.PopFont();
		imgui.PushFont(defaultFont, normalFontSize);
		if (Config.showValue[1] == true) then
			imgui.Text("Estimated Value: " .. formatInt(clammy.money));
		end
		if (Config.showClammyHealth[1] == true) then
			local barcolor = T{0, 0.75, 0, 1};
			if (clammy.bucketShouldBeTurnedIn == true) then
				barcolor = {1, 0.1, 0, 1};
			elseif (bucketBreakChance.percentWeight > 0) then
				barcolor = bucketBreakChance.color;
			end
			imgui.PushStyleColor(ImGuiCol_PlotHistogram, barcolor);
			imgui.ProgressBar(clammy.percentRemaining, {-1.0, 0}, "Bucket Health ".. (clammy.percentRemaining * 100).. "%");
			imgui.PopStyleColor(1);
		end
		if (Config.showPercentChanceToBreak[1] == true) then
			imgui.Text("Percent chance to break: "); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Percent chance to break:  "));
			imgui.PopFont();
			imgui.PushFont(defaultFont, enlargedFontSize); imgui.SetCursorPosY(imgui.GetCursorPosY() - (2 * Config.windowScaling[1]));
			imgui.TextColored(bucketBreakChance.color, formatChanceBreak(bucketBreakChance.percentWeight)); imgui.SameLine();
			imgui.PopFont();
			imgui.PushFont(defaultFont, normalFontSize); imgui.SetCursorPosY(imgui.GetCursorPosY() + (2 * Config.windowScaling[1]));
			-- imgui.SetWindowFontScale(normalFontSize); imgui.SetCursorPosY(imgui.GetCursorPosY() + (2 * Config.windowScaling[1]));
			if (string.len(bucketBreakChance.percentWeight) == 1) then
				imgui.SetCursorPosX(imgui.CalcTextSize("Percent chance to break:   " .. bucketBreakChance.percentWeight));
			elseif (string.len(bucketBreakChance.percentWeight) == 3) then
				imgui.SetCursorPosX(imgui.CalcTextSize("Percent chance to break:    " .. bucketBreakChance.percentWeight));
			elseif (string.len(bucketBreakChance.percentWeight) == 4) then
				imgui.SetCursorPosX(imgui.CalcTextSize("Percent chance to break:    " .. bucketBreakChance.percentWeight));
			elseif (string.len(bucketBreakChance.percentWeight) == 5) then
				imgui.SetCursorPosX(imgui.CalcTextSize("Percent chance to break:    " .. bucketBreakChance.percentWeight));
			end
			imgui.Text("%");
		end
		local textColor = {0.0, 0.75, 0.60, 1};
		if (Config.showSessionInfo[1] == true) then
			if Config.subtractBucketCostFromGilEarned[1] == true then
				clammy.trueSessionValue = clammy.sessionValue - (clammy.bucketsPurchased * 500);
			else
				clammy.trueSessionValue = clammy.sessionValue
			end
			clammy.trueSessionValueNPC = clammy.sessionValueNPC;
			clammy.trueSessionValueAH = clammy.sessionValueAH;
			imgui.Separator();
			if(Config.subtractBucketCostFromGilEarned[1] == true) then
				imgui.Text("Gil made"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Gil made  "));
				imgui.TextColored(textColor,"(Profit)"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Gil made  (Profit)"));
				imgui.Text(":"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   "));
				imgui.Text("".. formatInt(clammy.sessionValue)); imgui.SameLine();
				imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   " .. formatInt(clammy.sessionValue) .. " "));
				imgui.TextColored(textColor, "(" .. formatInt(clammy.trueSessionValue) .. ")");
			else
				imgui.Text("Gil made: "); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   "));
				imgui.Text("" .. formatInt(clammy.trueSessionValue));
			end

			if (Config.splitItemsBySellType[1] == true) then
				imgui.Text("Total gil earned(NPC): "); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   "));
				imgui.Text("" .. formatInt(clammy.trueSessionValueNPC));
				imgui.Text("Total gil earned(AH): "); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   "));
				imgui.Text("" .. formatInt(clammy.trueSessionValueAH));
			end
			if(Config.subtractBucketCostFromGilEarned[1] == true) then
				imgui.Text("Gil/hr"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Gil/hr  "));
				imgui.TextColored(textColor, "(Profit)"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Gil/hr  (Profit)"));
				imgui.Text(":"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   "));
				imgui.Text(""  .. formatInt(clammy.gilPerHour)) imgui.SameLine();
				imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   "   .. formatInt(clammy.gilPerHour) .. " "));
				imgui.TextColored(textColor, "(" .. formatInt(clammy.gilPerHourMinusBucket) .. ")");
			else
				imgui.Text("Gil/hr: "); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   "));
				imgui.Text("" .. formatInt(clammy.gilPerHour));
			end
			if (Config.splitItemsBySellType[1] == true) then
				imgui.Text("Gil/hr(NPC): "); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   "));
				imgui.Text("" .. formatInt(clammy.gilPerHourNPC));
				imgui.Text("Gil/hr(AH): "); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   "));
				imgui.Text("" .. formatInt(clammy.gilPerHourAH));
			end
			imgui.Separator();

			if (Config.subtractBucketCostFromGilEarned[1] == true) then
				local bucketCost = clammy.bucketsPurchased * 500;
				imgui.Text("Buckets"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Buckets "));
				imgui.TextColored(textColor, "(Bought)(Spent)"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Buckets (Bought)(Spent)"));
				imgui.Text(": " .. clammy.bucketsReceived); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Buckets  Bought)(Gil):    " .. clammy.bucketsReceived));
				imgui.TextColored(textColor, "(".. formatInt(clammy.bucketsPurchased) .. ")(" .. formatInt(bucketCost) .. ")");
			else
				imgui.Text("Buckets : "); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Buckets  (Gil spent):    "));
				imgui.Text("" .. clammy.bucketsPurchased);
			end
			imgui.Text("Session length:"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Buckets (Bought)(Spent): "));
			imgui.Text("".. formatTimestamp(now - clammy.startingTime))
			if Config.showAverageTimePerBucket[1] == true then
				imgui.Text('Avg time/bucket:'); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Buckets (Bought)(Spent): "));
				imgui.Text('' .. formatTimestamp(clammy.bucketAverageTime));
			end
		end
		if (Config.showClammingAttempts[1] == true) then
			imgui.Text('Clamming digs:          '.. clammy.clammingAttempts .. " (" .. math.round(clammy.clammingAttemptsPerHour, 1) .. " dpm)")
		end
		if (Config.checkEquippedItem[1] == true) then
			imgui.Separator();
			imgui.Text('HQ legs: ') imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize('HQ legs:  '));
			if clammy.hasHQLegs == true then
				imgui.TextColored({0, 1, 0, 1}, tostring(clammy.hasHQLegs)); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize('HQ legs:  '.. tostring(clammy.hasHQLegs)));
			else
				imgui.TextColored({1, 0, 0, 1}, tostring(clammy.hasHQLegs)); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize('HQ legs:  '.. tostring(clammy.hasHQLegs)));
			end
			imgui.Text(' HQ body: ');  imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize('HQ legs:  '.. tostring(clammy.hasHQLegs) .. ' HQ body: '));
			if clammy.hasHQBody == true then
				imgui.TextColored({0, 1, 0, 1}, tostring(clammy.hasHQBody));
			else
				imgui.TextColored({1, 0, 0, 1}, tostring(clammy.hasHQBody));
			end
		end

		if (Config.showClammingSkill[1] == true) then
			imgui.Text(('Clamming Skill:      %.1f'):format(Config.clammingSkill[1]));
		end

		if (Config.showItems[1] == true) then
			if clammy.showItemSeparator == true then
				imgui.Separator();
			end
			for idx,citem in ipairs(Config.items) do
				if (clammy.bucket[idx] ~= 0) then
					clammy.showItemSeparator = true;
					imgui.Text(" - " .. Config.items[idx].item .. " [" .. clammy.bucket[idx] .. "]");
					imgui.SameLine();
					local valTxt = "(" .. formatInt(Config.items[idx].gil[1] * clammy.bucket[idx]) .. ")"
					local x, _  = imgui.CalcTextSize(valTxt);
					imgui.SetCursorPosX(imgui.GetCursorPosX() + imgui.GetColumnWidth() - x - imgui.GetStyle().FramePadding.x);
					imgui.Text(valTxt);

				end
			end
		end
		imgui.PopFont();
    end
    imgui.End();
	return clammy;
end

return func;