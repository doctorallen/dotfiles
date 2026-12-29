#!/usr/bin/env bash
#
# Tries the dotfiles out in a throwaway home folder: `make test`, and CI.
# Needs git and a network connection. What needs zsh, tmux, vim, delta, atuin or
# ssh-keygen is skipped where that is missing.

set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# pwd -P: macOS's temp folder is behind a symlink, and zsh reports the real path
TMP="$(cd "$(mktemp -d)" && pwd -P)"
FAILED=0
export TMUX_TMPDIR="$TMP"
unset TMUX DOTFILES_PULLED DELTA_FEATURES XDG_CONFIG_HOME ZDOTDIR ZSH
trap 'tmux kill-server 2>/dev/null; rm -rf "$TMP"' EXIT

ok()   { printf 'ok      %s\n' "$1"; }
skip() { printf 'skip    %s\n' "$1"; }
no()   { printf 'FAILED  %s\n' "$1"; FAILED=$((FAILED + 1)); }
is()   { if [ "$2" = "$3" ]; then ok "$1"; else no "$1: expected '$3', got '$2'"; fi; }
has()  { command -v "$1" >/dev/null 2>&1; }

# A copy of the repo as it is now, uncommitted changes included, with a remote
# of its own for `update` to pull from.
export HOME="$TMP/home" GIT_CONFIG_GLOBAL="$TMP/home/.gitconfig"
DOT="$HOME/dotfiles"
mkdir -p "$DOT"
(cd "$REPO" && git ls-files -z --cached --others --exclude-standard | xargs -0 tar cf -) | tar xf - -C "$DOT"
cd "$DOT" || exit 1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
git init -q -b master . && git add -A && git commit -q -m test
git init -q --bare "$TMP/origin.git" && git remote add origin "$TMP/origin.git" && git push -q -u origin master

# ---- install ----

if bash install.sh install </dev/null >"$TMP/first" 2>&1; then ok "install"; else no "install"; cat "$TMP/first"; fi
bash install.sh install </dev/null >"$TMP/second" 2>&1 || no "second install"
is "a second install changes nothing" "$(grep -cE '^(link|backup|clone|unlink) ' "$TMP/second")" 0
if bash install.sh doctor </dev/null >"$TMP/doctor" 2>&1; then ok "doctor"; else no "doctor"; cat "$TMP/doctor"; fi
rm "$HOME/.vimrc"
bash install.sh doctor </dev/null >/dev/null 2>&1 && no "doctor misses a missing link" || ok "doctor finds a missing link"
bash install.sh link >/dev/null

# ---- update ----

git clone -q "$TMP/origin.git" "$TMP/elsewhere"
(cd "$TMP/elsewhere" && echo new > pulled && git add pulled && git commit -q -m new && git push -q)
bash install.sh update </dev/null >"$TMP/update" 2>&1 || { no "update"; cat "$TMP/update"; }
is "update pulls the dotfiles" "$(cat pulled 2>/dev/null)" new

# ---- git ----

git init -q -b master "$TMP/repo" && cd "$TMP/repo" || exit 1
git commit -q --allow-empty -m one
git branch main; git branch merged-branch; git checkout -q -b feature
git localclean >/dev/null 2>&1
is "localclean keeps master, main and the current branch" \
	"$(git for-each-ref --format='%(refname:short)' refs/heads | tr '\n' ' ')" "feature main master "
