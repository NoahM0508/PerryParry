#!/usr/bin/env bash
# Run after Godot 4.8 import from the repository root.
# Keep per-run logs, snapshots and profiles outside the Godot resource tree.
set -euo pipefail
out=$(mktemp -d)
echo "Campaign data directory $out"
for seed in 4086074219 42 12345 73 808 1907 3121 9001 25122026 777777 13579 24680 1001 2026; do
    for card in baseline quickdraw fire_rate velocity_rounds heavy_caliber; do
        log="$out/${seed}_$card.log"
        echo "Running seed $seed with $card"
        XDG_DATA_HOME=$(mktemp -d "$out/profile.XXXXXXXX") tools/godot-checked.sh \
            --fixed-fps 60 --script res://PerryParry/tests/campaign_audit.gd \
            -- "$seed" "$card" >"$log" 2>&1 || { tail -30 "$log"; exit 1; }
        if [[ $(grep -c '^AUDIT ' "$log") != 1 ]]; then
            echo "Missing or duplicate result in $log" >&2
            exit 1
        fi
        sed -n 's/^AUDIT //p' "$log" >>"$out/campaign.jsonl"
    done
done
