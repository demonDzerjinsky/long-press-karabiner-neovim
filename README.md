# Long-Press `j` / `k` / `l` Cursor Repeat in Vim/Neovim with Karabiner Home-Row Mods

When using Karabiner-Elements home-row modifiers (`j` = `Cmd`, `k` = `Opt`, `l` = `Ctrl`, `;` = `Shift`), holding `j`, `k`, or `l` in Vim/Neovim Normal mode activates the modifier instead of repeating cursor movement.

This setup makes `j`, `k`, and `l` **mode-aware** in Vim/Neovim:
- **In Normal & Visual modes** (and Terminal-Normal mode): pressing `j`, `k`, or `l` opens a short **250 ms modifier window** for chording with other keys (e.g. `j + c` → `Cmd+C`). If no other key is pressed before the 250 ms timeout completes, Karabiner discards the modifier and holds the letter down so the cursor moves repeatedly until you release the key.
- **In Insert, Command-line, Terminal, and Replace modes** (and in all non-terminal apps): your existing home-row modifier rules work completely unchanged—holding `j` will never accidentally spam `jjjjj`.
- `;` (Shift) and `h` (left) remain untouched.

## Files Included

- [`karabiner/vim-home-row-repeat.json`](karabiner/vim-home-row-repeat.json) — Karabiner-Elements Complex Modification rule for `j`, `k`, and `l`.
- [`neovim/karabiner_mode.lua`](neovim/karabiner_mode.lua) — Neovim Lua module to sync mode/focus state to Karabiner.
- [`vim/karabiner_mode.vim`](vim/karabiner_mode.vim) — Classic Vimscript plugin equivalent for Vim.

---

## How It Works

1. **Neovim / Vim** runs `karabiner_cli --set-variables '{"vim_normal_mode":1}'` whenever you enter Normal (`n`), Terminal-Normal (`nt`), or Visual (`v`, `V`, `<C-v>`) mode, and sets it back to `0` on Insert/Command-line/Terminal modes, `FocusLost`, `VimSuspend`, and `VimLeavePre`.
   - Calls are deduplicated (only triggered when the `0`/`1` state actually changes) and run asynchronously so mode transitions add zero lag.
   - On `VimLeavePre`, the reset waits briefly synchronously so `vim_normal_mode` is guaranteed to clear when you quit.
2. **Karabiner-Elements** matches `j`, `k`, `l` only when **both** `vim_normal_mode == 1` **and** the frontmost app is a terminal/Vim GUI:

| Input in Normal/Visual Mode | What Happens |
|---|---|
| Tap `j` (< 250 ms) | `to_if_alone` sends `j` (moves cursor 1 line) |
| Hold `j` + press another key within 250 ms | Lazy `right_command` flushes before the 2nd key (`Cmd+<key>`); `to_if_held_down` is cancelled so holding `j` longer stays `Cmd` |
| Hold `j` alone past 250 ms | Lazy `right_command` is discarded; `to_if_held_down` holds `j` down so macOS repeats cursor movement until release |
| Insert mode or non-terminal app | Rule is skipped; falls through to your existing home-row mod rules |

---

## Step-by-Step Installation

### 1. Install the Karabiner-Elements Rule

Make shure Karabiner-Elements installed, install and configure home row base rules:
```bash
brew install --cask karabiner-elements
```
Home row base rules example:
[`karabiner-base.json`](karabiner/karabiner-base.json)

Copy the complex modification JSON into Karabiner's assets directory:

```bash
mkdir -p ~/.config/karabiner/assets/complex_modifications
cp karabiner/vim-home-row-repeat.json ~/.config/karabiner/assets/complex_modifications/
```

Then enable and order it in Karabiner-Elements:

1. Open **Karabiner-Elements Settings → Complex Modifications**.
2. Click **Add predefined rule**.
3. Find **Vim/Neovim Normal & Visual Mode: Long-Press j/k/l Cursor Repeat** and click **Enable**.
4. **Critical:** Drag this rule **ABOVE** your existing home-row modifier rules. Karabiner evaluates rules top-to-bottom and executes the first matching manipulator; if your general home-row rule is above it, this rule will never match.

---

### 2. Install the Editor Mode-Sync Hook

#### Option A: Neovim (Lua — Recommended)

Copy the Lua module into your Neovim config:

```bash
mkdir -p ~/.config/nvim/lua
cp neovim/karabiner_mode.lua ~/.config/nvim/lua/karabiner_mode.lua
```

Add the following to `~/.config/nvim/init.lua`:

```lua
require("karabiner_mode").setup()
```

Optional overrides (shown with defaults):

```lua
require("karabiner_mode").setup({
  cli = "/Library/Application Support/org.pqrs/Karabiner-Elements/bin/karabiner_cli",
  variable = "vim_normal_mode",
})
```

