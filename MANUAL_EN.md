# KAI Mayday, user guide

Version 1.11.0 for Mac, 0.4 for Windows. Po slovensky: [NAVOD.md](NAVOD.md)

## 1. What you need

| | Mac | Windows |
|---|---|---|
| Computer | Apple chip (M1 or newer) | 64-bit processor |
| System | macOS 26 or newer | Windows 10 or 11 |
| Memory | 16 GB recommended | 16 GB recommended |
| Free space | about 5 GB | 12 GB |
| Graphics card | not needed | NVIDIA makes it faster, not required |
| Microphone | the built-in one is enough, a headset is better | same |
| Internet | only for installation | only for installation |

It has been tested only on a MacBook Pro M5 Pro with 24 GB. It has not yet run on a real Windows PC. The 16 GB figure is an estimate.

There is no app for iPhone, iPad, Android or Linux yet.

## 2. Installation

### Mac
There is no ready-made installer yet, the app is built from its folder. Install Python 3.11 first.

1. Apple tools:
```bash
xcode-select --install
```
2. Speech recognition environment:
```bash
python3.11 -m venv ~/whisper-env/venv
```
```bash
~/whisper-env/venv/bin/pip install openai-whisper==20250625
```
3. In the `mayday` folder:
```bash
./postav.sh
```
4. Open **KAI Mayday** and allow the microphone and folder access. The speech model (1.5 GB) is downloaded on first start.

Voice recognition needs the ECAPA model (83 MB) in `modely/ecapa`. Without it, and until the app knows your voice, you confirm every dictation with Send.

The app starts in Slovak. Switch it in **Nastavenia → Jazyk okna → English**, and the speech in **Speech language → English**.

### Windows
1. Extract the whole ZIP (right click, Extract All).
2. Double-click `Instaluj.cmd`. Windows may warn you, the package is not signed yet. The installer's messages are in Slovak.
3. Wait while Python, the libraries and the model are downloaded. The app then starts by itself.
4. If it cannot hear you: Settings, Privacy & security, Microphone, allow desktop apps.

The app starts in Slovak. Switch it with **Jazyk okna** and **Jazyk reči** in the window.

To remove it, run `Odinstaluj.cmd`. It also deletes the learned voice and saved dictations.

## 3. First start
1. Talk about anything for about half a minute, in your normal voice, somewhere quiet. The app learns your voice.
2. Keep **Strict voice check** on.

You can teach it again with **Learn my voice**. On a Mac it asks for your fingerprint.

## 4. Using it

### Dictation
1. Say **Mayday** and wait for the reply or the tone.
2. Say what you want.
3. Say **over and out**. The text is sent.

On Windows, first click into the text field in Claude or ChatGPT. In the desktop app the text is pasted by itself; in a browser, check it and click **Paste into**.

### Conversation (Mac only)
Click **Conversation** or say “Mayday, conversation”. Speak normally; after a short silence the sentence is sent by itself. Say “end conversation” to finish. It also ends after two minutes of silence.

Answers currently need a connected agent. Without one, only dictation works.

### What you can say

| English | Slovak | What happens |
|---|---|---|
| Mayday | Mayday | starts dictation |
| over and out | koniec | sends the dictation |
| Mayday, conversation | Mayday, rozhovor | starts a conversation |
| end conversation | koniec rozhovoru | ends the conversation |
| full screen | na celú obrazovku | enlarges the sample |
| next sample | ďalšia ukážka | next sample |
| previous sample | predošlá ukážka | previous sample |
| close | zavri | closes the sample |
| read it | prečítaj to | reads the open file aloud |
| stop | stop | stops reading the file |
| close file | zavri súbor | closes the open file |
| close all files | zavri všetky súbory | closes all files |

All rows except the first two are Mac only. The sample commands work only during a conversation. The last four work only while a file is open. English passed a test with a synthetic voice, a live speaker has not tried it.

### Reading files (Mac only)
Click **Open file** or a sample that contains text. It opens txt, md, pdf, csv and code. You can enlarge the text, search, copy and have it read aloud. If you select something, only that is read. Close it with the button or Esc. The file is never changed.

There is a short pause after each part, when the microphone can hear “stop”. The **Stop** button is more reliable. Slovak is read by KAI Voice Emotion, other languages by the system voice.

### Buttons
- **Send:** the app is not sure it is you, or sending failed. The text stays in the window until you send or discard it. Unsent text is offered again after a restart, for up to one day.
- **Interrupt:** the agent goes quiet at once (Mac, Cmd and full stop).
- **Discard:** the dictation is not sent.
- **Turn off:** switches the microphone off. Closing the window does the same.

### Settings
- **Assistant** (Mac): Claude or ChatGPT. With ChatGPT the text is copied and the app opens, press ⌘V. Only Claude can hold a conversation.
- **Sleep (Mac):** after 15 minutes without speech about 2.5 GB of memory is released. The microphone keeps listening and the first sentence is not lost, but the reply may come a few seconds later. Change the minutes with `spanok_min` in `nastavenia.json`, 0 turns sleep off.
- **Window language:** Slovak or English.
- **Speech language:** separate from the window. Besides Slovak and English, commands are in English for now and dictation ends with “over and out”. German was tried only with a synthetic voice, the others not at all.
- **Start and end words:** you can change them. Pick words you do not normally say.
- **Only when addressed** (Mac): a conversation takes only sentences with the name Claudia, Kai or Mayday, and for a short time after an answer also without it. Useful when more people are in the room.
- **Interrupt by voice** (Mac): headphones only. It is unreliable with a loudspeaker.
- **Delete texts:** Mac after 7, 30 or 90 days, Windows after 30. Only new texts, permanently.

## 5. If something does not work

| What you see | What to do |
|---|---|
| No reaction to Mayday | Check for “Waiting for the word Mayday” and that the microphone bar moves. |
| “strange or uncertain voice” | Speak closer and calmly. If it keeps happening, teach your voice again. |
| It writes down other people | Turn on Strict voice check and Only when addressed. |
| “No answer within a minute” | The agent is not running or is busy. The text is saved. |
| “Speech recognition stopped” | Turn it off and on. Details are in `chyby.log`. |

## 6. Privacy
Sound is not stored and does not leave the computer. Texts and numbers describing your voice are stored. When you paste or send a text to Claude or ChatGPT, that service receives it.

**The voice check is not a lock.** A recording or a very similar voice can pass. Do not confirm payments, deletion or publishing by voice.
