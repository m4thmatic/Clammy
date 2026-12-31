local chat = require('chat');
local bucket = require('bucket');
local messages = {};

local function report(message)
	print(chat.header(addon.name):append(chat.message(message)));
end

local function saveSettings(settings)
	if (not settings.save()) then
		print(chat.header(addon.name):append(chat.error('Failed to save settings.')));
	end
end

local function toggle(value, argument, enabledMessage, disabledMessage, settings)
	if (argument == 'true' or (argument == nil and not value[1])) then
		value[1] = true;
		report(enabledMessage);
	elseif (argument == 'false' or (argument == nil and value[1])) then
		value[1] = false;
		report(disabledMessage);
	else
		report('Invalid option: use true or false.');
		return;
	end
	saveSettings(settings);
end

function messages.handleCommand(args, clammy, config, settings)
	if (#args == 1) then
		clammy.editorIsOpen[1] = not clammy.editorIsOpen[1];
	elseif (#args == 2 and args[2]:any('reset')) then
		bucket.empty(clammy, config, false, true);
		report('Bucket reset.');
	elseif (#args == 2 and args[2]:any('resetsession')) then
		bucket.resetSession(clammy, config);
		report('Session reset.');
	elseif (#args == 3 and args[2]:any('weight')) then
		local weight = tonumber(args[3]);
		if (weight == nil) then
			report('Invalid weight.');
		else
			clammy.weight = weight;
			report(('Weight manually set to %s.'):fmt(weight));
		end
	elseif (args[2]:any('debug') and args[3] ~= nil) then
		if (args[3]:any('setbucketsize')) then
			local size = tonumber(args[4]);
			if (size == nil) then
				report('Invalid bucket size.');
			else
				clammy.bucketSize = size;
			end
		elseif (args[3]:any('breakbucket')) then
			clammy.bucketIsBroke = true;
		elseif (not args[3]:any('additem')) then
			report('Invalid debug command.');
		end
	elseif (args[2]:any('showsessioninfo')) then
		toggle(config.showSessionInfo, args[3], 'Showing session statistics.', 'Not showing session statistics.', settings);
	elseif (args[2]:any('setweightvalues')) then
		local field = ({ highvalue = 'highValue', midvalue = 'midValue', lowvalue = 'lowValue' })[args[3]];
		if (args[3] == 'showvalues') then
			report(('Low value is set to %s.'):fmt(config.lowValue[1]));
			report(('Mid value is set to %s.'):fmt(config.midValue[1]));
			report(('High value is set to %s.'):fmt(config.highValue[1]));
		elseif (field ~= nil and tonumber(args[4]) ~= nil) then
			config[field][1] = tonumber(args[4]);
			report(('%s setweightvalues set to %s.'):fmt(args[3], config[field][1]));
		else
			report('Invalid setweightvalues parameter passed.');
		end
		saveSettings(settings);
	elseif (#args == 3 and args[2]:any('showitems')) then
		toggle(config.showItems, args[3], 'Show items turned on.', 'Show items turned off.', settings);
	elseif (#args == 3 and args[2]:any('tone')) then
		toggle(config.tone, args[3], 'Play tone turned on.', 'Play tone turned off.', settings);
	else
		report('Invalid command passed, try /clammy for config menu.');
	end
	return clammy;
end

function messages.handleText(e, clammy, config, settings)
	local areaId = AshitaCore:GetMemoryManager():GetParty():GetMemberZone(0);
	if (areaId ~= 4) then
		return clammy;
	end

	local message = e.message:strip_colors();
	local gain, skill = message:match('Your clamming skill has increased by (%d+%.?%d*) raising it to (%d+%.?%d*)%.');
	if (skill ~= nil and (skill:match('^%d+$') or skill:match('^%d+%.%d$'))) then
		local value = tonumber(skill);
		if (value >= 0 and value <= 60) then
			local increase = tonumber(gain);
			if (increase > 0) then
				bucket.updateLastAction(clammy);
				clammy.sessionSkillGain = clammy.sessionSkillGain + increase;
				clammy.skilledUp = true;
			end
			if (config.clammingSkill[1] ~= value) then
				config.clammingSkill[1] = value;
				bucket.syncStartingBucketSize(clammy, config);
				if (not settings.save()) then
					print(chat.header(addon.name):append(chat.error('Failed to save clamming skill.')));
				end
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
			bucket.start(clammy, config);
		end
		return clammy;
	end
	if (lowerMessage:find('you return the clamming kit', 1, true)) then
		if (clammy.hasBucket) then
			bucket.empty(clammy, config, not clammy.bucketIsBroke, false);
			bucket.calculateTimePerBucket(clammy);
			bucket.updateLastAction(clammy);
		end
		clammy.bucketIsBroke = false;
		return clammy;
	end
	if (lowerMessage:find('dropped the clamming kit', 1, true)) then
		if (clammy.hasBucket) then
			bucket.empty(clammy, config, false, false);
			bucket.calculateTimePerBucket(clammy);
		end
		clammy.bucketIsBroke = false;
		return clammy;
	end

	local capacity = lowerMessage:match('your clamming capacity has increased to (%d+) ponzes');
	if (capacity ~= nil) then
		return bucket.upgrade(clammy, config, tonumber(capacity));
	end

	local foundItem = lowerMessage:match('you find an? (.-) and toss it into your bucket');
	local broke = lowerMessage:find('too much for the bucket', 1, true)
		or lowerMessage:find('something jumps into your bucket and breaks through the bottom', 1, true)
		or lowerMessage:find('all your shellfish are washed back into the sea', 1, true);
	if (foundItem ~= nil) then
		if (not clammy.hasBucket) then
			bucket.start(clammy, config);
		end
		local matched = false;
		for idx, item in ipairs(config.items) do
			if (foundItem:find(item.item:lower(), 1, true) ~= nil) then
				bucket.addItem(clammy, config, item, idx, broke);
				matched = true;
				break;
			end
		end
		if (not matched) then
			print(chat.header(addon.name):append(chat.warning('Unrecognized clamming item: ' .. foundItem)));
		end
	end
	if (broke) then
		bucket.breakBucket(clammy, config);
	end
	return clammy;
end

return messages;
