#!/usr/bin/env bash
#
# Dotfiles installer for macOS, Linux and WSL.
# (Native Windows uses install.ps1 instead.)
#
# Usage: ./install.sh [-n] <command>
#
#   install    link + deps, then offer a prompt theme and zsh as your login
#              shell (the default)
#   deps       fetch oh-my-zsh, powerlevel10k and the vim plugins
#   link       symlink everything into $HOME, backing up what is already there
#   update     pull this repo, then update oh-my-zsh, the prompt and the plugins
#   status     show what is linked, what differs and what is missing
#   doctor     check links, tools and settings, and say how to fix them
#   unlink     remove the symlinks this script created
#   packages   install the base packages for this OS
#   shell      make zsh your login shell
#   fonts      install the Hack Nerd Font that the prompt's icons need
#   ghostty    install the Ghostty terminal and link its config
#   theme      choose the colors of the prompt, Ghostty, tmux, Vim and delta, or
#              name them: theme lcars
#   signing    sign git commits with your SSH key, or name one: signing ~/.ssh/x.pub
#   tour       show TOUR.md, or one section of it: tour vim
#
#   -n         dry run: print what would happen, change nothing
#
# Written for bash 3.2 so that it runs on a stock macOS.

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly DOTFILES
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
readonly BACKUP_DIR

DRY_RUN=0
MODE="link"
BACKED_UP=0
PROBLEMS=0
NOT_LINKED=0

# ---------------------------------------------------------------- output ----

if [ -t 1 ]; then
	C_RED=$'\033[31m' C_GREEN=$'\033[32m' C_YELLOW=$'\033[33m' C_BLUE=$'\033[34m' C_OFF=$'\033[0m'
else
	C_RED='' C_GREEN='' C_YELLOW='' C_BLUE='' C_OFF=''
fi

say()  { printf '%s%-8s%s %s\n' "$1" "$2" "$C_OFF" "$3"; }
info() { say "$C_BLUE" "$1" "$2"; }
good() { say "$C_GREEN" "$1" "$2"; }
warn() { say "$C_YELLOW" "$1" "$2"; }
fail() { say "$C_RED" "$1" "$2" >&2; }

# Run a command, or just print it when in dry-run mode.
run() {
	if [ "$DRY_RUN" = 1 ]; then
		printf '         would run: %s\n' "$*"
	else
		"$@"
	fi
}

# Same, for steps whose effect the caller already reports on its own line.
quiet_run() {
	if [ "$DRY_RUN" != 1 ]; then
		"$@"
	fi
}

# Paths are easier to read with ~ in place of the home directory.
short() { printf '%s' "${1/#"$HOME"/~}"; }

# ------------------------------------------------------------- detection ----

detect_os() {
	case "$(uname -s)" in
		Darwin) echo macos ;;
		Linux)
			if grep -qi microsoft /proc/version 2>/dev/null; then
				echo wsl
			else
				echo linux
			fi
			;;
		MINGW* | MSYS* | CYGWIN*) echo windows ;;
		*) echo unknown ;;
	esac
}

OS="$(detect_os)"
readonly OS

# Where VS Code keeps user settings on this OS. Prints nothing when VS Code
# is not installed here, so that headless boxes don't grow an empty config dir.
vscode_user_dir() {
	local dir
	case "$OS" in
		macos) dir="$HOME/Library/Application Support/Code/User" ;;
		linux) dir="${XDG_CONFIG_HOME:-$HOME/.config}/Code/User" ;;
		*) return 0 ;; # WSL: VS Code runs on the Windows side, see install.ps1
	esac

	if [ -d "$dir" ] || command -v code >/dev/null 2>&1 ||
		[ -d "/Applications/Visual Studio Code.app" ]; then
		echo "$dir"
	fi
}

# -------------------------------------------------------------- manifest ----

# Every file this repo manages: <path in repo> <path on disk>.
# Add a line here when you add a config file to the repo.
manifest() {
	entry .gitconfig            "$HOME/.gitconfig"
	entry .gitignore_global     "$HOME/.gitignore_global"
	entry terminal/delta/esper.gitconfig  "$HOME/.config/git/esper-delta.gitconfig"
	entry .vimrc                "$HOME/.vimrc"
	entry .vim                  "$HOME/.vim"
	entry zsh/.zshrc            "$HOME/.zshrc"
	entry zsh/.zsh/.p10k.zsh    "$HOME/.zsh/.p10k.zsh"
	entry zsh/.zsh/p10k-theme.zsh  "$HOME/.zsh/p10k-theme.zsh"
	entry zsh/.zsh/p10k-themes  "$HOME/.zsh/p10k-themes"

	entry terminal/tmux         "$HOME/.config/tmux"
	entry terminal/atuin/config.toml  "$HOME/.config/atuin/config.toml"

	terminal_manifest

	local code_dir
	code_dir="$(vscode_user_dir)"
	if [ -n "$code_dir" ]; then
		entry vscode/settings.json                  "$code_dir/settings.json"
		entry vscode/snippets/global.code-snippets  "$code_dir/snippets/global.code-snippets"
		entry vscode/colors/helix-theme             "$HOME/.vscode/extensions/helix-theme"
	elif [ "$OS" = wsl ]; then
		info "skip" "VS Code settings live on the Windows side: run install.ps1 there"
	else
		info "skip" "VS Code not found, leaving its settings alone"
	fi
}

