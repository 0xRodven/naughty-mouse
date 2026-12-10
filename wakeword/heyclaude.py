"""heyclaude.py: offline "Hey Claude" wake word + end-of-speech detector for Naughty Mouse.

Started by Hammerspoon (naughty.lua), which reads its stdout line by line:
  READY  microphone open
  START  wake word heard at the start of a phrase: Hammerspoon presses the dictation key (Handy records)
  STOP   you went quiet: Hammerspoon releases the key (Handy transcribes and pastes)
On stdin Hammerspoon may send:
  IGNORE   the key is already held by hand: go back to listening
  PAUSE    stop listening for the wake word (RESUME to start again)
  DICTATE  the key was pressed by a quick left+right tap: just watch for the end of speech, then say STOP
Recognition is Vosk, fully offline. Nothing leaves the Mac and no audio is written to disk.

Test without a microphone:  python heyclaude.py --wav file.wav   (16 kHz mono 16-bit; prints START/STOP with times)
"""
import argparse
import json
import os
import queue
import sys
import threading
import time
import warnings
import wave
from collections import deque
from pathlib import Path

warnings.filterwarnings("ignore")  # vosk pulls in urllib3, which warns about macOS's LibreSSL; not relevant offline
import numpy as np  # noqa: E402
from vosk import KaldiRecognizer, Model, SetLogLevel

HERE = Path(__file__).resolve().parent

# ---- settings ---------------------------------------------------------------------------------------------
MODEL_DIR = os.environ.get("NAUGHTY_VOSK_MODEL", str(HERE / "vosk-model-small-en-us-0.15"))
# Wake phrases: comma-separated, from --wake (naughty.lua passes CONFIG.WAKE_PHRASES) or NAUGHTY_WAKE_PHRASES.
# Use ordinary English words: every word must exist in the Vosk model's vocabulary.
WAKE_PHRASES = [w.strip().lower() for w in os.environ.get("NAUGHTY_WAKE_PHRASES", "hey claude,okay claude,hi claude").split(",")
                if w.strip()]
# Sound-alikes the recognizer may pick instead of the wake phrase. Listening with a small grammar (wake phrases +
# sound-alikes + "[unk]" for everything else) is far more reliable than free dictation: on 30 test phrases spoken by
# 3 synthetic macOS voices it caught 9/9 wake phrases with 0/21 false starts ("Hey Claire", "Hey cloud", "Claude is
# great"...), against 4/9 caught for free recognition. Real voices and rooms differ: test yours (see the skill).
DECOYS = ["claude", "cloud", "hey cloud", "clyde", "claire", "chloe", "claudia", "glad", "close", "clod", "hey", "okay", "hi"]
RATE = 16000
BLOCK = 1600             # 100 ms of audio
SILENCE_END = 2.0        # seconds of silence after speech before STOP
GUARD = 0.7              # seconds ignored right after START (end of the wake word, the "tink" sound)
NO_SPEECH = 5.0          # STOP if nothing is said after START
MAX_DICTATION = 120.0
MARGIN_DB = 10.0         # speech = this many dB above the background noise
# -----------------------------------------------------------------------------------------------------------

state = {"mode": "idle", "paused": False, "force": False, "reset": False}


def say(msg, t=None):
    print(msg if t is None else f"{t:6.1f}s {msg}", flush=True)


def read_commands(reco):
    for line in sys.stdin:
        cmd = line.strip().upper()
        if cmd == "IGNORE":
            state["mode"] = "idle"
            state["reset"] = True
        elif cmd == "PAUSE":
            state["paused"] = True
        elif cmd in ("RESUME", "REPRISE"):
            state["paused"] = False
            state["reset"] = True
        elif cmd in ("DICTATE", "DICTEE"):
            state["force"] = True
    os._exit(0)  # stdin closed: Hammerspoon quit or reloaded, so free the microphone


def level_db(data: bytes) -> float:
    x = np.frombuffer(data, dtype=np.int16).astype(np.float32) / 32768.0
    if x.size == 0:
        return -120.0
    return float(20 * np.log10(np.sqrt(np.mean(x * x)) + 1e-9))


def is_wake(text: str) -> bool:
    padded = " " + " ".join(text.lower().split()) + " "
    return any(" " + p + " " in padded for p in WAKE_PHRASES)


def grammar() -> str:
    words = list(dict.fromkeys(WAKE_PHRASES + [d for d in DECOYS if d not in WAKE_PHRASES])) + ["[unk]"]
    return json.dumps(words)


