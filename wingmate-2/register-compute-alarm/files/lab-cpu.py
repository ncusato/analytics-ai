"""Five-minute CPU exercise for a small, disposable OCI Linux VM. No dependencies."""
import datetime
import http.client
import multiprocessing
import os
import re
import sys
import time


def stamp():
    return datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds")


def metadata_id():
    conn = http.client.HTTPConnection("169.254.169.254", timeout=3)
    try:
        conn.request("GET", "/opc/v2/instance/id", headers={"Authorization": "Bearer Oracle"})
        response = conn.getresponse()
        if response.status != 200:
            raise ValueError("OCI instance metadata unavailable")
        return response.read(512).decode("ascii").strip()
    finally:
        conn.close()


def validate(expected, actual, cpus):
    if not re.fullmatch(r"ocid1\.instance\.oc1\.[a-z0-9.-]+", expected) or expected != actual:
        raise ValueError("Instance OCID mismatch; no workload started")
    if not 1 <= cpus <= 4:
        raise ValueError("Use a disposable VM with 1 to 4 logical CPUs")


def worker(end):
    while time.monotonic() < end:
        busy_until = min(end, time.monotonic() + 0.075)
        while time.monotonic() < busy_until:
            pass
        time.sleep(0.025)


def run():
    if len(sys.argv) != 2 or sys.platform != "linux" or os.geteuid() == 0:
        raise ValueError("Run as a non-root Linux user: python3 lab-cpu.py INSTANCE_OCID")
    cpus = os.cpu_count() or 0
    validate(sys.argv[1], metadata_id(), cpus)
    print("START UTC", stamp(), "workers:", cpus, "limit: 300 seconds", flush=True)
    end = time.monotonic() + 300
    children = []
    try:
        for _ in range(cpus):
            child = multiprocessing.Process(target=worker, args=(end,))
            child.start()
            children.append(child)
        for child in children:
            child.join()
        if any(child.exitcode != 0 for child in children):
            raise ValueError("A worker exited early; check telemetry before continuing")
    finally:
        for child in children:
            if child.is_alive():
                child.terminate()
        for child in children:
            child.join()
        print("STOP UTC", stamp(), flush=True)


if __name__ == "__main__":
    try:
        run()
    except (ValueError, OSError, KeyboardInterrupt) as err:
        sys.exit(str(err) or "Stopped")
