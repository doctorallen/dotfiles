# dotfiles

Config for zsh, vim, git, tmux and VS Code, with one installer for macOS, Linux, WSL
and Windows.

## Install

### macOS, Linux, WSL

```sh
git clone https://github.com/doctorallen/dotfiles.git ~/dotfiles
cd ~/dotfiles
make packages   # optional: shell tools and the Hack Nerd Font
make install
```

No `make` yet? `./install.sh` does the same thing, and `./install.sh packages`
installs `make` on Linux.

`make install` ends with two questions: which [prompt theme](#prompt-and-terminal-themes)
you want, and whether to make zsh your login shell. Skip either and you can do
it later with `make theme` or `make shell`.

### Windows

Symlinks need Developer Mode (Settings > System > For developers) or an
elevated PowerShell.

```powershell
git clone https://github.com/doctorallen/dotfiles.git $HOME\dotfiles
cd $HOME\dotfiles
.\install.ps1 packages   # optional: Git, Vim and VS Code via winget
.\install.ps1
```

If you get an execution policy error, run it as
`powershell -ExecutionPolicy Bypass -File install.ps1`.

### WSL, from a bare Ubuntu

The shell, vim and git live inside WSL. The prompt's font and VS Code live on
the Windows side, so there are two halves.

Inside WSL:

```sh
sudo apt-get update && sudo apt-get install -y git
git clone https://github.com/doctorallen/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh packages   # git, vim, zsh, curl, make
make install            # links, oh-my-zsh, powerlevel10k, vim plugins, login shell
```

In PowerShell on Windows, from a clone of this repo:

```powershell
.\install.ps1 fonts     # Hack Nerd Font, for the prompt's icons
.\install.ps1           # optional: git, vim and VS Code settings for Windows itself
```

Then pick the font in Windows Terminal: Settings > Profiles > Defaults >
Appearance > Font face > `Hack Nerd Font`. Open a new WSL tab and the prompt
should look the same as on the Mac.

Native Windows has no zsh, so the oh-my-zsh and powerlevel10k prompt is only
available through WSL.

## Targets

| Target          | What it does                                                    |
| --------------- | --------------------------------------------------------------- |
| `make install`  | `link` then `deps`                                              |
| `make dry-run`  | Show what `install` would do, without changing anything         |
| `make deps`     | Fetch oh-my-zsh, powerlevel10k and the vim plugins              |
| `make update`   | Pull this repo, then update oh-my-zsh, the prompt and the plugins |
| `make link`     | Symlink the configs into place                                  |
| `make status`   | Show what is linked, what differs from the repo, what is missing |
| `make doctor`   | Check links, tools and settings, and say how to fix them        |
| `make unlink`   | Remove the symlinks                                             |
| `make packages` | Install the base packages (Homebrew, apt/dnf/pacman)            |
| `make shell`    | Make zsh your login shell                                       |
| `make fonts`    | Install the Hack Nerd Font (Linux desktops; see WSL above)      |
| `make ghostty`  | Install [Ghostty](#ghostty) and link its config                  |
| `make theme`    | Choose the colors everywhere, or name them: `make theme NAME=lcars` |
| `make signing`  | [Sign git commits](#git) with your SSH key                      |
| `make tour`     | Show [TOUR.md](TOUR.md): what the setup includes and how to use it |
| `make test`     | Try all of this out in a throwaway home folder, as CI does      |

`install.ps1` takes the same names, apart from `shell`, `theme` and `test`: `.\install.ps1 status`,
`.\install.ps1 link -DryRun`, and so on.

Nothing is ever deleted. A file that is already where a link should go is
moved to `~/.dotfiles-backup/<timestamp>/` first.

## What goes where

| In the repo                 | macOS / Linux / WSL       | Windows                      |
| --------------------------- | ------------------------- | ---------------------------- |
| `.gitconfig`                | `~/.gitconfig`            | `~\.gitconfig`               |
| `.vimrc`                    | `~/.vimrc`                | `~\_vimrc`                   |
| `.vim/`                     | `~/.vim`                  | `~\vimfiles`                 |
| `.gitignore_global`         | `~/.gitignore_global`     | `~\.gitignore_global`        |
| `terminal/delta/esper.gitconfig` | `~/.config/git/esper-delta.gitconfig` | the same      |
| `terminal/tmux/`            | `~/.config/tmux`          |                              |
| `terminal/atuin/config.toml` | `~/.config/atuin/config.toml` |                         |
| `zsh/.zshrc`                | `~/.zshrc`                |                              |
| `zsh/.zsh/.p10k.zsh`        | `~/.zsh/.p10k.zsh`        |                              |
| `zsh/.zsh/p10k-theme.zsh`   | `~/.zsh/p10k-theme.zsh`   |                              |
| `zsh/.zsh/p10k-themes/`     | `~/.zsh/p10k-themes`      |                              |
| `terminal/`                 | see [below](#prompt-and-terminal-themes) | see below     |
| `vscode/settings.json`      | VS Code user dir          | `%APPDATA%\Code\User`        |
| `vscode/snippets/`          | VS Code user dir          | `%APPDATA%\Code\User`        |
| `vscode/colors/helix-theme` | `~/.vscode/extensions`    | `~\.vscode\extensions`       |

The VS Code user dir is `~/Library/Application Support/Code/User` on macOS and
`~/.config/Code/User` on Linux. VS Code is skipped when it isn't installed.

To manage another file, add it to the repo and add one line to `manifest` in
`install.sh` (and `Get-Manifest` in `install.ps1` if it applies to Windows).

`iterm2/` is not linked: import it from iTerm2's settings.

## Prompt and terminal themes

Eleven [Esper Themes](https://github.com/doctorallen/esper-themes), for the
powerlevel10k prompt, Ghostty, tmux, Vim and delta: `lcars`, `replicant`, `oblivion`, `synthwave`, `tomcat`,
`cooper`, `razorback`, `bluey-night` and `helix`, and two for light terminals,
`fellowship` and `bluey`.

`make install` asks which one you want, and `make theme` asks again. In zsh,
`theme` lists them, `theme lcars` switches at once, and `theme default` goes
back to the colors in `.p10k.zsh`, and to LCARS everywhere else. The choice is kept in `~/.zsh/p10k-theme`,
which is not tracked, so each machine can have its own. The themes are colors
only; the prompt's layout stays in `.p10k.zsh`.

One command switches all of these:

| Program | When it changes                                                       |
| ------- | --------------------------------------------------------------------- |
| Prompt  | At once in this shell, and in new ones                                |
| Ghostty | At once from inside Ghostty 1.2+, otherwise when its config reloads   |
| tmux    | At once                                                               |
| Vim     | The next time it starts                                               |
| delta   | At once in this shell, and in new ones                                |

A `theme` in Ghostty's `local.ghostty` wins over this one.

They are 24-bit colors. A terminal that doesn't say it supports those (through
`COLORTERM`) gets the nearest of the 256 instead.

The same themes come as color schemes for the other terminals. `make link` adds them
to each one it finds installed, and you choose one there:

| Terminal         | Installed as                    | To use one                                         |
| ---------------- | ------------------------------- | -------------------------------------------------- |
| iTerm2           | profiles, `Esper LCARS` etc.    | Settings > Profiles, or import a file from `terminal/iterm2/presets/` into a profile of your own |
| Ghostty          | `~/.config/ghostty/themes/`     | `theme = Esper LCARS`, which is already set        |
| kitty            | `~/.config/kitty/esper/`        | `include esper/lcars.conf`                         |
| Alacritty        | `~/.config/alacritty/esper/`    | under `[general]`: `import = ["~/.config/alacritty/esper/lcars.toml"]` |
| Windows Terminal | a settings fragment (`install.ps1`) | Settings > Defaults > Appearance > Color scheme |

After the themes change, rebuild all of it with:

```sh
node scripts/build-terminal-themes.js
```

## Ghostty

`make ghostty` installs [Ghostty](https://ghostty.org) and links
`~/.config/ghostty` to `terminal/ghostty/`. Once it is installed, `make install`
keeps the link too.

| Platform         | What `make ghostty` does                                         |
| ---------------- | ---------------------------------------------------------------- |
| macOS            | Installs the Homebrew cask                                       |
| Ubuntu 26.04+    | `apt`                                                            |
| Arch, openSUSE   | `pacman`, `zypper`                                               |
| Other Linux      | The `ghostty` snap where there is snap, otherwise a link to the [install page](https://ghostty.org/docs/install/binary) |
| WSL              | As on Linux, without the snap; the window is drawn by WSLg       |
| Windows          | No official build. Use it in WSL, or Windows Terminal with the same colors |

Fedora, and Ubuntu and Debian versions without a package, have community builds
listed on that install page. The installer leaves those to you.

The config follows the iTerm2 setup: Hack Nerd Font at 20, select to copy, and
ctrl+\` for a terminal that drops from the top of the screen. The theme is LCARS.
Put settings for one machine in `~/.config/ghostty/local.ghostty`, which is not
tracked:

```
font-size = 15
theme = Esper Helix
```

It needs Ghostty 1.2.3 or newer, for the `config.ghostty` file name. On macOS a
config in `~/Library/Application Support/com.mitchellh.ghostty/` is read last
and wins over this one.

The theme goes in with `theme <name>`; put it in `local.ghostty` only for
Ghostty to differ from the rest.

## tmux

`terminal/tmux/tmux.conf` keeps the usual Ctrl-B prefix and adds the mouse,
24-bit color, Vim keys and splits that open in the current folder;
`tour tmux` lists the keys. It needs tmux 3.2 or newer. Settings for one machine
go in `~/.tmux.local.conf`. A `~/.tmux.conf` is read first and would win, so
move an old one there.

## Git

[delta](https://dandavison.github.io/delta/) shows diffs where it is installed,
and `less` does elsewhere. `git pull` rebases, setting uncommitted work aside
while it does. Conflicts show the original text too (`zdiff3`), which needs git
2.35 or newer; on an older one put this in `~/.gitconfig.local`:

```
[merge]
	conflictStyle = diff3
```

`make signing` signs commits and tags with your SSH key. It writes to
`~/.gitconfig.local`, so a machine without the key can still commit, and prints
how to give GitHub the key, which it needs before it shows "Verified". It takes
the first of `id_ed25519`, `id_ecdsa` and `id_rsa` in `~/.ssh`; for another, run
`./install.sh signing ~/.ssh/other.pub`.

## Shell history

[Atuin](https://atuin.sh) takes over Ctrl-R where it is installed. Run
`atuin import auto` once to bring in the history you have. Nothing leaves the
machine: syncing is off in `terminal/atuin/config.toml`.

## Vim colors

`.vim/colors/` holds the same eleven Esper Themes, generated
from the VS Code extension's theme files so the two editors use the same
colors. `.vimrc` loads the one that `theme` picked, or LCARS;
`:colorscheme helix` switches until you close it. The status line (airline's
`esper` theme) takes its colors from it too. After the themes change, rebuild
with:

```sh
node scripts/build-vim-colors.js
```

## Vim plugins

Plugins are managed by [vim-plug](https://github.com/junegunn/vim-plug). The
list lives at the top of `.vimrc`, and `make install` fetches them into
`.vim/plugged/`, which is not tracked.

| In vim         | What it does                                      |
| -------------- | ------------------------------------------------- |
| `:PlugInstall` | Install anything in the list that is missing      |
| `:PlugUpdate`  | Update every plugin to its latest version         |
| `:PlugClean`   | Remove plugins that are no longer in the list     |
| `:PlugUpgrade` | Update vim-plug itself (`.vim/autoload/plug.vim`) |

## Shell plugins and tools

`.zshrc` loads these oh-my-zsh plugins: `git`, `composer`, `aws`, `gh`, `ng`,
`uv`, `sudo`, `extract`, `alias-finder` and `colored-man-pages`, plus
`fzf`, `zoxide` and `docker` on machines where those tools are installed.

`make deps` also clones three plugins that are not part of oh-my-zsh:
[zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions),
[zsh-syntax-highlighting](https://github.com/zsh-users/zsh-syntax-highlighting)
and [fzf-tab](https://github.com/Aloxaf/fzf-tab).

`make packages` installs the tools behind them, from `packages/macos.txt`,
`packages/linux.txt` or `packages/winget.txt`.

Where [eza](https://eza.rocks/) is installed, `.zshrc` uses it for `ls`, `l`,
`ll` and `la` (icons, folders first, git status in long listings) and adds
`lt` and `tree` for a tree view that skips what `.gitignore` ignores. Without
it those names keep their plain `ls` meaning.

On macOS it only installs prebuilt Homebrew packages, leaves anything already
installed at its current version, and never compiles from source. Homebrew
stopped publishing prebuilt packages for Intel Macs in September 2026, so on
one of those `bat`, `delta`, `atuin` and `tmux` come from the projects' own
downloads instead. `packages/macos-intel.txt` has their versions and checksums,
and says how to update one. Anything else is skipped and listed at the end. `fzf`
still works there: `.zshrc` falls back to the copy that vim-plug downloads for vim.

The Linux list only has the tools every distro packages under the same name
(`fzf`, `zoxide`, `bat`, `ripgrep`, `tmux`). Install the rest by hand on Linux and WSL:

| Tool                                        | Install                                             |
| ------------------------------------------- | --------------------------------------------------- |
| [gh](https://cli.github.com/)               | `sudo apt install gh`, or see the site for others   |
| [eza](https://eza.rocks/)                   | `sudo apt install eza` on Ubuntu 24.04+ and Debian 13+, otherwise see its [install docs](https://github.com/eza-community/eza/blob/main/INSTALL.md) |
| [delta](https://github.com/dandavison/delta) | `sudo apt install git-delta` on Ubuntu 24.04+ and Debian 13+, `git-delta` in dnf and pacman |
| [atuin](https://atuin.sh)                   | see its [install docs](https://docs.atuin.sh/guide/installation/). Its script adds lines to `.zshrc`, which this one doesn't need |
| [uv](https://docs.astral.sh/uv/)            | `curl -LsSf https://astral.sh/uv/install.sh \| sh`  |
| [glow](https://github.com/charmbracelet/glow) | see the install section of its README             |
| [marp-cli](https://github.com/marp-team/marp-cli) | `npm install -g @marp-team/marp-cli`          |

Marp installs through npm on every platform and needs Node 18 or newer.

## Machine-specific settings

Keep anything that only belongs on one machine out of the repo:

- `~/.zshrc.local` is sourced at the end of `.zshrc`
- `~/.gitconfig.local` is included at the end of `.gitconfig`
- `~/.zsh/aliases` is sourced by `.zshrc` if it exists
- `~/.tmux.local.conf` is read at the end of `tmux.conf`
- `~/.config/ghostty/local.ghostty` is read at the end of Ghostty's config
