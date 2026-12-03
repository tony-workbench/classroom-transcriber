# Classroom Transcriber

A local Mac app that transcribes English lecture recordings with Whisper large-v3-turbo on the Apple GPU (MLX), writes an English summary with Qwen3-8B, and in full mode adds WhisperX word alignment and pyannote speaker labels. Everything runs on your Mac; no paid API is used.

## What you need

- An Apple Silicon Mac.
- Python 3.12. Install with `brew install python@3.12` or from [python.org](https://www.python.org/downloads/).
- Xcode or the Command Line Tools, for `swiftc`. Install the tools with `xcode-select --install`.
- At least 10 GB of free disk space, more for the three Python environments. The models alone take about 6.2 GB (Whisper about 1.6 GB, Qwen about 4.6 GB).
- Full mode only: a free [Hugging Face](https://huggingface.co/join) account with a read token, after accepting the [Community-1 model conditions](https://huggingface.co/pyannote/speaker-diarization-community-1).

## Steps

1. Get the code:

   ```sh
   git clone https://github.com/tony-workbench/classroom-transcriber.git
   cd classroom-transcriber
   ```

2. Create the three Python environments and build the app:

   ```sh
   ./setup.command
   ```

3. Download the Whisper model (needed for every mode):

   ```sh
   HF_HOME="$PWD/cache/whisper-mlx-hf" .whisper-mlx-venv/bin/hf download mlx-community/whisper-large-v3-turbo --revision a4aaeec0636e6fef84abdcbe3544cb2bf7e9f6fb --local-dir "$PWD/cache/whisper-mlx"
   ```

4. Download the summary model (needed for **Transcribe + Summary** and **Full Processing**):

   ```sh
   HF_HOME="$PWD/cache/summary-hf" .summary-venv/bin/hf download mlx-community/Qwen3-8B-4bit --revision 545dc4251c05440727734bcd94334791f6ab0192 --local-dir "$PWD/cache/summary-model"
   ```

5. Full mode only: create a read token at [Hugging Face token settings](https://huggingface.co/settings/tokens), then run the command below and paste the token at the hidden prompt. It downloads Community-1 and the English alignment model; the token is not saved.

   ```sh
   .venv/bin/python prepare_full.py
   ```

6. Open `ClassroomTranscriber.app`. Drop a recording (M4A, WAV, MP3, AAC or MP4) on the window, or click **Choose Recording** or **Choose Folder**, then pick a mode:

   - **Transcribe Only**: transcript only, fastest.
   - **Transcribe + Summary**: transcript and an English lecture summary.
   - **Full Processing**: word alignment, speaker labels and a summary.

   Results appear in a `Transcribe` folder next to the recording. Click **Open Results Folder** when it finishes.

Keep the app, the three `.venv` folders and `cache/` together in the project folder; the app finds them by its own location.

## Test

```sh
python3 -m unittest discover -s tests
```

After steps 2–3, an end-to-end run on a short recording of your own:

```sh
ClassroomTranscriber.app/Contents/MacOS/ClassroomApp --self-test path/to/short-lecture.m4a --transcribe-only
```

It prints `RESULT_DIR=…` and exits with 0 on success.

## More detail

- [How it works](docs/how-it-works.md): processing steps, output files, limits.
- [Transcription speed experiments](docs/transcription-speed-experiments.md): batch decoding trials that are not enabled in the app.