# The terminals installed here: all of Ghostty's config, and Esper color schemes
# for the others. A linked scheme is only made available: which one the terminal
# uses is set in that terminal.
terminal_manifest() {
	local config="${XDG_CONFIG_HOME:-$HOME/.config}"

	if [ "$OS" = macos ] && has_app iTerm; then
		entry terminal/iterm2/esper-profiles.json \
			"$HOME/Library/Application Support/iTerm2/DynamicProfiles/esper-profiles.json"
	fi
	if has_app Ghostty || has_program ghostty; then
		entry terminal/ghostty    "$config/ghostty"
	fi
	if has_app kitty || has_program kitty; then
		entry terminal/kitty      "$config/kitty/esper"
	fi
	if has_app Alacritty || has_program alacritty; then
		entry terminal/alacritty  "$config/alacritty/esper"
	fi
}

has_program() { command -v "$1" >/dev/null 2>&1; }
has_app() {
	[ "$OS" = macos ] && { [ -d "/Applications/$1.app" ] || [ -d "$HOME/Applications/$1.app" ]; }
}

entry() {
	local src="$DOTFILES/$1" dst="$2"

	if [ ! -e "$src" ]; then
		fail "error" "$1 is in the manifest but not in the repo"
		PROBLEMS=$((PROBLEMS + 1))
		return 0
	fi

	case "$MODE" in
		link) do_link "$src" "$dst" ;;
		status) do_status "$src" "$dst" ;;
		unlink) do_unlink "$src" "$dst" ;;
	esac
}

is_our_link() { [ -L "$2" ] && [ "$(readlink "$2")" = "$1" ]; }

do_link() {
	local src="$1" dst="$2"

	if is_our_link "$src" "$dst"; then
		good "ok" "$(short "$dst")"
		return 0
	fi

	# Anything already there (file, directory, or someone else's symlink) is
	# moved aside, never deleted.
	if [ -e "$dst" ] || [ -L "$dst" ]; then
		local backup="$BACKUP_DIR/${dst#"$HOME"/}"
		warn "backup" "$(short "$dst") -> $(short "$backup")"
		quiet_run mkdir -p "$(dirname "$backup")"
		quiet_run mv "$dst" "$backup"
		BACKED_UP=$((BACKED_UP + 1))
	fi

	quiet_run mkdir -p "$(dirname "$dst")"
	quiet_run ln -s "$src" "$dst"
	good "link" "$(short "$dst") -> $(short "$src")"
}

do_status() {
	local src="$1" dst="$2"

	if is_our_link "$src" "$dst"; then
		good "linked" "$(short "$dst")"
		return 0
	fi
	NOT_LINKED=$((NOT_LINKED + 1))
	if [ -L "$dst" ]; then
		warn "foreign" "$(short "$dst") is a symlink to $(readlink "$dst")"
	elif [ -e "$dst" ]; then
		if diff -rq "$src" "$dst" >/dev/null 2>&1; then
			warn "copy" "$(short "$dst") is an identical copy, not a link"
		else
			warn "differs" "$(short "$dst") is a copy that differs from the repo"
		fi
	else
		warn "missing" "$(short "$dst")"
	fi
}

do_unlink() {
	local src="$1" dst="$2"

	if is_our_link "$src" "$dst"; then
		quiet_run rm "$dst"
		good "unlink" "$(short "$dst")"
	else
		info "skip" "$(short "$dst") is not one of our links"
	fi
}

# -------------------------------------------------------------- commands ----

clone_if_missing() {
	local url="$1" dir="$2"

	if [ -d "$dir" ]; then
		good "ok" "$(short "$dir")"
	else
		info "clone" "$url -> $(short "$dir")"
		quiet_run git clone --quiet --depth 1 "$url" "$dir"
	fi
}

