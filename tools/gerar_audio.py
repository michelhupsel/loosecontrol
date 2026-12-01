"""Gera os efeitos sonoros e a música do menu (síntese própria, sem samples externos).
Uso: python tools/gerar_audio.py"""
import math, random, struct, wave, os

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
random.seed(7)

def save(name, samples, gain=0.8):
    peak = max(1e-9, max(abs(x) for x in samples))
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x / peak * gain)) * 32767)) for x in samples))

def tone(freq, dur, shape="sine", f_end=None, decay=6.0, vol=1.0):
    n = int(SR * dur); out = []; ph = 0.0
    for i in range(n):
        t = i / n
        f = freq + ((f_end - freq) * t if f_end else 0)
        ph += 2 * math.pi * f / SR
        if shape == "square": v = 1.0 if math.sin(ph) >= 0 else -1.0; v *= 0.5
        elif shape == "saw": v = ((ph / math.pi) % 2) - 1.0
        elif shape == "tri": v = 2 * abs(((ph / (2 * math.pi)) % 1) * 2 - 1) - 1
        else: v = math.sin(ph)
        env = math.exp(-decay * t) * min(1.0, i / 80)
        out.append(v * env * vol)
    return out

def noise(dur, decay=20.0, vol=1.0):
    n = int(SR * dur); last = 0.0; out = []
    for i in range(n):
        last = last * 0.6 + random.uniform(-1, 1) * 0.4
        out.append(last * math.exp(-decay * i / n) * vol)
    return out

def mix(*tracks):
    n = max(len(t) for t in tracks)
    return [sum(t[i] for t in tracks if i < len(t)) for i in range(n)]

def seq(parts):
    out = []
    for p in parts: out += p
    return out

def at(samples, offset_s, total_s):
    pad = [0.0] * int(SR * offset_s)
    out = pad + samples
    return out + [0.0] * max(0, int(SR * total_s) - len(out))

save("tiro", tone(900, 0.06, "tri", 600, decay=9), 0.5)
save("portao", seq([tone(660, 0.09, "sine", decay=5), tone(990, 0.16, "sine", decay=7)]), 0.6)
save("morte", mix(noise(0.08, 25, 0.7), tone(320, 0.08, "sine", 140, decay=10)), 0.6)
save("torre", mix(noise(0.18, 14, 0.6), tone(130, 0.2, "sine", 70, decay=9)), 0.75)
save("canhao_defesa", tone(520, 0.14, "saw", 180, decay=7, vol=0.8), 0.6)
save("clique", tone(700, 0.05, "square", 900, decay=8), 0.5)
save("moeda", seq([tone(1200, 0.07, "sine", decay=6), tone(1600, 0.2, "sine", decay=6)]), 0.6)
save("vitoria", seq([tone(f, 0.16, "tri", decay=3) for f in (523, 659, 784)] + [tone(1046, 0.5, "tri", decay=3)]), 0.7)
save("derrota", seq([tone(f, 0.2, "tri", decay=3) for f in (392, 330, 262)] + [tone(196, 0.6, "tri", decay=3)]), 0.7)

# Música do menu: 8 compassos a 120 bpm (16 s), Am F C G Am F G E
BEAT = 0.5
def midi(n): return 440.0 * 2 ** ((n - 69) / 12)
chords = [(57, 60, 64), (53, 57, 60), (48, 52, 55), (55, 59, 62), (57, 60, 64), (53, 57, 60), (55, 59, 62), (52, 56, 59)]
total = 8 * 4 * BEAT
tracks = []
for bar, ch in enumerate(chords):
    t0 = bar * 4 * BEAT
    tracks.append(at(tone(midi(ch[0] - 12), BEAT * 1.8, "tri", decay=2.5, vol=0.7), t0, total))
    tracks.append(at(tone(midi(ch[0] - 12), BEAT * 1.8, "tri", decay=2.5, vol=0.7), t0 + 2 * BEAT, total))
    for k in range(8):
        note = ch[[0, 1, 2, 1, 0, 1, 2, 1][k]] + 12
        tracks.append(at(tone(midi(note), BEAT * 0.5, "square", decay=6, vol=0.28), t0 + k * BEAT / 2, total))
    lead = [ch[2] + 24, ch[1] + 24, ch[2] + 24, ch[0] + 24] if bar % 2 == 0 else [ch[1] + 24, ch[2] + 24, ch[1] + 24, ch[2] + 28]
    for k, note in enumerate(lead):
        tracks.append(at(tone(midi(note), BEAT * 0.9, "sine", decay=3.5, vol=0.35), t0 + k * BEAT, total))
save("musica_menu", mix(*tracks), 0.55)
print("áudio gerado em", os.path.abspath(OUT))
