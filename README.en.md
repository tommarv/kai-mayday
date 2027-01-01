<img src="web/icon.svg" width="96" alt="">

# KAI Mayday

[Slovensky](README.md)

Say **“Mayday”**, speak, then say **“koniec”** (Slovak for “the end”). The app turns your speech into text on your own computer and passes it to an AI agent such as Claude.

**Status: test version 1.13.0 for Mac.** It has not been tested on another computer yet. See the [manual](MANUAL_EN.md).

## What it does

- takes dictation and free conversation in Slovak
- estimates whether the right person is speaking and holds back uncertain sentences
- shows questions with buttons and a chance to undo
- shows text, photos, sound, video and web pages in its own window

## What it does not do

- The voice check is **not a lock**. A recording or a similar voice can pass.
- Interrupting the agent by voice works only with headphones. The Interrupt button is reliable.
- The window and commands are available in English, but English speech has not been tested with a live speaker.

## Systems

| System | Status |
|---|---|
| macOS 26 or later, Apple silicon | in use |
| Windows | test version 0.6, not yet run on Windows |
| Android 13 or later | test version 0.3.1, emulator only so far; Slovak on the phone unverified |
| iPhone | project prepared, not built yet |

## Privacy

On Mac and Windows, audio is not stored or sent. On Android only the phone itself transcribes it. If it cannot, dictation does not start. The finished text goes to the agent you choose. This repository contains no voice profiles or recordings.

## Licence

**Free 30-day demo, then €10 per device per year.** Sales are not open yet. See [LICENSE.en.md](LICENSE.en.md) and the [third-party list](THIRD_PARTY.en.md).

© 2026–2027 Marv Technologies s. r. o. All rights reserved.