cmd_deps() {
	command -v git >/dev/null 2>&1 || { fail "error" "git is required"; exit 1; }

	# These are the paths .zshrc loads from.
	local omz="$HOME/.oh-my-zsh"
	clone_if_missing https://github.com/ohmyzsh/ohmyzsh.git "$omz"
	clone_if_missing https://github.com/romkatv/powerlevel10k.git \
		"$omz/custom/themes/powerlevel10k"

	# .zshrc skips plugins an older oh-my-zsh does not have; say so once here.
	if [ -d "$omz/plugins" ] && [ ! -d "$omz/plugins/uv" ]; then
		warn "note" "this oh-my-zsh is too old for some plugins in .zshrc: run 'omz update' in zsh"
	fi

	# zsh plugins that are not part of oh-my-zsh; .zshrc loads the ones it finds.
	clone_if_missing https://github.com/zsh-users/zsh-autosuggestions.git \
		"$omz/custom/plugins/zsh-autosuggestions"
	clone_if_missing https://github.com/zsh-users/zsh-syntax-highlighting.git \
		"$omz/custom/plugins/zsh-syntax-highlighting"
	clone_if_missing https://github.com/Aloxaf/fzf-tab.git \
		"$omz/custom/plugins/fzf-tab"

	# vim-plug reads the plugin list from .vimrc, so that has to be linked first.
	if ! command -v vim >/dev/null 2>&1; then
		warn "note" "vim is not installed: run 'make packages', then 'make deps'"
	elif ! is_our_link "$DOTFILES/.vimrc" "$HOME/.vimrc"; then
		# The ~ is only there to be read.
		# shellcheck disable=SC2088
		warn "note" "~/.vimrc is not linked yet: run 'make link', then 'make deps'"
	else
		info "deps" "vim plugins (vim-plug)"
		# Vim's exit status in silent mode is unreliable, so it is ignored;
		# :PlugStatus inside vim shows the result.
		run vim -es -u "$HOME/.vimrc" -i NONE -c 'PlugInstall --sync' -c 'qa' || true
	fi

}

# The login shell on record for this user, which is what a new terminal starts.
login_shell() {
	local entry
	if command -v getent >/dev/null 2>&1 && entry="$(getent passwd "$(id -un)")"; then
		echo "${entry##*:}"
	else
		echo "${SHELL:-}"
	fi
}

zsh_is_login_shell() { [ "$(basename "$(login_shell)")" = zsh ]; }

cmd_shell() {
	local zsh_path

	if ! zsh_path="$(command -v zsh)"; then
		warn "note" "zsh is not installed: run 'make packages', then 'make shell'"
		return 0
	fi
	if zsh_is_login_shell; then
		good "ok" "zsh is already your login shell"
		return 0
	fi

	# chsh refuses any shell that is not listed in /etc/shells.
	if [ -r /etc/shells ] && ! grep -qx "$zsh_path" /etc/shells; then
		info "shell" "adding $zsh_path to /etc/shells"
		as_root sh -c 'echo "$1" >> /etc/shells' sh "$zsh_path"
	fi

	info "shell" "making zsh your login shell (chsh may ask for your password)"
	if run chsh -s "$zsh_path"; then
		[ "$DRY_RUN" = 1 ] || good "ok" "open a new terminal to start using zsh"
	else
		warn "note" "the login shell was not changed: run 'make shell' to try again"
	fi
}

# Part of 'install': ask before touching the login shell, and never hang a
# script that is not attached to a terminal.
offer_shell() {
	local answer

	if ! command -v zsh >/dev/null 2>&1; then
		warn "note" "zsh is not installed: run 'make packages', then 'make shell'"
	elif zsh_is_login_shell; then
		return 0
	elif [ "$DRY_RUN" = 1 ] || [ ! -t 0 ]; then
		warn "note" "zsh is not your login shell: run 'make shell'"
	else
		printf 'Make zsh your login shell? [y/N] '
		read -r answer
		case "$answer" in
			y | Y | yes) cmd_shell ;;
			*) info "skip" "left the login shell alone: run 'make shell' to change it later" ;;
		esac
	fi
}

# ---------------------------------------------------------- prompt theme ----

THEME_DIR="$DOTFILES/zsh/.zsh/p10k-themes"
readonly THEME_DIR
# Which theme this machine uses. Not tracked, so machines can differ.
THEME_CHOICE="$HOME/.zsh/p10k-theme"
readonly THEME_CHOICE

theme_names() {
	local file
	for file in "$THEME_DIR"/*.zsh; do
		basename "$file" .zsh
	done
}

# One color from a theme file, as "r;g;b" for a terminal escape.
theme_rgb() {
	local hex
	hex="$(sed -n "s/^  $2  *'#\(.*\)'\$/\1/p" "$THEME_DIR/$1.zsh")"
	printf '%d;%d;%d' "0x${hex:0:2}" "0x${hex:2:2}" "0x${hex:4:2}"
}

# A small prompt in the theme's colors.
theme_sample() {
	local role text
	for role in os dir clean modified conflict; do
		case "$role" in
			os) text=' $ ' ;;
			dir) text=' ~/dotfiles ' ;;
			clean) text=' master ' ;;
			modified) text=' !2 ' ;;
			conflict) text=' ~1 ' ;;
		esac
		printf '\033[48;2;%sm\033[38;2;%sm%s' \
			"$(theme_rgb "$1" "$role")" "$(theme_rgb "$1" "${role}_ink")" "$text"
	done
	printf '\033[0m'
}

# Pass the choice on. Vim reads it when it starts, and delta gets it from zsh
# (see p10k-theme.zsh); Ghostty and tmux also change while they run.
theme_apps() {
	local ghostty="$DOTFILES/terminal/ghostty/theme.ghostty" tmux_theme="$1" label line=""
	[ "$DRY_RUN" != 1 ] || return 0

	if [ "$1" = default ]; then
		tmux_theme=lcars
	else
		# "# Bluey Night, for powerlevel10k. ..." is how the theme file starts.
		label="$(sed -n '1s/^# \(.*\), for powerlevel10k.*/\1/p' "$THEME_DIR/$1.zsh")"
		line="theme = Esper $label"
	fi
	if [ "$line" != "$(cat "$ghostty" 2>/dev/null || true)" ]; then
		if [ -n "$line" ]; then printf '%s\n' "$line" > "$ghostty"; else rm -f "$ghostty"; fi
		reload_ghostty
	fi
	if has_program tmux && tmux list-sessions >/dev/null 2>&1; then
		tmux source-file "$DOTFILES/terminal/tmux/themes/$tmux_theme.conf" || true
	fi
}

