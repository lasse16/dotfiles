#! /usr/bin/env bash

# Run some internet radio lists

print_usage ()
{
    cat <<EOF
Usage: $(basename "$0") STATION

Play an internet radio stream using \$PLAYER.

Arguments:
  STATION       Name of the station to play. One of:
                trance, lofi, edm, jazz, chill

Options:
  -h, --help    Show this help message and exit.

Examples:
  $(basename "$0") lofi
  $(basename "$0") jazz
EOF
}

if [[ "$1" == "-h" || "$1" == "--help" ]]; then
    print_usage
    exit 0
fi

case "$1" in
    trance)
        url="http://ubuntu.hbr1.com:19800/trance.ogg"
        ;;
    lofi)
        url="https://live.hunter.fm/lofi_high"
        ;;
    edm)
        url="https://ec6.yesstreaming.net:1455/stream"
        ;;
    jazz)
        url="https://ec3.yesstreaming.net:3455/stream"
        ;;
    chill)
        url="https://relay.rainwave.cc/chill.ogg"
        ;;
    *)
        echo "Error: unknown station '$1'" >&2
        print_usage
        exit 1
        ;;
esac

$PLAYER $url
