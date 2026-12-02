# Notes: Finder service to remove the quarantine attribute

## 1. The three approaches tested

| Approach | Where it appears in the context menu | Repository folder |
|---|---|---|
| Service of the **Xattr-remove** app (`NSServices` in its `Info.plist`) | Top level of the menu, or the *Services* submenu if there are many | `Xcode-project/` |
| Automator **Quick Action** (`.workflow`) | *Quick Actions* submenu | `Finder-QuickAction/` |
| Minimal **Remove-quarantine** app (service declared by an app) | **Top level of the menu** | `Finder-Service-App/` |

**Why the position changes:**

- Services declared by an application in its `Info.plist`, such as "New Terminal at Folder", appear at the top level of the context menu.
- Automator workflows appear under *Quick Actions*. If they are disabled as a Quick Action in *Settings → Extensions → Finder*, they disappear from the context menu and remain only in **Finder → Services**, in the menu bar. There is no `.workflow` setting that moves them to the top level.
- If more than 4 or 5 services are active for the selection, Finder groups them all into a **Services** submenu.

### Comparison `xattr -c` vs `xattr -d`

| Command | Effect |
|---|---|
| `xattr -cr <path>` | Removes **all** extended attributes, recursively: color tags, Finder comments, `kMDItemWhereFroms`, etc. |
| `xattr -dr com.apple.quarantine <path>` | Removes **only** the quarantine attribute, recursively. **This is the one to use.** |

Code equivalent: `removexattr(path, "com.apple.quarantine", XATTR_NOFOLLOW)`. It returns `ENOATTR` if the attribute does not exist, which can be ignored.

## 3. Quick Action with Automator

The most reliable way is to create it in Automator. A hand-written `.workflow` may not be accepted by macOS.

1. In Automator, choose *File → New → Quick Action*.
2. Set *Workflow receives current* **files or folders** in **Finder.app**.
3. Add the **Run Shell Script** action, with *Shell* `/bin/bash` and *Pass input* **as arguments**.
4. Paste this script:

   ```bash
   for f in "$@"; do
       /usr/bin/xattr -dr com.apple.quarantine "$f" 2>/dev/null
   done
   exit 0
   ```

5. Save it with ⌘S. It is saved to `~/Library/Services/<name>.workflow`.

It is enabled and disabled in two places:

- *System Settings → General → Login Items & Extensions → Finder*, which controls the *Quick Actions* submenu.
- *System Settings → Keyboard → Keyboard Shortcuts → Services → Files and Folders*, which controls *Finder → Services*.

To test a workflow from Terminal:

```bash
touch /tmp/t.txt && xattr -w com.apple.quarantine "0000;00000000;Safari;" /tmp/t.txt
automator -i /tmp/t.txt ~/Library/Services/"<name>.workflow"
xattr -l /tmp/t.txt   # should print nothing
```

## 4. Removing the Xattr-remove app's service

It is not a separate file: it lives in the app's `Info.plist`, and macOS registers it for **every copy** of the app it finds, including those built by Xcode in DerivedData.

- **Just hide it:** uncheck it in *Keyboard Shortcuts → Services → Files and Folders*.
- **Remove it completely:**

```bash
# Optional: delete the Xcode builds
rm -rf ~/Library/Developer/Xcode/DerivedData/Xattr-remove-*

/System/Library/CoreServices/pbs -flush; /System/Library/CoreServices/pbs -update
killall Finder
```

To keep it from registering again, remove the `NSServices` block from the `Info.plist` and rebuild. Otherwise it comes back as soon as the app is opened.

## 5. Troubleshooting when a service does not appear

1. **Is it installed?** Check `ls ~/Library/Services/` (workflows) or `~/Applications` (apps).
2. **Does the system see it?**

   ```bash
   /System/Library/CoreServices/pbs -dump | grep -i -A3 "<name>"
   ```

3. **Does it appear in *Finder → Services*,** in the menu bar, with a file selected? If it shows up there, the service works and the only issue is where the context menu places it.
4. **Right-click on a file or folder,** not on the empty space of the window.
5. **Disable services you don't use,** so Finder doesn't group them into the *Services* submenu.
6. **Refresh the cache:** `pbs -flush; pbs -update; killall Finder`. If that is not enough, **log out and log back in**.

Services cache files:

```
~/Library/Caches/com.apple.ServicesMenu.Services.plist
~/Library/Caches/com.apple.nsservicescache.plist
```

## 6. Minimal Remove-quarantine app (`Finder-Service-App/`)

### Design

- It is an AppKit app with no window and no Dock icon (`LSUIElement = true`), not sandboxed, for macOS 13 or later. It is built as a universal binary (arm64 and x86_64).
- It declares a single service in `NSServices`:
  - `NSMessage = removeQuarantine`, which calls the `removeQuarantine(_:userData:error:)` method.
  - `NSPortName = Remove-quarantine`, which **must match the app name**.
  - `NSSendFileTypes = public.item`.
  - `NSRequiredContext = {}`.
