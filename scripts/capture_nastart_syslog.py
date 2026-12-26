#!/usr/bin/env python3
"""Capture only Nastart syslog for a device window the operator already owns."""

import argparse
import datetime as dt
import json
import math
import os
from pathlib import Path
import selectors
import signal
import subprocess
import time


def capture(command, output, seconds, max_bytes, should_stop):
    started_at = dt.datetime.now(dt.timezone.utc).isoformat()
    started = time.monotonic()
    count = 0
    reason = "collectorExited"
    forced_stop = False
    with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          start_new_session=True) as proc:
        try:
            with selectors.DefaultSelector() as selector:
                selector.register(proc.stdout, selectors.EVENT_READ)
                while True:
                    if should_stop():
                        reason = "operatorStopped"
                        break
                    remaining = seconds - (time.monotonic() - started)
                    if remaining <= 0:
                        reason = "timeLimit"
                        break
                    if not selector.select(min(remaining, 0.2)):
                        continue
                    chunk = os.read(proc.stdout.fileno(), min(65536, max_bytes - count))
                    if not chunk:
                        break
                    if output.write(chunk) != len(chunk):
                        raise OSError("Incomplete syslog write")
                    count += len(chunk)
                    if count == max_bytes:
                        reason = "byteLimit"
                        break
        finally:
            if proc.poll() is None:
                # A normal collector can close stdout just before exiting.
                if reason == "collectorExited":
                    try:
                        proc.wait(timeout=0.2)
                    except subprocess.TimeoutExpired:
                        reason = "collectorStreamClosed"
                if proc.poll() is None:
                    proc.terminate()
                    try:
                        proc.wait(timeout=2)
                    except subprocess.TimeoutExpired:
                        forced_stop = True
                        proc.kill()
                        proc.wait()
    return {
        "startedAt": started_at,
        "endedAt": dt.datetime.now(dt.timezone.utc).isoformat(),
        "elapsedSeconds": round(time.monotonic() - started, 3),
        "bytesWritten": count,
        "requestedSeconds": seconds,
        "maximumBytes": max_bytes,
        "stopReason": reason,
        "collectorReturnCode": proc.returncode,
        "forcedStop": forced_stop,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--device", required=True, help="UDID verified in the current owned USB window")
    parser.add_argument("--output", type=Path, required=True, help="New private directory outside the repository")
    parser.add_argument("--seconds", type=float, default=120)
    parser.add_argument("--max-bytes", type=int, default=16 * 1024 * 1024)
    args = parser.parse_args()
    if not math.isfinite(args.seconds) or args.seconds <= 0:
        parser.error("--seconds must be finite and positive")
    if args.max_bytes <= 0:
        parser.error("--max-bytes must be positive")
    repo = Path(__file__).resolve().parents[1]
    directory = args.output.expanduser().resolve()
    if directory == repo or repo in directory.parents:
        parser.error("Save raw syslog outside the repository")

    stop_requested = False

    def request_stop(_signum, _frame):
        nonlocal stop_requested
        stop_requested = True

    signal.signal(signal.SIGINT, request_stop)
    signal.signal(signal.SIGTERM, request_stop)
    os.umask(0o077)
    directory.mkdir(mode=0o700, parents=True, exist_ok=False)
    command = ["idevicesyslog", "--udid", args.device, "--process", "Nastart", "--exit", "--no-colors"]
    with (directory / "syslog-private.log").open("wb", buffering=0) as output:
        try:
            report = capture(command, output, args.seconds, args.max_bytes, lambda: stop_requested)
        except OSError:
            report = {"stopReason": "captureError", "bytesWritten": os.fstat(output.fileno()).st_size}
    (directory / "syslog-capture.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    return 0 if report["stopReason"] in {"timeLimit", "byteLimit", "operatorStopped"} else 1


if __name__ == "__main__":
    raise SystemExit(main())