# SIGUSR2 makes Ghostty 1.2 and newer read its config again. An older one would
# quit, so it is only sent from inside a Ghostty that says it is new enough.
reload_ghostty() {
	[ "${TERM_PROGRAM:-}" = ghostty ] || return 0
	case "${TERM_PROGRAM_VERSION:-}" in
		'' | 0.* | 1.0* | 1.1 | 1.1.* | 1.1-*) return 0 ;;
	esac
	pkill -USR2 -U "$(id -u)" -x ghostty 2>/dev/null || true
}

set_theme() {
	if [ "$1" = default ]; then
		quiet_run rm -f "$THEME_CHOICE"
		theme_apps default
	elif [ -f "$THEME_DIR/$1.zsh" ]; then
		quiet_run mkdir -p "$(dirname "$THEME_CHOICE")"
		if [ "$DRY_RUN" != 1 ]; then printf '%s\n' "$1" > "$THEME_CHOICE"; fi
		theme_apps "$1"
	else
		fail "error" "no theme called '$1'. There are: default $(theme_names | tr '\n' ' ')"
		exit 2
	fi
	good "theme" "$1: open a new terminal to see it, or run 'theme $1' in this one"
}

cmd_theme() {
	local names name answer i=0

	if [ -n "${1:-}" ]; then
		set_theme "$1"
		return 0
	fi

	names="$(theme_names)"
	if [ ! -t 0 ] || [ ! -t 1 ]; then
		printf '%s\n' default "$names"
		return 0
	fi

	printf '\nThemes for the prompt, Ghostty, tmux, Vim and delta, from Esper Themes:\n\n'
	printf '  %2d  %s\n' 0 "default (the colors in .p10k.zsh)"
	for name in $names; do
		i=$((i + 1))
		printf '  %2d  %-12s %s\n' "$i" "$name" "$(theme_sample "$name")"
	done
	while :; do
		printf '\nNumber or name, or Enter to leave it as it is: '
		read -r answer || answer=''
		case "$answer" in
			'')
				info "skip" "left the prompt theme alone: run 'make theme' to change it later"
				return 0
				;;
			0) name=default ;;
			*[!0-9]*) name="$answer" ;;
			*) name="$(printf '%s\n' "$names" | sed -n "${answer}p")" ;;
		esac
		if [ "$name" = default ] || printf '%s\n' "$names" | grep -qxF -- "${name:-?}"; then
			set_theme "$name"
			return 0
		fi
		warn "note" "there is no theme '$answer'"
	done
}

# Part of 'install': ask once, and never hang a script without a terminal.
offer_theme() {
	if [ -f "$THEME_CHOICE" ]; then
		good "ok" "theme: $(cat "$THEME_CHOICE")"
		if [ -f "$THEME_DIR/$(cat "$THEME_CHOICE").zsh" ]; then
			theme_apps "$(cat "$THEME_CHOICE")"
		fi
	elif [ "$DRY_RUN" = 1 ] || [ ! -t 0 ] || [ ! -t 1 ]; then
		info "note" "the prompt has themes: run 'make theme' to choose one"
	else
		cmd_theme
	fi
}

# Files that used to be in the repo. Their links now point at nothing.
retired() {
	local dst="$HOME/$1"
	if is_our_link "$DOTFILES/$1" "$dst" && [ ! -e "$dst" ]; then
		quiet_run rm "$dst"
		good "unlink" "$(short "$dst") is no longer part of these dotfiles"
	fi
}

cmd_link() {
	MODE="link"
	manifest
	retired .bash_aliases
	if [ "$BACKED_UP" -gt 0 ]; then
		warn "note" "$BACKED_UP existing item(s) moved to $(short "$BACKUP_DIR")"
	fi
}

cmd_status() {
	MODE="status"
	info "os" "$OS"
	manifest
}

cmd_unlink() {
	MODE="unlink"
	manifest
	info "note" "earlier versions of your files, if any, are in ~/.dotfiles-backup"
}

# Use sudo only when we are not already root (containers often have no sudo).
as_root() {
	if [ "$(id -u)" -eq 0 ]; then run "$@"; else run sudo "$@"; fi
}

# Package names from a list file: comments and blank lines removed.
read_list() { sed -e 's/#.*//' -e 's/[[:space:]]*$//' "$1" | grep -v '^$'; }

