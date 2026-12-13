# Save recovery

Each slot keeps its most recent completed save and, after the next successful write, a `.bak` copy of the previous readable save. A save writes and flushes a temporary file next to the slot before replacing it. An interrupted write can leave a `.tmp` file, which is not used as a save.

If a slot's main file is missing or unreadable, loading uses its own backup when possible. This may return you to the previous save. The game does not overwrite a good backup with a damaged primary, and a save from a newer game version still asks you to update the game. The old v2 file is migrated when slot 1 is first opened, and the original is kept.

`./build.sh test` includes recovery and failed-write checks in a disposable subfolder. The rest of the game's autotest can write saves of its own; give it isolated user data if you already play locally (see [bike feel regression checks](bike-feel-regression.md) for a Windows example).

This protects against a typical interrupted process or failed replacement, not all storage loss. Rename and flush guarantees vary across filesystems, operating systems and browser storage. In particular, replacement cannot be assumed atomic everywhere. It does not guarantee survival of sudden power loss, deletion of both copies, or simultaneous writes by separate game instances.
