# trackbar

**skip songs without switching apps.**

trackbar puts spotify controls on your macbook pro’s touch bar.

![playing a track with the pause button](screenshots/playing.png)

![paused track with the play button](screenshots/paused.png)

tap the cover to open spotify. use the left side for screen brightness, keyboard lighting and volume. quit spotify to restore your usual touch bar.

## install

requires a touch bar, macos 13 or later, spotify desktop and the xcode command line tools.

```sh
git clone https://github.com/vishruthb/trackbar.git
cd trackbar
./build.sh --install
```

open spotify and allow trackbar to control it. trackbar runs without a dock or menu bar icon. for automatic startup, add trackbar to system settings → general → login items.

## performance on intel macs

a one-second timer checks spotify **3,600 times an hour**. pause a song and the timer keeps running. trackbar listens for playback changes so the cpu can sleep between updates.

trackbar used **14.6 ms of cpu time** in a minute of playback.

| app | cpu | memory |
| :--- | ---: | ---: |
| trackbar 1.3 | 0.024% | 11.9 mib |
| pock + spotify playing | 0.247% | 19.3 mib |
| muse bar (compact) | 0.456% | 17.0 mib |
| pock without progress or icon animation | 0.575% | 20.9 mib |

i tested each setup for 60 seconds on a 2019 16-inch intel i9 macbook pro. cpu is a percentage of one core. memory is the main app’s average footprint. pock still scrolled the song title in the last run.

[benchmark details](benchmarks/) / [raw samples](benchmarks/samples.csv)

## compatibility

trackbar recreates seven system keys on a 1004 × 30 point touch bar. it uses private macos apis, so check compatibility after macos updates. run `./build.sh --test` to test the controls without changing playback.
