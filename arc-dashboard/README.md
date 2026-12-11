# Arc Pro B60 dashboard (Lian Li Universal Screen, 1920 × 480)

A Rainmeter dashboard that runs in a window on the Universal Screen while the screen is in
**Secondary Screen Mode**. It shows your Arc Pro B60's load, **Total Board Power**, VRAM and temperature, plus
CPU load, power and temperature, RAM, UPS load and the time.

* **Data source:** HWiNFO's free "Gadget" registry output. This isn't the shared-memory feature,
  so the free HWiNFO's 12-hour cutoff doesn't apply.
* **L-Connect:** Keep it running for fans and lighting. This dashboard never touches the Lian Li USB device.
* **Drivers:** No new drivers or kernel components. You only install Rainmeter (free).
* **Licensing:** The free HWiNFO and Rainmeter are both fine on a personal PC.

> **⚠ Known conflict (found 2026-12-11 on WORK-AC-EDIT):** while the Universal Screen is in
> **Secondary Screen Mode**, Windows runs it through a USB display driver ("LIANLI USB Secondary
> Display"). With that driver active, **Lightroom Classic disables GPU acceleration**: System Info shows
> "Init State: GPU disconnected" and Preferences shows "Graphics acceleration is disabled due to an error".
> Pinning Lightroom to the B60 in Windows Graphics settings did **not** fix it. Turning Secondary Screen
> Mode off restored full acceleration. On an editing machine, don't leave this dashboard running on the
> Universal Screen.

## Setup (about 10 minutes)

### 1. HWiNFO: set it to start on its own (one time)
Open HWiNFO64 and click **Settings** at the start screen (or the gear in the Sensors window, then **Main Settings** in older layouts). Tick:
- **Auto Start**
- **Show Sensors on Startup** and **Minimize Sensors on Startup**

In the Sensors window settings, set the **Polling Period** to **2000 ms**.

### 2. HWiNFO: share the values the dashboard needs
In the **Sensors** window, click the **gear** and open the **HWiNFO Gadget** tab:
1. Tick **Enable reporting to Gadget**.
2. Select each sensor below, tick **Report value in Gadget**, then click **OK**.

| Section in HWiNFO | Sensor |
|---|---|
| GPU [#x]: Intel Arc Pro B60 | **Total Board Power** |
| GPU [#x]: Intel Arc Pro B60 | **GPU Total Usage** |
| GPU [#x]: Intel Arc Pro B60 | **GPU Memory Allocated** |
| GPU [#x]: Intel Arc Pro B60 | **GPU Core Temperature** (or GPU Temperature) |
| GPU [#x]: Intel Arc Pro B60 | **GPU Core Clock** (or GPU Clock) |
| CPU [#0]: AMD Ryzen 9 7900X: Enhanced | **CPU Package Power** |
| CPU [#0]: AMD Ryzen 9 7900X: Enhanced | **CPU (Tctl/Tdie)** |
| UPS section | The **load in watts** reading |

Make sure you pick the entries under the **Intel Arc Pro B60**, not the AMD Radeon 610M.
CPU load, RAM and the time come from Rainmeter itself, so you don't share those.

### 3. Run the installer
Copy this whole `arc-dashboard` folder to the PC (for example to `Downloads`). Open it, then
**right-click inside the folder > Open in Terminal** and run:

```
powershell -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1
```

The installer:
1. Installs Rainmeter through winget if it's missing, after asking you first.
2. Copies the skin into `Documents\Rainmeter\Skins\ArcDashboard`.
3. Matches each dashboard tile to the right HWiNFO value. It asks you only if a match is ambiguous.
4. Loads the dashboard onto monitor 3.

The first time Rainmeter starts, it shows its sample "illustro" widgets on your main screen. Right-click each
one and choose **Unload skin**.

## Day-to-day use
- At sign-in, HWiNFO and Rainmeter both start on their own and the dashboard reappears.
- The top-right corner shows **LIVE · HWiNFO**, or **HWiNFO IS NOT RUNNING** in red.
- If HWiNFO's value numbers ever shift (for example after you share another sensor), the dashboard re-finds
  its sensors within 2 minutes, with no action needed from you.
- A tile showing `--` isn't mapped. Right-click the dashboard > **Custom skin actions** > **Re-map HWiNFO sensors**.

## Adjusting
Right-click > **Custom skin actions** > **Edit settings** opens `Dashboard.ini`. At the top you can change:
- `Monitor=3`: Rainmeter's number for the Universal Screen. Its numbering can differ from Windows', so try 1, 2 or 4 if the dashboard lands on the wrong screen.
- `GpuMaxW=200`, `CpuMaxW=170`, `UpsMaxW=1000`, `VramTotalGB=24`: the full-scale values for the bars.

Save the file, then right-click > **Refresh skin**.

## Checking that the power reading is believable (recommended once)
Run a Lightroom AI Denoise batch and watch **BOARD POWER** climb. The **UPS LOAD** tile should rise by a
similar amount, plus some power-supply loss. UPS load covers everything plugged into the UPS, not just the GPU.

## Overhead
Rainmeter redraws once a second and reads values every 2 seconds. Every 2 minutes it also runs a hidden PowerShell check that lasts under a second.
HWiNFO writes a handful of registry values each poll. To confirm the cost on your PC, open Task Manager during a
Lightroom export and check **Rainmeter.exe** and **HWiNFO64.exe**.

## Updating to a new version
Unzip the new package and run the same `Install.ps1` command again. It keeps your `Monitor=` number and
your sensor choices, so no questions are asked.

## Removing it
Right-click the dashboard > **Unload skin**. To remove it completely, uninstall Rainmeter and turn off
**Enable reporting to Gadget** in HWiNFO.
