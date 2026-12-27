#!/usr/bin/env bash
# North XL stats helper. Polled by the Plasmoid every ~2s via the
# plasma5support "executable" DataSource. Emits flat `key|value` lines.
# One ~1s sampling window covers CPU% (overall + per-core) and net rates,
# so each invocation blocks for roughly one second by design.
set -uo pipefail
export LC_ALL=C
IFACE="${NETIFACE:-enp10s0}"
ROOTDEV="$(findmnt -no SOURCE / 2>/dev/null | xargs -r basename)"
HOMEDEV="$(findmnt -no SOURCE /home 2>/dev/null | xargs -r basename)"
RAPL="/sys/class/powercap/intel-rapl:0/energy_uj"   # CPU package energy (root-readable only by default)

# ---- t0 snapshot for the rate-based metrics (one 1s window covers them all) ----
snap1="$(grep '^cpu' /proc/stat)"
net1="$(awk -v i="${IFACE}:" '$1==i {print $2" "$10}' /proc/net/dev)"
ds1="$(cat /proc/diskstats)"
e1="$(cat "$RAPL" 2>/dev/null)"
sleep 1
snap2="$(grep '^cpu' /proc/stat)"
net2="$(awk -v i="${IFACE}:" '$1==i {print $2" "$10}' /proc/net/dev)"
ds2="$(cat /proc/diskstats)"
e2="$(cat "$RAPL" 2>/dev/null)"

# CPU busy% per line: "cpu" -> overall, "cpuN" -> core N. paste joins the
# two snapshots column-wise; fields 1-11 are t0, 12-22 are t1.
paste <(printf '%s\n' "$snap1") <(printf '%s\n' "$snap2") | awk '{
    idle1=$5+$6;  tot1=0; for (i=2;  i<=11; i++) tot1+=$i
    idle2=$16+$17; tot2=0; for (i=13; i<=22; i++) tot2+=$i
    dt=tot2-tot1; di=idle2-idle1
    pct=(dt>0)?(100*(dt-di)/dt):0
    printf "%s|%.0f\n", $1, pct
}'

# Net bytes/sec over the 1s window
read -r rx1 tx1 <<<"${net1:-0 0}"
read -r rx2 tx2 <<<"${net2:-0 0}"
printf 'net_rx|%d\n' "$(( rx2 - rx1 ))"
printf 'net_tx|%d\n' "$(( tx2 - tx1 ))"

# Memory + swap (kB -> values in bytes for uniform formatting in QML)
awk '
    /^MemTotal:/     {mt=$2} /^MemAvailable:/ {ma=$2}
    /^SwapTotal:/    {st=$2} /^SwapFree:/     {sf=$2}
    END {
        mu=mt-ma; su=st-sf
        printf "mem_used|%d\nmem_total|%d\nmem_pct|%.0f\n", mu*1024, mt*1024, (mt>0?100*mu/mt:0)
        printf "swap_used|%d\nswap_total|%d\nswap_pct|%.0f\n", su*1024, st*1024, (st>0?100*su/st:0)
    }' /proc/meminfo

# GPU via nvidia-smi (authoritative on this box; conky ${nvidia} is unreliable)
if command -v nvidia-smi >/dev/null 2>&1; then
    IFS=',' read -r gu mu mt gt gf gc gp < <(nvidia-smi \
        --query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu,fan.speed,clocks.gr,power.draw \
        --format=csv,noheader,nounits 2>/dev/null | head -1)
    # MiB -> bytes for VRAM so QML's size formatter handles it
    printf 'gpu_pct|%s\n'   "$(echo "${gu:-0}"  | tr -dc '0-9')"
    printf 'vram_used|%d\n' "$(( $(echo "${mu:-0}" | tr -dc '0-9') * 1048576 ))"
    printf 'vram_total|%d\n' "$(( $(echo "${mt:-0}" | tr -dc '0-9') * 1048576 ))"
    # Newer drivers give decimals (47.31); without the point it read 4731.
    printf 'gpu_temp|%.0f\n' "$(echo "${gt:-0}" | tr -dc '0-9.')"
    printf 'gpu_fan|%s\n'   "$(echo "${gf:-0}"  | tr -dc '0-9')"
    printf 'gpu_clock|%s\n' "$(echo "${gc:-0}"  | tr -dc '0-9')"
    printf 'gpu_power|%.0f\n' "$(echo "${gp:-0}" | tr -dc '0-9.')"
fi

# Top processes by CPU: emit proc0..proc4 as "<cpu> <mem> <name>" (name may have
# spaces, so the two leading numeric tokens are parsed off in QML).
ps -eo pcpu,pmem,comm --sort=-pcpu 2>/dev/null | awk 'NR>1 && NR<7 {
    n=""; for (i=3;i<=NF;i++) n = n (i>3 ? " " : "") $i
    printf "proc%d|%.1f %.1f %s\n", NR-2, $1, $2, n
}'

# Load average + uptime
read -r l1 l5 l15 _ < /proc/loadavg
printf 'load|%s %s %s\n' "$l1" "$l5" "$l15"
printf 'uptime_s|%d\n' "$(awk '{print int($1)}' /proc/uptime)"

