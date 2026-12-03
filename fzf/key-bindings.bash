#     ____      ____
#    / __/___  / __/
#   / /_/_  / / /_
#  / __/ / /_/ __/
# /_/   /___/_/ key-bindings.bash
#
# - $FZF_TMUX_OPTS
# - $FZF_CTRL_T_COMMAND
# - $FZF_CTRL_T_OPTS
# - $FZF_CTRL_R_OPTS
# - $FZF_ALT_C_COMMAND
# - $FZF_ALT_C_OPTS

# Key bindings
# ------------
# Determine what C-t should select based on the command before the cursor.
# Prints "dir" or "forgit <command>"; prints nothing for the default file selection.
__fzf_context__() {
  local line="${READLINE_LINE:0:${READLINE_POINT:-0}}"
  # Only look at the current simple command
  line="${line##*[|;&(]}"
  local -a words
  read -r -a words <<< "$line"
  # Without trailing whitespace the last word is still being typed
  if [[ -n "$line" && "$line" != *[[:space:]] && ${#words[@]} -gt 0 ]]; then
    unset 'words[${#words[@]}-1]'
  fi

  [[ -z "${words[0]}" ]] && return 0

  # Resolve shell aliases (alias g=git, alias gco='git checkout') on the command word
  local expansion i
  local -a expanded
  for i in 1 2 3 4 5; do
    expansion="${BASH_ALIASES[${words[0]}]}"
    [[ -z "$expansion" ]] && break
    read -r -a expanded <<< "$expansion"
    [[ "${expanded[0]}" == "${words[0]}" ]] && break
    words=("${expanded[@]}" "${words[@]:1}")
  done

  # Resolve git aliases (git co -> git checkout); shell aliases (!cmd) are left alone
  if [[ "${words[0]}" == git ]]; then
    for i in 1 2 3 4 5; do
      expansion="$(git config --get "alias.${words[1]}" 2> /dev/null)"
      [[ -z "$expansion" || "$expansion" == !* ]] && break
      read -r -a expanded <<< "$expansion"
      [[ "${expanded[0]}" == "${words[1]}" ]] && break
      words=(git "${expanded[@]}" "${words[@]:2}")
    done
  fi

  # Same list of directory commands as fzf's own `**<TAB>` completion
  if [[ " ${FZF_COMPLETION_DIR_COMMANDS-cd pushd rmdir} " == *" ${words[0]} "* ]]; then
    [[ ${#words[@]} -eq 1 ]] && echo dir
    return 0
  fi

  if [[ "${words[0]}" == git && ${#words[@]} -eq 2 ]]; then
    case "${words[1]}" in
      checkout|switch) echo "forgit checkout_branch" ;;
      rebase) echo "forgit rebase" ;;
      add) echo "forgit add" ;;
    esac
  fi
}

# $ctx is inherited from fzf-file-widget
__fzf_select__() {
  local cmd="${FZF_CTRL_T_COMMAND:-"command find -L . -mindepth 1 \\( -path '*/\\.*' -o -fstype 'sysfs' -o -fstype 'devfs' -o -fstype 'devtmpfs' -o -fstype 'proc' \\) -prune \
    -o -type f -print \
    -o -type d -print \
    -o -type l -print 2> /dev/null | cut -b3-"}"
  if [[ "$ctx" == dir ]]; then
    cmd="${FZF_ALT_C_COMMAND:-"command find -L . -mindepth 1 \\( -path '*/\\.*' -o -fstype 'sysfs' -o -fstype 'devfs' -o -fstype 'devtmpfs' -o -fstype 'proc' \\) -prune \
      -o -type d -print 2> /dev/null | cut -b3-"}"
  fi
  eval "$cmd" | FZF_DEFAULT_OPTS="--height ${FZF_TMUX_HEIGHT:-40%} --reverse --bind=ctrl-z:ignore $FZF_DEFAULT_OPTS $FZF_CTRL_T_OPTS" $(__fzfcmd) -m "$@" | while read -r item; do
    printf '%q ' "$item"
  done
  echo
}

if [[ $- =~ i ]]; then

__fzfcmd() {
  [ -n "$TMUX_PANE" ] && { [ "${FZF_TMUX:-0}" != 0 ] || [ -n "$FZF_TMUX_OPTS" ]; } &&
    echo "fzf-tmux ${FZF_TMUX_OPTS:--d${FZF_TMUX_HEIGHT:-40%}} -- " || echo "fzf"
}

fzf-file-widget() {
  local ctx="$(__fzf_context__)"
  if [[ "$ctx" == forgit* ]]; then
    # forgit runs the git action itself, so the typed command is replaced
    echo
    git-forgit ${ctx#forgit }
    READLINE_LINE=""
    READLINE_POINT=0
    return
  fi
  local selected
  # Like fzf's `cd **<TAB>`, directory commands take a single selection
  if [[ "$ctx" == dir ]]; then
    selected="$(__fzf_select__ +m)"
  else
    selected="$(__fzf_select__)"
  fi
  READLINE_LINE="${READLINE_LINE:0:$READLINE_POINT}$selected${READLINE_LINE:$READLINE_POINT}"
  READLINE_POINT=$(( READLINE_POINT + ${#selected} ))
}

__fzf_cd__() {
  local cmd dir
  cmd="${FZF_ALT_C_COMMAND:-"command find -L . -mindepth 1 \\( -path '*/\\.*' -o -fstype 'sysfs' -o -fstype 'devfs' -o -fstype 'devtmpfs' -o -fstype 'proc' \\) -prune \
    -o -type d -print 2> /dev/null | cut -b3-"}"
  dir=$(eval "$cmd" | FZF_DEFAULT_OPTS="--height ${FZF_TMUX_HEIGHT:-40%} --reverse --bind=ctrl-z:ignore $FZF_DEFAULT_OPTS $FZF_ALT_C_OPTS" $(__fzfcmd) +m) && printf 'cd %q' "$dir"
}

__fzf_history__() {
  local output
  output=$(
    builtin fc -lnr -2147483648 |
      last_hist=$(HISTTIMEFORMAT='' builtin history 1) perl -n -l0 -e 'BEGIN { getc; $/ = "\n\t"; $HISTCMD = $ENV{last_hist} + 1 } s/^[ *]//; print $HISTCMD - $. . "\t$_" if !$seen{$_}++' |
      FZF_DEFAULT_OPTS="--height ${FZF_TMUX_HEIGHT:-40%} $FZF_DEFAULT_OPTS -n2..,.. --tiebreak=index --bind=ctrl-r:toggle-sort,ctrl-z:ignore $FZF_CTRL_R_OPTS +m --read0" $(__fzfcmd) --query "$READLINE_LINE"
  ) || return
  READLINE_LINE=${output#*$'\t'}
  if [ -z "$READLINE_POINT" ]; then
    echo "$READLINE_LINE"
  else
    READLINE_POINT=0x7fffffff
  fi
}

# Required to refresh the prompt after fzf
bind -m emacs-standard '"\er": redraw-current-line'

bind -m vi-command '"\C-z": emacs-editing-mode'
bind -m vi-insert '"\C-z": emacs-editing-mode'
bind -m emacs-standard '"\C-z": vi-editing-mode'

if [ "${BASH_VERSINFO[0]}" -lt 4 ]; then
  # CTRL-T - Paste the selected file path into the command line
  bind -m emacs-standard '"\C-t": " \C-b\C-k \C-u`__fzf_select__`\e\C-e\er\C-a\C-y\C-h\C-e\e \C-y\ey\C-x\C-x\C-f"'
  bind -m vi-command '"\C-t": "\C-z\C-t\C-z"'
  bind -m vi-insert '"\C-t": "\C-z\C-t\C-z"'

  # CTRL-R - Paste the selected command from history into the command line
  bind -m emacs-standard '"\C-r": "\C-e \C-u\C-y\ey\C-u"$(__fzf_history__)"\e\C-e\er"'
  bind -m vi-command '"\C-r": "\C-z\C-r\C-z"'
  bind -m vi-insert '"\C-r": "\C-z\C-r\C-z"'
else
  # CTRL-T - Paste the selected file path into the command line
  bind -m emacs-standard -x '"\C-t": fzf-file-widget'
  bind -m vi-command -x '"\C-t": fzf-file-widget'
  bind -m vi-insert -x '"\C-t": fzf-file-widget'

  # CTRL-R - Paste the selected command from history into the command line
  bind -m emacs-standard -x '"\C-r": __fzf_history__'
  bind -m vi-command -x '"\C-r": __fzf_history__'
  bind -m vi-insert -x '"\C-r": __fzf_history__'
fi

# ALT-C - cd into the selected directory
bind -m emacs-standard '"\ec": " \C-b\C-k \C-u`__fzf_cd__`\e\C-e\er\C-m\C-y\C-h\e \C-y\ey\C-x\C-x\C-d"'
bind -m vi-command '"\ec": "\C-z\ec\C-z"'
bind -m vi-insert '"\ec": "\C-z\ec\C-z"'

fi
