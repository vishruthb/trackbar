# trackbar

spotify on your macbook pro’s touch bar, even when another app is in front.

![playing with brightness, volume, album art, track details and playback controls](screenshots/playing.png)

![paused with the play button ready](screenshots/paused.png)

tap the cover to bring spotify forward. skip tracks or pause on the right. adjust screen brightness, keyboard backlighting and volume on the left. quit spotify to get your usual touch bar back.

## install

you’ll need a macbook pro with a touch bar, macos 13 or later, spotify desktop and the xcode command line tools.

```sh
git clone https://github.com/vishruthb/trackbar.git
cd trackbar
./build.sh --install
```

open spotify and allow trackbar to control it when prompted. trackbar runs without a dock or menu bar icon. to start it at login, add trackbar from your applications folder to system settings → general → login items.

## why every wakeup matters

on an intel macbook pro, i want the cpu to stay idle when the music is paused. checking spotify once a second would still mean **3,600 checks an hour**. trackbar listens for playback changes instead and downsamples album art to 60 pixels.

during one minute of playback, trackbar used **14.6 milliseconds of cpu time**.

| app | cpu | memory |
| :--- | ---: | ---: |
| trackbar 1.3 | 0.024% | 11.9 mib |
| pock + spotify playing | 0.247% | 19.3 mib |
| muse bar (compact) | 0.456% | 17.0 mib |
| pock without progress or icon animation | 0.575% | 20.9 mib |

each row covers 60 seconds on a 2019 16-inch intel i9 macbook pro. cpu is a percentage of one core. memory is the main app’s average physical footprint. pock’s title still scrolled in the last run, even with icon animation off.

[how i measured it](benchmarks/) / [raw samples](benchmarks/samples.csv)

## compatibility

the layout fits the 1004 × 30 point touch bar. it recreates seven system keys and uses private macos apis that may change with updates. run `./build.sh --test` to check the controls without changing playback.
