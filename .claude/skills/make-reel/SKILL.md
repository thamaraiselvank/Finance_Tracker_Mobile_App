---
name: make-reel
description: Make or change a Money Mani Instagram Reel (funny cartoon money video, always in both Tamil and English) with clear voice, captions and music. Use when the user asks for the next video, a new reel, a change to a reel, or what videos are done or pending.
---

# Make a Money Mani Reel

Everything lives in `marketing/` (git-ignored, only on this PC). Run commands
from `marketing/` in Git Bash. It is all free and offline; do not use paid
generators unless the user asks.

**Two styles (since 2026-12-14):** the old 2D cartoons are in `marketing/2d-cartoon/` (pass
`2d-cartoon/NN-short-name` wherever a command below says `NN-short-name`). New videos are
realistic 3D, in `marketing/3d-realistic/`: the user makes the clips in Google Flow from Claude's
prompts (`3d-realistic/FLOW-PROMPTS.md`), and Claude adds voices, captions, ₹ numbers, name tags
and the end screen.

**Every video is made twice, in Tamil and in English.** One folder per video:

```text
NN-short-name/
├── script.json, scenes.js     shared by both languages
├── tamil/                     Money-Mani-NN-tamil.mp4, -no-voice.mp4, cover.jpg, caption.txt
├── english/                   Money-Mani-NN-english.mp4, -no-voice.mp4, cover.jpg, caption.txt
└── work/<language>/           temporary files
```

## Steps
1. **Read `marketing/CLAUDE.md`**: rules, the list of videos, what is pending. Pick the video the user asked for, or the first PENDING one. Then read its story in `marketing/SEASON-1.md` and the `profile.md` of everyone in it. Nobody may appear before their first episode.
2. **Make the folder** with `script.json` and `scenes.js` (copy the shape of `01-salary-enga-pochu/`).
3. **Sound first**, because the pictures follow its timing. Run in the background: it can take more than 10 minutes.
   `PYTHONUTF8=1 tools/py/Scripts/python engine/sound.py NN-short-name tamil` and again with `english`
   It makes several takes of each line and keeps the one speech recognition understands best.
   - Any line under 0.7, or an important word heard wrong: pick a simpler word, use everyday spoken Tamil, or slow it (`"slow": 1.2` or more).
   - The voice must be 15 dB or more above the music. Fix any "longer than its space" warning.
   - If it says "using the smaller listener", memory was low and the Tamil scores cannot be trusted: run it again.
4. **Pictures**: `node engine/render.js NN-short-name tamil frames 0.5,2,4,...` then look at `work/tamil/sheet.png`. Do the same for `english`. Check every scene for overlaps, cut-off text and wrong sums, that no Tamil words are left in the English one, and that nothing important is above y=180 or below y=1600 (Instagram covers those).
5. **Final**: `bash engine/make.sh NN-short-name NN <cover second>` makes both languages (a few minutes, run in the background). Check the length, 1080x1920 size, sound (about -14 LUFS; `make.sh` evens it out) and `work/<language>/final.png`.
6. **Captions**: write `tamil/caption.txt` (Tanglish, with the voice credit line) and `english/caption.txt` (English, no credit needed). Each has a hook question, "tag a friend", a follow line and 5 to 8 hashtags.
7. **Update the status table** in `marketing/CLAUDE.md`.
8. **Tell the user** which two MP4s to open, and that Claude cannot hear them, so they should listen before posting.

## script.json
- `duration` seconds, `takes` (6 to 8, Tamil only).
- `voice.tamil` {engine piper, model, speaker, pitch, slow}. Mani is `ta_IN-google-medium`, speaker 28, pitch 1.04, slow 1.12. Other speakers: 23 to 39 male, 0 to 22 female. `ta_IN-rasa_female-medium` (no speaker number, credit AI4Bharat Rasa, CC BY 4.0) is a clear woman's voice.
- `voice.english` {engine kokoro, voice, lang, pitch, slow}. Mani is `hm_omega`. Compare others with `engine/voice_test.py`. Women: `hf_alpha`, `hf_beta`.
- `lines`: `a` start, `max` seconds it may take (both languages must fit), then `tamil` {text Tanglish caption, sub small English line, say in **Tamil script** with numbers as words, optional slow} and `english` {text, say, optional slow}.
- `music`: [start, end, style]. Styles: party, rush, sad, sneaky, light.
- `sfx`: [time, name, volume]. Names: whoosh, coin, slide, fall, up, boing, ding, thud, scribble.
- Leave about 0.3 seconds between lines and do not put loud effects on top of them.