# Install one thing with Homebrew and nothing else. By default brew follows an
# install with a cleanup of the whole prefix, which can fail on files that
# have nothing to do with us (a root-owned leftover from Docker Desktop, for
# one) and would stop the run halfway through the list.
brew_install() {
	if ! run env HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_ENV_HINTS=1 brew install "$@"; then
		fail "failed" "brew install $*: see the Homebrew output above"
		PROBLEMS=$((PROBLEMS + 1))
	fi
}

# True when Homebrew has a prebuilt package (a "bottle") for this Mac, and for
# everything it would install or upgrade along with it: eza has one on Intel
# Macs, but the OpenSSL it depends on does not.
# Without one, brew would compile the formula and everything it depends on,
# which can take hours.
brew_has_prebuilt() {
	local plan
	brew info --json=v2 "$1" 2>/dev/null | grep '"cellar"' >/dev/null || return 1
	plan="$(HOMEBREW_NO_AUTO_UPDATE=1 brew install --dry-run "$1" </dev/null 2>&1 || true)"
	case "$plan" in *"build from source"*) return 1 ;; esac
}

# Intel Macs: the project's own download, where packages/macos-intel.txt has one.
# Fails when it has none; a download that goes wrong is reported here.
intel_download() {
	local program sum url tmp found bin

	[ "$(uname -m)" = x86_64 ] || return 1
	read -r program sum url <<< "$(awk -v name="$1" '$1 == name { print $2, $3, $4 }' "$DOTFILES/packages/macos-intel.txt")"
	[ -n "$url" ] || return 1

	if has_program "$program"; then
		good "ok" "$1"
		return 0
	fi
	bin="$(brew --prefix)/bin"
	info "install" "$1, from $url"
	[ "$DRY_RUN" != 1 ] || return 0

	tmp="$(mktemp -d)"
	if ! curl -fsSL -o "$tmp/download.tar.gz" "$url"; then
		fail "failed" "$1 could not be downloaded"
		PROBLEMS=$((PROBLEMS + 1))
	elif [ "$(shasum -a 256 "$tmp/download.tar.gz" | cut -d' ' -f1)" != "$sum" ]; then
		fail "failed" "$1 is not the file that packages/macos-intel.txt expects, so it was not installed"
		PROBLEMS=$((PROBLEMS + 1))
	elif tar -xzf "$tmp/download.tar.gz" -C "$tmp" &&
		found="$(find "$tmp" -type f -name "$program" | head -n 1)" && [ -n "$found" ] &&
		mkdir -p "$bin" && install -m 755 "$found" "$bin/$program"; then
		good "ok" "$(short "$bin/$program")"
	else
		fail "failed" "$1 could not be installed in $bin"
		PROBLEMS=$((PROBLEMS + 1))
	fi
	rm -rf "$tmp"
}

packages_macos() {
	local pkg skipped=""

	if ! command -v brew >/dev/null 2>&1; then
		fail "error" "Homebrew is not installed: see https://brew.sh"
		exit 1
	fi

	# One at a time, so that nothing already installed is upgraded and
	# nothing is ever built from source.
	for pkg in $(read_list "$DOTFILES/packages/macos.txt"); do
		if brew list --formula "$pkg" >/dev/null 2>&1; then
			good "ok" "$pkg"
		elif brew_has_prebuilt "$pkg"; then
			info "install" "$pkg"
			brew_install "$pkg"
		elif intel_download "$pkg"; then
			:
		else
			skipped="$skipped $pkg"
		fi
	done

	if [ -n "$skipped" ]; then
		warn "skip" "Homebrew has no prebuilt package for this Mac:$skipped"
		case " $skipped " in *" fzf "*)
			warn "" "  fzf: nothing to do, 'make install' gives vim its own copy and .zshrc uses it" ;;
		esac
	fi

	if ! command -v marp >/dev/null 2>&1; then
		info "note" "Marp installs through npm: npm install -g @marp-team/marp-cli (needs Node 18 or newer)"
	fi

	cmd_fonts
}

cmd_packages() {
	local pkgs

	case "$OS" in
		macos)
			packages_macos
			;;
		linux | wsl)
			pkgs="$(read_list "$DOTFILES/packages/linux.txt" | tr '\n' ' ')"
			# Word splitting of $pkgs is intended: one argument per package.
			# shellcheck disable=SC2086
			if command -v apt-get >/dev/null 2>&1; then
				as_root apt-get update
				as_root apt-get install -y $pkgs
			elif command -v dnf >/dev/null 2>&1; then
				as_root dnf install -y $pkgs
			elif command -v pacman >/dev/null 2>&1; then
				as_root pacman -S --needed --noconfirm $pkgs
			else
				fail "error" "no supported package manager (apt, dnf, pacman): install by hand: $pkgs"
				exit 1
			fi
			cmd_fonts
			;;
	esac
}

readonly FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Hack.tar.xz"

