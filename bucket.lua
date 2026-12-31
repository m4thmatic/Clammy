local const = require('constants');
local colors = const.colors;
local bucket = {};

local function startingSize(config)
	if (config.clammingSkill[1] >= 20) then
		return 150;
	elseif (config.clammingSkill[1] >= 10) then
		return 100;
	end
	return 50;
end

function bucket.syncStartingBucketSize(clammy, config)
	if (not clammy.hasBucket) then
		clammy.bucketSize = startingSize(config);
	end
	return clammy;
end

local function updateGilPerHour(clammy)
	local elapsed = os.clock() - clammy.startingTime;
	if (elapsed > 0) then
		clammy.gilPerHourMinusBucket = math.floor(clammy.trueSessionValue / (elapsed / 3600));
		clammy.gilPerHour = math.floor(clammy.sessionValue / (elapsed / 3600));
	end
end

local function updateSessionValue(clammy, config)
	if (config.subtractBucketCostFromGilEarned[1]) then
		clammy.trueSessionValue = clammy.sessionValue - (clammy.bucketsPurchased * 500);
	else
		clammy.trueSessionValue = clammy.sessionValue;
	end
end

local openLogFile = function(clammy)
	if (ashita.fs.create_directory(clammy.fileDir) ~= false) then
        local file;
		local fileExists = io.open(clammy.filePath, 'r');
		if (fileExists == nil) then
			file = io.open(clammy.filePath, 'a');
			local headers = 'DigTime, Item, Gil, CurrentSkill, WearingHQGear, DigSkilledUp, DigsSinceLastSkillUp, NewBucket, BrokeBucket\n'
			if (file ~= nil) then
				file:write(headers);
				io.close(file);
			end
		else
			io.close(fileExists);
		end
		file = io.open(clammy.filePath, 'a');

		if (file == nil) then
			print("Clammy: Could not open log file.")
		else
			return file;
		end
	end
end

local closeLogFile = function(file)
	if (file ~= nil) then
		io.close(file)
	end
end

function bucket.calculateTimePerBucket(clammy)
	local elapsed = os.clock() - clammy.bucketStartTime;
	clammy.bucketTimeWith = clammy.bucketTimeWith + elapsed;
	if (clammy.bucketAverageTime == 0) then
		clammy.bucketAverageTime = elapsed;
	else
		clammy.bucketAverageTime = clammy.bucketTimeWith / clammy.bucketsReceived;
	end
	return clammy;
end

function bucket.empty(clammy, config, turnedIn, isReset)
	clammy.bucketSize = startingSize(config);
	clammy.weight = 0;
	clammy.money = 0;
	clammy.hasBucket = false;
	clammy.showItemSeparator = false;
	for idx in ipairs(config.items) do
		clammy.bucket[idx] = 0;
	end
	if (not isReset) then
		local file;
		if (config.logResults[1] == true) then
			file = openLogFile(clammy, turnedIn);
		end
		for _, item in ipairs(clammy.trackingBucket) do
			if (turnedIn) then
				clammy.sessionValue = clammy.sessionValue + item.gil;
			end
			if (config.logResults[1] == true) then
				local fdata = ('%s, %s, %s, %s, %s, %s, %s, %s, %s\n'):fmt(
					item.digTime,
					item.item,
					item.gil,
					item.currentSkill,
					item.hasHQLegs,
					item.GaveSkillUp,
					item.DigsSinceSkillUp,
					item.NewBucket,
					item.CausedBucketToBreak
				);
				file:write(fdata);
			end
		end
		if (config.logResults[1] == true) then
			closeLogFile(file);
		end
	end
	clammy.trackingBucket = {};
	updateSessionValue(clammy, config);
	updateGilPerHour(clammy);
	if (isReset) then
		clammy.bucketAverageTime = 0;
	end
	return clammy;
end

function bucket.start(clammy, config)
	clammy.bucketSize = startingSize(config);
	clammy.bucketsPurchased = clammy.bucketsPurchased + 1;
	clammy.bucketsReceived = clammy.bucketsReceived + 1;
	clammy.hasBucket = true;
	clammy.bucketIsBroke = false;
	clammy.newBucket = true;
	clammy.bucketStartTime = os.clock();
	return clammy;
end

