#!/usr/bin/env python3
"""Builds the listening practice bank (FT2-E): item JSON + synthetic audio.

    python3 tool/content/build_listening_bank.py --piper PATH/TO/piper \
        --model PATH/TO/en-us-libritts-high.onnx
    python3 tool/content/build_listening_bank.py --json-only   # no audio

Audio: Piper TTS (MIT) with the "en-us-libritts-high" voice, trained on
LibriTTS (CC BY 4.0, openslr.org/60). Every file is SYNTHETIC and labelled so
in the item metadata. mp3, mono, 22.05 kHz, 40 kbit/s (ffmpeg).

Each prompt's duration is checked against the length Pearson states for the
task (docs/16, verified 2026-11-29). Out-of-range prompts are reported and
fail the build.
"""

from __future__ import annotations

import argparse
import json
import math
import re
import struct
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from listening_items_a import MCMA, SST  # noqa: E402
from listening_items_b import HCS, LFIB, MCSA  # noqa: E402
from listening_items_c import HIW, SMW, WFD  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "apps/pte_app"
AUDIO_DIR = APP / "assets/audio"
BANK = APP / "assets/content/listening_bank.json"
VOICE = "piper en-us-libritts-high"

# Pearson-stated prompt lengths in seconds (docs/16-listening-implementation-plan.md).
RANGES = {
    "summarizeSpokenText": (60, 90),
    "listeningMultipleChoiceMultiple": (80, 120),
    "listeningFillInBlanks": (30, 60),
    "highlightCorrectSummary": (30, 90),
    "listeningMultipleChoiceSingle": (30, 60),
    "selectMissingWord": (20, 70),
    "highlightIncorrectWords": (15, 50),
    "writeFromDictation": (3, 5),
}

LICENCE = "original"
REVIEW = "automated-checks-only"  # not human-reviewed


def _bracketed(text: str) -> tuple[str, list[str]]:
    words = re.findall(r"\[([^\]]+)\]", text)
    return re.sub(r"\[([^\]]+)\]", r"\1", text), words


def build_items() -> list[dict]:
    items: list[dict] = []

    def base(d: dict, type_: str, spoken: str, content: dict, key: dict, expl: dict) -> dict:
        return {
            "id": d["id"],
            "type": type_,
            "version": 1,
            "topic": d["topic"],
            "difficulty_authored": d["difficulty"],
            "licence": LICENCE,
            "review_status": REVIEW,
            "content": content,
            "answer_key": key,
            # The transcript is review material: kept out of `content` so it is
            # never part of an exam payload.
            "explanation": {"transcript": spoken, **expl},
            "_audio": {"text": spoken, "speaker": d["speaker"], "speed": d["speed"]},
        }

    for d in SST:
        it = base(
            d, "summarizeSpokenText", d["script"],
            {"prompt": "You will hear a short lecture. Write a summary for a fellow "
                       "student who was not present. Write 50-70 words."},
            {}, {"key_points": d["key_points"]},
        )
        it["model_answer"] = d["model_answer"]
        items.append(it)
    for d in MCMA:
        items.append(base(
            d, "listeningMultipleChoiceMultiple", d["script"],
            {"question": d["question"], "options": d["options"]},
            {"correct": d["correct"]},
            {"summary": "Correct: " + ", ".join(d["correct"]) + ".",
             "distractors": d["distractors"]},
        ))
    for d in LFIB:
        spoken, words = _bracketed(d["text"])
        segments = re.split(r"\[[^\]]+\]", d["text"])
        items.append(base(
            d, "listeningFillInBlanks", spoken,
            {"segments": segments},
            {"blanks": [[w] for w in words]},
            {"summary": "Missing words: " + ", ".join(words) + "."},
        ))
    for d in HCS:
        items.append(base(
            d, "highlightCorrectSummary", d["script"],
            {"question": "Select the summary that best matches the recording.",
             "options": d["options"]},
            {"correct": d["correct"]},
            {"summary": f"Correct: {d['correct']}.", "distractors": d["distractors"]},
        ))
    for d in MCSA:
        items.append(base(
            d, "listeningMultipleChoiceSingle", d["script"],
            {"question": d["question"], "options": d["options"]},
            {"correct": d["correct"]},
            {"summary": f"Correct: {d['correct']}.", "distractors": d["distractors"]},
        ))
    for d in SMW:
        full, missing = _bracketed(d["text"])
        heard = d["text"][: d["text"].index("[")].rstrip()
        it = base(
            d, "selectMissingWord", full,
            {"question": "Select the option that best completes the recording.",
             "options": d["options"]},
            {"correct": d["correct"]},
            {"summary": f"The recording ends: \"…{missing[-1]}\"."},
        )
        it["_audio"]["text"] = heard
        it["_audio"]["beep"] = True
        items.append(it)
    for d in HIW:
        shown, heard = d["display"].split(" "), d["spoken"].split(" ")
        if len(shown) != len(heard):
            raise SystemExit(f"{d['id']}: display and spoken must have the same word count")
        norm = lambda w: re.sub(r"[^\w'-]", "", w.lower())  # noqa: E731
        errors = [i for i, (a, b) in enumerate(zip(shown, heard, strict=True)) if norm(a) != norm(b)]
        items.append(base(
            d, "highlightIncorrectWords", d["spoken"],
            {"display_text": d["display"]},
            {"errors": errors},
            {"corrections": {str(i): f"{shown[i]} → {heard[i]}" for i in errors}},
        ))
    for d in WFD:
        items.append(base(
            d, "writeFromDictation", d["sentence"], {}, {"reference": d["sentence"]},
            {"summary": d["sentence"]},
        ))
    return items