- It reads the URLs from the pasteboard and applies `removexattr` with `XATTR_NOFOLLOW` recursively, including hidden files and bundle contents.
- It quits on its own: 2 seconds after the service is used, or 10 seconds after being opened manually. macOS relaunches it when the service is used.
- Bundle identifier: `yo.remove-quarantine`. Development region: `en`.

### Files

| File | Purpose |
|---|---|
| `Sources/main.swift` | Service provider and auto-quit |
| `Info.plist` | `LSUIElement`, icon, `CFBundleLocalizations` and `NSServices` |
| `Resources/<language>.lproj/ServicesMenu.strings` | Localized service name |
| `AppIcon.png` | 1024×1024 icon, converted to `.icns` at build time |
| `build.sh` | `swiftc` for each architecture, `lipo`, icon, languages and signing |
| `notarize.sh` | Notarization, ticket stapling and zip for distribution |
| `install.sh` / `uninstall.sh` | Install and register the service in `~/Applications`, and remove it |
| `README.md` / `README-ES.md` | Documentation in English and Spanish |

### Usage

```bash
cd Finder-Service-App
./build.sh && ./install.sh     # build and install
./uninstall.sh                 # uninstall
```

### Icon

`build.sh` generates `AppIcon.icns` from `AppIcon.png` with `sips` (sizes from 16 to 1024 px, with their @2x variants) and `iconutil`, and sets `CFBundleIconFile = AppIcon`. If Finder does not show the new icon:

```bash
touch ~/Applications/Remove-quarantine.app && killall Finder Dock
```

### Service name translations

The default name is in the `Info.plist` (`NSMenuItem → default = "Remove quarantine"`). Translations go in `Resources/<code>.lproj/ServicesMenu.strings`:

```
"Remove quarantine" = "Eliminar cuarentena";
```

To add a language, create its `.lproj`, add the code to `CFBundleLocalizations` and rebuild.

## 7. Signing and notarization for distribution

- With **ad hoc** signing (`codesign --sign -`), the app only works on your own Mac. On other Macs, Gatekeeper asks for approval in *Privacy & Security*.
- **Developer ID Application** + **notarization** let it open without warnings.
- The **Apple Development** certificate cannot be used for distribution.
- The app needs no entitlements: the hardened runtime does not block `removexattr()`.

### Notarization credentials (one time only)

```bash
xcrun notarytool store-credentials "notary-profile" --apple-id "you@email.com" --team-id "TEAMID"
```

It asks for an app-specific password, which is created at appleid.apple.com.

### Each release

```bash
./build.sh        # signs with the first "Developer ID Application" in the keychain; if none, ad hoc
# or with a specific identity:
SIGN_IDENTITY="Developer ID Application: Name (TEAMID)" ./build.sh

./notarize.sh     # submits to Apple, waits, staples the ticket, verifies and creates build/Remove-quarantine.zip
```

The internal steps are:

```bash
codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" App.app
ditto -c -k --keepParent App.app App.zip
xcrun notarytool submit App.zip --keychain-profile notary-profile --wait
xcrun stapler staple App.app
spctl --assess --type execute --verbose=2 App.app
```

If notarization fails, the reason can be seen with:

```bash
xcrun notarytool log <id> --keychain-profile notary-profile
```

### What the other user does

1. Unzips the file and moves the app to `/Applications` or `~/Applications`.
2. Opens it once. The app quits on its own and leaves the service registered.
3. Checks that **Remove quarantine** is enabled in *Keyboard Shortcuts → Services*.

> When the bundle identifier changes, macOS treats the app as a new one. A duplicate entry may remain in *Services*; uncheck it or log out and log back in.

## 8. Useful commands

```bash
# Add and view the quarantine attribute (testing)
xattr -w com.apple.quarantine "0000;00000000;Safari;" file
xattr -l file

# Remove only the quarantine attribute
xattr -dr com.apple.quarantine file_or_folder

# Services cache
/System/Library/CoreServices/pbs -flush; /System/Library/CoreServices/pbs -update
/System/Library/CoreServices/pbs -dump | grep -i -A3 "name"

# LaunchServices
LSREG=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
$LSREG -dump | grep -i "path:.*AppName.app"
$LSREG -f /path/App.app     # register
$LSREG -u /path/App.app     # unregister

# Signing
security find-identity -v -p codesigning
codesign -dv --verbose=2 App.app
codesign --verify --strict --verbose=2 App.app

# Architectures of a binary
lipo -archs App.app/Contents/MacOS/App

killall Finder
```