# In-game FPS via MangoHud continuous logging (if configured). The widget reads
# the newest *.csv in this folder and takes the last data row's fps column, but
# only if the file was touched in the last few seconds (i.e. a game is running).
FPSDIR="$HOME/.local/share/north-xl-stats/fps"
fps=""
newest="$(ls -t "$FPSDIR"/*.csv 2>/dev/null | head -1)"
if [ -n "$newest" ] && [ $(( $(date +%s) - $(stat -c %Y "$newest" 2>/dev/null || echo 0) )) -le 5 ]; then
    fps="$(tail -3 "$newest" 2>/dev/null | awk -F, '($1+0)==($1+0) && $1+0>0 {v=$1} END{ if (v!="") printf "%.0f", v }')"
fi
printf 'fps|%s\n' "$fps"
# Housekeeping: each game session leaves one CSV here; drop any older than a day.
find "$FPSDIR" -maxdepth 1 -name '*.csv' -mtime +0 -delete 2>/dev/null

# Disk I/O bytes/sec over the window. diskstats: $3=dev, $6=sectors read,
# $10=sectors written; sector = 512 bytes.
disk_rate() {  # arg: device basename -> prints "<read_bytes> <write_bytes>"
    local dev="$1" r1 w1 r2 w2
    read -r r1 w1 < <(printf '%s\n' "$ds1" | awk -v d="$dev" '$3==d {print $6, $10}')
    read -r r2 w2 < <(printf '%s\n' "$ds2" | awk -v d="$dev" '$3==d {print $6, $10}')
    printf '%d %d' "$(( ( ${r2:-0} - ${r1:-0} ) * 512 ))" "$(( ( ${w2:-0} - ${w1:-0} ) * 512 ))"
}
read -r rrd rwr < <(disk_rate "$ROOTDEV")
read -r hrd hwr < <(disk_rate "$HOMEDEV")
printf 'root_rd|%d\nroot_wr|%d\n' "$rrd" "$rwr"
printf 'home_rd|%d\nhome_wr|%d\n' "$hrd" "$hwr"

# CPU package power: energy_uj delta over 1s = microwatts; /1e6 = watts.
if [ -n "$e1" ] && [ -n "$e2" ] && [ "$e2" -ge "$e1" ] 2>/dev/null; then
    printf 'cpu_power|%d\n' "$(( (e2 - e1) / 1000000 ))"
fi

# Ping latency (ms) to a fast anycast resolver
pingms="$(ping -c1 -W1 1.1.1.1 2>/dev/null | grep -oE 'time=[0-9.]+' | head -1 | cut -d= -f2)"
printf 'ping|%s\n' "${pingms:-}"

# Now Playing via MPRIS. playerctl if present (clean); else a qdbus fallback.
np_status=""; np_text=""
if command -v playerctl >/dev/null 2>&1; then
    np_status="$(playerctl status 2>/dev/null)"
    if [ "$np_status" = "Playing" ] || [ "$np_status" = "Paused" ]; then
        np_text="$(playerctl metadata title 2>/dev/null)§$(playerctl metadata artist 2>/dev/null)"
    fi
else
    qd="$(command -v qdbus6 || command -v qdbus)"
    if [ -n "$qd" ]; then
        player="$("$qd" 2>/dev/null | grep -m1 'org.mpris.MediaPlayer2' | tr -d ' ')"
        if [ -n "$player" ]; then
            np_status="$("$qd" "$player" /org/mpris/MediaPlayer2 org.mpris.MediaPlayer2.Player.PlaybackStatus 2>/dev/null)"
            meta="$("$qd" "$player" /org/mpris/MediaPlayer2 org.mpris.MediaPlayer2.Player.Metadata 2>/dev/null)"
            t="$(printf '%s\n' "$meta" | awk -F': ' '/xesam:title/{print $2; exit}')"
            a="$(printf '%s\n' "$meta" | awk -F': ' '/xesam:artist/{print $2; exit}')"
            [ -n "$t" ] && np_text="${t}§${a}"
        fi
    fi
fi
printf 'np_status|%s\n' "$np_status"
printf 'np|%s\n' "$np_text"

# CPU package temps via lm-sensors (k10temp). Strip +, the degree glyph and C.
sensors 2>/dev/null | awk '
    /^Tctl:/   {v=$2; gsub(/[^0-9.]/,"",v); print "cpu_temp|"v}
    /^Tccd1:/  {v=$2; gsub(/[^0-9.]/,"",v); print "tccd1|"v}
    /^Tccd2:/  {v=$2; gsub(/[^0-9.]/,"",v); print "tccd2|"v}'

# Disks (bytes)
df -B1 --output=used,size / 2>/dev/null | awk 'NR==2{
    printf "root_used|%d\nroot_total|%d\nroot_pct|%.0f\n",$1,$2,($2>0?100*$1/$2:0)}'
df -B1 --output=used,size /home 2>/dev/null | awk 'NR==2{
    printf "home_used|%d\nhome_total|%d\nhome_pct|%.0f\n",$1,$2,($2>0?100*$1/$2:0)}'
