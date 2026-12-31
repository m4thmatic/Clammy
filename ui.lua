local const = require('constants');
local bucket = require('bucket');
local chat = require('chat');
local d3d8 = require('d3d8');
local ffi = require('ffi');

pcall(ffi.cdef, [[
    int __stdcall mciSendStringA(const char* cmd, char* ret, unsigned int retLen, void* hwnd);
]]);
local okWinmm, winmm = pcall(ffi.load, 'winmm');

local imgui = require('imgui');
local ui = {};
local defaultFont = imgui.GetFont();
local defaultFontSize = imgui.GetFontSize();
local itemIcons = {};
local warnedUnknownIcons = {};
local itemIconIds = {
	['Bibiki slug'] = 5122,
	['Bibiki urchin'] = 4318,
	['Broken willow fishing rod'] = 485,
	['Coral fragment'] = 887,
	['Quality crab shell'] = 1193,
	['Crab shell'] = 881,
	['Elshimo coconut'] = 5187,
	['Elm log'] = 690,
	['Fish scales'] = 864,
	['Goblin armor'] = 510,
	['Goblin mail'] = 507,
	['Goblin mask'] = 511,
	['Hobgoblin bread'] = 4328,
	['Hobgoblin pie'] = 4325,
	['Igneous rock'] = 1654,
	['Jacknife'] = 5123,
	['Lacquer tree log'] = 1446,
	['Maple log'] = 691,
	['Nebimonite'] = 4361,
	['Oxblood'] = 1311,
	['Pamamas'] = 4468,
	['Pamtam kelp'] = 624,
	['Pebble'] = 17296,
	['Petrified log'] = 703,
	['Quality pugil scales'] = 1587,
	['Pugil scales'] = 868,
	['Rock salt'] = 936,
	['Seashell'] = 888,
	['Shall shell'] = 4484,
	['Titanictus shell'] = 1586,
	['Tropical clam'] = 5124,
	['Turtle shell'] = 885,
	['Uragnite shell'] = 1618,
	['Vongola clam'] = 5131,
	['White sand'] = 1889,
};

function ui.loadIcons()
	local device = d3d8.get_device();
	if (device == nil) then
		print(chat.header(addon.name):append(chat.warning('Cannot load item icons: Direct3D device unavailable.')));
		return;
	end
	for name, id in pairs(itemIconIds) do
		local path = addon.path .. ('\\icons\\%d.png'):format(id);
		local texture = ffi.new('IDirect3DTexture8*[1]');
		if (not ashita.fs.exists(path)) then
			print(chat.header(addon.name):append(chat.warning('Missing item icon: ' .. path)));
		elseif (ffi.C.D3DXCreateTextureFromFileA(device, path, texture) ~= ffi.C.S_OK or texture[0] == nil) then
			print(chat.header(addon.name):append(chat.warning('Failed to load item icon: ' .. path)));
		else
			itemIcons[name] = texture[0];
		end
	end
end

function ui.unloadIcons()
	for name, texture in pairs(itemIcons) do
		texture:Release();
		itemIcons[name] = nil;
	end
end

local function mediaControlInterface(cmd)
    if (not okWinmm) then return -1; end
    return winmm.mciSendStringA(cmd, nil, 0, nil);
end

local playSound = function(clammy, config)

	local waveFile = 'clam.wav';
	if (clammy.stopSound == true) then
		waveFile = 'stop.wav';
		clammy.stopSound = false;
	end
	if (config.tone[1] == true) and (clammy.playTone == true) then
		mediaControlInterface('close clamTone');
		local played = (mediaControlInterface(string.format('open "%s" type mpegvideo alias clamTone', addon.path:append(waveFile))) == 0)
            and (mediaControlInterface(string.format('setaudio clamTone volume to %d', (config.alertVolume[1] * 10))) == 0)
            and (mediaControlInterface('play clamTone') == 0);

		if (not played) then
			mediaControlInterface('close clamTone');
            ashita.misc.play_sound(path);
		end

		clammy.playTone = false;
	end
    return clammy;
end


local formatChanceBreak = function(percentWeight)
	if (percentWeight == 0) or (percentWeight == 100) then
		percentWeight = ("%0.0f"):fmt(percentWeight);
	else
		percentWeight = ("%.2f"):fmt(percentWeight * 100);
	end
	return percentWeight;
end

