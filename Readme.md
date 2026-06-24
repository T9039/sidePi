# 🖥️ SidePi: Plug-and-Play Headless USB-C Display

SidePi transforms a Raspberry Pi 4 into a zero-latency, hardware-accelerated secondary monitor using a single USB-C cable.

By utilizing Linux USB Gadget Mode, a direct point-to-point network tunnel, and a highly optimized Wayland VNC loop, this setup tricks your main PC into seeing the Pi as a native physical monitor. Just plug in the cable, hit a shortcut, and your desktop expands. No external routers, no Wi-Fi lag, and no manual IP configuration required.

---

## ✨ Features

- **True Plug-and-Play:** NetworkManager is locked to a spoofed hardware MAC address, meaning the network tunnel instantly configures itself upon connection.
- **Autonomous Receiver:** The Pi utilizes a custom `systemd` override to bypass the login screen and instantly launch a `cage` Wayland session.
- **Hardware Timings:** Bypasses software resolution guessing by forcing strict TV-standard HDMI hardware timings to the physical monitor.
- **Cross-Ecosystem:** Built on open standards (`wayvnc`, `nmcli`) that can be adapted for almost any Linux distribution.

---

## 🛠️ Hardware Requirements

- **Raspberry Pi 4B** (Provides the required USB-C OTG data capability).
- **Main Host PC** (Running a Linux Desktop Environment / Compositor).
- **High-Quality USB-C Cable** (Must support both power delivery and high-speed data).
- **External Monitor & Micro-HDMI Cable**.

---

## 📦 Software & Dependencies

Depending on your daily driver, you will need to install the corresponding packages on your Host PC and your Raspberry Pi.

### Host PC (The Broadcaster)

NetworkManager (`nmcli`) is universal across most modern Linux distributions. Your VNC server depends heavily on your display server/compositor.

| Compositor Ecosystem                  | Required VNC Server    | Install Command (Host)                                                                                                     |
| :------------------------------------ | :--------------------- | :------------------------------------------------------------------------------------------------------------------------- |
| **Hyprland, Sway, Labwc** _(wlroots)_ | `wayvnc`               | **Arch:** `sudo pacman -S wayvnc`<br>**Fedora:** `sudo dnf install wayvnc`<br>**Debian/Ubuntu:** `sudo apt install wayvnc` |
| **GNOME / Mutter**                    | `gnome-remote-desktop` | _(Usually pre-installed in GNOME Settings -> Sharing)_                                                                     |
| **KDE Plasma / KWin**                 | `krfb`                 | **Arch:** `sudo pacman -S krfb`<br>**Fedora:** `sudo dnf install krfb`                                                     |

### Raspberry Pi (The Receiver)

The Pi needs a lightweight Wayland kiosk (`cage`) and a VNC client.

| Pi Operating System          | Install Command (Pi)                             |
| :--------------------------- | :----------------------------------------------- |
| **Manjaro ARM / Arch**       | `sudo pacman -S cage tigervnc xorg-xwayland`     |
| **Raspberry Pi OS / Debian** | `sudo apt install cage tigervnc-viewer xwayland` |

---

## 🚀 Step 1: Raspberry Pi Hardware Spoofing

We must instruct the Pi's Linux kernel to act as an Ethernet adapter, spoof a permanent MAC address, and blast a forced 1080p signal to the monitor.

1. **Access the boot partition** (Either via SSH or plugging the SD card into your PC).
2. **Force Hardware Timings:** Open `/boot/config.txt` and ensure these lines are present/uncommented:

   ```ini
   # Use Fake KMS to allow hardware overrides
   dtoverlay=vc4-fkms-v3d

   # Force standard HDMI signal and TV-standard 1080p 60Hz
   hdmi_force_hotplug=1
   hdmi_drive=2
   hdmi_group=1
   hdmi_mode=16
   ```

