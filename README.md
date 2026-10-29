# NorthXL

Marcy's KDE Plasma widget for the North XL 450×1920 stats LCD (`org.northxl.stats`, v0.6): now playing, CPU (load, temperatures, per-core grid), GPU
(usage, graphics memory, temperature, fan, clock, power), power draw, memory. QML (`contents/ui/`) with a shell
helper for the readings (`contents/code/stats.sh`).

The live copy is installed at `~/.local/share/plasma/plasmoids/org.northxl.stats/`; this folder keeps its source under
git so it isn't lost. CorridorKey Desktop's dev.4 GPU panel (its backlog row 171) is ported from it.

Install a change from here: `kpackagetool6 --type Plasma/Applet --upgrade org.northxl.stats`
