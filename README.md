# Callboard

The right group first, and why.

Callboard is an LFG and group finder window for WoW Forever. It puts Blizzard's listings and the "LFM" posts from your chat channels into one list, with the best match for you at the top and the reason written on the row, for example "needs damage" or "in Westfall".

![Callboard with a list of dungeon groups. Each row shows the roles that are filled, the classes that fill them and an Ask button.](docs/screenshots/dungeons.png)

Open it with `/cb`, the minimap button, the tab beside Blizzard's group finder, or a key you set in the game's key bindings. Search can have its own key too.

## Finding a group

Choose what you want to do, tick the roles you can play and click Search. Click Ask on a row and Callboard whispers the leader. Point at the button first to read the message. You can write your own in the settings; if you don't, it picks one that fits the group and varies it.

The list starts with groups for your level. "Show all levels" in the activity menu shows the rest.

![The activity menu with "Show all levels" ticked and three raids to pick from.](docs/screenshots/activities.png)

Filters narrow the list further. The number behind each one says how many groups or players fit it.

![The filter menu, with a number behind each filter.](docs/screenshots/filters.png)

![Callboard with a list of raid groups. Two rows for Onyxia's Lair say "you lack Drakefire Amulet".](docs/screenshots/raids.png)

## Filling a group

When you lead a group, the window asks which roles you still need and lists the players who fit them first. Click Invite to invite one. "List or post" makes a listing in Blizzard's group finder or writes a post for a chat channel, and with a listing up it lets you edit it or take it down.

## Also there

- Right-click a row to whisper, write a note, mark a good player or hide someone. Shift-click hides them at once.

  ![The right-click menu of a row.](docs/screenshots/row-menu.png)

- Likely gold sellers wait in a folded section at the bottom, each with a Report button. You can report anyone else from the right-click menu.
- Alerts show a small notice when a new listing or post fits your picks. They're off until you switch them on. The taskbar icon can flash too, for when you're in another program.
- Quest groups posted in General show up under "Quests & Zones". If you have the quest, they come first and say so.
- The game only searches your own language. Outside the US, Filters, Languages adds the others, which can turn up a lot more groups.
- People you grouped with are listed, so you can ask them again.
- Ask can add your GearScore, your item level or both to the whisper. It's off until you choose it in the settings.
- Rows show the GearScore or item level people write in chat, and say when you're below what a group asks for.
- Groups say when you have the key to their dungeon, and when you're already saved to their raid.

Callboard never searches, whispers, posts or invites unless you click. It also can't find listings on its own: the game only allows a search from a click, so new listings appear after you search. Chat posts come in by themselves.

The settings are in the game's options, under AddOns. The small button beside the close button and `/cb options` open them too.

![Callboard's settings page: alerts, messages, and what the list and window show.](docs/screenshots/settings.png)

## Limits

Callboard uses your game's language, including Italian, Korean, Russian and Chinese. The chat reader only understands English posts. It guesses from the words, so now and then a post lands under the wrong dungeon or gets missed. During boss fights the game hides names and chat from addons, and the list waits until the fight is over.

## Installing

Put the `Callboard` folder into `World of Warcraft\_forever_\Interface\AddOns` and restart the game.

`/cb perf` prints how much time and memory the addon has used since your last reload. If something is slow, please send that line with your report.

## Support

Callboard is free. If you'd like to help it along, you can leave a tip on [PayPal](https://www.paypal.com/paypalme/kkthnxtv), [Buy Me a Coffee](https://buymeacoffee.com/kkthnx) or [Ko-fi](https://ko-fi.com/kkthnx). For questions, bug reports and news, join the [Discord](https://discord.gg/Rc9wcK9cAB). The links are also at the end of Callboard's settings page.

## License

Written by Josh "Kkthnx" Russell. All Rights Reserved: you can use Callboard and change your own copy, but not share or reuse it without permission. The full text is in [LICENSE.txt](Callboard/LICENSE.txt).
