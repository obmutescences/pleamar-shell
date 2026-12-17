#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
p="${PLEAMAR:-}"
if [[ -z "$p" || ! -x "$p" ]]; then
    p="$("$root/bin/pleamar-shell" --path 2>/dev/null || true)"
fi
if [[ -z "$p" || ! -x "$p" ]]; then
    p="$(ls -d /nix/store/*-pleamar-*/bin/pleamar 2>/dev/null | sort -V | tail -1)"
fi
[[ -n "$p" && -x "$p" ]] || { echo "pleamar not found; set PLEAMAR" >&2; exit 1; }
"$p" --check "$root/scenes/notches.plm"
"$p" --check "$root/lockscreen/lockscreen.plm"
"$p" --check "$root/scenes/centerkeys.plm"
"$p" --check "$root/scenes/settingskeys.plm"
"$p" --check "$root/experiments/wrap.plm"
"$p" --check "$root/experiments/probe.plm"

#  Headless layout QA check (introduced in pleamar 0.8-exp).
"$p" --layout "$root/scenes/notches.plm" | tail -n 1 | python3 -c '
import json, sys
report = json.load(sys.stdin)
assert isinstance(report, dict), report
'

#  The lock and keyboard helpers run this discovery from a systemd unit whose
#  PATH has no nix-store.  It used to exit 127 there, which made every button
#  that starts a helper do nothing; it must still print a usable binary.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for c in bash dirname sed sort tail; do
    src="$(type -P "$c")"
    [[ -n "$src" ]] || { echo "$c is required" >&2; exit 1; }
    ln -s "$src" "$tmp/$c"
done
helper_bin="$(env -i HOME="${HOME:-/tmp}" PATH="$tmp" "$root/bin/pleamar-shell" --path)"
[[ -x "$helper_bin" ]] || {
    echo "pleamar-shell --path failed with a minimal PATH" >&2
    exit 1
}

#  Frame-pacing chatter belongs to tuning, not the journal.  The wrapper
#  drops it by default and PLEAMAR_RENDER_LOG=1 brings it back.
cat >"$tmp/fake-pleamar" <<'EOF'
#!/usr/bin/env bash
if [[ " $* " == *" --version "* ]]; then echo "fake 1.0"; exit 0; fi
echo 'render · slow frame: 34 ms at 90.55 s'
echo 'render · this scene does not keep up: 12.1 ms a frame'
echo 'render · captures of a glass go straight onto the card (480×560), the processor never reads them'
echo 'render · the compositor is not showing this surface: painting once a second until it shows it again'
echo 'render · the compositor is showing it again'
echo 'cycle  ·  569 frames · mean 19.71 ms · p99  66.67 ms · max  66.67 ms · reading the scene 1.02 ms · with the logic blocked: 0 frames, max 0.00 ms'
echo 'render · failed to import capture'
echo 'kept line'
echo 'fatal kept on stderr' >&2
EOF
chmod +x "$tmp/fake-pleamar"
PLEAMAR="$tmp/fake-pleamar" "$root/bin/pleamar-shell" notches >"$tmp/filtered" 2>&1
grep -q '^kept line$' "$tmp/filtered" || { echo "render filter ate ordinary output" >&2; exit 1; }
grep -q 'fatal kept on stderr' "$tmp/filtered" || { echo "render filter ate stderr" >&2; exit 1; }
! grep -q '^render · slow frame' "$tmp/filtered" || { echo "render filter left slow frames" >&2; exit 1; }
PLEAMAR="$tmp/fake-pleamar" PLEAMAR_RENDER_LOG=1 "$root/bin/pleamar-shell" notches >"$tmp/unfiltered" 2>&1
grep -q '^render · slow frame' "$tmp/unfiltered" || { echo "PLEAMAR_RENDER_LOG did not restore logs" >&2; exit 1; }
! grep -q '^render · captures of a glass' "$tmp/filtered" || { echo "render filter left capture notices" >&2; exit 1; }
! grep -q '^render · the compositor is' "$tmp/filtered" || { echo "render filter left compositor pacing notices" >&2; exit 1; }
! grep -q '^cycle[[:space:]]\+·' "$tmp/filtered" || { echo "render filter left cycle stats" >&2; exit 1; }
grep -q '^render · failed to import capture' "$tmp/filtered" || { echo "render filter ate a failure" >&2; exit 1; }
grep -q '^render · captures of a glass' "$tmp/unfiltered" || { echo "PLEAMAR_RENDER_LOG did not restore capture notices" >&2; exit 1; }
grep -q '^render · the compositor is not showing this surface' "$tmp/unfiltered" || { echo "PLEAMAR_RENDER_LOG did not restore compositor notices" >&2; exit 1; }
grep -q '^cycle  ·  569 frames' "$tmp/unfiltered" || { echo "PLEAMAR_RENDER_LOG did not restore cycle stats" >&2; exit 1; }
bash -n "$root/bin/pleamar-shell" "$root/bin/pleamar-lock" "$root/bin/pleamar-lock-keeper" "$root/bin/pleamar-settingskeys" "$root/bin/pleamar-logout"