# The powerlevel10k prompt draws its icons with a Nerd Font. The font has to
# be on the machine that draws the terminal window, which for WSL is Windows.
cmd_fonts() {
	local dir="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/HackNerdFont"

	case "$OS" in
		macos)
			# Matches both current file names (HackNerdFont-Regular.ttf) and
			# older ones (Hack Regular Nerd Font Complete.ttf).
			if ls "$HOME/Library/Fonts"/Hack*Nerd*Font*.ttf >/dev/null 2>&1 ||
				brew list --cask font-hack-nerd-font >/dev/null 2>&1; then
				good "ok" "Hack Nerd Font"
			else
				info "fonts" "Hack Nerd Font (Homebrew cask)"
				brew_install --cask font-hack-nerd-font
			fi
			;;
		wsl)
			warn "note" "the prompt font belongs on the Windows side. In PowerShell, from this repo:"
			warn "" "    .\\install.ps1 fonts"
			warn "" "then choose 'Hack Nerd Font' in Windows Terminal:"
			warn "" "    Settings > Profiles > Defaults > Appearance > Font face"
			;;
		linux)
			if ! command -v fc-cache >/dev/null 2>&1; then
				info "skip" "no desktop font system here: install Hack Nerd Font on the machine your terminal runs on"
			elif ls "$dir"/*.ttf >/dev/null 2>&1; then
				good "ok" "$(short "$dir")"
			else
				info "fonts" "Hack Nerd Font -> $(short "$dir")"
				if [ "$DRY_RUN" != 1 ]; then
					mkdir -p "$dir"
					curl -fsSL "$FONT_URL" | tar -xJ -C "$dir"
					fc-cache -f "$dir"
					good "ok" "set your terminal's font to 'Hack Nerd Font'"
				fi
			fi
			;;
	esac
}

# --------------------------------------------------------------- ghostty ----

# Only from Homebrew and the distro's own packages (or Ghostty's snap). For the
# rest there are community builds, which are yours to choose: see the README.
cmd_ghostty() {
	if has_app Ghostty || has_program ghostty; then
		good "ok" "Ghostty is installed"
	elif [ "$OS" = macos ]; then
		has_program brew || { fail "error" "Homebrew is not installed: see https://brew.sh"; exit 1; }
		info "install" "Ghostty (Homebrew cask)"
		brew_install --cask ghostty
	elif has_program apt-cache && apt-cache policy ghostty 2>/dev/null | grep -q 'Candidate: [0-9]'; then
		info "install" "Ghostty (apt)"
		as_root apt-get install -y ghostty
	elif has_program pacman; then
		info "install" "Ghostty (pacman)"
		as_root pacman -S --needed --noconfirm ghostty
	elif has_program zypper; then
		info "install" "Ghostty (zypper)"
		as_root zypper install -y ghostty
	elif has_program snap && [ "$OS" = linux ]; then
		info "install" "Ghostty (snap)"
		as_root snap install ghostty --classic
	else
		warn "note" "no package for this system: see https://ghostty.org/docs/install/binary"
		warn "" "then run 'make ghostty' again to link its config"
		return 0
	fi

	if [ "$PROBLEMS" -eq 0 ]; then
		MODE="link"
		entry terminal/ghostty "${XDG_CONFIG_HOME:-$HOME/.config}/ghostty"
	fi
	if [ "$OS" = wsl ]; then
		info "note" "Ghostty's window is drawn by WSLg: it needs Windows 11, or an up-to-date Windows 10"
		info "" "Its font has to be installed inside WSL as well (~/.local/share/fonts)"
	fi
	cmd_ghostty_overrides
}

# On macOS Ghostty reads this second place last, so a file there wins.
cmd_ghostty_overrides() {
	local dir="$HOME/Library/Application Support/com.mitchellh.ghostty" file
	[ "$OS" = macos ] || return 0
	for file in "$dir/config.ghostty" "$dir/config"; do
		if [ -s "$file" ]; then
			warn "note" "$(short "$file") overrides the linked config: move it away if you don't want that"
		fi
	done
}

# ---------------------------------------------------------------- update ----

# Bring one clone up to date, or say why not and carry on with the next.
pull_clone() {
	local dir="$1" before after

	[ -d "$dir/.git" ] || return 0
	if [ "$DRY_RUN" = 1 ]; then
		run git -C "$dir" pull --ff-only
		return 0
	fi
	before="$(git -C "$dir" rev-parse HEAD)"
	# pull.rebase is on in .gitconfig; here a clone only ever moves forward.
	if ! git -C "$dir" -c pull.rebase=false pull --quiet --ff-only; then
		fail "failed" "$(short "$dir") was not updated: see git's message above"
		PROBLEMS=$((PROBLEMS + 1))
		return 0
	fi
	after="$(git -C "$dir" rev-parse HEAD)"
	if [ "$before" = "$after" ]; then
		good "ok" "$(short "$dir")"
	else
		good "update" "$(short "$dir") ($(git -C "$dir" rev-parse --short HEAD))"
	fi
}

# The dotfiles, oh-my-zsh, the prompt, and the zsh and vim plugins. The programs
# from 'make packages' belong to brew, apt or winget, which update them.
cmd_update() {
	local before omz="$HOME/.oh-my-zsh" dir

	command -v git >/dev/null 2>&1 || { fail "error" "git is required"; exit 1; }

	if [ -z "${DOTFILES_PULLED:-}" ]; then
		if ! git -C "$DOTFILES" rev-parse --verify --quiet '@{upstream}' >/dev/null; then
			warn "skip" "$(short "$DOTFILES") is on a branch with no remote to pull from"
		else
			before="$(git -C "$DOTFILES" rev-parse HEAD)"
			pull_clone "$DOTFILES"
			# Carry on with the version of this script that was just pulled.
			if [ "$(git -C "$DOTFILES" rev-parse HEAD)" != "$before" ]; then
				DOTFILES_PULLED=1 exec bash "$DOTFILES/install.sh" update
			fi
		fi
	fi

	cmd_link
	for dir in "$omz" "$omz"/custom/themes/*/ "$omz"/custom/plugins/*/; do
		pull_clone "${dir%/}"
	done
	cmd_deps
	if command -v vim >/dev/null 2>&1 && is_our_link "$DOTFILES/.vimrc" "$HOME/.vimrc"; then
		info "update" "vim plugins"
		run vim -es -u "$HOME/.vimrc" -i NONE -c 'PlugUpdate --sync' -c 'qa' || true
	fi
	info "note" "open a new terminal to use what changed"
}

# --------------------------------------------------------------- signing ----

git_at_least() {
	local have
	have="$(git version | sed 's/^git version \([0-9]*\)\.\([0-9]*\).*/\1 \2/')"
	[ "${have% *}" -gt "$1" ] || { [ "${have% *}" -eq "$1" ] && [ "${have#* }" -ge "$2" ]; }
}