local function renderBucketConfig(settingsTabHeight, clammy, Config)
	imgui.BeginChild('settings_bucket', { 0, settingsTabHeight, }, ImGuiChildFlags_Borders);
		imgui.SetNextItemWidth(100);
		if (imgui.InputFloat('Clamming Skill', Config.clammingSkill, 0.1, 0.1, '%.1f')) then
			Config.clammingSkill[1] = math.floor(math.max(0, math.min(60, Config.clammingSkill[1])) * 10 + 0.5) / 10;
			bucket.syncStartingBucketSize(clammy, Config);
		end
		imgui.ShowHelp('Set your current clamming skill from 0.0 to 60.0. Skill-ups update it automatically.');
		imgui.Checkbox('Show Clamming Skill', Config.showClammingSkill);
		imgui.ShowHelp('Show clamming skill in the main window.');
		imgui.Checkbox('Show Weight Bar', Config.showWeightBar);
		imgui.ShowHelp('Show the bucket weight progress bar.');
		imgui.Checkbox('Show Break Chance', Config.showPercentChanceToBreak);
		imgui.ShowHelp('Show the chance that the next clamming attempt will break your bucket.');
		imgui.Checkbox('Show Equipment Status', Config.checkEquippedItem);
		imgui.ShowHelp('Shows whether you are wearing the HQ clamming set.');
		--imgui.SeparatorText('Stop Tone Thresholds');
		imgui.SeparatorText('Sounds');
		imgui.Checkbox('Cooldown Tone', Config.tone);
		imgui.ShowHelp('Play a tone when you can clam again.');
		if (Config.tone[1] == true) then
			imgui.Checkbox('Stop Tone', Config.useStopTone);
			imgui.ShowHelp('Play a separate tone at the set turn-in weight.');
			imgui.SliderFloat('Alert Tone Volume', Config.alertVolume, 1, 100, "%.0f");
			imgui.ShowHelp('Set Alert tone volume.');
		end
		imgui.Checkbox('Log results', Config.logResults);
		imgui.ShowHelp('Log results to the addon folder.');
		imgui.SetNextItemWidth(100);
		imgui.InputInt('High Value Amount', Config.highValue);
		imgui.ShowHelp('Value threshold for stopping with less than 20 ponze remaining.');
		imgui.SetNextItemWidth(100);
		imgui.InputInt('Medium Value Amount', Config.midValue);
		imgui.ShowHelp('Value threshold for stopping with less than 11 ponze remaining.');
		imgui.SetNextItemWidth(100);
		imgui.InputInt('Low Value Amount', Config.lowValue);
		imgui.ShowHelp('Value threshold for stopping with less than 7 ponze remaining.');
	imgui.EndChild();
end

local function renderSessionConfig(settingsTabHeight, Config)
	imgui.BeginChild('settings_session', { 0, settingsTabHeight, }, ImGuiChildFlags_Borders);
		imgui.Checkbox('Show Session Stats', Config.showSessionInfo);
		imgui.ShowHelp('Show or hide all session statistics without changing individual selections.');
		imgui.SeparatorText('Statistics');
		imgui.Checkbox('Gil Made', Config.showGilMade);
		imgui.Checkbox('Gil per Hour', Config.showGilPerHour);
		imgui.Checkbox('Buckets Purchased', Config.showBucketsPurchased);
		imgui.Checkbox('Session Length', Config.showSessionLength);
		imgui.Checkbox('Skill Gained', Config.showSessionSkillGain);
		imgui.Checkbox('Average Time per Bucket', Config.showAverageTimePerBucket);
		imgui.Checkbox('Clamming Digs', Config.showClammingAttempts);
		imgui.Checkbox('Digs per Minute', Config.showDigsPerMinute);
		imgui.SeparatorText('Session Options');
		imgui.Checkbox('Show Profit', Config.subtractBucketCostFromGilEarned);
		imgui.ShowHelp('Show profit after subtracting bucket costs from gil made and gil per hour.');
		imgui.Checkbox('Auto Reset Session', Config.autoResetSession);
		imgui.ShowHelp('Reset session statistics after a period without clamming actions.');
		if (Config.autoResetSession[1] == true) then
			imgui.SetCursorPosX(20); imgui.SetNextItemWidth(100); imgui.InputInt('Minutes Before Reset', Config.minutesBeforeAutoReset);
			imgui.ShowHelp('Time in minutes before automatically resetting the session.');
		end
	imgui.EndChild();
end

