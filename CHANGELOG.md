# Changelog

## 0.10.2

- Raids you picked can alert you even when nobody says which role is open. Callboard couldn't tell before and stayed silent. Full raids don't alert, and neither do raids while you lead a group of your own.

## 0.10.1

- A chat post only goes to the channel you opened it for. If a new zone gave that number to another channel, Callboard tells you and sends nothing.
- Ask and Invite check again that the listing and its leader are still the same before anything is sent.
- If the game blocks a whisper, an invite or a post, Callboard says so and doesn't count it as sent.
- A player whose surname hasn't loaded yet is no longer mixed up with someone who has the same first name.
- "Invited you" goes away when the invite is withdrawn or runs out, and the row shows what it showed before.
- An alert that had to wait is checked again before it pops up, so you don't hear about a group that filled up or was taken down.
- A full five-player group gets no more dungeon alerts, but a raid you picked can still alert you. If a group started to fit while yours was full or you were in an instance, you hear about it afterwards.
- A full listing no longer shows open roles.
- Roles you ticked by hand under "I need" stay until someone joins, leaves or changes role. They only count for the category you ticked them in.
- GearScore and item level are remembered separately, so a newer item level doesn't make an old GearScore look new.
- Someone who posts again after ten quiet minutes gets the "New" label again.
- The chat reader understands "arms or cath", "meat shield" and "anyone wanna duo" with a linked quest, and "my inventory is full" in a whisper isn't taken for "inv" anymore.

## 0.10.0

Close the game completely before updating. This version has a new file that `/reload` doesn't find.

- Ask can tell the leader your gear: "780 GS, 61 ilvl". It's off until you choose GearScore, item level or both under "Gear in whispers" in the settings. Point at Ask to see the whisper first.
- Your own message gets the numbers too. To put them somewhere else in it, write `{gs}` or `{ilvl}`.
- When someone writes their GearScore or item level in chat or a whisper, their row shows it. If a group's post asks for one, the row says "wants 750 GS", or "you're below 750 GS".
- New filter "Group has these classes", for when you want a mage or a paladin along. Chat posts stay in the list, because they don't say who's in the group.
- "List or post" and "Edit Listing" open Blizzard's window in a way that shouldn't get its search or your listing blocked. It opens on the tab you used last, so you may have to click the top tab yourself.
- When a leader posts in chat and has a listing too, the row keeps what only the post said, such as "needs healer".
- Alerts leave out posts whose group your filters hide. When you lead a group, they work for every place you picked, not only for the category that's open.
- The alert popup is easier to read: place, name with group size and reason each have their own line, and it stays for seven seconds. Point at it to keep it open and see everything, including what they wrote.
- Shaman names are a lighter blue, because the dark one was hard to read.
- After a click on an alert, its row stays marked when the search finds the listing.
- Opening the window searches when the chosen category wasn't searched yet, and the age of another category's search is no longer shown.
- A full group no longer passes "Matches my roles". Someone you invited turns to "Joined" even if the game loads their name late.
- The chat reader understands "LF priest for scholo" and "forming scholo group", and ignores "you need a tank for strat".
- Greyed lines in the right-click menu say why. Hiding a player tells you so, and how to get them back.
- A button beside the close button opens the settings, and so does `/cb options`. Settings that need another one are greyed while that one is off.
- The button on a row turns green when someone replied or invited you, and says "Gone" when the listing is gone.

## 0.9.2

- Callboard asks the game for its list of activities when that list is empty at login or when you open the window.
- If there's still nothing to choose, the menu and the list say why. If nothing fits your level, the activity menu says that too.
- Search lights up again after a search fails, or when Blizzard's own window replaces your results.
- A group that starts to fit during a fight alerts you when the fight is over.
- The Hinterlands works like the other zones: your quests there count, and so do posts in its General channel.
- An error in one part of Callboard no longer stops the other parts from loading.

## 0.9.1