## scenes.js
Plain canvas code at 1080x1920. Define `render(t)`; optional `window.overlay=t=>flash(t,[cut times])`. Captions are drawn for you from the lines.
- **Words inside the pictures**: `say('Tamil words','English words')`. The end badge uses `HERO`.
- Maths: `p(t,a,b)` 0 to 1 between two times, `ease`, `inout`, `back` (bouncy), `lerp`, `rnd`.
- Scene: `rays(colour,colour,t)`, `floor(colour,y)`, `shadow`, `calendar`, `pill(balance,x,y)`, `badge`, `bill`, `notebook`, `bulb`, `magnifier`, `note`, `coin`, `PROPS.house/biryani/bag/cab/popcorn`.
- Friends: `person('sekar'|'priya'|'elango'|'siva'|'thatha', x,y,size,{...})` takes the same options as `hero`, plus `hold:false` and Sekar's `shades:'head'`. Looks are in `marketing/characters/`; change them there, then run `node engine/characters.js`.
- End of every video: `endScreen(t,t0)`, with 3 seconds or more left. Also in `kit2.js`: `logo`, `endTitle`, `wallet`, `moth`, `bubble`, `coinMan`, `teaShop`, `chalkboard`, `sticker`, `PROPS.tea/snacks/auto`.
- `hero(x,y,size,{rich,outfit,notes,empty,eyes,brow,look,armL,armR,bendL,bendR,step,r,sx,sy,crown,glasses,chain,sweat,tear,sad,mess,stubble,pale,...talk(t)})`. Feet are at y, about 720 tall at size 1 (0.95 fits under the balance with a crown). What each option does is at the top of `engine/hero.js`. `talk(t)` moves the mouth with the voice.
- Put new reusable props in `engine/kit.js` and other people in `engine/hero.js`, not in the video.
- Captions take y 250 to 600, so keep pictures below that. Draw icons yourself (no emoji, no brand logos).

## More than one person talking (EP 2 onwards)
In `script.json` use `voices` instead of `voice`: `{"mani": {"tamil": {...}, "english": {...}}, "sekar": {...}}`, and give each line a `who` (mani if left out). In scenes use `talk(t,'sekar')` so only that person's mouth moves. The strong caption words take the speaker's colour (`CAPCOL` in `kit.js`; add new people there). Copy `02-just-20-dhaane/`.
Voices are chosen when a person first appears: `engine/voice_test_tamil.py <out> <pitch> <slow> <speakers...>` (change its lines `L` to that person's; 15 minutes or more for all) and `engine/voice_test.py` for English. Use a clear one that is far from the others in pitch, write it in `profile.md`, and leave samples in `characters/NN-name/voices/` for the user.
Speech recognition mishears very short openings ("Vaa da, tea", "Snacks!"), and cannot say some English words in Tamil ("Budget", "friend", "recharge"): test a doubtful word first. Start a line with a whole phrase ("Tea kudikkalaam!", "Samosa!").
**A new friend** always gets the 3-second `friendIntro(t,who)` at the start of their first video (Mani: "Ivan en nanban, ...!"), and Mani says their name again later; a friend coming back gets `nameTag(t,t0,who,x,y)`. Rules: "How to introduce a friend" in `marketing/CLAUDE.md`. Look at the intro closely (pose, hands, band) the first time each person uses it.
Never switch the whole background light and dark many times a second.

## App videos only (12 onwards)
Copy `engine/app_capture_test.dart.txt` to `mobile/test/promo_capture_test.dart`, change the made-up data, run
`flutter test test/promo_capture_test.dart --dart-define=OUT=<absolute path to NN-short-name/shots>`,
then move it out of `mobile/test` again. In scenes.js set `window.VIDEO={shots:{inbox:95}}` and draw with `phone(x,y,size,tilt,SHOTS.inbox[i],nextFrame,k)`.

## If tools/ is missing
```bash
cd marketing/tools && python -m venv py && py/Scripts/python -m pip install imageio-ffmpeg numpy pillow piper-tts faster-whisper kokoro-onnx
mkdir -p cap voices && (cd cap && npm init -y && npm i puppeteer-core)
B=https://huggingface.co/rhasspy/piper-voices/resolve/main/ta/ta_IN/google/medium
for f in ta_IN-google-medium.onnx ta_IN-google-medium.onnx.json; do curl -fL -o voices/$f $B/$f; done
K=https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0
for f in kokoro-v1.0.int8.onnx voices-v1.0.bin; do curl -fL -o voices/$f $K/$f; done
```
Google Chrome must be installed. If `marketing/engine` itself is lost, it must be rebuilt: it is not in git.
Long shell commands get cut off here (and heredocs then fail), so write files with the Write tool. Do not add `rm` to long commands: move old files to `marketing/old/`.
