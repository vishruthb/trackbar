"""recalculate the readme table from the raw one-second samples."""

import csv
import statistics
from pathlib import Path

runs = {
    "TrackBar": "trackbar 1.3",
    "PockDefault": "pock + spotify playing",
    "MuseSteady": "muse bar (compact)",
    "PockSettled": "pock without progress or icon animation",
}

with Path(__file__).with_name("samples.csv").open(newline="") as source:
    samples = list(csv.DictReader(source))

print("| app | cpu | memory |")
print("| :--- | ---: | ---: |")
for run, label in runs.items():
    rows = [row for row in samples if row["Run ID"] == run]
    assert len(rows) == 60 and rows[-1]["Spotify events since start"] == "0"
    elapsed = float(rows[-1]["Elapsed seconds"])
    cpu_ms = float(rows[-1]["CPU time since start (ms)"])
    percent = 100 * cpu_ms / (elapsed * 1000)
    memory = statistics.mean(float(r["Physical footprint (MiB)"]) for r in rows)
    print(f"| {label} | {percent:.3f}% | {memory:.1f} mib |")