- Raid posts that mention loot council or a trial are read again, and so are Hyjal raids that also mention a quest.
- "Need group, healer 60" is a player again.
- A group listed for several places is checked for all of them, and the tooltip names the raid you're saved to.
- The list updates when you pick up a key.
- "Report advert" works again while Blizzard's thank-you message is still open.

## 0.9.0

Close the game completely before updating. This version has a new file that `/reload` doesn't find.

- Groups for a place say "you have the key" when you carry it: Scholomance, Blackrock Depths, Upper Blackrock Spire, Dire Maul West and North, the Scarlet Armory and Cathedral, Stratholme's service gate and the City of Dalaran. The whisper to the leader mentions the key too.
- Onyxia's Lair says "you lack Drakefire Amulet" if you don't have it.
- Raids you're saved to say so. The tooltip has the time left and the bosses that are down.
- The chat reader no longer loses the role in posts like "need tank and healer ready to go", reads posts "in Hyjal Summit", and ignores questions like "scholo key anyone?".
- Sellers who ask for a role in the same post are dropped again.
- "4/5 need group healer" is a group again, not a player.
- While Blizzard's report window is open, Callboard doesn't start another report. Your comment could have gone along with the wrong player.

## 0.8.6

- In a row, what fits you ("needs damage") comes before the playstyle, so a narrow window no longer cuts it off.
- Dungeon names get a bit more room next to the group's size.
- The tooltip says how full a group is, like "Members (4/5)", and no longer repeats the leader's level or the role counts when the list of members already has them.
- What a player wrote is in quotes in the tooltip, and ages read "6m ago".
- The tooltip of Ask and Invite opens beside the window too.
- Shorter "Invite again?" buttons in Spanish, Portuguese and Russian.

## 0.8.5

- The tooltip of a row opens beside the window instead of over the Search and Filters buttons. If the window is on the right half of your screen, it opens on the left.
- In the tooltip, why a group fits you is on one line, and its playstyle and age are on the next.

## 0.8.4

- A button under your mouse can't turn into Report when you change a setting or take "Good player" off someone.
- A listing that was taken down, or that has a new leader since you looked, is no longer reported.
- If Blizzard's report window is already open, Report uses that window instead of sending a second report behind it.
- A low-level leader with more than five people in the group isn't filed under likely sellers. That's usually someone's alt running a real raid.
- Chat posts that ask for a role stay in the list even with a web address or words like "cheap" in them.
- "Where's BRD anyway?" and "all 5 of us doing BRD" no longer show up as groups.

## 0.8.3

- Rows and tooltips show the playstyle a group picked when it listed itself: Learning, Relaxed, Competitive or Carry Offered. Filters has a Playstyle menu to show only the ones you want. Chat posts stay, because they don't say.
- Chat posts for Hyjal Summit and The Barrow Deeps are read by their short names too, like "LFM hyjal need 2 healers".
- Groups that mention their guild, a gold farm or "no boost" are no longer dropped as if they were selling something.
- More ways of asking for a group in chat are understood, and "tank and healer set" no longer counts as asking for them.
- "Groups without my class" checks everyone in a raid, not only the first ten.

## 0.8.2

- When Blizzard turns a report down, the player stays in your list and Callboard no longer says "Reported" as well.

## 0.8.1

- A double click on Report no longer reports the next player in the list as well.
- "Report for something else" checks that the listing is still the one you clicked. If it's gone, Callboard says so.
- An Ask button never turns into a Report button while your mouse is on the list.
- You get a message when Blizzard doesn't take a report, and listings without a leader's name can be reported too.
- Chat posts like "have w w w p" or "sign up www.raid-helper.dev" are no longer mistaken for sellers.
- People you've grouped with before never count as sellers.
- The Search key searches with one press again after the game refused an earlier search.

## 0.8.0

- Likely gold sellers get a folded section of their own at the bottom of the list. The game doesn't let addons read a listing's note, so Callboard goes by the leader's level: a level 15 leader listing three level 60 raids isn't going to any of them. Friends, guild members and players you marked as good never end up there. You can switch this off in the settings.
- Reporting. Each likely seller has a Report button, which tells Blizzard the listing is an advert and hides the player. The right-click menu has the same for any listing, plus Blizzard's report window for other reasons and for chat posts.
- Chat posts with a seller's website or words like "Trustpilot" and "PayPal" are left out.
- The tooltip of a raid says which classes fill each role. This and the class icons under the roles can be switched off in the settings.
- The Search key asks the game only once per press, even when the game refuses.

