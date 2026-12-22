"""Generate natural first-person voice narration WAV clips for GENESIS Milestone 4.

Uses edge-tts neural voices at build time and normalizes to 24 kHz mono PCM WAV
via ffmpeg so runtime remains 100% offline with zero network calls.
Includes an offline Windows System.Speech fallback if edge-tts cannot connect.
"""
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
    "voice_cold": "The temperature is dropping fast... I need fire or shelter.",
    "voice_botany": "A woven pouch full of leaves. She was collecting plants when it happened.",
    "voice_timber": "A carpenter's tool, worn smooth at the grip. He knew how to build.",
    "voice_brine": "I could catch that drip in a hollowed log.",
    "voice_resin": "Across the river, I saw gold on the roots of an old tree. Resin might bind this.",
    "voice_heat": "A little heat from the fire might bring the resin and brine together.",
    "voice_choice": "Just enough for one person. I need to choose carefully.",
    "voice_mira": "How long have I been asleep?",
    "voice_kael": "How long have I been asleep?",

    "voice_nudge_bend": "There's something unusual down by the river bend...",
    "voice_nudge_return": "How did I break free? Maybe the cave where I woke up holds a clue.",
    "voice_nudge_tools": "I'll need basic tools and fire before night settles in.",
    "voice_nudge_dusk": "It's getting dark fast... I should build a shelter to make it through the night.",

    "voice_awakening": "Everything is so quiet. How long was I in there?",
    "voice_statue": "It isn't a carving... it's a person. Frozen in stone.",
    "voice_cave": "This water... it's been dripping on me for centuries. It's what dissolved the stone.",
    "voice_campfire": "A fire at last. That should keep the chill off through the night.",
    "voice_shelter": "Timber, vine, and pine boughs... enough to keep the night wind out.",
    "voice_morning": "Made it through the first night. With fire and shelter, I can finally test that cave water on the statue.",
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
    edge_ok = True
    for key, text in LINES.items():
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