local function resetInactiveSession(clammy)
	clammy.bucketsPurchased = clammy.hasBucket and 1 or 0;
	clammy.bucketsReceived = clammy.hasBucket and 1 or 0;
	clammy.sessionValue = 0;
	clammy.trueSessionValue = 0;
	clammy.startingTime = os.clock();
	clammy.lastClammingAction = clammy.startingTime;
	clammy.gilPerHour = 0;
	clammy.gilPerHourMinusBucket = 0;
	clammy.clammingAttemptsPerHour = 0;
	clammy.clammingAttempts = 0;
	clammy.sessionSkillGain = 0;
	clammy.bucketAverageTime = 0;
	clammy.bucketTimeWith = 0;
	clammy.sessionWasReset = false;
	clammy.fileName = ('log_%s.txt'):fmt(os.date('%Y_%m_%d__%H_%M_%S'));
	clammy.filePath = clammy.fileDir .. clammy.fileName;
end

function bucket.updateLastAction(clammy)
	clammy.lastClammingAction = os.clock();
	if (clammy.sessionWasReset) then
		resetInactiveSession(clammy);
	end
	return clammy;
end

function bucket.resetSession(clammy, config)
	local hasBucket = clammy.hasBucket;
	clammy.startingTime = os.clock();
	bucket.updateLastAction(clammy);
	clammy.bucketStartTime = hasBucket and os.clock() or 0;
	clammy.bucketTimeWith = 0;
	bucket.empty(clammy, config, false, true);
	clammy.hasBucket = hasBucket;
	clammy.gilPerHour = 0;
	clammy.gilPerHourMinusBucket = 0;
	clammy.clammingAttemptsPerHour = 0;
	clammy.clammingAttempts = 0;
	clammy.sessionSkillGain = 0;
	clammy.bucketsPurchased = hasBucket and 1 or 0;
	clammy.bucketsReceived = hasBucket and 1 or 0;
	clammy.sessionValue = 0;
	clammy.bucketIsBroke = false;
	clammy.sessionWasReset = false;
	updateSessionValue(clammy, config);
	return clammy;
end

function bucket.addItem(clammy, config, item, idx, broke)
	local wasBroke = false;
	if (broke) then
		wasBroke = true;
	end
	table.insert(clammy.trackingBucket, {
		digTime = os.date('%Y-%m-%dT%H:%M:%S'),
		item = item.item,
		gil = item.gil[1],
		currentSkill = config.clammingSkill[1],
		hasHQLegs = clammy.hasHQLegs,
		GaveSkillUp = clammy.skilledUp,
		DigsSinceSkillUp = clammy.digsSinceSkillUp,
		NewBucket = clammy.newBucket,
		CausedBucketToBreak = wasBroke,
	});
	if (clammy.skilledUp == true) then
		clammy.skilledUp = false;
		clammy.digsSinceSkillUp = 1;
	else
		clammy.digsSinceSkillUp = clammy.digsSinceSkillUp + 1;
	end
	if (clammy.newBucket == true) then
		clammy.newBucket = false;
	end
	bucket.updateLastAction(clammy);
	clammy.weight = clammy.weight + item.weight;
	clammy.money = clammy.money + item.gil[1];
	clammy.bucket[idx] = clammy.bucket[idx] + 1;
	clammy.showItemSeparator = true;
	clammy.cooldown = os.clock() + 10.5;
	clammy.clammingAttempts = clammy.clammingAttempts + 1;
	clammy.hasBucket = true;
	clammy.playTone = true;
	return clammy;
end

function bucket.upgrade(clammy, config, capacity)
	if (not clammy.hasBucket) then
		bucket.start(clammy, config);
	end
	clammy.bucketSize = capacity;
	clammy.bucketsReceived = clammy.bucketsReceived + 1;
	bucket.calculateTimePerBucket(clammy);
	clammy.bucketStartTime = os.clock();
	return bucket.updateLastAction(clammy);
end

function bucket.breakBucket(clammy, config)
	if (not clammy.bucketIsBroke) then
		if (clammy.hasBucket) then
			bucket.empty(clammy, config, false, false);
			bucket.calculateTimePerBucket(clammy);
		end
		clammy.bucketIsBroke = true;
		clammy.playTone = true;
		clammy.stopSound = true;
	end
	return clammy;
end