# The public key to sign with: the one already set, or the usual names in ~/.ssh.
find_signing_key() {
	local key
	key="$(git config --global --includes --type=path user.signingkey 2>/dev/null || true)"
	for key in "$key" "$HOME/.ssh/id_ed25519.pub" "$HOME/.ssh/id_ecdsa.pub" "$HOME/.ssh/id_rsa.pub"; do
		if [ -n "$key" ] && [ -f "$key" ]; then
			echo "$key"
			return 0
		fi
	done
	return 1
}

# Sign commits and tags with an SSH key. Written to ~/.gitconfig.local, because
# git refuses to commit at all on a machine whose key is missing.
cmd_signing() {
	local key="${1:-}" local_config="$HOME/.gitconfig.local"
	local signers="$HOME/.config/git/allowed_signers" email line

	git_at_least 2 34 || { fail "error" "signing with SSH needs git 2.34 or newer: this is $(git version)"; exit 1; }

	if [ -z "$key" ] && ! key="$(find_signing_key)"; then
		fail "error" "no SSH key in ~/.ssh. Make one, then run 'make signing' again:"
		say "" "" "    ssh-keygen -t ed25519" >&2
		exit 1
	fi
	case "$key" in *.pub) ;; *) key="$key.pub" ;; esac
	[ -f "$key" ] || { fail "error" "there is no public key at $(short "$key")"; exit 1; }
	email="$(git config --global --includes user.email || true)"
	[ -n "$email" ] || { fail "error" "git has no user.email: run 'make link' first"; exit 1; }

	quiet_run git config --file "$local_config" gpg.format ssh
	quiet_run git config --file "$local_config" user.signingkey "$key"
	quiet_run git config --file "$local_config" gpg.ssh.allowedSignersFile "$signers"
	quiet_run git config --file "$local_config" commit.gpgsign true
	quiet_run git config --file "$local_config" tag.gpgsign true
	good "ok" "commits and tags are signed with $(short "$key") (set in ~/.gitconfig.local)"

	# Lets 'git log --show-signature' recognize your own signatures.
	line="$email namespaces=\"git\" $(cut -d' ' -f1,2 "$key")"
	if ! grep -qxF -- "$line" "$signers" 2>/dev/null; then
		quiet_run mkdir -p "$(dirname "$signers")"
		if [ "$DRY_RUN" != 1 ]; then printf '%s\n' "$line" >> "$signers"; fi
		good "ok" "added it to $(short "$signers")"
	fi

	info "next" "GitHub shows 'Verified' once it has the key as a signing key, which is"
	info "" "separate from the one you push with. At https://github.com/settings/ssh/new"
	info "" "choose Key type: Signing Key, or run:"
	info "" "    gh auth refresh -h github.com -s admin:ssh_signing_key"
	info "" "    gh ssh-key add $(short "$key") --type signing"
}

# ---------------------------------------------------------------- doctor ----

check() { # <what is fine> <how to fix it> <test...>
	local fine="$1" fix="$2"
	shift 2
	if "$@" >/dev/null 2>&1; then
		good "ok" "$fine"
	else
		warn "fix" "$fix"
		ADVICE=$((ADVICE + 1))
	fi
}