def _beep(path: Path, rate: int, seconds: float = 0.8, freq: float = 1000.0) -> None:
    n = int(rate * seconds)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        pad = int(rate * 0.25)
        frames = b"".join(struct.pack("<h", 0) for _ in range(pad))
        frames += b"".join(
            struct.pack("<h", int(9000 * math.sin(2 * math.pi * freq * i / rate))) for i in range(n)
        )
        w.writeframes(frames)


def synthesise(
    items: list[dict], piper: str, model: str, only: set[str] | None = None
) -> list[str]:
    AUDIO_DIR.mkdir(parents=True, exist_ok=True)
    problems = []
    for it in items:
        if only is not None and it["id"] not in only:
            continue
        a = it["_audio"]
        out = AUDIO_DIR / f"{it['id']}.mp3"
        with tempfile.TemporaryDirectory() as tmp:
            wav = Path(tmp, "a.wav")
            subprocess.run(
                [piper, "-m", model, "-c", model + ".json", "-s", str(a["speaker"]),
                 "--length-scale", f"{1 / a['speed']:.3f}", "--sentence-silence", "0.35",
                 "-f", str(wav)],
                input=a["text"].encode(), check=True, capture_output=True,
            )
            src = wav
            if a.get("beep"):
                with wave.open(str(wav)) as w:
                    rate = w.getframerate()
                beep = Path(tmp, "beep.wav")
                _beep(beep, rate)
                src = Path(tmp, "joined.wav")
                subprocess.run(
                    ["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-i", str(beep),
                     "-filter_complex", "[0:a][1:a]concat=n=2:v=0:a=1", str(src)],
                    check=True,
                )
            subprocess.run(
                ["ffmpeg", "-y", "-loglevel", "error", "-i", str(src), "-ac", "1", "-ar",
                 "22050", "-b:a", "40k", "-map_metadata", "-1", str(out)],
                check=True,
            )
        dur = float(subprocess.run(
            ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of",
             "default=nw=1:nk=1", str(out)], check=True, capture_output=True, text=True,
        ).stdout)
        lo, hi = RANGES[it["type"]]
        if not lo <= dur <= hi:
            problems.append(f"{it['id']}: {dur:.1f} s outside Pearson range {lo}-{hi} s")
        a["duration_ms"] = int(dur * 1000)
    return problems


def finalise(items: list[dict]) -> list[dict]:
    out = []
    for it in items:
        a = it.pop("_audio")
        it["content"]["audio"] = {
            "uri": f"asset:assets/audio/{it['id']}.mp3",
            "synthetic": True,
            "voice": f"{VOICE} (speaker {a['speaker']})",
            "speed": a["speed"],
            **({"duration_ms": a["duration_ms"]} if "duration_ms" in a else {}),
        }
        out.append(it)
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--piper")
    ap.add_argument("--model")
    ap.add_argument("--json-only", action="store_true")
    ap.add_argument("--only", help="comma-separated item ids to re-synthesise")
    args = ap.parse_args()
    items = build_items()
    problems: list[str] = []
    only = set(args.only.split(",")) if args.only else None
    if not args.json_only:
        problems = synthesise(items, args.piper, args.model, only)
    if BANK.exists() and (args.json_only or only):  # keep measured durations
        old = {i["id"]: i for i in json.loads(BANK.read_text())["items"]}
        for it in items:
            ms = old.get(it["id"], {}).get("content", {}).get("audio", {}).get("duration_ms")
            if ms and "duration_ms" not in it["_audio"]:
                it["_audio"]["duration_ms"] = ms
    bank = {
        "bank_version": "listening-0.1.0",
        "notice": "Original practice items written for this app. Audio is synthetic "
                  "(text-to-speech), not human recordings. Not Pearson material. Items have "
                  "passed automated checks only; no human expert review yet.",
        "audio_credit": "Voice: Piper en-us-libritts-high, trained on LibriTTS "
                        "(CC BY 4.0, http://www.openslr.org/60/).",
        "items": finalise(items),
    }
    BANK.write_text(json.dumps(bank, indent=2, ensure_ascii=False) + "\n")
    print(f"wrote {len(bank['items'])} items to {BANK.relative_to(ROOT)}")
    for p in problems:
        print("LENGTH:", p)
    if problems:
        sys.exit(1)


if __name__ == "__main__":
    main()