#  lockscreen.plm must declare `screens: all` unquoted (quoted `"all"` matches a
#  literal monitor name and breaks ext-session-lock on DPMS wake).
grep -qE '^[[:space:]]*screens:[[:space:]]*all([[:space:]]|$)' "$root/lockscreen/lockscreen.plm"

#  The centre panel's System page is fed by this helper; a broken JSON line
#  would silently blank the whole monitor.
"$root/bin/pleamar-sysmon" --once | python3 -B -c '
import json, sys
row = json.load(sys.stdin)
assert "cpu" in row and "mem" in row and "net" in row and "disk" in row
assert "app_rx" in row["net"] and "app_tx" in row["net"], row["net"]
assert "procs" in row and isinstance(row["procs"], list)
if row["procs"]:
    assert "mem_mb" in row["procs"][0], row["procs"][0]
assert "net_procs" in row and isinstance(row["net_procs"], list)
if row["net_procs"]:
    np = row["net_procs"][0]
    assert "n" in np and "rx" in np and "tx" in np, np
'

#  Bar widgets use --lite mode: ensure its first JSON line arrives promptly.
python3 -B - "$root/bin/pleamar-sysmon" <<'PY'
import json, subprocess, sys
for flags in (["--lite"], ["--lite", "--gpu"], ["--lite", "--gpu", "--net"]):
    proc = subprocess.Popen([sys.argv[1], *flags], stdout=subprocess.PIPE, text=True)
    try:
        line = proc.stdout.readline()
    finally:
        proc.terminate()
        proc.wait(timeout=4)
    row = json.loads(line)
    assert row.get("lite") is True, row
    assert "cpu" in row and "total" in row["cpu"], row
    assert "mem" in row and "total" in row["mem"] and "used" in row["mem"], row
    assert "net" in row and "rx" in row["net"] and "tx" in row["net"], row
    if "--gpu" in flags:
        assert "gpu" in row, row
    if "--net" in flags:
        assert "app_rx" in row["net"] and "app_tx" in row["net"], row["net"]
PY

#  The calendar's countdown follows the month on screen, not the month of
#  today, and keeps an anniversary that has just passed (marked 已过).  The
#  grid also carries the full lunar date used by hover.
python3 - "$root" "$tmp/calendar" <<'PY'
import json, os, shutil, subprocess, sys
from datetime import date
from pathlib import Path

root, work = Path(sys.argv[1]), Path(sys.argv[2])
today = date.today()
if today.month == 12:
    next_year, next_month = today.year + 1, 1
else:
    next_year, next_month = today.year, today.month + 1
conf = work / "conf" / "pleamar-shell"
cache = work / "cache" / "pleamar-shell" / "holidays"
conf.mkdir(parents=True)
cache.mkdir(parents=True)
(conf / "anniversaries.json").write_text(json.dumps([
    {"name": "PastTest", "calendar": "solar", "month": today.month, "day": 1},
    {"name": "NextTest", "calendar": "solar", "month": next_month, "day": 1},
]), encoding="utf-8")
for year in {today.year, next_year}:
    (cache / f"{year}.json").write_text('{"days":[]}', encoding="utf-8")
env = dict(os.environ, XDG_CONFIG_HOME=str(work / "conf"),
           XDG_CACHE_HOME=str(work / "cache"))

def build(year, month):
    out = subprocess.run(
        [sys.executable, str(root / "bin" / "pleamar-calendar"),
         "--year", str(year), "--month", str(month)],
        env=env, check=True, capture_output=True, text=True, timeout=30,
    ).stdout
    return json.loads(out)