local function renderDisplayConfig(settingsTabHeight, Config)
	imgui.BeginChild('settings_display', { 0, settingsTabHeight, }, ImGuiChildFlags_Borders);
		imgui.SliderFloat('Window Scale', Config.windowScaling, 0.1, 2.0, '%.2f');
		imgui.ShowHelp('Scale the main window.');
		imgui.Checkbox('Hide Outside Bibiki Bay', Config.hideInDifferentZone);
		imgui.ShowHelp('Hide the main window outside Bibiki Bay.');
	imgui.EndChild();
end

local itemLabels = {
	[3] = 'Bkn. willow rod',
	[5] = 'H.Q. crab shell',
	[25] = 'H.Q. pugil Scls.',
};

local function renderItemListConfig(settingsTabHeight, Config)
	imgui.BeginChild('settings_items', {0, settingsTabHeight, }, ImGuiChildFlags_Borders);
	imgui.Checkbox('Show Bucket Value', Config.showBucketValue);
	imgui.ShowHelp('Show the current bucket value.');
	imgui.Checkbox('Show Items in Bucket', Config.showItems);
	imgui.ShowHelp('Show the items in the current bucket.');
	imgui.SeparatorText('Item Prices');
	imgui.Text('    Item Value:');
	imgui.ShowHelp('Set sale price of item.');
	imgui.Separator();
	for idx, item in ipairs(Config.items) do
		local label = itemLabels[idx] or item.item;
		imgui.SetNextItemWidth(100);
		imgui.InputInt(('%-17s##value_%d'):format(label, idx), item.gil);
	end
	imgui.EndChild();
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


ui.renderEditor = function(clammy, Config, Settings)
    if (not clammy.editorIsOpen[1]) then
        return clammy;
    end
	local settingsTabHeight = 545;
	local settingsWindowHeight = 670;
    imgui.SetNextWindowSize({ 500, settingsWindowHeight, });
    imgui.SetNextWindowSizeConstraints({ 0, 0, }, { FLT_MAX, FLT_MAX, });
    if (imgui.Begin('Clammy##Config', clammy.editorIsOpen)) then

        if (imgui.Button('Save Settings')) then
			if (Settings.save()) then
				print(chat.header(addon.name):append(chat.message('Settings saved.')));
			else
				print(chat.header(addon.name):append(chat.error('Failed to save settings.')));
			end
        end
        imgui.SameLine();
        if (imgui.Button('Reset Settings')) then
			if (Settings.reset()) then
				Config = Settings.get();
				print(chat.header(addon.name):append(chat.message('Settings reset to defaults.')));
			else
				print(chat.header(addon.name):append(chat.error('Failed to reset settings.')));
			end
        end
        imgui.SameLine();
        if (imgui.Button('Reset Session')) then
            clammy = bucket.resetSession(clammy, Config);
            print(chat.header(addon.name):append(chat.message('Reset session.')));
        end

        imgui.Separator();

        if (imgui.BeginTabBar('##clammy_tabbar', ImGuiTabBarFlags_NoCloseWithMiddleMouseButton)) then
            if (imgui.BeginTabItem('Bucket', nil)) then
                renderBucketConfig(settingsTabHeight, clammy, Config);
                imgui.EndTabItem();
            end
            if (imgui.BeginTabItem('Session', nil)) then
                renderSessionConfig(settingsTabHeight, Config);
                imgui.EndTabItem();
            end
            if (imgui.BeginTabItem('Display', nil)) then
                renderDisplayConfig(settingsTabHeight, Config);
                imgui.EndTabItem();
            end
            if (imgui.BeginTabItem('Items', nil)) then
                renderItemListConfig(settingsTabHeight, Config);
                imgui.EndTabItem();
            end
            imgui.EndTabBar();
        end

    end
    imgui.End();
    return clammy;
end

