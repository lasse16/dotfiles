#!/usr/bin/env bash

tmuxp-fzf() {
	local selected
	selected=$(tmuxp ls --ndjson |
		jq -r '[.name, (.session_name // "-"), .source, .path] | @tsv' |
		column -t -s $'\t' |
		fzf-tmux -p 60%,40% -- \
			--prompt='tmuxp> ' \
			--header=$'NAME  SESSION  SOURCE  PATH' \
			--no-preview |
		awk '{print $1}')

	[[ -n "$selected" ]] && tmuxp load "$selected"
}

export -f tmuxp-fzf
