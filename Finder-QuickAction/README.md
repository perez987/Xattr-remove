# Finder Quick Action: Remove quarantine attribute

An Automator Quick Action that adds the **Quick Actions → Remove quarantine** option to the Finder context menu.

For each selected file, folder, app, `.dmg` or `.pkg`, it runs:

```bash
/usr/bin/xattr -dr com.apple.quarantine "<item>"
```

It removes only the `com.apple.quarantine` attribute (also inside folders and `.app` bundles). All other extended attributes, such as Finder tags or comments, are kept. It shows no message: if the attribute exists it removes it, and if not, it does nothing.

## Installation

**Option A, with the script:**
```bash
cd Finder-QuickAction
./install.sh
```

**Option B, manually:** double-click `Remove quarantine.workflow` and click **Install**. You can also copy it to `~/Library/Services/`.

If it does not appear in the menu:

- Enable it in **System Settings → Keyboard → Keyboard Shortcuts → Services** (*Files and Folders* section)
- Clear the cache with:

```bash
/System/Library/CoreServices/pbs -flush; /System/Library/CoreServices/pbs -update
killall Finder
```

## Uninstallation

```bash
./uninstall.sh
```
