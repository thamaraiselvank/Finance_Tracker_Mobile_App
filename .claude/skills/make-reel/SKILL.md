---
name: make-reel
description: Make or change a Purse Anna Instagram Reel (funny Tamil/Tanglish cartoon money video) with clear voice, captions and music. Use when the user asks for the next video, a new reel, a change to a reel, or what videos are done or pending.
---

# Make a Purse Anna Reel

Everything lives in `marketing/` (git-ignored, only on this PC). Run commands
from `marketing/` in Git Bash. It is all free and offline; do not use paid
generators unless the user asks.

## Steps
1. **Read `marketing/CLAUDE.md`**: rules, the list of videos, what is pending. Pick the video the user asked for, or the first PENDING one.
2. **Make the folder** `marketing/NN-short-name/` with `script.json` and `scenes.js` (copy the shape of `01-salary-enga-pochu/`).
3. **Sound first**, because the pictures follow its timing:
   `PYTHONUTF8=1 tools/py/Scripts/python engine/sound.py NN-short-name`
   It makes several takes of each line and keeps the one speech recognition understands best.
   - Any line under 0.7, or an important word heard wrong: respell it in everyday spoken Tamil, slow it (`"scale": 1.2` or more) or pick a simpler word.
   - The voice must be 15 dB or more above the music. Fix any "longer than its space" warning.
4. **Pictures**: `node engine/render.js NN-short-name frames 0.5,2,4,...` then look at `work/sheet.png`. Check every scene for overlaps, cut-off text, wrong sums, and that nothing important is above y=180 or below y=1600 (Instagram covers those).
5. **Final**: `bash engine/make.sh NN-short-name Purse-Anna-NN <cover second>`. Check that the length, 1080x1920 size and sound (about -14 LUFS) are right. Look at a sheet of frames from the finished MP4.
6. **Caption**: write `caption.txt` (hook question, "tag a friend", follow line, 5 to 8 hashtags, the voice credit).
7. **Update the status table** in `marketing/CLAUDE.md`.
8. **Tell the user** which MP4 to open, and that Claude cannot hear it, so they should listen before posting.

## script.json
- `duration` seconds, `takes` (6 to 8), `voice` {model, speaker, pitch, scale}. Anna is `ta_IN-google-medium`, speaker 28, pitch 1.04, scale 1.12. Another character can use another speaker: 23 to 39 are male, 0 to 22 female. `ta_IN-rasa_female-medium` (no speaker number) is a clear woman's voice.
- `lines`: `a` start, `max` seconds it may take, `text` Tanglish caption, `en` small English line, `say` the same words in **Tamil script** (numbers as words), optional `scale`.
- `music`: [start, end, style]. Styles: party, rush, sad, sneaky, light.
- `sfx`: [time, name, volume]. Names: whoosh, coin, slide, fall, up, boing, ding, thud, scribble.
- Voice carries the story: leave about 0.3 seconds between lines and do not put loud effects on top of them.

## scenes.js
Plain canvas code at 1080x1920. Define `render(t)`; optional `window.overlay=t=>flash(t,[cut times])`. Captions are drawn for you from the lines.
- Maths: `p(t,a,b)` 0 to 1 between two times, `ease`, `inout`, `back` (bouncy), `lerp`, `rnd`.
- Scene: `rays(colour,colour,t)`, `floor(colour,y)`, `shadow`, `calendar`, `pill(balance,x,y)`, `badge`, `bill`, `notebook`, `bulb`, `magnifier`, `note`, `coin`, `PROPS.house/biryani/bag/cab/popcorn`.
- `anna(x,y,size,{fat,notes,eyes,brow,look,armL,armR,bendL,bendR,step,r,sx,sy,crown,glasses,chain,sweat,tear,sad,skin,dark,...talk(t)})`. Feet are at y. `fat` is 0 to 1. `eyes`: open, happy, shock, tired, dead. `talk(t)` moves the mouth with the voice.
- Put new reusable props in `engine/anna.js`, not in the video.
- Captions take y 250 to 600, so keep pictures below that. Draw icons yourself (no emoji, no brand logos).

## App videos only (12 onwards)
Copy `engine/app_capture_test.dart.txt` to `mobile/test/promo_capture_test.dart`, change the made-up data, run
`flutter test test/promo_capture_test.dart --dart-define=OUT=<absolute path to NN-short-name/shots>`,
then **delete it from mobile/test**. In scenes.js set `window.VIDEO={shots:{inbox:95}}` and draw with `phone(x,y,size,tilt,SHOTS.inbox[i],nextFrame,k)`.

## If tools/ is missing
```bash
cd marketing/tools && python -m venv py && py/Scripts/python -m pip install imageio-ffmpeg numpy pillow piper-tts faster-whisper
mkdir -p cap voices && (cd cap && npm init -y && npm i puppeteer-core)
B=https://huggingface.co/rhasspy/piper-voices/resolve/main/ta/ta_IN/google/medium
for f in ta_IN-google-medium.onnx ta_IN-google-medium.onnx.json; do curl -fL -o voices/$f $B/$f; done
```
Google Chrome must be installed. If `marketing/engine` itself is lost, it must be rebuilt: it is not in git.
Long shell commands get cut off here, so write files with the Write tool.