# Links that are wrong are problems, and make this fail. The rest is advice: a
# machine can do without most of it.
cmd_doctor() {
	local omz="$HOME/.oh-my-zsh" tool key seconds missing="" TIMEFORMAT=%R
	ADVICE=0

	MODE="status"
	info "os" "$OS"
	manifest
	PROBLEMS=$((PROBLEMS + NOT_LINKED))
	[ "$NOT_LINKED" -eq 0 ] || fail "fix" "$NOT_LINKED not linked: run 'make link'"

	check "git $(git version | sed 's/^git version //')" \
		"git is older than 2.35, which stops at 'zdiff3' in .gitconfig: update git, or put conflictStyle = diff3 under [merge] in ~/.gitconfig.local" \
		git_at_least 2 35

	for tool in vim zsh fzf zoxide bat rg delta atuin tmux eza gh; do
		has_program "$tool" || { [ "$tool" = bat ] && has_program batcat; } ||
			{ [ "$tool" = atuin ] && [ -x "$HOME/.atuin/bin/atuin" ]; } ||
			missing="$missing $tool"
	done
	check "all the tools are installed" "not installed:$missing. Run 'make packages', or see the README's table" \
		test -z "$missing"

	check "oh-my-zsh, the prompt and the zsh plugins" "some zsh plugins are missing: run 'make deps'" \
		test -d "$omz/custom/themes/powerlevel10k" -a -d "$omz/custom/plugins/fzf-tab" \
		-a -d "$omz/custom/plugins/zsh-autosuggestions" -a -d "$omz/custom/plugins/zsh-syntax-highlighting"
	check "vim plugins" "the vim plugins are missing: run 'make deps'" test -d "$DOTFILES/.vim/plugged/vim-airline"
	check "zsh is your login shell" "zsh is not your login shell: run 'make shell'" zsh_is_login_shell

	if [ "$(git config --global --includes --type=bool commit.gpgsign 2>/dev/null || true)" = true ]; then
		key="$(git config --global --includes --type=path user.signingkey 2>/dev/null || true)"
		check "commits are signed" "git signs commits, but its key ${key:-(none)} is not there: run 'make signing'" \
			test -f "$key"
	else
		info "note" "commits are not signed: 'make signing' sets that up"
	fi

	# tmux and Ghostty both read another file that would win over ours.
	# The ~ is only there to be read.
	# shellcheck disable=SC2088
	check "nothing overrides tmux.conf" "~/.tmux.conf is read before ~/.config/tmux: move it to ~/.tmux.local.conf" \
		test ! -e "$HOME/.tmux.conf"
	cmd_ghostty_overrides

	if has_program zsh; then
		seconds="$({ time zsh -ic exit </dev/null >/dev/null 2>&1; } 2>&1 || true)"
		info "time" "a new zsh takes ${seconds}s to start"
	fi

	if [ "$PROBLEMS" -gt 0 ]; then
		fail "result" "$PROBLEMS problem(s), $ADVICE suggestion(s)"
	else
		good "result" "no problems, $ADVICE suggestion(s)"
	fi
}

# ------------------------------------------------------------------ tour ----

# Shows TOUR.md, or only the section whose heading starts with the given word.
cmd_tour() {
	local file="$DOTFILES/TOUR.md" topic="${1:-}" text
	if [ -n "$topic" ]; then
		text="$(awk -v t="$topic" '
			/^## / { show = (index(tolower($0), "## " tolower(t)) == 1) }
			show' "$file")"
		if [ -z "$text" ]; then
			fail "error" "no section called '$topic'. Sections:"
			sed -n 's/^## /  /p' "$file" | tr '[:upper:]' '[:lower:]' >&2
			exit 2
		fi
	else
		text="$(cat "$file")"
	fi
	if [ -t 1 ] && command -v glow >/dev/null 2>&1; then
		if [ -n "$topic" ]; then
			printf '%s\n' "$text" | glow -
		else
			printf '%s\n' "$text" | glow -p -
		fi
	else
		printf '%s\n' "$text"
	fi
}

# ------------------------------------------------------------------ main ----

usage() { sed -n '3,26p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

while getopts "nh" opt; do
	case "$opt" in
		n) DRY_RUN=1 ;;
		h) usage; exit 0 ;;
		*) usage >&2; exit 2 ;;
	esac
done
shift $((OPTIND - 1))

if [ "${1:-}" = tour ]; then
	cmd_tour "${2:-}"
	exit 0
fi

case "$OS" in
	windows)
		fail "error" "native Windows shells can't make real symlinks with ln: run install.ps1 from PowerShell"
		exit 1
		;;
	unknown)
		fail "error" "unsupported OS: $(uname -s)"
		exit 1
		;;
esac

case "${1:-install}" in
	install) cmd_link; cmd_deps; offer_theme; offer_shell ;;
	deps) cmd_deps ;;
	update) cmd_update ;;
	doctor) cmd_doctor ;;
	signing) cmd_signing "${2:-}" ;;
	link) cmd_link ;;
	status) cmd_status ;;
	unlink) cmd_unlink ;;
	packages) cmd_packages ;;
	shell) cmd_shell ;;
	fonts) cmd_fonts ;;
	ghostty) cmd_ghostty ;;
	theme) cmd_theme "${2:-}" ;;
	*) usage >&2; exit 2 ;;
esac

if [ "$PROBLEMS" -gt 0 ]; then
	exit 1
fi
