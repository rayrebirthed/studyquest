# StudyQuest plan
Files: main (entry), sq* modules (storage, tasks, ui now; clock, combat, adventure, items, themes, settings later), data/ (monsters, items, skills, zones, quests, achievements), assets/, tests/.
Rule: game logic is pure Lua and tested; only UI files touch KOReader. Rewards are tied to record ids, so undo and date changes cannot pay twice.

1. Skeleton, clock, tasks, saving, settings
1b. Subtasks, templates, custom repeats, estimates, analog/large clocks, widget order, export/import
2. Focus, reading goals, daily boss, XP, energy, weekly summary, trophies
3. Combat, items, classes, first zone, ASSETS.md
4. All zones, dungeons, tower, story, shops, crafting, pets, mounts, house, fishing, mining
5. First-run setup, full/plain mode, feature toggles, presets, sliders, themes, achievements