cur = build(today.year, today.month)
assert cur["countdown_title"] == "本月倒计时", cur["countdown_title"]
past = next(c for c in cur["countdowns"] if c["title"] == "PastTest")
assert past["days"] <= 0
assert past["when"] == "今天" or past["when"].startswith("已过"), past
nxt = build(next_year, next_month)
assert nxt["countdown_title"] == f"{next_month}月倒计时", nxt["countdown_title"]
nxt_item = next(c for c in nxt["countdowns"] if c["title"] == "NextTest")
assert nxt_item["days"] > 0
ncd = cur.get("next_countdown")
assert ncd is not None, cur
expected_title = "PastTest" if today.day == 1 else "NextTest"
assert ncd["title"] == expected_title, ncd
assert ncd["days"] >= 0 and ncd["days_txt"] and ncd["label"].startswith(expected_title), ncd
assert isinstance(cur.get("upcoming"), list) and len(cur["upcoming"]) >= 1, cur
assert cur["upcoming"][0]["title"] == expected_title, cur["upcoming"]
assert cur.get("upcoming_total", 0) >= 1, cur
assert len(nxt["days"]) == 42
assert all(c["hover"] for c in nxt["days"])
if shutil.which("ccal"):
    assert any("农历" in c["hover"] for c in nxt["days"])
PY

#  pleamar-logout must treat niri's EOF-on-quit as a clean compositor exit
#  (exit 0), fall back to stopping niri.service when active, and only return
#  exit 2 (fallback to logind session.logout) when no niri session exists.
python3 -B - "$root/bin/pleamar-logout" "$tmp/logout" <<'PY'
import json, os, shutil, socket, subprocess, sys, threading
from pathlib import Path

helper = Path(sys.argv[1])
work = Path(sys.argv[2])
work.mkdir(parents=True, exist_ok=True)

def make_fake_systemctl(bindir: Path, state: str, log_file: Path):
    sc = bindir / "systemctl"
    sc.write_text(
        "#!/usr/bin/env bash\n"
        f'printf "%s\\n" "$*" >> "{log_file}"\n'
        'if [[ "$1" == "--user" && "$2" == "show" ]]; then\n'
        f'    echo "{state}"\n'
        "    exit 0\n"
        "fi\n"
        "exit 0\n",
        encoding="utf-8",
    )
    sc.chmod(0o755)

def make_fake_niri(bindir: Path):
    # Minimal IPC client matching niri-ipc/src/socket.rs behavior (exits 1 on EOF).
    niri = bindir / "niri"
    niri.write_text(
        f"#!{sys.executable}\n"
        "import json, os, socket, sys\n"
        "sock_path = os.environ.get('NIRI_SOCKET', '')\n"
        "if not sock_path:\n"
        "    sys.exit(1)\n"
        "args = sys.argv[1:]\n"
        "if args == ['msg', 'version']:\n"
        "    req = 'Version'\n"
        "elif args == ['msg', 'action', 'quit', '--skip-confirmation']:\n"
        "    req = {'Action': {'Quit': {'skip_confirmation': True}}}\n"
        "else:\n"
        "    sys.exit(2)\n"
        "try:\n"
        "    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)\n"
        "    s.connect(sock_path)\n"
        "    s.sendall((json.dumps(req) + '\\n').encode())\n"
        "    data = s.recv(4096)\n"
        "    s.close()\n"
        "    if not data:\n"
        "        sys.exit(1)\n"
        "    reply = json.loads(data.decode())\n"
        "    sys.exit(0 if isinstance(reply, dict) and 'Ok' in reply else 1)\n"
        "except Exception:\n"
        "    sys.exit(1)\n",
        encoding="utf-8",
    )
    niri.chmod(0o755)

def start_mock_niri(sock_path: Path, mode: str):
    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    srv.bind(str(sock_path))
    srv.listen(4)
    seen = []

    def loop():
        while True:
            try:
                conn, _ = srv.accept()
            except OSError:
                break
            data = conn.recv(4096).decode().strip()
            seen.append(data)
            if data == '"Version"':
                conn.sendall(b'{"Ok":{"Version":"mock"}}\n')
                conn.close()
            elif "Quit" in data:
                if mode == "eof":
                    # Mirror niri's actual quit path: unlink socket & close with EOF.
                    try:
                        os.unlink(sock_path)
                    except OSError:
                        pass
                    conn.close()
                    srv.close()
                    break
                elif mode == "ok":
                    conn.sendall(b'{"Ok":"Handled"}\n')
                    conn.close()
                    srv.close()
                    break
                elif mode == "reject":
                    conn.sendall(b'{"Err":"refused"}\n')
                    conn.close()
            else:
                conn.close()

    t = threading.Thread(target=loop, daemon=True)
    t.start()
    return srv, t, seen

