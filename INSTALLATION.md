# Installation

1. Close X-Plane.
2. Unpack the release archive anywhere outside the aircraft folder.
3. Run `python3 z_Install.py check --aircraft-root "<aircraft root>"`. The
   aircraft root is the folder containing `plugins/xlua/scripts`.
4. Run `python3 z_Install.py install --aircraft-root "<aircraft root>"`.
5. Start X-Plane. Keep the installed FMS script readable. The FO extension
   reads and verifies the required source once; the first check may take a
   few seconds on ordinary Lua 5.1. It creates no additional aircraft files.

If `Log.txt` reports `CPDLC local source`, the FO extension could not verify
its local source. Do not edit the hashes or disable the check. Keep the log
and use the project support channel. Existing handlers remain in control;
this fallback does not make an otherwise modified aircraft a supported one.

For an existing standalone 1.1.0, 1.2.0, candidate 1.2.1, 1.3.0, 1.3.1, 1.3.2, 1.3.3 or 1.3.4
installation, run `check` and `install` from the newer unpacked package.
Version 1.3.6 is an Experimental Beta; simulator, physical CDU and live
Hoppie/SayIntentions acceptance remain pending. Use a separate aircraft copy.

For Maintenance Toolkit installations, use MTK 0.33.0 or newer, refresh to
catalog 2.0.15 or newer and select `CPDLC FANS PAGES (Experimental Beta)` in
the patch selection. These versions support Zibo 4.05.35 and LevelUp S1.51C
with Zibomod 4.05.35, including the product-specific manifests introduced in 1.3.3.
The module is optional and off by default. Normal patch Update resolves the
Experimental Beta for an already selected CPDLC module.
There is no separate channel switch for this patch. LevelUp S1.50 remains
blocked in MTK; the standalone source baseline does not grant MTK approval.
Do not use the standalone installer on an MTK-owned file.

`verify` reports the installed state. `uninstall` restores the owned blocks
and keeps unrelated local changes. A backup of the original file is stored in
`.zibo-cpdlc-patch/backups/` inside the aircraft root.

After an aircraft update, run `check` again: a changed owned block is
reported before anything is written.

## Installation ownership

MTK and the standalone installer remain separate supported installation methods.
Use the same owner for updates and removal. To switch, uninstall through the
current owner first, then install through the other. Neither installer adopts
already patched files on the strength of matching hashes alone.

Keep the complete extracted package, including `standalone_guard.py` and
`standalone-ownership.json`. The standalone installer checks its recorded
original backups and stops if MTK owns this patch or a shared target file.
Unknown, duplicate or incomplete patch blocks and unowned companion files also
block the operation. Other correctly installed patches are preserved.

A failed operation restores the bytes it changed. If the process is interrupted,
keep the `.patch-ownership` receipt, transaction journal and lock, together with
any older patch backup/state directory. Do not delete them to retry. Ask for
support before changing those files.

Older standalone installs without a complete receipt are not automatically
migrated. Remove them using the installer and original backups that created
them. Those ownership checks are separate from the 1.2.1 ATC-routing change.

For LevelUp 1.3.6 sound notifications, enable the existing FMC beep setting.
Restart X-Plane after updating; the native LevelUp sound and volume controls apply.