*(If you share your dotfiles on Linux, the module checks whether `karabiner_cli` is executable and silently does nothing when it isn't present.)*

#### Option B: Classic Vim (Vimscript)

Copy the script into your Vim plugins directory so it loads automatically:

```bash
mkdir -p ~/.vim/plugin
cp vim/karabiner_mode.vim ~/.vim/plugin/karabiner_mode.vim
```

*(Alternatively, add `source /path/to/vim/karabiner_mode.vim` to your `~/.vimrc`.)*

---

### 3. If You Use `tmux` (Recommended)

Add this line to `~/.tmux.conf` so switching from a Neovim/Vim pane to a shell pane emits `FocusLost` / `FocusGained` events:

```tmux
set -g focus-events on
```

Reload tmux config with `tmux source-file ~/.tmux.conf`.

---

## Customization & Tuning

### Adjust the Timeout Window (`250 ms`)

In `~/.config/karabiner/karabiner.json` (or `vim-home-row-repeat.json` before re-enabling), edit both parameters on each of the `j`, `k`, and `l` manipulators:

```json
"parameters": {
  "basic.to_if_alone_timeout_milliseconds": 250,
  "basic.to_if_held_down_threshold_milliseconds": 250
}
```

- **Keep both numbers equal** so there is no dead zone between tapping and holding.
- **Lower (e.g., `180`–`220` ms):** cursor repeat kicks in faster, but you must press the second key of a `Cmd`/`Opt`/`Ctrl` chord sooner.
- **Higher (e.g., `300`–`350` ms):** more relaxed chord window, slight extra delay before cursor starts repeating.

### Tune macOS Key Repeat (Eliminate Double-Pause)

When `to_if_held_down` fires at `250 ms`, Karabiner sends a single `j` key-down (moving the cursor 1 step immediately), and then **macOS waits its own `InitialKeyRepeat` delay** before continuous repeating starts.

1. Make sure macOS Press-and-Hold (accent popup) is disabled so letter keys can repeat everywhere:
   ```bash
   defaults write -g ApplePressAndHoldEnabled -bool false
   ```
2. Speed up `InitialKeyRepeat` and `KeyRepeat` (lower = faster; log out and back in or restart your terminal for changes to take effect):
   ```bash
   # Default fastest System Settings slider is InitialKeyRepeat=15, KeyRepeat=2
   defaults write -g InitialKeyRepeat -int 12
   defaults write -g KeyRepeat -int 2
   ```

### Switch `right_*` to `left_*` Modifiers

The included rule emits `right_command`, `right_option`, and `right_control`. Some macOS terminals (e.g., iTerm2, Terminal.app) can be configured to treat only **Left Option** as Meta (`Esc+`).

If your existing home-row rules use left-side modifiers (or `<M-...>` shortcuts don't register with `k`), replace the `to` key codes in `vim-home-row-repeat.json`:
- `right_command` → `left_command`
- `right_option` → `left_option`
- `right_control` → `left_control`

To check what your existing home-row rules use:

```bash
grep -E '"(left|right)_(command|option|control)"' ~/.config/karabiner/karabiner.json
```

### Add Another Terminal or GUI App

The rule includes a `frontmost_application_if` safety guard covering Terminal.app, iTerm2, Ghostty, WezTerm, Kitty, Alacritty, Warp, VS Code, Cursor, Neovide, and MacVim.

If you use another app:
1. Open **Karabiner-EventViewer** and select the **Frontmost Application** tab.
2. Focus your terminal/editor app and note its **Bundle Identifier** (e.g., `com.example.MyTerm`).
3. Add `"^com\\.example\\.MyTerm$"` to the `bundle_identifiers` array in all three manipulators (`j`, `k`, `l`).

---

## Verification Checklist

1. Open **Karabiner-EventViewer → Variables** tab.
2. Open Neovim/Vim in your terminal:
   - In Normal mode, verify `vim_normal_mode` is `1`.
   - Press `i` (Insert mode) → `vim_normal_mode` flips to `0`.
   - Press `<Esc>` → flips back to `1`.
   - Press `v` (Visual mode) → stays `1`.
   - Press `:` (Command-line) → flips to `0`.
   - Quit Vim (`:q`) or `Cmd+Tab` to another app → flips to `0`.
3. Test all four behaviors inside Neovim/Vim:
   - **Quick tap** `j` / `k` / `l` in Normal mode → moves cursor 1 step.
   - **Chord within 250 ms** (e.g., hold `j` + press `c` or `t`) → fires `Cmd+C` / `Cmd+T` without moving the cursor.
   - **Long-press** `j` / `k` / `l` alone past 250 ms in Normal or Visual mode → repeats cursor movement smoothly until release.
   - **Long-press** `j` / `k` / `l` in Insert mode → behaves as normal home-row modifier (does not type `jjjjj`).

---

## Troubleshooting

- **Long-pressing `j`/`k`/`l` still acts as a modifier in Normal mode:**
  - Confirm **Karabiner-EventViewer → Variables** shows `"vim_normal_mode": 1`.
  - Confirm the new rule is dragged **above** your existing home-row mod rules in **Karabiner-Elements → Complex Modifications**.
  - Confirm your terminal's bundle identifier is listed in `bundle_identifiers`.
- **Single `j` fires after 250 ms, then stops instead of repeating:**
  - Check `defaults read -g ApplePressAndHoldEnabled` — it must be `0`. Restart the terminal app after setting it to `false`.
- **Variable stays `1` after switching tmux panes or remote SSH sessions:**
  - Add `set -g focus-events on` to `~/.tmux.conf`.
  - Note: over SSH, the remote Vim cannot call your local macOS `karabiner_cli`. If you primarily edit over SSH, you can remove the `variable_if` condition from `vim-home-row-repeat.json` (keeping `frontmost_application_if`) to enable the 250 ms timeout-to-repeat unconditionally inside your terminal app.
- **Manually reset the variable if ever needed:**
  ```bash
  "/Library/Application Support/org.pqrs/Karabiner-Elements/bin/karabiner_cli" --set-variables '{"vim_normal_mode":0}'
  ```