touch .DS_Store
is "the global gitignore is in use" "$(git status --porcelain)" ""
is "delta's colors are included" "$(git config --get-all delta.esper-lcars.syntax-theme)" ansi
echo a > file && git add file && git commit -q -m two && echo b > file
is "git diff works with this pager" "$(git -c core.pager="$(git config core.pager)" diff | grep -c '^+b')" 1
if has delta; then
	for name in "$DOT"/zsh/.zsh/p10k-themes/*.zsh; do
		name="$(basename "$name" .zsh)"
		git diff | DELTA_FEATURES="esper-$name" delta --paging=never >/dev/null 2>"$TMP/delta" && [ ! -s "$TMP/delta" ] ||
			no "delta with esper-$name: $(cat "$TMP/delta")"
	done
	ok "delta reads every theme"
else
	skip "delta is not installed"
fi

if has ssh-keygen; then
	mkdir -p "$HOME/.ssh" && ssh-keygen -q -t ed25519 -N '' -f "$HOME/.ssh/id_ed25519"
	bash "$DOT/install.sh" signing >"$TMP/signing" 2>&1 || { no "signing"; cat "$TMP/signing"; }
	bash "$DOT/install.sh" signing >/dev/null 2>&1
	is "signing twice adds the key once" "$(wc -l < "$HOME/.config/git/allowed_signers" | tr -d ' ')" 1
	# The signer is the committer's email, which the test sets, so it is dropped here.
	(unset GIT_COMMITTER_EMAIL GIT_AUTHOR_EMAIL; git commit -q --allow-empty -m signed)
	is "a commit is signed, and git trusts it" "$(git log -1 --format=%G?)" G
else
	skip "ssh-keygen is not installed"
fi

# ---- themes ----

theme() { bash "$DOT/install.sh" theme "$1" >/dev/null 2>&1; }

if has tmux; then
	tmux -f "$HOME/.config/tmux/tmux.conf" new-session -d -s t 2>"$TMP/tmux" || no "tmux starts"
	sleep 1
	is "tmux has no complaints" "$(cat "$TMP/tmux"; tmux show-messages 2>/dev/null | grep -iE 'invalid|unknown|no such' )" ""
	is "tmux starts with LCARS" "$(tmux show -gv pane-active-border-style)" "fg=#EB943A"
else
	skip "tmux is not installed"
fi

theme bluey-night
is "theme: the choice is kept" "$(cat "$HOME/.zsh/p10k-theme")" bluey-night
is "theme: Ghostty" "$(cat "$DOT/terminal/ghostty/theme.ghostty")" "theme = Esper Bluey Night"
for name in "$DOT"/zsh/.zsh/p10k-themes/*.zsh; do
	theme "$(basename "$name" .zsh)"
	[ -f "$DOT/terminal/ghostty/themes/$(sed 's/^theme = //' "$DOT/terminal/ghostty/theme.ghostty")" ] ||
		no "theme: Ghostty has no $(basename "$name" .zsh)"
	if has vim; then
		vim -es -u "$HOME/.vimrc" -i NONE -c 'redir! > '"$TMP/vim" -c 'silent echo g:colors_name' -c 'redir END' -c 'qa!' >/dev/null 2>&1
		is "theme: Vim, $(basename "$name" .zsh)" "$(tr -d '\n' < "$TMP/vim")" "$(basename "$name" .zsh)"
	fi
done
theme bluey-night
if has tmux; then
	is "theme: tmux changes while it runs" "$(tmux show -gv pane-active-border-style)" \
		"$(sed -n 's/^set -g pane-active-border-style "\(.*\)"/\1/p' "$DOT/terminal/tmux/themes/bluey-night.conf")"
	tmux kill-server; sleep 1
	tmux -f "$HOME/.config/tmux/tmux.conf" new-session -d -s t; sleep 1
	is "theme: a new tmux starts with it" "$(tmux show -gv pane-active-border-style)" \
		"$(sed -n 's/^set -g pane-active-border-style "\(.*\)"/\1/p' "$DOT/terminal/tmux/themes/bluey-night.conf")"
fi
theme no-such-theme && no "theme: an unknown name is refused" || ok "theme: an unknown name is refused"
theme default
[ ! -e "$HOME/.zsh/p10k-theme" ] && [ ! -e "$DOT/terminal/ghostty/theme.ghostty" ] &&
	ok "theme default clears the choice" || no "theme default clears the choice"

if has zsh; then
	zsh_says() { TERM=xterm-256color zsh -ic "$1" </dev/null 2>"$TMP/zsh" | tail -1; }
	is "zsh: theme sets the prompt and delta" \
		"$(zsh_says 'theme lcars; print -r -- "$DELTA_FEATURES $POWERLEVEL9K_OS_ICON_BACKGROUND"')" "esper-lcars #EB943A"
	is "zsh: a new shell keeps it" "$(zsh_says 'print -r -- $DELTA_FEATURES')" esper-lcars
	is "zsh: theme default" "$(zsh_says 'theme default; print -r -- "${DELTA_FEATURES:-unset}"')" unset
	mkdir -p "$HOME/.local/bin" && printf '#!/bin/sh\necho found\n' > "$HOME/.local/bin/only-here" && chmod +x "$HOME/.local/bin/only-here"
	is "zsh: commands in ~/.local/bin are found" "$(zsh_says only-here)" found
	is "zsh: ~/.local/bin is on PATH once in a nested shell" \
		"$(zsh_says 'zsh -ic "print -l \$path" 2>/dev/null | grep -cFx ~/.local/bin')" 1
	if has atuin; then
		is "zsh: Ctrl-R is atuin's" "$(zsh_says 'bindkey "^R"' | grep -c atuin)" 1
	else
		skip "atuin is not installed"
	fi
else
	skip "zsh is not installed"
fi

echo
if [ "$FAILED" -gt 0 ]; then echo "$FAILED failed"; exit 1; fi
echo "all passed"