ui.renderClammy = function(clammy, Config)
	local bucketBreakChance = bucket.calculateChanceOfBreak(clammy, Config, clammy.bucketSize - clammy.weight);
	local now = os.clock();

	local windowSize = (300 * Config.windowScaling[1]);
	imgui.PushStyleColor(ImGuiCol_WindowBg, const.colors.windowBackground);
	imgui.PushStyleColor(ImGuiCol_Border, const.colors.windowBorder);
	imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, const.windowBorderSize);
    imgui.SetNextWindowSize({ windowSize, -1, }, ImGuiCond_Always);
	if (imgui.Begin('Clammy', true, bit.bor(ImGuiWindowFlags_NoDecoration))) then

		if (Config.showClammingSkill[1] == true) then
			imgui.SeparatorText(('Clamming Skill:  %.1f'):format(Config.clammingSkill[1]));
		end

		if (clammy.hasBucket == true) then
			imgui.PushStyleColor(ImGuiCol_Text, const.colors.hasBucket);
			imgui.SeparatorText('Bucket Acquired');
			imgui.PopStyleColor();
		elseif(clammy.bucketIsBroke == true) then
			imgui.PushStyleColor(ImGuiCol_Text, const.colors.noBucket);
			imgui.SeparatorText('Broken');
			imgui.PopStyleColor();
		else
			imgui.PushStyleColor(ImGuiCol_Text, const.colors.noBucket);
			imgui.SeparatorText('No Bucket');
			imgui.PopStyleColor();
		end

		local cdTime = math.floor(clammy.cooldown - os.clock());
		if (Config.useStopTone[1] == true and (clammy.stopSound == true or clammy.bucketIsBroke == true)) then
			cdTime = cdTime - 9;
		end
		local timerText = cdTime <= 0 and '[*]' or ('[%d]'):format(cdTime);

		local normalFontSize = Config.windowScaling[1] * defaultFontSize;
		imgui.PushFont(defaultFont, normalFontSize);
		local indent = imgui.CalcTextSize(' ');
		local timerTextWidth = imgui.CalcTextSize(timerText);
		imgui.Indent(indent);
		imgui.Text('Bucket Weight: ');
		imgui.SameLine(0, 0);
		imgui.TextColored(bucketBreakChance.color, ('%s/%s'):format(clammy.weight, clammy.bucketSize));
		imgui.SameLine();
		imgui.SetCursorPosX(imgui.GetCursorPosX() + math.max(0, imgui.GetContentRegionAvail() - timerTextWidth));
		if (cdTime <= 0) then
			imgui.TextColored(const.colors.ready, timerText);
			clammy = playSound(clammy, Config);
		else
			imgui.TextColored(const.colors.cooldown, timerText);
		end

		if (Config.showWeightBar[1] == true) then
			imgui.PushStyleColor(ImGuiCol_FrameBg, const.colors.weightBarBackground);
			local color = bucketBreakChance.color;
			imgui.PushStyleColor(ImGuiCol_PlotHistogram, { color[1], color[2], color[3], color[4] * const.weightBarOpacity });
			local weightFraction = clammy.bucketSize > 0 and math.max(0, math.min(1, clammy.weight / clammy.bucketSize)) or 0;
			imgui.ProgressBar(weightFraction, {-1.0, 0}, '');
			imgui.PopStyleColor(2);
		end
		if (Config.showPercentChanceToBreak[1] == true) then
			imgui.Text("Percent chance to break: "); imgui.SameLine();
			imgui.TextColored(bucketBreakChance.color, formatChanceBreak(bucketBreakChance.percentWeight) .. '%');
		end
		if (Config.checkEquippedItem[1] == true) then
		--	imgui.Separator();
			imgui.Text('HQ legs: ') imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize('HQ legs:  ') + indent);
			if clammy.hasHQLegs == true then
				imgui.TextColored(const.colors.hasBucket, tostring(clammy.hasHQLegs)); --imgui.SameLine();
				--imgui.SetCursorPosX(imgui.CalcTextSize('HQ legs:  '.. tostring(clammy.hasHQLegs)));
			else
				imgui.TextColored(const.colors.breakCertain, tostring(clammy.hasHQLegs)); --imgui.SameLine();
				--imgui.SetCursorPosX(imgui.CalcTextSize('HQ legs:  '.. tostring(clammy.hasHQLegs)));
			end
			imgui.Text('HQ body: ');  imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize('HQ body:  ') + indent);
			if clammy.hasHQBody == true then
				imgui.TextColored(const.colors.hasBucket, tostring(clammy.hasHQBody));
			else
				imgui.TextColored(const.colors.breakCertain, tostring(clammy.hasHQBody));
			end
		end
		imgui.Unindent(indent);

		local textColor = const.colors.session;
		if (Config.showSessionInfo[1] == true) then
			imgui.SeparatorText("Session Stats");
			imgui.Indent(indent);
			if (Config.showGilMade[1] == true) then
				if(Config.subtractBucketCostFromGilEarned[1] == true) then
					imgui.Text("Gil made"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Gil made  ") + indent);
					imgui.TextColored(textColor,"(Profit)"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Gil made  (Profit)") + indent);
					imgui.Text(":"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   ") + indent);
					imgui.Text("".. formatInt(clammy.sessionValue)); imgui.SameLine();
					imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   " .. formatInt(clammy.sessionValue) .. " ") + indent);
					imgui.TextColored(textColor, "(" .. formatInt(clammy.trueSessionValue) .. ")");
				else
					imgui.Text("Gil made: "); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   ") + indent);
					imgui.Text("" .. formatInt(clammy.trueSessionValue));
				end
			end

			if (Config.showGilPerHour[1] == true) then
				if(Config.subtractBucketCostFromGilEarned[1] == true) then
					imgui.Text("Gil/hr"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Gil/hr  ") + indent);
					imgui.TextColored(textColor, "(Profit)"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Gil/hr  (Profit)") + indent);
					imgui.Text(":"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   ") + indent);
					imgui.Text(""  .. formatInt(clammy.gilPerHour)) imgui.SameLine();
					imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   "   .. formatInt(clammy.gilPerHour) .. " ") + indent);
					imgui.TextColored(textColor, "(" .. formatInt(clammy.gilPerHourMinusBucket) .. ")");
				else
					imgui.Text("Gil/hr: "); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   ") + indent);
					imgui.Text("" .. formatInt(clammy.gilPerHour));
				end
			end
			if (Config.showBucketsPurchased[1] == true) then
				imgui.Text("Buckets purchased: "); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Total gil earned(NPC):   ") + indent);
				imgui.Text("" .. formatInt(clammy.bucketsPurchased));
			end
			if (Config.showSessionLength[1] == true) then
				imgui.Text("Session length:"); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Buckets (Bought)(Spent): ") + indent);
				imgui.Text("".. formatTimestamp(now - clammy.startingTime))
			end
			if (Config.showSessionSkillGain[1] == true) then
				imgui.Text('Skill gained:'); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Buckets (Bought)(Spent): ") + indent);
				imgui.Text(('%.1f'):format(clammy.sessionSkillGain));
			end
			if Config.showAverageTimePerBucket[1] == true then
				imgui.Text('Avg time/bucket:'); imgui.SameLine(); imgui.SetCursorPosX(imgui.CalcTextSize("Buckets (Bought)(Spent): ") + indent);
				imgui.Text('' .. formatTimestamp(clammy.bucketAverageTime));
			end
			if (Config.showClammingAttempts[1] or Config.showDigsPerMinute[1]) then
				local digsText = '';
				if (Config.showClammingAttempts[1]) then
					digsText = 'Clamming digs:          ' .. clammy.clammingAttempts;
				end
				if (Config.showDigsPerMinute[1]) then
					local rate = math.round(clammy.clammingAttemptsPerHour, 1);
					digsText = digsText ~= '' and (digsText .. ' (' .. rate .. ' dpm)') or ('Digs per minute: ' .. rate);
				end
				imgui.Text(digsText);
			end
			imgui.Unindent(indent);
		end

		if (Config.showBucketValue[1] == true) then
			imgui.SeparatorText(('Bucket Value: %sg'):format(formatInt(clammy.money)));
		elseif (Config.showItems[1] == true and clammy.showItemSeparator == true) then
			imgui.SeparatorText('');
		end
		if (Config.showItems[1] == true) then
			imgui.Indent(indent);
			for idx,citem in ipairs(Config.items) do
				if (clammy.bucket[idx] ~= 0) then
					local texture = itemIcons[citem.item];
					if (texture ~= nil) then
						local iconSize = math.max(1, math.floor(16 * Config.windowScaling[1]));
						imgui.Image(tonumber(ffi.cast('uint32_t', texture)), {iconSize, iconSize});
					else
						if (itemIconIds[citem.item] == nil and not warnedUnknownIcons[citem.item]) then
							print(chat.header(addon.name):append(chat.warning('No icon configured for item: ' .. citem.item)));
							warnedUnknownIcons[citem.item] = true;
						end
						imgui.Text('-');
					end
					imgui.SameLine();
					imgui.Text(citem.item .. " [" .. clammy.bucket[idx] .. "]");
					imgui.SameLine();
					local valTxt = "(" .. formatInt(Config.items[idx].gil[1] * clammy.bucket[idx]) .. ")"
					local x, _  = imgui.CalcTextSize(valTxt);
					imgui.SetCursorPosX(imgui.GetCursorPosX() + math.max(0, imgui.GetContentRegionAvail() - x));
					imgui.Text(valTxt);

				end
			end
			imgui.Unindent(indent);
		end
		imgui.PopFont();
    end
    imgui.End();
	imgui.PopStyleVar();
	imgui.PopStyleColor(2);
	return clammy;
end

return ui;