3. **Spoof the MAC Address:** Open `/boot/cmdline.txt`. **CRITICAL:** This file must remain one single continuous line. Add a space at the very end and append:
   ```text
   modules-load=dwc2,g_ether g_ether.host_addr=02:11:22:33:44:55 g_ether.dev_addr=02:11:22:33:44:66
   ```

---

## 🤖 Step 2: Raspberry Pi Automation

The Pi must log in autonomously and start hunting for your Host PC's video stream without requiring a keyboard.

1. **Bypass the TTY1 Login Screen:**
   Run the following command on the Pi to create a systemd drop-in override:

   ```bash
   sudo systemctl edit getty@tty1
   ```

   Paste exactly this at the top of the file, replacing `YOUR_USERNAME` with your actual Pi user (e.g., `thuto`):

   ```ini
   [Service]
   ExecStart=
   ExecStart=-/sbin/agetty -o '-p -f -- \\u' --noclear --autologin YOUR_USERNAME %I $TERM
   ```

2. **Create the Infinite Kiosk Loop:**
   Open your bash profile (`nano ~/.bash_profile` or `nano ~/.profile` depending on your distro) and add this to the bottom:
   ```bash
   # Only execute on the physical monitor, never over SSH
   if [[ -z $DISPLAY && $(tty) == /dev/tty1 ]]; then
       clear
       # Infinite loop: If connection drops, wait 3 seconds and retry
       while true; do
           cage -- vncviewer -FullScreen 10.0.0.1
           sleep 3
       done
   fi
   ```

---

## 💻 Step 3: Host PC Network Lock

Over on your main PC, we need to configure NetworkManager to look for the spoofed MAC address and instantly assign the `10.0.0.1` gateway.

1. **Clear old conflicting profiles:**
   ```bash
   nmcli connection delete Pi-Dongle
   ```
2. **Create the static master profile:**
   ```bash
   nmcli connection add type ethernet ifname "*" connection.id "Pi-Dongle" ipv4.method manual ipv4.addresses 10.0.0.1/24 connection.autoconnect yes
   ```
3. **Lock the profile to the Pi's MAC address:**
   ```bash
   nmcli connection modify "Pi-Dongle" ethernet.mac-address "02:11:22:33:44:55"
   ```

---

## 🎮 Step 4: Host PC Compositor Integration

Finally, configure your desktop to map the headless monitor and trigger the VNC server.

### Option A: Hyprland (wlroots)

Add these lines to `~/.config/hyprland/hyprland.conf`:

```text
# Define the virtual monitor layout
monitor = HEADLESS-2, 1920x1080@60, auto, 1

# Toggle server: Super + Shift + V
bind = SUPER SHIFT, V, exec, pkill wayvnc || wayvnc -o HEADLESS-2 10.0.0.1
```

### Option B: Sway (wlroots)

Add these lines to `~/.config/sway/config`:

```text
# Define the virtual monitor output
output HEADLESS-1 resolution 1920x1080 position 1920,0

# Toggle server: Super + Shift + V
bindsym Mod4+Shift+v exec pkill wayvnc || wayvnc -o HEADLESS-1 10.0.0.1
```

### Option C: GNOME / KDE

Because GNOME and KDE do not support arbitrary headless outputs as easily as `wlroots` compositors, you must rely on native screen sharing.

- **GNOME:** Go to `Settings -> Sharing -> Remote Desktop`. Enable it, and connect the Pi to `10.0.0.1` using standard credentials.
- **KDE:** Launch `krfb` (Desktop Sharing), configure a password, and the Pi will pull the active screen space.

---

## 🏁 Daily Usage Workflow

1. Plug the USB-C cable from the Pi into your PC.
2. Wait ~15 seconds. NetworkManager will silently detect `02:11:22:33:44:55` and establish the tunnel.
3. The Pi boots directly into its infinite waiting loop.
4. Press your shortcut (e.g., `Super + Shift + V`).
5. The screen springs to life.
