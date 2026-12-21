#!/usr/bin/env bash

REORDER_DELAY=0.5
if busctl --user status "org.kde.keyboard" &> /dev/null; then
    DBUS_SERVICE="org.kde.keyboard"
    DBUS_PATH="/Layouts"
    DBUS_INTERFACE="org.kde.KeyboardLayouts"
    NUM_LAYOUTS=$(gdbus call --session \
            --dest "$DBUS_SERVICE" \
            --object-path "$DBUS_PATH" \
        --method "$DBUS_INTERFACE.getLayoutsList" | grep -oE "\('[^']*', '[^']*', '[^']*'\)" | wc -l)
    GET_LAYOUT="getLayout"
    SET_LAYOUT="setLayout"
    echo "Using the org.kde.keyboard D-Bus service"
elif busctl --user status "org.nazar0360.LayoutBridge" &> /dev/null; then
    DBUS_SERVICE="org.nazar0360.LayoutBridge"
    DBUS_PATH="/org/nazar0360/LayoutBridge"
    DBUS_INTERFACE="org.nazar0360.LayoutBridge"
    NUM_LAYOUTS=$(gdbus call --session \
            --dest "$DBUS_SERVICE" \
            --object-path "$DBUS_PATH" \
        --method "$DBUS_INTERFACE.GetCount" | sed "s/(.* //;s/,)//")
    GET_LAYOUT="GetCurrentIndex"
    SET_LAYOUT="SwitchIndex"
    echo "Using the custom org.nazar0360.LayoutBridge D-Bus service"
else
    echo "No matching D-Bus service found" >&2
    exit 1
fi

if (( NUM_LAYOUTS == 0 )); then
    echo "No keyboard layouts found" >&2
    exit 1
fi

STATE_DIR=$(mktemp -d)
FIFO="$STATE_DIR/events"

mkfifo "$FIFO"
exec 3<>"$FIFO"

generation=0

layouts=()
for ((n = 0; n < NUM_LAYOUTS; n++)); do
    layouts+=("$n")
done

i="$(qdbus "$DBUS_SERVICE" "$DBUS_PATH" "$DBUS_INTERFACE.$GET_LAYOUT")"

if ! [[ "$i" =~ ^[0-9]+$ ]] || (( i >= NUM_LAYOUTS )); then
    echo "Invalid current layout index: $i" >&2
    exit 1
fi

reorder () {
    layout="${layouts[$i]}"
    unset 'layouts[i]'
    layouts=("$layout" "${layouts[@]}")
    i=0

    printf 'Layout indices reordered, new order: %s\n' "${layouts[*]}"
}

schedule_reorder () {
    local gen=$1
    (
        sleep "$REORDER_DELAY"
        printf "%s\n" "$gen" >&3
    ) &
}

toggle () {
    local next=$(( (i + 1) % NUM_LAYOUTS ))
    if qdbus "$DBUS_SERVICE" "$DBUS_PATH" "$DBUS_INTERFACE.$SET_LAYOUT" "${layouts[$next]}" > /dev/null; then
        i=$next
        ((generation++))

        echo "Layout index set to ${layouts[$i]}, MRU index: $i"

        schedule_reorder "$generation"
    else
        echo "Failed to change layout" >&2
    fi
}

trap 'toggle' USR1
trap 'rm -rf -- "$STATE_DIR"' EXIT

while true; do
    if IFS= read -r -u 3 expired_gen; then
        [[ "$expired_gen" == "$generation" ]] && reorder
    fi
done
