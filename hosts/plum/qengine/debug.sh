#!/usr/bin/env bash
# probe: how far did activation get, is podman-qengine up, why didn't
# var-lib-vllm.mount stop. Run as root; writes ./debug.log (also tee'd).
# usage: sudo ./debug.sh [logfile]

set -uo pipefail

OUT="${1:-./debug.log}"
URL="http://192.168.99.53:11111"

exec > >(tee "$OUT") 2>&1

echo "=== context $(date -Is)"
id
echo "hostname=$(hostname)"

# HTTP probes need a python; if root's PATH has none, fall back to raw TCP
PYBIN="$(command -v python3 || true)"

# Scope every journal query to the current server run rather than to the whole
# calendar day: a restart in the middle of the day used to drag the previous
# container's lines (and its stale archive/disk-cache errors) into the report.
START_TS="$(systemctl show podman-qengine.service \
  -p ExecMainStartTimestamp --value 2>/dev/null || true)"
if [ -n "$START_TS" ] && SINCE_ISO="$(date -Is -d "$START_TS" 2>/dev/null)";
then
  J_SINCE=(--since "$SINCE_ISO")
  echo "journal scoped to this server run since $SINCE_ISO"
else
  J_SINCE=(-b)
  echo 'journal scoped to this boot (unit start time unavailable)'
fi

tcp_probe() {  # tcp_probe PORT PATH — bare HTTP/1.0 GET via /dev/tcp
  local port=$1 path=$2
  exec 3<>/dev/tcp/192.168.99.53/${port} || { echo "ERR connect :${port}"; return 1; }
  printf 'GET %s HTTP/1.0\r\nConnection: close\r\n\r\n' "$path" >&3
  head -c 400 <&3 | tr -d '\r'; echo
  exec 3<&-
}