def run_case(name: str, env_extra: dict, systemctl_state: str, use_real_niri: bool = False):
    case_dir = work / name
    bindir = case_dir / "bin"
    rundir = case_dir / "run"
    bindir.mkdir(parents=True, exist_ok=True)
    rundir.mkdir(parents=True, exist_ok=True)
    sc_log = case_dir / "systemctl.log"
    make_fake_systemctl(bindir, systemctl_state, sc_log)
    if use_real_niri and shutil.which("niri"):
        os.symlink(shutil.which("niri"), bindir / "niri")
    else:
        make_fake_niri(bindir)
    wl_sock = rundir / "wayland-1"
    wl_srv = None
    if env_extra.pop("_make_wl_sock", True):
        wl_srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        wl_srv.bind(str(wl_sock))
        wl_srv.listen(1)
    env = {
        "PATH": f"{bindir}:{os.environ.get('PATH', '')}",
        "XDG_RUNTIME_DIR": str(rundir),
        "WAYLAND_DISPLAY": "wayland-1",
    }
    env.update(env_extra)
    try:
        res = subprocess.run([str(helper)], env=env, capture_output=True, text=True, timeout=10)
    finally:
        if wl_srv is not None:
            wl_srv.close()
    log_txt = sc_log.read_text(encoding="utf-8") if sc_log.exists() else ""
    return res.returncode, log_txt

# 1. Real niri CLI (when present) hitting EOF on quit -> must exit 0 (never fallback!).
sock1 = work / "eof_real" / "run" / "niri.wayland-1.101.sock"
sock1.parent.mkdir(parents=True, exist_ok=True)
srv1, t1, seen1 = start_mock_niri(sock1, "eof")
rc, sc_log = run_case("eof_real", {"NIRI_SOCKET": str(sock1)}, "inactive", use_real_niri=True)
t1.join(timeout=2)
assert rc == 0, f"eof_real expected rc=0, got {rc}"
assert any("Quit" in x for x in seen1), seen1

# 2. Explicit Ok(Handled) reply on quit -> exit 0.
sock2 = work / "ok_reply" / "run" / "niri.wayland-1.102.sock"
sock2.parent.mkdir(parents=True, exist_ok=True)
srv2, t2, seen2 = start_mock_niri(sock2, "ok")
rc, _ = run_case("ok_reply", {"NIRI_SOCKET": str(sock2)}, "inactive")
t2.join(timeout=2)
assert rc == 0, f"ok_reply expected rc=0, got {rc}"

# 3. Stale NIRI_SOCKET + live discovered socket -> skips stale, quits live -> exit 0.
run3 = work / "discover" / "run"
run3.mkdir(parents=True, exist_ok=True)
stale = run3 / "niri.wayland-1.1.sock"
stale_srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
stale_srv.bind(str(stale))
stale_srv.close()  # dead socket file left on disk
live3 = run3 / "niri.wayland-1.103.sock"
srv3, t3, seen3 = start_mock_niri(live3, "eof")
rc, _ = run_case("discover", {"NIRI_SOCKET": str(stale)}, "inactive")
t3.join(timeout=2)
assert rc == 0, f"discover expected rc=0, got {rc}"
assert any("Quit" in x for x in seen3), seen3

# 4. Non-niri compositor (no niri socket, niri.service inactive, live Wayland socket) -> exit 2.
rc, _ = run_case("non_niri", {}, "inactive")
assert rc == 2, f"non_niri expected rc=2, got {rc}"

# 5. Active niri.service when IPC socket missing -> stops niri.service cleanly -> exit 0.
rc, sc_log = run_case("systemd_stop", {}, "active")
assert rc == 0, f"systemd_stop expected rc=0, got {rc}"
assert "stop --no-block niri.service" in sc_log, sc_log

# 6. Already deactivating niri.service -> exit 0 without stopping again or falling back.
rc, sc_log = run_case("deactivating", {}, "deactivating")
assert rc == 0, f"deactivating expected rc=0, got {rc}"
assert "stop" not in sc_log, sc_log

# 7. Wayland socket already gone (compositor already exiting) -> exit 0, never exit 2.
rc, _ = run_case("wl_gone", {"_make_wl_sock": False}, "inactive")
assert rc == 0, f"wl_gone expected rc=0, got {rc}"

# 8. Live niri socket rejects quit while staying alive -> exit 1 (must NOT return 2).
sock8 = work / "reject" / "run" / "niri.wayland-1.108.sock"
sock8.parent.mkdir(parents=True, exist_ok=True)
srv8, t8, seen8 = start_mock_niri(sock8, "reject")
try:
    rc, _ = run_case("reject", {"NIRI_SOCKET": str(sock8)}, "inactive")
finally:
    srv8.close()
assert rc == 1, f"reject expected rc=1, got {rc}"
PY