## 0.7.1

- "Show all levels" under an empty list also changes the activity box, which kept saying "My level".
- The tooltip of a big group says how many members it doesn't name, for example "+20 more".
- Raids for one level say "(60)", not "(60-60)".

## 0.7.0

- A key for Search. Set it in the game's key bindings, under AddOns. It opens the window if it's closed.
- The Filters menu shows how many groups or players each choice would leave, for example "Has a healer (4)". Languages have no number, because only a new search can tell.
- The taskbar icon can flash with each alert, for when you're in another program. It's off until you switch it on in the settings.

## 0.6.18

Chat posts that were read wrong:

- "Have everyone but healer" now asks for a healer. It used to ask for everyone else.
- "Need someone who can tank" and "we have room for a healer" are groups again, not players to invite.
- An LFM post that says "it will take me 5 mins" stays a group.
- "LFG BRD missing 1 quest" is a player, not a group.
- "10 am" no longer hides the roles named after it, and "arms cath" no longer asks for damage.

Also fixed:

- You can invite someone from the right-click menu again when they whisper you after posting for their own group.

## 0.6.17

- A dungeon group always shows five icons again. 0.6.13 could show six when one free place could go to two roles.
- A group with one place left and no healer asks for a healer only, even if it has just two damage dealers. The same goes for a tank, and for what your own group needs.

## 0.6.16

- The settings page ends with links to Discord, PayPal, Buy Me a Coffee and Ko-fi. "Copy link" opens a box to copy the address from.

## 0.6.15

- The green "new" before a listing's age is gone. The "NEW" label already says it.

## 0.6.14

- The "NEW" label is a fifth smaller, the size Blizzard uses in its own menus.

## 0.6.13

- A group with no room for your role now says what it still needs, in grey: "needs healer". Before, the row just had less to say.
- Every member has a lit icon. With four damage dealers in a 4/5 group, one was missing.
- "Clear picks" is grey when nothing is picked, and "Invite" is grey for someone who's already in a group.
- Callboard sits under "Kkthnx's AddOns" in the addon list.
- Redrawing the list makes about a third less garbage for the game to clean up.
- On clients that aren't in English, a misspelled dungeon name could be read differently from one session to the next.
- "I am" lines up with the list, your level stands apart from the damage icon, and the text at the bottom is level with its buttons.

## 0.6.12

- English chat posts are now read on every client. On German, French, Spanish, Portuguese, Russian, Korean and Chinese clients most of them were missed, because the reader only knew the dungeon names in the client's language.
- "Quests & Zones" now also lists what it finds in the zones of your quests. 0.6.10 searched them, then left those groups out as "not your level".
- The chat reader understands many more ways to ask: "whos up for scholo", "last spot, any dps", "tank available for BRD", "any room for a rogue", "all but tank".
- It no longer takes "lock summons" for a wanted warlock, "19:30 st" for Sunken Temple or "thanks for the help with scholo" for a call.
- The "NEW" label stands closer to the title, so more of the title stays readable.
- In a narrow window, your level no longer runs under the Filters button in Russian and Chinese.
- The message at the bottom is no longer cut off in several languages.
- Your own message no longer goes out with two commas in a row in Chinese when a word is unknown.
- In the US, a language filter saved by an older version is dropped, as the menu there can't take it away.
- The window's title sits two pixels higher. The attempt in an earlier version did nothing.

## 0.6.11

- A second read of all ten translations corrected wrong meanings and stiff lines, mostly in the whispers.
- Callboard is All Rights Reserved by Josh "Kkthnx" Russell. The terms are in `LICENSE.txt`, and every file names its author, its license and what it does.

## 0.6.10

