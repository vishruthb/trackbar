# playback benchmark

2019 16-inch macbook pro, intel core i9-9880h, macos 26.6. spotify desktop played music in the background. one touch bar app ran at a time.

the [raw samples](samples.csv) include warm-up, overlapping windows, and a separate sample of pock’s startup helper. the table uses one 60-second window per configuration with no track changes. the songs and title lengths varied.

| run | configuration |
| --- | --- |
| trackbar | trackbar 1.3 with the seven system controls |
| pockdefault | pock 0.9.0-22 with only spotify playing 1.1, default settings |
| musesteady | muse bar 4.3.4 in its compact control strip mode |
| pocksettled | same pock widget with progress and icon animation off. the title resumed scrolling near the end |

## reading the numbers

- cpu is the main process’s user and system cpu time divided by elapsed time, as a percentage of one core. the sampler used macos process resource counters once per second.
- memory is the mean physical footprint across those 60 samples, in mebibytes. spotify, system services and separate helper processes are excluded.
- pock’s separate startup helper used 12.5 mib while waiting for permission in a 10-second check. that’s a setup measurement.
- the first 30 seconds of the last run averaged 0.016% cpu. the full minute averaged 0.575%. a scrolling title can make a short sample look very different.

run `python3 benchmarks/summary.py` from the repo root to rebuild the table. these are observations on one mac. the test did not measure battery life or temperature.
