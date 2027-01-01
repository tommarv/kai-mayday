# KAI Mayday, user guide

Version 1.14.0 for Mac, 0.7 for Windows, 0.4 for Android, 0.7 for iPhone. Po slovensky: [NAVOD.md](NAVOD.md)

## 1. What you need

| | Mac | Windows |
|---|---|---|
| Computer | Apple chip (M1 or newer) | 64-bit processor |
| System | macOS 26 or newer | Windows 10 or 11 |
| Memory | 16 GB recommended | 16 GB recommended |
| Free space | 8 GB | 12 GB |
| Graphics card | not needed | NVIDIA makes it faster, not required |
| Microphone | the built-in one is enough, a headset is better | same |
| Internet | only for installation | only for installation |

It has been tested only on a MacBook Pro M5 Pro with 24 GB. It has not yet run on a real Windows PC. The 16 GB figure is an estimate.

There are test versions for Android and iPhone. There is no app for iPad or Linux yet.

**Android:** speech is transcribed on the phone only and the audio never leaves it. Dictation therefore needs **Android 13 or newer** and a phone that can transcribe the chosen language by itself. If the phone offers the language for download, the app asks first. If the phone cannot do it, the app says so and does not record. Typing, copying and sending text works from Android 8. We do not know yet which phones can transcribe Slovak. Google does not name it in its [published lists](https://developers.google.com/ml-kit/genai/speech-recognition/android) (as of 1 January 2027).

**iPhone (0.6):** it is not in the App Store and we cannot offer a download for iPhone yet. If you have a Mac, you can build it from source. You need an iPhone with iOS 18 or newer, Xcode and an Apple account. A free account is enough, the app then works for 7 days and has to be installed again. The window and the action names are in Slovak.

1. Open `iphone/KAI Mayday.xcodeproj` in Xcode.
2. Choose your team in **Signing & Capabilities** for both targets, KAI Mayday and MaydayWidget. If the identifier is taken, use your own. The widget identifier must start with the app identifier.
3. Connect the iPhone by cable, turn on Developer Mode on it and press **Run** in Xcode.
4. On the iPhone open **Settings → General → VPN & Device Management** and trust your account.

Tap **Mayday**, speak and say "koniec" (with English selected, "over and out"). Speech is transcribed on the iPhone only and the audio never leaves it. Slovak works on an iPhone 17 Pro, other models have not been tried. The widget starts dictation with a tap, it does not listen.

**Ask Claude and hear the answer without copying:** set up a shortcut named **Mayday** once, see [the step by step guide](SHORTCUT_IPHONE.md).

This works on an iPhone 17 Pro. The yellow button should start the same shortcut after "koniec". The yellow button has not been tried live yet. Starting by voice through **Settings → Accessibility → Vocal Shortcuts** has not been tried yet either.

**ChatGPT:** hearing the answer does not work yet. The ChatGPT actions in Shortcuts that we tried on 1 January 2027 only open the app and return no answer. With ChatGPT selected, the text is copied and ChatGPT opens when you finish. Paste the text there and send it.

## 2. Installation

### Mac
**Package:** extract `KAI_Mayday_Mac_1.14.0.zip`, open `Instaluj.command` and follow `CITAJ.txt`. The installer's messages are in Slovak. It has not been tried on another Mac yet.

**From source:** install Python 3.11 first.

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

On first start choose English in the top right corner of the first question. You can change it later in **Settings**.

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

You can start without saying Mayday: use the **Dictate** button or the shortcut **⌃⌥M** (Control, Option, M) in any app (Mac). Press it again to send the text. The app must be turned on, and your voice is checked in the same way.

If you forget to say the end words, the dictation ends by itself after three minutes of silence. The text is not sent, it waits in the window.

On Windows, first click into the text field in Claude or ChatGPT. In the desktop app the text is pasted by itself; in a browser, check it and click **Paste into**.

### Conversation (Mac only)
Click **Conversation** or say “Mayday, conversation”. Speak normally; after a short silence the sentence is sent by itself. Say “end conversation” to finish. It also ends after two minutes of silence.

Answers currently need a connected agent. Without one, only dictation works.

### What you can say

| English | Slovak | What happens |
|---|---|---|
| Mayday | Mayday | starts dictation |
| over and out | koniec | sends the dictation |
| new line | nový riadok | continues on a new line |
| new paragraph | nový odsek | leaves an empty line |
| delete last sentence | zmaž poslednú vetu | deletes the last sentence of the dictation |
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

New line, new paragraph and deleting work only during dictation. Say them on their own, with a short pause before and after. In the middle of a sentence they are ordinary words. The commands from the conversation row down are Mac only. The sample commands work only during a conversation. The last four work only while a file is open. English passed a test with a synthetic voice, a live speaker has not tried it.

### Reading files (Mac only)
Click **Open file** or a sample that contains text. It opens txt, md, pdf, csv and code. You can enlarge the text, search, copy and have it read aloud. If you select something, only that is read. Close it with the button or Esc. The file is never changed.

There is a short pause after each part, when the microphone can hear “stop”. The **Stop** button is more reliable. Slovak is read by KAI Voice Emotion, other languages by the system voice.

### Buttons
- **Dictate** (Mac): starts dictation without saying Mayday.
- **Menu bar icon** (Mac): shows whether the app is listening. You can dictate from it, copy the last dictation, and turn the app on or off.
- **Send:** the app is not sure it is you, or sending failed. On the Mac you can correct the text first. It stays in the window until you send or discard it. Unsent text is offered again after a restart, for up to one day.
- **Interrupt:** the agent goes quiet at once (Mac, Cmd and full stop).
- **Discard:** the dictation is not sent.
- **Turn off:** switches the microphone off. Closing the window does the same.

### Settings
- **Assistant** (Mac): where the text goes. The app asks on first start. **Clipboard** is the default: the text is copied and you paste it anywhere with ⌘V. **ChatGPT** also opens. **Claude** needs a Claude Code agent, otherwise the text stays in a folder and nobody reads it. Only Claude can hold a conversation.
- **Dictionary** (Mac): what the computer gets wrong and what it should write, for example `ja blko = Jablko`. It works on whole words, add other word forms separately.
- **Show the text for correction before sending** (Mac): the dictation waits in the window until you check it and click **Send**. Off by default.
- **Sleep (Mac):** after 15 minutes without speech about 2.5 GB of memory is released. The microphone keeps listening and the first sentence is not lost, but the reply may come a few seconds later. Change the minutes with `spanok_min` in `nastavenia.json`, 0 turns sleep off.
- **Window language:** Slovak or English.
- **Speech language:** separate from the window. Besides Slovak and English, commands are in English for now and dictation ends with “over and out”. German was tried only with a synthetic voice, the others not at all.
- **Start and end words:** you can change them. Pick words you do not normally say.
- **Only when addressed** (Mac): a conversation takes only sentences with the name Claudia, Kai or Mayday, and for a short time after an answer also without it. Useful when more people are in the room.
- **Interrupt by voice** (Mac): headphones only. It is unreliable with a loudspeaker.
- **Delete texts:** Mac after 7, 30 or 90 days, Windows after 30. Only new texts, permanently.

## 5. Demo and licence
The **demo** lasts 30 days from the first start and can do everything. No account or card is needed. During the last 7 days the window shows how many are left.

A **licence** costs €10 per device and year:
1. Open **Settings → Licence…** (Windows and Android: the button in the window).
2. Click **Buy a licence**. An e-mail with the device code opens and you send it yourself. The terms and conditions are linked next to it.
3. After payment you receive a key in the form KAI-XXXXX-XXXXX-XXXXX-XXXXX. Paste it into the field and click **Enter key**.
4. The marvtechnologies.sk page opens. Click **Check the key**. This needs the internet once.
5. On a phone tap **Back to KAI Mayday**. On a computer click **Copy the licence** and paste it into the same field.

The first check ties the key to one device and the page refuses it on any other. The year runs from the day of the check. If you get a new phone or computer, write to info@marvtechnologies.sk.

A reminder appears two weeks before the end. The licence does not renew by itself. If you enter an older key by mistake, the longer one stays.

After it ends, you cannot start a new dictation or conversation. A dictation in progress is finished and everything else keeps working. The app itself sends nothing. Only a fingerprint of the key and the device code go to marvtechnologies.sk, and only when you click Check the key on the page. After that the licence is checked on the device alone. While the window says keys are not issued yet, only the demo runs.

The demo start and the key stay on the computer after uninstalling. On a phone they are deleted with the app, so keep the key.

## 6. If something does not work

| What you see | What to do |
|---|---|
| No reaction to Mayday | Check for “Waiting for the word Mayday” and that the microphone bar moves. |
| “strange or uncertain voice” | Speak closer and calmly. If it keeps happening, teach your voice again. |
| It writes down other people | Turn on Strict voice check and Only when addressed. |
| “No answer within a minute” | The agent is not running or is busy. The text is saved. |
| “Speech recognition stopped” | Turn it off and on. Details are in `chyby.log`, from the previous run in `chyby_predosle.log`. |
| “The microphone is muted” | Turn on the microphone on your headphones or in the sound settings. |
| “The microphone is not sending sound” | The app keeps trying for two minutes. Then check it and click Turn on. |

## 7. Privacy
Sound is not stored and does not leave the computer. Texts and numbers describing your voice are stored. When you paste or send a text to Claude or ChatGPT, that service receives it.

**The voice check is not a lock.** A recording or a very similar voice can pass. Do not confirm payments, deletion or publishing by voice.
