# Esper Themes on the powerlevel10k prompt, and the `theme` command.
#
# .zshrc sources this after .p10k.zsh, which keeps the prompt's layout and its
# own colors. The palettes are in ~/.zsh/p10k-themes. The one this machine uses
# is named in ~/.zsh/p10k-theme, which is not tracked; without that file the
# prompt looks the way .p10k.zsh says. The other programs that follow the choice
# are set by install.sh, except delta, which reads it from DELTA_FEATURES.

typeset -g _p10k_theme_dir=~/.zsh/p10k-themes
typeset -g _p10k_theme_choice=~/.zsh/p10k-theme
# Follows the link back to the dotfiles folder
typeset -g _p10k_theme_installer=${${(%):-%x}:A:h:h:h}/install.sh

# Put the named palette on the prompt.
function _p10k_theme_apply() {
  emulate -L zsh
  [[ -r $_p10k_theme_dir/$1.zsh ]] || return 1

  # The palettes are 24-bit color. Where the terminal doesn't say it has that,
  # zsh picks the nearest of the 256 instead.
  if [[ $COLORTERM != (truecolor|24bit) && -z $WT_SESSION ]]; then
    zmodload zsh/nearcolor 2>/dev/null
  fi

  export DELTA_FEATURES=esper-$1
  source $_p10k_theme_dir/$1.zsh
  local -A c=("${(@kv)p10k_palette}")
  unset p10k_palette
  local s

  typeset -g POWERLEVEL9K_MULTILINE_FIRST_PROMPT_PREFIX="%F{$c[frame]}╭─"
  typeset -g POWERLEVEL9K_MULTILINE_NEWLINE_PROMPT_PREFIX="%F{$c[frame]}├─"
  typeset -g POWERLEVEL9K_MULTILINE_LAST_PROMPT_PREFIX="%F{$c[frame]}╰─%F{$c[ok]}\$"

  typeset -g POWERLEVEL9K_OS_ICON_BACKGROUND=$c[os]
  typeset -g POWERLEVEL9K_OS_ICON_FOREGROUND=$c[os_ink]

  typeset -g POWERLEVEL9K_DIR_BACKGROUND=$c[dir]
  for s in DIR DIR_SHORTENED DIR_ANCHOR; do
    typeset -g POWERLEVEL9K_${s}_FOREGROUND=$c[dir_ink]
  done

  # .p10k.zsh's git formatter reads P10K_GIT_INK for its text, so one ink has
  # to work on every state. The conflict state changes the background instead.
  typeset -g P10K_GIT_INK="%F{$c[clean_ink]}"
  for s in CLEAN UNTRACKED; do
    typeset -g POWERLEVEL9K_VCS_${s}_BACKGROUND=$c[clean]
  done
  typeset -g POWERLEVEL9K_VCS_MODIFIED_BACKGROUND=$c[modified]
  typeset -g POWERLEVEL9K_VCS_CONFLICTED_BACKGROUND=$c[conflict]
  typeset -g POWERLEVEL9K_VCS_LOADING_BACKGROUND=$c[muted]
  for s in CLEAN UNTRACKED MODIFIED CONFLICTED LOADING; do
    typeset -g POWERLEVEL9K_VCS_${s}_FOREGROUND=$c[clean_ink]
  done

  typeset -g POWERLEVEL9K_PROMPT_CHAR_OK_{VIINS,VICMD,VIVIS,VIOWR}_FOREGROUND=$c[ok]
  typeset -g POWERLEVEL9K_PROMPT_CHAR_ERROR_{VIINS,VICMD,VIVIS,VIOWR}_FOREGROUND=$c[error]

  # On the right: how long it took and what's running, then whose machine and
  # which cloud, then language versions.
  unset -m 'POWERLEVEL9K_ASDF_*_(FOREGROUND|BACKGROUND)'
  for s in COMMAND_EXECUTION_TIME BACKGROUND_JOBS DIRENV; do
    typeset -g POWERLEVEL9K_${s}_BACKGROUND=$c[muted]
    typeset -g POWERLEVEL9K_${s}_FOREGROUND=$c[muted_ink]
  done
  for s in ASDF VIRTUALENV ANACONDA PYENV GOENV NODENV NVM NODEENV PHPENV \
    HASKELL_STACK NIX_SHELL VIM_SHELL; do
    typeset -g POWERLEVEL9K_${s}_BACKGROUND=$c[info]
    typeset -g POWERLEVEL9K_${s}_FOREGROUND=$c[info_ink]
  done
  for s in KUBECONTEXT_DEFAULT TERRAFORM_DEFAULT AWS_DEFAULT AWS_EB_ENV AZURE \
    GCLOUD GOOGLE_APP_CRED_DEFAULT CONTEXT CONTEXT_REMOTE CONTEXT_REMOTE_SUDO; do
    typeset -g POWERLEVEL9K_${s}_BACKGROUND=$c[dir]
    typeset -g POWERLEVEL9K_${s}_FOREGROUND=$c[dir_ink]
  done
  typeset -g POWERLEVEL9K_CONTEXT_ROOT_BACKGROUND=$c[conflict]
  typeset -g POWERLEVEL9K_CONTEXT_ROOT_FOREGROUND=$c[conflict_ink]

  (( ! $+functions[p10k] )) || p10k reload
}

# theme            list the themes
# theme <name>     use one from now on: prompt, Ghostty, tmux, Vim and delta
# theme default    go back to the colors in .p10k.zsh, and LCARS elsewhere
function theme() {
  emulate -L zsh
  local -a names=($_p10k_theme_dir/*.zsh(N:t:r))
  local current=default name
  [[ -r $_p10k_theme_choice ]] && current=$(<$_p10k_theme_choice)

  if (( ! $# )); then
    for name in default $names; do
      print -r -- "${${${(M)name:#$current}:+*}:- } $name"
    done
    return 0
  fi

  if [[ $1 != default && ${names[(Ie)$1]} -eq 0 ]]; then
    print -ru2 -- "theme: no theme called '$1'. There are: default $names"
    return 1
  fi

  # Keeps the choice, and passes it on to the other programs.
  bash $_p10k_theme_installer theme $1 >/dev/null || return

  # The layout file clears every prompt setting first, so nothing of the
  # last theme is left behind.
  unset P10K_GIT_INK
  source ~/.zsh/.p10k.zsh
  if [[ $1 == default ]]; then
    unset DELTA_FEATURES
  else
    _p10k_theme_apply $1
  fi
}

if (( $+functions[compdef] )); then
  function _theme() { compadd default $_p10k_theme_dir/*.zsh(N:t:r) }
  compdef _theme theme
fi

[[ ! -r $_p10k_theme_choice ]] || _p10k_theme_apply "$(<$_p10k_theme_choice)"