function bucket.calculateChanceOfBreak(clammy, config, remainingWeight)
	local six, seven, eleven, twenty = 0, 0, 0, 0;
	local items = clammy.hasHQLegs and config.items or const.clammingRarityNoHQGear;
	for _, item in ipairs(items) do
		if (item.weight == 20) then
			twenty = twenty + item.rarity[1];
		elseif (item.weight == 11) then
			eleven = eleven + item.rarity[1];
		elseif (item.weight == 7) then
			seven = seven + item.rarity[1];
		elseif (item.weight == 6) then
			six = six + item.rarity[1];
		end
	end
	local result;
	if (remainingWeight < 3) then
		result = { color = colors.breakCertain, percentWeight = 100 };
	elseif (remainingWeight < 6) then
		result = { color = colors.breakHigh, percentWeight = twenty + eleven + seven + six };
	elseif (remainingWeight < 7) then
		result = { color = colors.breakMediumHigh, percentWeight = twenty + eleven + seven };
	elseif (remainingWeight < 11) then
		result = { color = colors.breakMedium, percentWeight = twenty + eleven };
	elseif (remainingWeight < 20) then
		result = { color = colors.breakLow, percentWeight = twenty };
	else
		result = { color = colors.breakNone, percentWeight = 0 };
	end
	if (clammy.bucketSize == 200 and config.clammingSkill[1] < 10 and result.percentWeight ~= 100) then
		local modifier = clammy.hasHQBody and 0.95 or 0.9;
		result.percentWeight = 1 - ((1 - result.percentWeight) * modifier);
	end
	return result;
end

local function updateStopWarning(clammy, config)
	local remaining = clammy.bucketSize - clammy.weight;
	local value = clammy.money;
	local stop = false;
	if (remaining < 6 or
		(value >= config.lowValue[1] and remaining < 7) or
		(value >= config.midValue[1] and remaining < 11) or
		(value >= config.highValue[1] and remaining < 20) or
		clammy.weight > 130) then
		local modifier = 1;
		if (config.clammingSkill[1] < 10) then
			modifier = clammy.hasHQBody and 0.95 or 0.9;
		end
		stop = remaining < 6 or
			(value >= math.floor(config.lowValue[1] * modifier) and remaining < 7) or
			(value >= math.floor(config.midValue[1] * modifier) and remaining < 11) or
			(value >= math.floor(config.highValue[1] * modifier) and remaining < 20) or
			(value >= config.highValue[1] and clammy.bucketSize == 200);
	end
	if (stop and config.useStopTone[1]) then
		clammy.stopSound = true;
	end
end

local function updateEquipment(clammy)
	local inv = AshitaCore:GetMemoryManager():GetInventory();
	local bodyEquip = inv:GetEquippedItem(5);
	if (bodyEquip == nil) then
		return;
	end
	local bodyIndex = bit.band(bodyEquip.Index, 0x00FF);
	local bodyContainer = bit.band(bodyEquip.Index, 0xFF00) / 256;
	local bodyItem = inv:GetContainerItem(bodyContainer, bodyIndex);
	clammy.bodyItemId = bodyItem.Id;
	clammy.hasHQBody = false;
	local legEquip = inv:GetEquippedItem(7);
	local legIndex = bit.band(legEquip.Index, 0x00FF);
	local legContainer = bit.band(legEquip.Index, 0xFF00) / 256;
	local legItem = inv:GetContainerItem(legContainer, legIndex);
	clammy.legItemId = legItem.Id;
	clammy.hasHQLegs = false;
	for _, item in ipairs(const.hqGearIndexes) do
		if (item.id == clammy.bodyItemId) then clammy.hasHQBody = true; end
		if (item.id == clammy.legItemId) then clammy.hasHQLegs = true; end
	end
end

function bucket.updateFrame(clammy, config)
	local player = GetPlayerEntity();
	local areaId = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0);
	if (areaId ~= 0 and areaId ~= 4 and clammy.hasBucket) then
		bucket.empty(clammy, config, false, false);
		bucket.calculateTimePerBucket(clammy);
		clammy.bucketIsBroke = false;
	end
	if (areaId ~= 4 and config.hideInDifferentZone[1]) then
		return false;
	end
	if (player ~= nil) then
		updateEquipment(clammy);
	end
	local now = os.clock();
	if (config.autoResetSession[1] and not clammy.hasBucket and
		clammy.lastClammingAction < now - config.minutesBeforeAutoReset[1] * 60) then
		clammy.lastClammingAction = now;
		clammy.sessionWasReset = true;
	end
	clammy.clammingAttemptsPerHour = clammy.clammingAttempts / ((now - clammy.startingTime) / 60);
	updateSessionValue(clammy, config);
	updateStopWarning(clammy, config);
	return true;
end

return bucket;
