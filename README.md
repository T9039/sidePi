# 🖥️ SidePi: Zero-Touch USB-C Headless Display

SidePi transforms a Raspberry Pi 4 into a hardware-accelerated, zero-latency secondary monitor using a single USB-C cable. 

By utilizing Linux USB Gadget Mode, a point-to-point network tunnel, and an intelligent Host-Side Daemon, this setup tricks your main PC into seeing the Pi as a native physical monitor. **It is completely zero-touch:** plug in the cable, and your desktop expands automatically. No external routers, no Wi-Fi lag, and no keyboard shortcuts required.

---

## ✨ Features
* **Zero-Touch Automation:** An intelligent background daemon detects the hardware connection, dynamically provisions a headless display output, and maps the VNC server to it autonomously.
* **Smart Receiver Loop:** The Pi silently monitors the USB network tunnel and only launches the Wayland display when it detects an active video stream, preventing crashes and GUI error popups.
* **Hardware Spoofing:** Bypasses software resolution guessing by forcing strict TV-standard HDMI timings direct to the physical monitor.
* **Keyboard-less Kiosk:** Configured to securely bypass Wayland's strict input-device requirements (`WLR_LIBINPUT_NO_DEVICES=1`), allowing it to run entirely headless.

---

## 🛠️ Hardware Requirements
* **Raspberry Pi 4B** (Provides the required USB-C OTG data capability).
* **Main Host PC** (Running a Linux Desktop Environment / Compositor).
* **High-Quality USB-C Cable** (Must support both power delivery and high-speed data).
* **External Monitor & Micro-HDMI Cable**.

---

## 📦 Software & Dependencies

### Host PC (The Broadcaster)
* `networkmanager` (Universal)
* `wayvnc` (For `wlroots` compositors like Hyprland/Sway)

### Raspberry Pi (The Receiver)
* `cage` (Lightweight Wayland kiosk)
* `tigervnc` (VNC Client)
* `xorg-xwayland` (Translation layer)

---

## 🚀 Step 1: Raspberry Pi Hardware Spoofing

We must instruct the Pi's Linux kernel to act as an Ethernet adapter, spoof a permanent MAC address, and blast a forced 1080p signal.

1. **Force Hardware Timings:** Open `/boot/config.txt` and ensure these lines are present:
   ```
   dtoverlay=vc4-fkms-v3d
   hdmi_force_hotplug=1
   hdmi_drive=2
   hdmi_group=1
   hdmi_mode=16
   ```

2. **Spoof the MAC Address:** Open `/boot/cmdline.txt`. **CRITICAL:** This file must remain one single continuous line. Add a space at the very end and append:
   ```
   modules-load=dwc2,g_ether g_ether.host_addr=02:11:22:33:44:55 g_ether.dev_addr=02:11:22:33:44:66
   ```

---

## 🤖 Step 2: Raspberry Pi Automation (Smart Receiver)

The Pi must log in autonomously and silently scan the network for a video stream without crashing when a keyboard isn't detected.

1. **Bypass the TTY1 Login Screen:**
   Run `sudo systemctl edit getty@tty1` and paste:
   ```
   [Service]
   ExecStart=
   ExecStart=-/sbin/agetty -o '-p -f -- \\u' --noclear --autologin YOUR_USERNAME %I $TERM
   ```

2. **Create the Smart Kiosk Loop:**
   Open `~/.bash_profile` (or `~/.profile`) and add this block:
   ```bash
   # Only run on the physical monitor (TTY1), not over SSH
   if [[ -z $DISPLAY && $(tty) == /dev/tty1 ]]; then
       clear
       # Prevent Wayland panic when no keyboard is attached
       export WLR_LIBINPUT_NO_DEVICES=1

       while true; do
           # Silently test if the Host PC is broadcasting on port 5900
           if (timeout 1 bash -c '</dev/tcp/10.0.0.1/5900') 2>/dev/null; then
               cage -- vncviewer -FullScreen 10.0.0.1
           fi
           sleep 3
       done
   fi
   ```

---

## 💻 Step 3: Host PC Network Lock

Configure NetworkManager to detect the Pi's spoofed MAC address and instantly assign the `10.0.0.1` gateway.

Create the static master profile:
```bash
nmcli connection add type ethernet ifname "*" connection.id "Pi-Dongle" ipv4.method manual ipv4.addresses 10.0.0.1/24 connection.autoconnect yes
```

Lock the profile to the Pi's MAC address:
```bash
nmcli connection modify "Pi-Dongle" ethernet.mac-address "02:11:22:33:44:55"
```

---

## 🧠 Step 4: Host PC Daemon (Hyprland)

Instead of relying on manual keyboard shortcuts, use an intelligent background daemon to dynamically provision monitors and launch the stream.

1. **Create the script** at `~/.config/hyprland/sidepi-auto.sh`:
   ```bash
   #!/bin/bash
   IS_CONNECTED=0

   while true; do
       # Ping the Pi to verify it has fully booted and connected
       if ping -c 1 -W 1 10.0.0.2 &> /dev/null; then
           if [ $IS_CONNECTED -eq 0 ]; then
               IS_CONNECTED=1

               # Check for existing headless monitor or create one dynamically
               HEADLESS_NAME=$(hyprctl monitors all | grep "Monitor HEADLESS" | awk '{print $2}' | sort -V | tail -n 1)

               if [ -z "$HEADLESS_NAME" ]; then
                   hyprctl output create headless
                   sleep 1
                   HEADLESS_NAME=$(hyprctl monitors all | grep "Monitor HEADLESS" | awk '{print $2}' | sort -V | tail -n 1)
               fi

               # Launch WayVNC on the dynamic output
               pkill wayvnc
               if [ -n "$HEADLESS_NAME" ]; then
                   wayvnc -o "$HEADLESS_NAME" 10.0.0.1 &
               fi
           fi
       else
           # Cleanup if the Pi is unplugged
           if [ $IS_CONNECTED -eq 1 ]; then
               IS_CONNECTED=0
               pkill wayvnc
           fi
       fi
       sleep 2
   done
   ```

2. **Make it executable:**
   ```bash
   chmod +x ~/.config/hyprland/sidepi-auto.sh
   ```

3. **Add to `hyprland.conf`:**
   ```
   exec-once = ~/.config/hyprland/sidepi-auto.sh
   ```

---

## &#128279; References

- **GitHub repository:** [github.com/T9039/sidePi](https://github.com/T9039/sidePi)
- **Raspberry Pi config.txt docs:** [raspberrypi.com/documentation/computers/config_txt.html](https://www.raspberrypi.com/documentation/computers/config_txt.html)
- **Linux USB Ethernet Gadget:** [kernel.org/doc/html/latest/usb/gadget_ether.html](https://www.kernel.org/doc/html/latest/usb/gadget_ether.html)
- **Hyprland Headless Outputs:** [wiki.hyprland.org/Configuring/Monitors](https://wiki.hyprland.org/Configuring/Monitors/#creating-headless-outputs)
- **wayvnc man page:** [man.archlinux.org/man/wayvnc.1](https://man.archlinux.org/man/wayvnc.1)
- **cage — Wayland kiosk:** [github.com/Hjdskes/cage](https://github.com/Hjdskes/cage)
- **TigerVNC:** [tigervnc.org](https://tigervnc.org/)

---

## 🏁 Daily Usage Workflow

1. Plug the USB-C cable from the Pi into your PC.
2. Wait ~20 seconds.
3. NetworkManager establishes the tunnel, the Daemon creates the virtual monitor, and the Pi pulls the stream. **Your screen expands automatically.**
4. Unplug the cable to instantly destroy the session and clean up system resources.
