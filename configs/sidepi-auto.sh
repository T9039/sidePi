#!/bin/bash

# State tracker so we don't spam commands every 2 seconds
IS_CONNECTED=0

while true; do
    # The ultimate test: Can we ping the Pi?
    # This ensures the cable is plugged in, the IP is assigned, AND the Pi has finished booting.
    if ping -c 1 -W 1 10.0.0.2 &>/dev/null; then

        # If it just connected this exact moment
        if [ $IS_CONNECTED -eq 0 ]; then
            IS_CONNECTED=1

            # 1. Check if a headless monitor already exists
            HEADLESS_NAME=$(hyprctl monitors all | grep "Monitor HEADLESS" | awk '{print $2}' | sort -V | tail -n 1)

            # 2. If it doesn't exist, create it dynamically
            if [ -z "$HEADLESS_NAME" ]; then
                hyprctl output create headless
                sleep 1 # Give Hyprland a moment to register the new hardware
                # Fetch the dynamic name (e.g., HEADLESS-1, HEADLESS-2)
                HEADLESS_NAME=$(hyprctl monitors all | grep "Monitor HEADLESS" | awk '{print $2}' | sort -V | tail -n 1)
            fi

            # 3. Kill any ghost VNC servers
            pkill wayvnc

            # 4. Launch WayVNC using the exact, dynamic monitor name
            if [ -n "$HEADLESS_NAME" ]; then
                wayvnc -o "$HEADLESS_NAME" 10.0.0.1 &
            fi
        fi
    else
        # If the Pi is unplugged or turns off
        if [ $IS_CONNECTED -eq 1 ]; then
            IS_CONNECTED=0
            # Kill the server to free up system resources
            pkill wayvnc
        fi
    fi

    # Wait 2 seconds before checking the connection again
    sleep 2
done
