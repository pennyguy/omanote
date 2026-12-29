# OmaNote

[فارسی](README.fa.md) · [Project journal](JOURNAL.md)

OmaNote keeps notes and reusable prompts in the Omarchy bar. Assign a shortcut to a note, close the panel, and copy the latest text from any app. Paste it with your usual paste shortcut.

![OmaNote showing a bilingual weekly review, an editable table and two assigned shortcuts](docs/en.png)

## Install

OmaNote 4.2.0 was tested on Omarchy 4.0.0.alpha with Hyprland 0.57.2 and Quickshell 0.3.2. Global shortcuts use Hyprland's Lua bindings, `hyprctl`, `omarchy-shell` and `wl-copy` from `wl-clipboard`.

Run this in your Omarchy session and choose a bar section when prompted.

```sh
omarchy plugin add https://github.com/pennyguy/omanote.git --enable
```

If OmaNote is already installed from Git, run `omarchy plugin update masoud.omanote`. To enable a disabled widget, run `omarchy plugin enable masoud.omanote --section right`.

## Copy a prompt from anywhere

1. Click the notebook icon and type a prompt in an empty note. OmaNote saves edits automatically.
2. Right-click the note and choose **Copy shortcut**. Pick an available key from **Super+E**, **Super+R**, **Super+Y** or **Super+U**. OmaNote checks existing Hyprland bindings and asks before moving a key from another note.
3. Press **Ctrl+W** to close the panel. Press your assigned shortcut, then paste into another app. The clipboard receives the source text, including Markdown markers.

Right-click the notebook icon to see notes with shortcuts. To free a key, open the note's **Copy shortcut** menu and choose **Remove shortcut**.

If shortcut registration fails, open the panel and select **Retry shortcuts** after checking Hyprland. If a global copy fails, check `wl-clipboard` and press the shortcut again. OmaNote also sends a desktop notification when the panel is closed and the copy first fails.

## Edit and organize

| Shortcut | Action |
| --- | --- |
| Ctrl+N | Add a note |
| Ctrl+F | Search titles and text |
| Ctrl+R | Rename the current note |
| Ctrl+P | Add or remove the note from Prompts |
| Ctrl+K | Copy the entire note |
| Ctrl+D | Switch between formatted text and source |
| Ctrl+I | Choose a color and icon |
| Ctrl+E | Toggle focus mode |
| Ctrl+, | Open settings |
| Ctrl+Z / Ctrl+Y | Undo / redo |

Pin frequently used notes or lock a note to prevent accidental edits. You can edit table cells directly. Use **Ctrl+D** to change rows or columns in the source. Undo history lasts until the shell restarts.

In **Settings**, choose English or فارسی. **Auto** detects text direction for each paragraph and table in the formatted editor. Choose **LTR** or **RTL** to override it.

## Local storage and removal

OmaNote stores plain text in `prompts.json` and preferences in `preferences.ini` under `$XDG_STATE_HOME/omarchy/omanote/`. The default directory is `~/.local/state/omarchy/omanote/`. The lock protects against edits. Anyone with access to the files can read the notes.

```sh
omarchy plugin disable masoud.omanote
omarchy plugin remove masoud.omanote
```

The plugin directory and the local notes directory are separate. To keep the notes, retain the state directory.

## Checks

From the repository root, run the manifest check and the offscreen Qt tests. The tests use an in-memory store and require Python 3, Qt 6 Quick, Quick Controls and Qt Test with `/usr/lib/qt6/bin/qmltestrunner`.

```sh
omarchy plugin validate .
./tests/run.sh
```

[MIT License](LICENSE)
