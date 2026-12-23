# Clammy
FFXI addon for AshitaXI v4 that displays basic clamming information. Bucket size & weight, countdown timer, and contents. This addon has been customized for HorizonXI and the new mechanics added in Patch 2.1. Max bucket weight, break chance, etc., automatically update with your skill level.

Clammy tracks the bucket from clamming messages. If loaded during an existing bucket, it can only track items dug after it loads; earlier contents are not recovered.

Colors can be changed by editing `constants.lua`.

## Setup

If your clamming skill is above 10, manually set your clamming skill in the Bucket settings tab (type /clammy into chat) and save the settings. Clammy automatically updates clamming skill when skill-up message appears, so if you are below 10 you may skip this step.

### Cleaning up old config
If you are updating this from Clammy v0.4 or older, please make sure to delete your old config file at:

`%gameinstalldirectory%\Game\config\addons\Clammy\%charactername%_######\settings.lua`

## Commands:
### Options
 `/clammy` *Opens a config menu for general configs*

### Debug
 `/clammy reset` *Manually clear bucket information*
 `/clammy weight` *Manually adjust bucket weight*
