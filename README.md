# Vox

Transcribe a recording on an Apple Silicon Mac. Give Vox a file and a language. It chooses a local speech model, downloads the missing files, and writes a transcript beside the recording. No API key or audio upload.

```sh
brew install wtfsayo/tap/vox
vox doctor
vox interview.m4a                 # writes interview.txt
```

Requires **macOS 15 or newer** and native arm64 [Homebrew](https://brew.sh/). Homebrew installs FFmpeg, Python 3.12 and the Python dependencies in an isolated environment. The release includes a precompiled TinyASR library. You don't need Rust. To update, run `brew update` then `brew upgrade wtfsayo/tap/vox`.

## First recording

```sh
vox interview.m4a --dry-run       # inspect the download without fetching it
vox talk.mp4 -l hinglish          # use the Hindi pack for mixed Hindi and English
vox lecture.wav -l auto           # ask Whisper to detect the language
vox note.mp3 -l fr -o -           # print text instead of writing a file
vox languages                     # language names, codes and default engines
```

English is the default, not automatic detection. Use `-l` when you know the language. For a short English clip, `vox note.mp3 -m tinyasr` downloads about 36 MB instead of 2.51 GB for Parakeet. These are model downloads, separate from the Homebrew install.

| Language or override | Engine | First download |
| --- | --- | ---: |
| English | Parakeet v3, MLX | 2.51 GB |
| Hindi or Hinglish | TinyASR, arm64 CPU | 34.5 MB |
| `-l auto` | Whisper large-v3 Turbo, MLX | 1.61 GB |
| `-m whisper-tiny` | Whisper tiny.en, MLX | 74 MB |
| `-m whisper-cpu` | Whisper tiny.en, whisper.cpp | 78 MB |
| `-m qwen` | Qwen3-ASR 0.6B, MLX | 713 MB |
| `-m omni` | Omnilingual ASR, ONNX CPU | 328 MB |

`whisper-cpu` is optional and needs `brew install whisper.cpp`. Not every engine accepts every language. `vox languages --json` lists 127 routes, including the [Ethnologue 2026 top 70](https://www.ethnologue.com/insights/ethnologue200/). Read `note` for dialects that share a broader model. A route is not an accuracy guarantee. Check names, numbers and language switches against the recording.

## Prepare for offline use

```sh
vox fetch -l hi --dry-run --json
vox fetch -l hi
vox meeting.wav -l hi --offline
vox models --json
```

Vox fetches pinned files from Hugging Face, not the whole collection. Languages in one TinyASR pack share the download. Shared files like the voice activity detector download once. If a transfer stops, rerun the same command. Vox requests the remaining bytes, restarts if the server can't resume, and verifies the complete file before using it. `downloadBytes` counts whole missing files, including any partial transfers.

Models live under `~/.local/share/vox/models`. Set `VOX_HOME` to change the cache root. `--offline` refuses missing files and tells you what to fetch. It doesn't block a separate tool you use to obtain the recording. Vox accepts local files or stdin, not URLs.

For YouTube, download the original audio first, without subtitles. For example, with [yt-dlp](https://github.com/yt-dlp/yt-dlp) installed:

```sh
yt-dlp --ignore-config --no-playlist --no-write-subs --no-write-auto-subs \
  -f 'bestaudio[language^=hi][language!*=dubbed]' -x --audio-format wav -o 'talk.%(ext)s' "$URL"
vox talk.wav -l hi
```

If the source doesn't label its audio, inspect `yt-dlp -F "$URL"` and select the original track by ID.

## Scripts and agents

```sh
vox help --all --json
vox interview.m4a --json --fields language,engine,transcript
vox - -l hi --offline --json < meeting.wav
vox transcribe interview.m4a --json -o edited.txt
```

- A file input normally creates a new `.txt` and prints the path. Vox refuses to overwrite an existing file. `-o -` prints the text. Piped input uses a temporary file and prints the text by default.
- `--json` writes one result to stdout and creates no transcript file unless you pass `-o PATH`. A failure leaves stdout empty and writes one error to stderr with `reason`, `message`, `next` and `data`. Use `next[].argv` without invoking a shell. Human progress goes to stderr and is suppressed in JSON mode.
- `vox doctor --json` checks the runtime, Metal, native library, decoder and storage without fetching a model. Required failures return the checks in `data.checks` on stderr. A missing optional `whisper-cli` doesn't fail the installation.
- Exit codes: `0` success, `1` operation or required check failed, `2` invalid input, `130` interrupted, `143` terminated.

## Reproduce a benchmark

Download the [release archive](https://github.com/wtfsayo/homebrew-tap/releases/latest), unpack it, and run these commands from its directory. Use `python3.12` from the Homebrew install. The default example synthesizes one English sentence with the macOS Samantha voice.

```sh
vox fetch -m tinyasr
vox fetch -m parakeet
python3.12 benchmarks/bench.py -m tinyasr -m parakeet -n 3

# For an accuracy comparison, use a short clip and a human-checked reference.
python3.12 benchmarks/bench.py clip.wav -l en -m parakeet -n 3 -r reference.txt
sqlite3 -header -column benchmarks.sqlite3 \
  'SELECT session_id, engine, successful_runs, failed_runs, median_seconds, mean_cer FROM summaries;'
```

Each run starts a new `vox --offline` process. Timing includes startup, model loading and decoding, not downloads. Speed is audio duration divided by elapsed time: 10× means one minute of audio took six seconds. Character error rate is edit distance divided by reference length after Unicode normalization, case folding, punctuation removal and whitespace cleanup. Lower is better. A synthetic sentence checks the installation, not real-world accuracy.

The SQLite database stores audio and reference hashes, runtime and hardware details, individual timings and summaries, not recordings or transcripts. Compare results on matching inputs. The synthesized voice can vary by macOS release.

## Build from source

The source archive includes the arm64 library. From the unpacked source directory, with FFmpeg and Python 3.12 installed:

```sh
python3.12 -m venv .venv
.venv/bin/python -m pip install --only-binary=:all: --require-hashes -r requirements.txt
.venv/bin/python -m pip install --no-deps .
.venv/bin/vox doctor
.venv/bin/python -m unittest discover -s tests
```

Only maintainers rebuilding the native library need a Rust compiler supporting the 2024 edition. Run `python3.12 -m tools.build_native` before building the wheel. The build fetches pinned upstream sources, checks their Git blob IDs and targets macOS 15 arm64.

## License

Vox is [MIT licensed](LICENSE). The bundled TinyASR library uses Apache 2.0. Model weights are downloaded separately and retain their upstream terms. See [NOTICE](NOTICE).
