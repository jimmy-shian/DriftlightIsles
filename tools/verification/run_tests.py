import argparse
import ctypes
import os
import pathlib
import re
import shutil
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[2]
GODOT = pathlib.Path(r"D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe")
BAD = re.compile(r"SCRIPT ERROR|Parse Error|^FAIL|FAILED", re.M)


class Memory(ctypes.Structure):
    _fields_ = [("length", ctypes.c_ulong), ("load", ctypes.c_ulong)] + [
        (name, ctypes.c_ulonglong) for name in ("total", "free", "page", "page_free", "virtual", "virtual_free", "extended")
    ]


def free_mb():
    state = Memory()
    state.length = ctypes.sizeof(Memory)
    ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(state))
    return state.free // 1048576


def launch(test, out):
    home = out / test.stem
    shutil.rmtree(home, ignore_errors=True)
    home.mkdir(parents=True)
    log = open(home / "log.txt", "w", encoding="utf-8")
    env = dict(os.environ, APPDATA=str(home))
    command = [str(GODOT), "--headless", "--path", str(ROOT / "game"), "--fixed-fps", "60", "--script", f"res://tests/{test.name}"]
    return {"test": test, "log": log, "home": home, "from": time.time(), "run": subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT, env=env)}


def finish(job, limit):
    code = job["run"].poll()
    late = code is None and time.time() - job["from"] > limit
    if code is None and not late:
        return None
    if late:
        subprocess.run(["taskkill", "/PID", str(job["run"].pid), "/T", "/F"], capture_output=True)
        job["run"].wait()
        code = -1
    job["log"].close()
    text = (job["home"] / "log.txt").read_text(encoding="utf-8", errors="replace")
    bad = [line for line in text.splitlines() if BAD.search(line)]
    good = code == 0 and not bad
    print(f"{'PASS' if good else 'FAIL'} {job['test'].stem} exit={code} {time.time() - job['from']:.0f}s", flush=True)
    for line in bad[:8]:
        print("     " + line[:240], flush=True)
    return good


def run(tests, out, most, spare, limit):
    waiting = list(tests)
    active = []
    failed = []
    opened = 0.0
    while waiting or active:
        for job in list(active):
            good = finish(job, limit)
            if good is None:
                continue
            active.remove(job)
            if not good:
                failed.append(job["test"])
        room = not active or (len(active) < most and free_mb() > spare and time.time() - opened > 4)
        if waiting and room:
            active.append(launch(waiting.pop(0), out))
            opened = time.time()
        time.sleep(0.3)
    return failed


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("names", nargs="*")
    parser.add_argument("--jobs", type=int, default=3)
    parser.add_argument("--spare", type=int, default=1200)
    parser.add_argument("--limit", type=int, default=600)
    parser.add_argument("--out", default=str(ROOT / "build" / "test_runs"))
    given = parser.parse_args()
    every = sorted((ROOT / "game" / "tests").glob("test_*.gd"))
    tests = [test for test in every if not given.names or any(name in test.stem for name in given.names)]
    tests.sort(key=lambda test: -test.stat().st_size)
    out = pathlib.Path(given.out).resolve()
    from_time = time.time()
    failed = run(tests, out, given.jobs, given.spare, given.limit)
    if failed:
        print("RETRY ALONE " + " ".join(test.stem for test in failed), flush=True)
        failed = run(failed, out, 1, given.spare, given.limit)
    print(f"TESTS {len(tests)} FAILED {len(failed)} {time.time() - from_time:.0f}s " + " ".join(test.stem for test in failed), flush=True)
    sys.exit(1 if failed else 0)


main()
