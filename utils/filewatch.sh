#!/usr/bin/env bash

source "$HOME/klipper-backup/.env"
watchlist=""
for path in "${backupPaths[@]}"; do
    for file in $path; do
        if [ ! -h "$file" ]; then
            file_dir=$(dirname "$file")
            if [ "$file_dir" = "." ]; then
                watchlist+=" $HOME/$file"
            else
                watchlist+=" $HOME/$file_dir"
            fi
        fi
    done
done

watchlist=$(echo "$watchlist" | tr ' ' '\n' | sort -u | tr '\n' ' ')

# Ignore .git directories of repositories inside the watched paths (e.g. macro repos cloned
# into printer_data/config): every backup touches files inside them, which retriggered
# the watcher and caused an endless backup loop.
exclude_pattern=".swp|.tmp|printer-[0-9]*_[0-9]*.cfg|.bak|.bkp|/\.git(/|$)"

inotifywait -mrP -e close_write -e move -e delete --exclude "$exclude_pattern" $watchlist |
while read -r path event file; do
    if [ -z "$file" ]; then
        file=$(basename "$path")
    fi

    status=$(curl -s http://localhost:7125/printer/objects/query?print_stats | jq -r '.result.status.print_stats.state // empty')
    if [ "$status" != "printing" ]; then
        echo "Event Type: $event, Watched Path: $path, File Name: $file"
        if ! output=$(/usr/bin/env bash "$HOME/klipper-backup/script.sh" -c "$file modified - $(date +'%x - %X')" 2>&1 </dev/null); then
            echo "Backup failed:"
            echo "$output" | tr '\r' '\n' | tail -n 20
        fi
    fi
done
