#!/usr/bin/env bash
if ! command -v wf-recorder &>/dev/null; then
    notify-send "wf-recorder is not installed"
    exit 1
fi

pid=$(pgrep wf-recorder)

if [ -n "$pid" ]; then
    kill -SIGINT "$pid"
    notify-send "Recording stopped"
else
    output=$(swaymsg -t get_outputs | jq -r '.[] | select(.make | test("dell";"i")) | .name')
    if [ -z "$output" ]; then
        output="eDP-1"
    fi
    wf-recorder -o "$output" -f ~/recordings/$(date +%Y-%m-%d_%H-%M-%S).mp4 &
    notify-send "Recording started on $output"
fi
