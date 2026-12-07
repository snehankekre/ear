# ear

My Mac records the microphone all the time, keeps the last three hours, and transcribes
only the stretch I ask for. Everything runs on the laptop. Nothing becomes text until I
ask, and `ear.sh off` deletes the audio.

```
$ ear.sh on
ear: on (default input, keeps last 3 h)
$ say "Can you pick me up from the airport on Friday at six forty? My flight is G A four zero eight."
$ ear.sh peek 1
Can you pick me up from the airport on Friday at 6:40?
My flight is GA408.
```

It is a 62-line shell script around one ffmpeg command and whisper.cpp, plus an optional
112-line Swift menu-bar app. The write-up, with measurements, is at
[snehankekre.com/posts/a-microphone-that-keeps-the-last-three-hours](https://snehankekre.com/posts/a-microphone-that-keeps-the-last-three-hours/).

The microphone is on the whole time. Tell the people around you, and check the law where
you are before you record anyone.

## Install

macOS only (it records through AVFoundation).

```sh
brew install ffmpeg whisper-cpp
mkdir -p ~/.cache/whisper-cpp && cd ~/.cache/whisper-cpp
curl -LO https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin   # 1.6 GB
curl -LO https://huggingface.co/ggml-org/whisper-vad/resolve/main/ggml-silero-v5.1.2.bin     # 885 KB
```

Then put `ear.sh` somewhere on your PATH. The first `ear.sh on` makes macOS ask for
microphone access for your terminal app.

## Use

| Command | What it does |
|---|---|
| `ear.sh on` | Start recording into `~/.ear/buffer`: 36 five-minute Opus chunks, the oldest overwritten |
| `ear.sh peek 2` | Print a transcript of the last 2 minutes. Saves nothing |
| `ear.sh 30 standup` | Save the last 30 minutes to `~/.ear/saved/<date>-standup.opus` and `-transcript.txt` |
| `ear.sh 30 standup de` | The same, telling whisper the language (default: detect from the first 30 s) |
| `ear.sh status` | Whether it's on, and how many chunks are buffered |
| `ear.sh off` | Stop recording and delete the buffer |

`EAR_DIR`, `EAR_MODEL` and `EAR_VAD` override the folder and the two model paths.

## Menu-bar icon

```sh
./build.sh    # builds ~/Applications/Ear.app with ear.sh inside it
open ~/Applications/Ear.app
```

An ear in the menu bar: filled while recording, faded when off, a waveform while whisper
runs. The menu has the status line, grab the last 5, 15, 30 or 60 minutes, on and off, and
the saved folder. The app is its own bundle, so macOS asks for microphone access for Ear
the first time it starts the recorder. Add it to Login Items if you want it after a
restart. The recorder itself starts only when you turn it on.

## Limits

- No speaker labels. Whisper writes the words and nothing about who said them.
- One language per clip, detected from its first 30 seconds.
- A peek misses roughly the last half second of audio, which ffmpeg hasn't written yet.
- Sleep is untested. If ffmpeg keeps running through it, a grab joins the audio on both
  sides of the gap as if no time passed.
- The recorder is a background ffmpeg started with `nohup`. It doesn't restart itself
  after a crash or a reboot.

## License

MIT
