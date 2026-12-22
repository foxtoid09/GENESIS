"""Generate Awakening reflections and the two survivor lines.

Uses edge-tts neural voices at build time and normalizes to 24 kHz mono PCM WAV
via ffmpeg so runtime remains 100% offline with zero network calls.
Includes an offline Windows System.Speech fallback if edge-tts cannot connect.
"""
import argparse
import asyncio
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "awakening" / "voice"
OUT_DIR.mkdir(parents=True, exist_ok=True)

VOICE = "en-US-AndrewMultilingualNeural"
RATE = "-10%"
PITCH = "-2Hz"

SPECIALISTS = {'voice_mira': 'en-US-AvaMultilingualNeural', 'voice_kael': 'en-US-BrianMultilingualNeural'}

LINES = {
    "voice_mira": "How long have I been asleep?",
    "voice_kael": "How long have I been asleep?",
    "voice_horizon": "Everything is gone... I need to see what's out here.",
    "voice_trapped": "They're still trapped in stone... somehow I broke free.",
    "voice_dissolved": "This water dissolved the stone. If I can carry it... maybe it works again.",
    "voice_exposed": "It's getting cold. I won't last the night out in the open.",
}


async def _synth_edge(key: str, text: str, mp3_path: Path) -> None:
    import edge_tts

    comm = edge_tts.Communicate(text, SPECIALISTS.get(key, VOICE), rate=RATE, pitch=PITCH)
    await comm.save(str(mp3_path))


def _to_wav(src: Path, dst: Path) -> None:
    subprocess.run(
        [
            "ffmpeg",
            "-y",
            "-loglevel",
            "error",
            "-i",
            str(src),
            "-ar",
            "24000",
            "-ac",
            "1",
            "-af",
            "highpass=f=85,lowpass=f=7600,acompressor=threshold=-18dB:ratio=2.2:attack=15:release=140,volume=1.15",
            "-c:a",
            "pcm_s16le",
            str(dst),
        ],
        check=True,
    )


def _synth_sapi_fallback(text: str, dst: Path) -> None:
    tmp_wav = dst.with_suffix(".raw.wav")
    escaped = text.replace("'", "''")
    ps = (
        "Add-Type -AssemblyName System.Speech; "
        "$s = New-Object System.Speech.Synthesis.SpeechSynthesizer; "
        "try { $s.SelectVoice('Microsoft Mark') } catch {}; "
        "$s.Rate = -1; "
        f"$s.SetOutputToWaveFile('{tmp_wav}'); "
        f"$s.Speak('{escaped}'); "
        "$s.Dispose()"
    )
    subprocess.run(["powershell", "-NoProfile", "-Command", ps], check=True)
    _to_wav(tmp_wav, dst)
    tmp_wav.unlink(missing_ok=True)


async def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--reflections-only", action="store_true")
    parser.add_argument("--sapi", action="store_true")
    args = parser.parse_args()
    edge_ok = not args.sapi
    for key, text in LINES.items():
        if args.reflections_only and key in SPECIALISTS:
            continue
        wav_path = OUT_DIR / f"{key}.wav"
        mp3_path = OUT_DIR / f"{key}.mp3"
        used_edge = False
        if edge_ok:
            try:
                await asyncio.wait_for(_synth_edge(key, text, mp3_path), timeout=25.0)
                _to_wav(mp3_path, wav_path)
                mp3_path.unlink(missing_ok=True)
                print(f"Generated neural voice: {wav_path.name}")
                used_edge = True
            except Exception as exc:
                mp3_path.unlink(missing_ok=True)
                print(f"edge-tts failed for {key} ({exc}); switching to SAPI fallback")
                edge_ok = False
        if not used_edge:
            _synth_sapi_fallback(text, wav_path)
            print(f"Generated SAPI fallback voice: {wav_path.name}")


if __name__ == "__main__":
    asyncio.run(main())