- "Quests & Zones" also searches the zones you have quests in, whatever their level.
- "Search all languages" waits until the game allows the next search. Before, a quick click did nothing and the window said no groups were found.
- Groups and players that are new since your last search, and chat posts that come in while the window is open, carry the game's glowing "NEW" label for five seconds.
- Callboard speaks German, French, Italian, Spanish (Spain and Latin America), Brazilian Portuguese, Russian, Korean and Chinese (Simplified and Traditional), prepared whispers included. It still reads chat posts in English only.
- The addon's files are sorted into folders. Restart the game after this update: `/reload` doesn't find new files.
- In your own invite message, an unknown place is now called "our group".
- Callboard has a slogan: "The right group first, and why."
- The language choice is hidden in the US, where the game doesn't offer one.
- Fixed: a listing for one quest hid that its leader's chat post was about one of yours.

## 0.6.9

- Posts and listings about a quest you still have to do move up and say "you have this quest". They show even when the zone isn't for your level.
- When a search finds nothing, one click searches all languages. "All languages" is also in Filters.
- Pointing at a player tells you their class and role in words, for example "Mage, damage (ranged)".
- A player's role icon stands beside the Invite button instead of above it.
- The window title sits in the middle of its bar. Old chat posts fade less.
- Fixed: a group listed for your pick and for something else could rank above a better one, and the row or the whisper could name a dungeon the level doesn't fit.

## 0.6.8

- A player listed for several dungeons is ranked by the ones that matter to you. Someone waiting in Orgrimmar for Ragefire Chasm no longer ranks high for Hall of Thanes, and the row names the dungeon that fits you first.
- Whoever is already at the dungeon comes before those who are only in its zone.

## 0.6.7

- "BRD need 1 good healer" and "need 2 guys for UBRS" are groups again. 0.6.4 dropped them.
- "what 2 hand weapon drops in RFD?" and talk about the LFG tool stay out of the list.
- "LF healer cath, anyone need the hat?" stays a group.
- "LF 24M MC" is a group that misses 24 people.
- Dead Man's Plea is no longer taken for the Deadmines.

## 0.6.6

- In a wide window an arrow leads from each filled role to the class that fills it. Narrow windows leave this out, so the words keep their room.

## 0.6.5

- The group size is colored: sand for a new group, yellow as it fills, green when one place is left in a group of five.

## 0.6.4

- The chat reader finds more posts. It understands "LFM hogger" in General, "anyone wanna run WC?" and "1 more for SFK", and it copes with typos such as "marudon" or "shadow fang keep".
- "need 5 more yeti fur" is no longer read as a group.
- "anyone need a healer for BRD?" is listed under players, because that's someone offering to join.
- "healer LF tank" asks for a tank. It used to ask for a healer too.
- "SM lib" and "scarlet monastery lib" both mean the Library only.

## 0.6.3

- "hunter LF 5m scholo" is a player again. 0.6.2 read it as a group.
- The title of a linked quest no longer counts as the writer's words. "LFM [Gold Dust Exchange]" was thrown out as a sale.
- Quest talk such as "need 3 more kills for [Hogger]" stays out of the list.
- A quest post doesn't replace the same player's dungeon post any more.
- The greyed Search button says whether a search is running or a boss fight is on.
- The title stands in the middle of the window.
- `/cb perf` prints what the addon costs.

## 0.6.2

- Quest groups posted in General show up under "Quests & Zones", in their zone.
- "LF 1m" with a space counts as a group. It was read as a single player.
- Players' rows show their level.
- "List or post" can edit your listing or take it down.
- Shift-click hides a row.

## 0.6.1

- The age comes right after the name, and other people's words stand out from the rest of the row.
- When nothing at your level is found, a button offers to show all levels.
- Blackrock Mountain counts as the entrance to its dungeons, and players already inside Scarlet Monastery, Stratholme or Dire Maul are recognised.

## 0.6.0

- Rows show where people are, and those near the entrance come first.
- There are three seconds between two searches.
- A search that the game blocks ends at once. It used to wait 15 seconds.
