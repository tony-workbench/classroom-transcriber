# How it works

## Processing steps

The app (`ClassroomApp.swift`) runs `pipeline.py` with the chosen mode:

| Mode | Flag | Steps |
| --- | --- | --- |
| Transcribe Only | `--transcribe-only` | `transcribe.py` |
| Transcribe + Summary | `--summary` | `transcribe.py`, then `summarize.py` |
| Full Processing | `--full` | `transcribe_full.py`, then `summarize.py` |

1. ffmpeg (from `imageio-ffmpeg`) decodes the recording to 16 kHz mono WAV in a temporary folder inside the project.
2. The WhisperX pyannote voice-activity detector finds speech regions on the Apple GPU (MPS).
3. `mlx_transcribe.py` transcribes each region with Whisper large-v3-turbo in its own environment (`.whisper-mlx-venv`).
4. Full mode only: WhisperX aligns words with the English wav2vec2 model and pyannote Community-1 assigns speaker labels.
5. `summarize.py` (in `.summary-venv`) splits long transcripts into sections of about 6,000 tokens, summarizes each with Qwen3-8B, and combines the section notes in groups of four until one summary remains.

All models load from `cache/` with Hugging Face offline mode on, so daily use needs no network.

## Output files

Each run writes to a new folder `Transcribe/<recording>-<id>/` next to the recording, so earlier results are never overwritten:

- `<recording>.txt`, `<recording>.md`, `<recording>.srt`: the transcript.
- `<recording>-lecture-summary.md`: the summary (summary and full modes).
- `processing-log.txt`: the full log of the run.

In the first two modes, timestamps mark detected speech regions, not word-level subtitle timing, and there are no speaker labels. Full mode adds word-aligned timestamps and estimated speaker labels.

If the summary step fails, the transcript files are kept and the app says so. If processing is interrupted, start the recording again.

## Limits

- Speech detection, transcripts, speaker labels and summaries are machine estimates; a summary can omit or misread material, so check it against the transcript.
- On an M-series Mac, the GPU transcription stage of a one-hour recording took about 4.5 minutes, not counting speech detection ([transcription-speed-experiments.md](transcription-speed-experiments.md)). The summary step took from 1 min 49 s to 8 min 58 s on the recordings it was timed on.
- Lock files record the exact package versions for each environment: `requirements-lock.txt` (`.venv`), `whisper-mlx-requirements-lock.txt` and `summary-requirements-lock.txt`.
