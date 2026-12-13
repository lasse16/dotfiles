#!/usr/bin/env bash

nix() {
	if [[ "$1" == "packages" ]]; then
		shift
		local name_only=false
		if [[ "$1" == "-n" || "$1" == "--name-only" ]]; then
			name_only=true
		fi
		jq -r '.elements[].attrPath' ~/.nix-profile/manifest.json |
			fzf --preview 'jq --arg attr {} ".elements[] | select(.attrPath == \$attr)" ~/.nix-profile/manifest.json' |
			jq -Rr --argjson name_only "$name_only" 'if $name_only then split(".")[-1] else . end'

	else
		command nix "$@"
	fi
}

export -f nix