def run(blocks, reco, clock, simulated=False):
    """blocks yields 100 ms chunks of int16 mono audio; clock() returns seconds."""
    background = deque(maxlen=50)    # 5 s of levels while idle = background noise estimate
    start = last_sound = 0.0
    speech_seen = False
    voice_until = 0.0
    closed = True
    pre_roll = deque(maxlen=3)       # 300 ms kept so the start of "hey" is not lost
    for d in blocks:
        db = level_db(d)
        now = clock()
        if state["reset"]:              # asked by a command; done here so Vosk is only touched by this thread
            state["reset"] = False
            reco.Reset()
        if state["force"]:
            state["force"] = False
            state["mode"] = "dictation"
            start = last_sound = now
            speech_seen = False
            reco.Reset()
        if state["paused"] and state["mode"] == "idle":
            continue
        if state["mode"] == "idle":
            # Vosk only runs while someone is talking, so the CPU sleeps the rest of the time
            background.append(db)
            voice_threshold = max(float(np.percentile(background, 30)) + MARGIN_DB - 2, -55.0)
            if db > voice_threshold:
                if now >= voice_until:
                    for b in pre_roll:
                        reco.AcceptWaveform(b)
                voice_until = now + 1.0
            pre_roll.append(d)
            if now < voice_until:
                done = reco.AcceptWaveform(d)
                text = json.loads(reco.Result())["text"] if done else json.loads(reco.PartialResult())["partial"]
                closed = False
            elif voice_until and not closed:
                text = json.loads(reco.FinalResult())["text"]
                closed = True
                reco.Reset()
            else:
                continue
            if text and is_wake(text):
                state["mode"] = "dictation"
                start = last_sound = now
                speech_seen = False
                reco.Reset()
                say("START", now if simulated else None)
        elif state["mode"] == "dictation":
            threshold = max(float(np.percentile(background, 30)) + MARGIN_DB, -55.0) if background else -45.0
            if db > threshold and now - start > GUARD:
                last_sound = now
                speech_seen = True
            finished = (speech_seen and now - last_sound >= SILENCE_END) \
                or (not speech_seen and now - start >= NO_SPEECH) \
                or now - start >= MAX_DICTATION
            if finished:
                say("STOP", now if simulated else None)
                state["mode"] = "rest"
                start = now
        else:  # rest: one second deaf while Handy pastes
            if now - start >= 1.0:
                reco.Reset()
                state["mode"] = "idle"


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--wav", help="read this 16 kHz mono WAV instead of the microphone (test mode)")
    ap.add_argument("--wake", help='wake phrases, comma-separated (default "hey claude,okay claude,hi claude")')
    args = ap.parse_args()
    if args.wake:
        WAKE_PHRASES[:] = [w.strip().lower() for w in args.wake.split(",") if w.strip()]

    SetLogLevel(-1)
    if not Path(MODEL_DIR).is_dir():
        sys.exit(f"Vosk model not found: {MODEL_DIR} (run install-wakeword.sh)")
    reco = KaldiRecognizer(Model(MODEL_DIR), RATE, grammar())

    if args.wav:
        w = wave.open(args.wav, "rb")
        if w.getframerate() != RATE or w.getnchannels() != 1 or w.getsampwidth() != 2:
            sys.exit("test WAV must be 16 kHz, mono, 16-bit")
        tick = {"n": 0}

        def wav_blocks():
            for _ in range(10):          # 1 s of silence first, as a microphone would hear before you speak
                tick["n"] += 1
                yield b"\x00\x00" * BLOCK
            while True:
                d = w.readframes(BLOCK)
                if not d:
                    break
                tick["n"] += 1
                yield d
            for _ in range(40):          # 4 s of digital silence at the end
                tick["n"] += 1
                yield b"\x00\x00" * BLOCK

        run(wav_blocks(), reco, lambda: tick["n"] * BLOCK / RATE, simulated=True)
        return

    import sounddevice as sd
    q: "queue.Queue[bytes]" = queue.Queue()
    threading.Thread(target=read_commands, args=(reco,), daemon=True).start()

    def callback(indata, frames, t, status):
        q.put(bytes(indata))

    def mic_blocks():
        while True:
            yield q.get()

    with sd.RawInputStream(samplerate=RATE, blocksize=BLOCK, dtype="int16", channels=1, callback=callback):
        say("READY")
        run(mic_blocks(), reco, time.monotonic)


if __name__ == "__main__":
    main()
