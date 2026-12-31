"""Record the narration with the voice of the What Remains film: Chatterbox (Resemble AI, MIT licence) with ten seconds of
that film's own synthetic narrator as its reference. No real person's voice is used. Resumable: a take that exists is kept.
    WR=/path/to/what-remains/video/feature  $WR/out/venv_tts/bin/python video/src/record.py SEED [SEED ...] [--only n01,n02]"""
import json, os, sys, time
import soundfile as sf, torch, torchaudio
from chatterbox.tts import ChatterboxTTS
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, "..", "out", "voice", "takes")
REF = os.path.join(os.environ["WR"], "out", "vo6", "raw", "reference_narrator.wav")
only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else None
os.makedirs(OUT, exist_ok=True); seeds = [int(a) for a in sys.argv[1:] if a.isdigit()]; torch.set_num_threads(int(os.environ.get("THREADS", "4")))
model = ChatterboxTTS.from_pretrained(device="cpu")
for seed in seeds:
    for l in json.load(open(os.path.join(HERE, "narration.json")))["lines"]:
        fp = os.path.join(OUT, f"{l['id']}_s{seed}.wav")
        if os.path.exists(fp) or (only and l["id"] not in only): continue
        torch.manual_seed(seed); t0 = time.time()
        wav = torchaudio.functional.resample(model.generate(l["text"], audio_prompt_path=REF), model.sr, 48000).squeeze(0).numpy()
        sf.write(fp + ".tmp.wav", wav, 48000, subtype="PCM_24"); os.replace(fp + ".tmp.wav", fp)
        print(f"{l['id']} seed {seed}: {len(wav) / 48000:.2f} s in {time.time() - t0:.0f} s", flush=True)