pyget() { "${PYBIN:-python3}" -c 'import json,sys,time
u=sys.argv[1]
try:
    import urllib.request as rq
except Exception as e:
    print("no urllib:", e); sys.exit(2)
t=time.time()
try:
    with rq.urlopen(u, timeout=10) as r:
        body=r.read().decode()[:4000]
        print(f"{r.status} {u} ({(time.time()-t)*1000:.0f} ms)")
        print(body)
except Exception as e:
    print(f"ERR {u}: {e}")' "$@"; }

echo "=== system links"
for l in /run/current-system /nix/var/nix/profiles/system; do
  printf '%-40s -> %s\n' "$l" "$(readlink -f "$l" 2>/dev/null || echo MISSING)"
done

echo
echo "=== units matching vllm|qengine"
systemctl list-units --all --full \
  --properties=LoadState,ActiveState,SubState,UnitFileState \
  'vllm*' '*vllm*' 'qengine*' '*qengine*' 'user@971*' 'user@985*'

echo
echo "=== var-lib-vllm.mount detail"
systemctl show var-lib-vllm.mount \
  -p LoadState,ActiveState,SubState,Followed,What,Where 2>&1
findmnt -T /var/lib/vllm 2>&1 | head -5
grep -i ' /var/lib/vllm ' /proc/mounts || echo '/var/lib/vllm not in /proc/mounts'

echo
echo "=== persistence dirs"
ls -ld /mnt/persist/var/lib/vllm /mnt/persist/var/lib/qengine \
  /var/lib/vllm /var/lib/qengine /var/lib/qengine/cache 2>&1

echo
echo "=== podman-qengine.service"
systemctl cat podman-qengine.service 2>&1 | head -60
systemctl show podman-qengine.service \
  -p LoadState,ActiveState,SubState,Result,ExecMainStatus,ExecMainStartTimestamp,InactiveExitTimestamp,NRestarts
systemctl status --no-pager -l podman-qengine.service \
  qengine-image-load.service 2>&1

echo
echo "=== containers (root view)"
podman ps -a --format '{{.Names}} {{.Status}} {{.Image}}' 2>&1

echo
echo "=== images"
podman images --format '{{.Repository}}:{{.Tag}} {{.ID}} {{.Size}}' 2>&1

echo
echo "=== qengine user home listing"
ls -laR /var/lib/qengine 2>&1 | head -60

# The container logs to journald (log-driver=journald), so the whole
# engine start-up banner is retrievable per unit. One filter per query:
# combining _SYSTEMD_UNIT= with SYSLOG_IDENTIFIER= ANDs the groups.
echo
echo "=== qengine start-up banner (what did the engine load?)"
journalctl --no-pager -o short-iso "${J_SINCE[@]}" \
  _SYSTEMD_UNIT=podman-qengine.service | head -120

echo
echo "=== start-up: weights / drafter / P2P / slots / context"
banner=$(journalctl --no-pager -o cat "${J_SINCE[@]}" \
  _SYSTEMD_UNIT=podman-qengine.service)
PATTERNS='dense|g15|int8|drafter|mtp|dflash|ngram|peer|p2p|nvlink'
PATTERNS="$PATTERNS'|slot|context|pool|graph|sm_|device|tensor|cache|warm'"
grep -Ei "$PATTERNS" <<<"$banner" || echo 'no such lines'

# Optional diagnostics, off in the module: QE_POOL_LOG ("pool: slot …"),
# per-engine cache lines ([ink cache] / flash-next's equivalents) and
# QE_SCHED_TRACE, which takes a file path inside the container's cache dir,
# i.e. host-visible at /var/lib/qengine/cache/sched.jsonl (uid 985).
echo
echo "=== diagnostic markers in this run"
for m in '^pool:' '\[ink cache\]' '\[flash' '\[ink-ctx-arch\]' 'archive'; do
  n=$(journalctl --no-pager -o cat "${J_SINCE[@]}" \
        _SYSTEMD_UNIT=podman-qengine.service | grep -c "$m" || true)
  printf '%-18s %s\n' "$m" "$n"
done

echo
echo "=== scheduler trace (QE_SCHED_TRACE)"
TRACE=/var/lib/qengine/cache/sched.jsonl
if [ -f "$TRACE" ]; then
  ls -l "$TRACE"
  echo "lines: $(wc -l < "$TRACE")"
  echo '--- event kinds'
  sed -E 's/^\["([a-z_]+)".*/\1/' "$TRACE" | sort | uniq -c | sort -rn
  echo '--- first 5'
  head -5 "$TRACE"
  echo '--- last 10'
  tail -10 "$TRACE"
else
  echo "missing: $TRACE (server not restarted since the flag was set?)"
fi

echo
echo "=== persistent engine log (QE_LOG_FILE default location)"
ls -l /var/lib/qengine/cache/logs/ 2>&1 || echo 'no logs dir'

echo
echo "=== last 40 engine lines"
journalctl --no-pager -o cat "${J_SINCE[@]}" \
  _SYSTEMD_UNIT=podman-qengine.service | tail -40

echo
echo "=== qengine-image-load (this boot)"
journalctl --no-pager -o short-iso -b _SYSTEMD_UNIT=qengine-image-load.service

echo
echo "=== activation history (boot)"
journalctl --no-pager -o short-iso -b \
  SYSLOG_IDENTIFIER=switch-to-configuration | tail -40

echo
echo "=== GPU"
command -v nvidia-smi >/dev/null && nvidia-smi --query-gpu=index,name,utilization.gpu,memory.used,pstate --format=csv 2>&1 || echo no-nvidia-smi

echo
echo "=== who listens on :11111"
ss -ltnp 2>&1 | grep -E ':11111|State' || echo 'nothing on :11111'

echo
echo
if [ -z "$PYBIN" ]; then
  echo "no python3 in PATH: probing /health with raw TCP only"
  tcp_probe 11111 /health
else
  echo "=== endpoint probes ($PYBIN)"
  pyget "$URL/health"
  pyget "$URL/v1/models"
  pyget "$URL/props"

  echo
  echo "=== chat smoke test"
"$PYBIN" - <<'PY'
import json, time, urllib.request as rq
url = 'http://192.168.99.53:11111/v1/chat/completions'
body = json.dumps({
    'model': 'qwen4-35b-a3b',
    'messages': [{'role': 'user',
                  'content': 'What is 17*23? Answer with just the number.'}],
    'max_tokens': 64, 'temperature': 0,
}).encode()
req = rq.Request(url, data=body, headers={'Content-Type': 'application/json'})
t = time.time()
try:
    with rq.urlopen(req, timeout=180) as r:
        d = json.loads(r.read())
    print(f'{r.status} in {(time.time()-t)*1000:.0f} ms')
    print(json.dumps(d)[:2000])
except Exception as e:
    print('ERR', repr(e))
PY
fi

echo
echo "=== done $(date -Is) -> $OUT"
