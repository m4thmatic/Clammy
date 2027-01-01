--[[
* Addons - Copyright (c) 2021 Ashita Development Team
* Contact: https://www.ashitaxi.com/
* Contact: https://discord.gg/Ashita
*
* This file is part of Ashita.
*
* Ashita is free software: you can redistribute it and/or modify
* it under the terms of the GNU General Public License as published by
* the Free Software Foundation, either version 3 of the License, or
* (at your option) any later version.
*
* Ashita is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
* GNU General Public License for more details.
*
* You should have received a copy of the GNU General Public License
* along with Ashita.  If not, see <https://www.gnu.org/licenses/>.

--]]

addon.author   = 'MathMatic/DrifterX';
addon.name     = 'Clammy';
addon.desc     = 'Clamming calculator: displays bucket weight, items in bucket, value, and other stats.';
addon.version  = '2.0.0';

require('common');
local const = require('constants');
local bucket = require('bucket');
local messages = require('messages');
local ui = require('ui');
local Settings = require('settings');


local defaultConfig = T{
	showItems = T{ true, },
	showBucketValue = T{ true, },
	showWeightBar = T{ true, },
	showSessionInfo = T{ true, },
	showGilMade = T{ true, },
	showGilPerHour = T{ true, },
	showBucketsPurchased = T{ true, },
	showSessionLength = T{ true, },
	showSessionSkillGain = T{ true, },
	tone = T{ false, },
	useStopTone = T{ true, },
	hideInDifferentZone = T{ true, },
	autoResetSession = T{ false, },
	minutesBeforeAutoReset = T{ 120, },
	highValue = T{ 5000 },
	midValue = T{ 1000 },
	lowValue = T{ 500 },
	items = const.clammingItems,
	subtractBucketCostFromGilEarned = T{ true, },
	showAverageTimePerBucket = T{ true, },
	showPercentChanceToBreak = T{ true, },
	checkEquippedItem = T{ true, },
	windowScaling = T{ 1.0, },
	showClammingAttempts = T{ true, },
	showDigsPerMinute = T{ true, },
	clammingSkill = T{ 0.0, },
	showClammingSkill = T{ true, },
	logResults = T{ true, },
	alertVolume = T{ 30 },
}
local Config = Settings.load(defaultConfig);

local clammy = T{
	bucketSize = 50,
	weight = 0,
	money  = 0,
	sessionValue = 0,
	bucketsPurchased = 0,
	bucketsReceived = 0,
	bucket = {},
	trackingBucket = {},
	cooldown = 0,
	startingTime = os.clock(),
	clammingAttempts = 0,
	sessionSkillGain = 0,
	bucketStartTime = 0,
	lastClammingAction = os.clock(),
	sessionWasReset = false,
	bucketAverageTime = 0,
	bucketTimeWith = 0,
	gilPerHour = 0,
	gilPerHourMinusBucket = 0,
	clammingAttemptsPerHour = 0,
	trueSessionValue = 0,
	hasBucket = false,
	bucketIsBroke = false,
	editorIsOpen = T{ false, },
	hasHQLegs = false,
	hasHQBody = false,
	bodyItemId = 0,
	legItemId = 0,
	stopSound = false,
	playTone = false,
	showItemSeparator = false,
	fileName = ('log_%s.txt'):fmt(os.date('%Y_%m_%d__%H_%M_%S')),
	fileDir = ('%s\\addons\\Clammy\\logs\\'):fmt(AshitaCore:GetInstallPath()),
	skilledUp = false,
	digsSinceSkillUp = 0,
	newBucket = true,
}

clammy.filePath = clammy.fileDir .. clammy.fileName;

local function applySettings(settings)
	local migrated = settings.autoResetLog ~= nil or settings.resetFullSession ~= nil
		or settings.log ~= nil or settings.legacyLog ~= nil or settings.showClammyHealth ~= nil
		or settings.splitItemsBySellType ~= nil or settings.alwaysStopAtThirdBucket ~= nil
		or settings.showValue ~= nil or settings.showGilMadeNPC ~= nil
		or settings.showGilMadeAH ~= nil or settings.showGilPerHourNPC ~= nil
		or settings.showGilPerHourAH ~= nil or settings.colorWeightBasedOnValue ~= nil;
	local autoResetSession = settings.autoResetSession[1];
	-- Preserve the old full-session timeout preference while removing log settings.
	if (settings.autoResetLog ~= nil and settings.resetFullSession ~= nil) then
		autoResetSession = settings.autoResetLog[1] and settings.resetFullSession[1];
	end
	settings.autoResetSession = T{ autoResetSession };
	settings.showBucketValue = T{ settings.showBucketValue[1] };
	settings.showWeightBar = T{ settings.showWeightBar[1] };
	if (settings.splitItemsBySellType ~= nil) then
		settings.showDigsPerMinute = T{ settings.showClammingAttempts[1] };
	end
	for _, field in ipairs({
		'showGilMade', 'showGilPerHour', 'showBucketsPurchased', 'showSessionLength', 'showDigsPerMinute',
		'showSessionSkillGain',
	}) do
		settings[field] = T{ settings[field][1] };
	end
	settings.splitItemsBySellType = nil;
	settings.alwaysStopAtThirdBucket = nil;
	settings.showValue = nil;
	settings.showGilMadeNPC = nil;
	settings.showGilMadeAH = nil;
	settings.showGilPerHourNPC = nil;
	settings.showGilPerHourAH = nil;
	settings.colorWeightBasedOnValue = nil;
	settings.autoResetLog = nil;
	settings.resetFullSession = nil;
	settings.log = nil;
	settings.legacyLog = nil;
	settings.showClammyHealth = nil;
	Config = settings;
	bucket.syncStartingBucketSize(clammy, Config);
	if (migrated and not Settings.save()) then
		print('Clammy: Failed to save migrated settings.');
	end
end

Settings.register('settings', 'clammy_settings', applySettings);
applySettings(Config);

--------------------------------------------------------------------
ashita.events.register('load', 'load_cb', function()
	clammy = bucket.empty(clammy, Config, true, true);
	ui.loadIcons();

end);

--------------------------------------------------------------------
ashita.events.register('unload', 'unload_cb', function()
	ui.unloadIcons();
end);

--------------------------------------------------------------------
ashita.events.register('command', 'command_cb', function (e)
    -- Parse the command arguments..
    local args = e.command:args();
    if (#args == 0 or not args[1]:any('/clammy')) then
		return;
    end

    -- Block all related commands..
    e.blocked = true;

	clammy = messages.handleCommand(args, clammy, Config, Settings);
end);

--------------------------------------------------------------------
ashita.events.register('text_in', 'Clammy_HandleText', function (e)

    if (e.injected == true) then
        return;
    end

	clammy = messages.handleText(e, clammy, Config, Settings);

end);

--------------------------------------------------------------------
--[[
* event: d3d_present
* desc : Event called when the Direct3D device is presenting a scene.
--]]
ashita.events.register('d3d_present', 'present_cb', function ()

	if (clammy.editorIsOpen[1] == true) then
		clammy = ui.renderEditor(clammy, Config, Settings);
	end

	if (bucket.updateFrame(clammy, Config)) then
		clammy = ui.renderClammy(clammy, Config);
	end
end);