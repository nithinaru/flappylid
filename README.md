<p align="center">
  <img src="docs/card.png" width="480" alt="flappy lid">
</p>

<p align="center">
  <img src="docs/demo.gif" width="360" alt="playing flappy lid">
</p>

# flappy lid

flappy bird, but you flap your macbook's lid.

no keys, no clicks. tip the lid closed a little and the bird flaps. the faster you flick it, the higher it jumps.

## how it works

- reads the built-in lid angle sensor straight from the mac's motion chip, about 120 times a second
- watches how fast the lid is closing. a quick flick past the trigger speed counts as a flap
- a harder flick gives a bigger jump, and there's a short cooldown so one flick = one flap
- pixel art, pipes and sounds are all made in code, no image or audio files
- native swift app, no extra hardware

## run it

you need a macbook with a lid angle sensor (most recent macbook pros and airs; built and tested on an m3 pro), macOS 14 or newer, and xcode or the command line tools.

```bash
git clone https://github.com/nithinaru/flappylid
cd flappylid
./run.sh
```

it builds in release mode and opens fullscreen.

## play it

open the lid partway, rest a finger on top, and flick it a little toward closed to flap. hit a pipe and it's bonk. flap to try again. your best score is saved.

**keys** (none of them fly the bird, only the lid does)

| key | does |
|---|---|
| `-` | flaps need a harder flick |
| `=` | flaps trigger more easily |
| `` ` `` | show the live lid angle |
| `F1` | film mode, for recording demos |
| `return` | look for the sensor again |
| `esc` | leave fullscreen |

if the bird flaps on its own or ignores you, nudge the trigger with `-` / `=`. it remembers your setting.

## remix it

the whole lid reading is in `LidSensor.swift`, about 40 lines, and `Flight.swift` turns lid speed into flaps. fork it and make your own lid-controlled game. if you build something, send it to me.

also see [lidcordion](https://github.com/nithinaru/lidcordion), the same sensor turned into an accordion.

## about me

i'm nithin, 18. i build weird, fun things with ai and hardware and post them on x: [x.com/nithinaru](https://x.com/nithinaru)

## license

MIT
