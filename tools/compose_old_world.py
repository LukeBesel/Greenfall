#!/usr/bin/env python3
"""Play the nine Old World scores using original instruments and arrangements.

Use Python 3.10+, numpy, scipy and ffmpeg. Pass one or more song ids to render
a subset. --out DIR keeps all renders separate from the game until reviewed.
No sound fonts, external recordings or sampled loops.
"""
import argparse
import json
import math
from pathlib import Path
import re
import subprocess
import numpy as np
from scipy import signal
from compose_bonus import RATE, TAU, SONGS, voice
from old_world_score import SCORES

ROOT = SONGS.parents[1]
PITCH = dict(zip("CDEFGAB", (0, 2, 4, 5, 7, 9, 11)))
VOICES = {
    "6": (0, 4, 7, 9), "maj7": (0, 4, 7, 11), "7": (0, 4, 7, 10),
    "m7": (0, 3, 7, 10), "m7b5": (0, 3, 6, 10),
    "m9": (3, 7, 10, 14), "maj9": (4, 7, 11, 14),
}


def pitch(note):
    letter = note[0]
    alter = {"b":-1, "#":1, "":0}[note[1:]]
    return 60 + 12*letter.islower() + PITCH[letter.upper()] + alter


def read_score(score):
    bars = []
    for section in (score.tune, score.bridge):
        for line in section.strip().splitlines():
            label, melody = map(str.strip, line.split("|"))
            name, flavor = re.fullmatch(r"([A-G][#b]?)(.*)", label).groups()
            root = pitch(name) - 24
            if root >= 44:
                root -= 12
            notes = [root+12+d for d in VOICES[flavor]]
            # The lowest note belongs to the bass. Invert the keyboard chord
            # to keep its color tones near the top of the voicing.
            notes = sorted(x + 12 if x < 49 else x for x in notes)
            k, lead = 0, []
            for token in melody.split():
                if token == ".":
                    k += 1
                    continue
                n, length = re.fullmatch(r"([a-gA-G][#b]?)([1-9]?)", token).groups()
                eighths = int(length or 1)
                lead.append((k / 2, pitch(n), eighths / 2))
                k += eighths
            if k != 2 * score.meter:
                raise ValueError(f"Expected {2*score.meter} eighths, got {k} at {line}")
            bars.append((root,notes,lead))
    assert len(bars) == 16
    return bars


def oscillator(kind, hz, duration, rng):
    """A small bank of resonant strings, blown pipes, mallets and percussion."""
    if kind in {"keys", "bass", "kick", "rim", "brush", "hat", "pad"}:
        return voice(kind, hz, duration, rng)
    t = np.arange(int(RATE * duration), dtype=np.float32) / RATE
    ph = TAU * hz * t
    attack, release = .004, .09

    def band(low, high):
        filt = signal.butter(2, (low, high), btype="bandpass", fs=RATE, output="sos")
        return signal.sosfilt(filt, rng.standard_normal(len(t))).astype(np.float32)

    def modes(groups):
        return sum(gain * np.sin(ph * ratio) * np.exp(-decay * t) for ratio,gain,decay in groups)

    if kind in ("guitar", "dulcimer", "felt"):
        # Model the location of the pluck/hammer with missing harmonics.
        pick, stiffness, damping, attack, release = {
            "guitar": (.225, .000082, 2.05, .0025, .074),
            "dulcimer": (.155, .00023, 2.8, .002, .17),
            "felt": (.135, .00013, .78, .008, .24),
        }[kind]
        y = np.zeros_like(t)
        for n in range(1, min(12, int(11500/hz))):
            gain = math.sin(math.pi*n*pick) / (n**1.47 * math.sin(math.pi*pick))
            phase = ph * (n*math.sqrt(1 + stiffness*n*n))
            decay = damping*(.78 + .18*n*n) * (.88 + hz/1750)
            s = np.sin(phase)
            if kind != "guitar":
                s = .66*s + .34*np.sin(phase * (1.0035 if kind=="dulcimer" else 1.0012))
            y += gain * s * np.exp(-t*decay)
        y += .14 * band(400, 4100) * np.exp(-62*t)
    elif kind in ("mallet", "pan", "glass", "chime"):
        y = modes({
            "mallet": [(1,1,5.0),(3.99,.24,16),(10.07,.07,26)],
            "pan": [(1,.86,3.3),(1.003,.28,3.5),(2.004,.49,6.6),(2.98,.16,13),(4.66,.12,35)],
            "glass": [(1,.82,1.7),(1.002,.26,1.62),(2.728,.138,4.4),(5.312,.071,8)],
            "chime": [(1,.96,3.5),(2.003,.41,8),(4.37,.13,18),(7.2,.11,29)],
        }[kind])
        release = .19
    elif kind in ("cello","strings","flute"):
        flute = kind == "flute"
        attack = .042 if flute else .092
        release = .16 if flute else .30
        ph += np.sin(TAU*5.14*t) * np.minimum(.42,t*.85)
        ph -= (.32 if flute else 1.4)*(1-np.exp(-23*t))
        weights = (1,.16,.06) if flute else (.76,.41,.28,.17,.13,.09,.09,.024,.04)
        y = sum(w*np.sin((n+1)*ph) for n,w in enumerate(weights))
        if kind == "strings":
            y = .6*y + .25*np.sin(ph*.996)+.24*np.sin(ph*1.006)+.14*np.sin(1.992*ph)
        y = (y+.046*band(850,5600))*np.exp(-.54*t)
    elif kind in ("tape", "velvet"):
        ph += .19*np.sin(4.25*t) + .012*np.sin(68*t)
        ph += (.42 if kind=="tape" else .18)*np.sin(ph*1.999) * np.exp(-3*t)
        attack = .012 if kind=="tape" else .067
        release = .22
        y = (np.sin(ph)+.26*np.sin(ph*1.003)+.12*np.sin(2.992*ph))*np.exp(-.85*t)
    elif kind == "hand":
        y = modes([(1,1,13),(1.56,.27,23),(2.16,.21,32)])
        y += .45*band(780, 4200)*np.exp(-54*t)
    elif kind == "clap":
        s = band(620, 6600)
        hit = sum(np.exp(-95*np.maximum(t-k,0))*(t>=k) for k in [0,.009,.021,.028])
        y = s*(hit + .59*np.exp(-16*t))
    else:
        raise ValueError(kind)
    return (y*(1-np.exp(-t/attack))*np.minimum(1,(duration-t)/release)).astype(np.float32)


class Session:
    """Stereo mix, sends and one dry sample per distinct note and duration."""
    def __init__(self, score, bpm):
        self.rng = np.random.default_rng(score.seed)
        self.tempo = 60.0 / bpm
        self.swing = score.swing
        self.length = score.meter * len(score.form) * 8 * self.tempo + 6
        self.mix = np.zeros((round(RATE*self.length),2), np.float32)
        self.send = np.zeros_like(self.mix)
        self.cache = {}

    def note(self, kind, tone, at, beats, gain, pan=0.0, room=.25):
        if not gain:
            return
        rng = self.rng
        onset = at + (self.swing if abs(at % 1 - .5) < .001 else 0)
        i = round(RATE*(.13 + self.tempo*onset + rng.uniform(-.009,.009)))
        key = (kind, tone, round(beats,2))
        if key not in self.cache:
            self.cache[key] = oscillator(kind,440*2**((tone-69)/12),beats*self.tempo,rng)
        wave = self.cache[key][:len(self.mix)-i]
        gain *= rng.uniform(.91,1.065)
        for side,balance in enumerate((1-pan,1+pan)):
            v = wave*(gain*math.sqrt(.5*balance))
            self.mix[i:i+len(v),side] += v
            if room:
                self.send[i:i+len(v),side] += room*v

    def room(self, tail, echo):
        # The reverb never feeds the dry bass. First reflections are fixed,
        # with a stereo tap at a dotted eighth where the arrangement allows it.
        filt = signal.butter(2, (210,5400), btype="band", fs=RATE, output="sos")
        for side in range(2):
            wet = signal.sosfilt(filt, self.send[:,side]).astype(np.float32)
            t = np.arange(int(RATE*tail),dtype=np.float32)/RATE
            ir = self.rng.normal(size=t.size)*np.exp(-6.9*t/tail)*np.minimum(1,30*t)
            ir = np.float32(ir*.72/np.linalg.norm(ir))
            self.mix[:,side] += signal.oaconvolve(wet,ir)[:len(wet)]
            for dt,amp in ((.024,.19),(.041,.15),(.068,.11),(.75*self.tempo,echo),(1.5*self.tempo,.43*echo)):
                d = int(RATE*dt)
                self.mix[d:,1-side] += wet[:-d]*amp
        self.cache.clear()

    def save(self, path, title):
        # A gentle soft knee tames the highest transients. Two passes keep
        # true peaks and integrated level consistent across quiet and full tracks.
        mix = self.mix
        mix *= .18/max(.01,float(np.std(mix[int(RATE*16):int(RATE*28)])))
        np.tanh(mix, out=mix)
        mix[-RATE*2:] *= np.linspace(1,0,2*RATE,dtype=np.float32)[:,None]
        ff = ["ffmpeg","-hide_banner","-threads","1","-filter_threads","1","-f","f32le",
              "-ar",str(RATE),"-ac","2","-i","-"]
        norm = "loudnorm=I=-15.5:TP=-1.6:LRA=11"
        pcm = memoryview(mix).cast("B")
        scan = subprocess.run(ff+["-af",norm+":print_format=json","-f","null","-"],
                              input=pcm,stderr=subprocess.PIPE,check=True)
        report, _ = json.JSONDecoder().raw_decode(scan.stderr[scan.stderr.rfind(b"{"):].decode())
        for out,name in (("measured_I","input_i"),("measured_TP","input_tp"),
                         ("measured_LRA","input_lra"),("measured_thresh","input_thresh"),
                         ("offset","target_offset")):
            norm += f":{out}={report[name]}"
        subprocess.run(ff+["-y","-loglevel","error","-af",norm+":linear=true","-ar",str(RATE),
                       "-c:a","libvorbis","-q:a","5","-metadata",f"title={title}",
                       "-metadata","artist=Lucas",str(path)],input=pcm,check=True)


def rhythm(play, song, t, j, intensity, end):
    """Kick, hands and sticks, with gaps for the lead to turn the phrase."""
    island = song in ("low_tide_lofi","salt_and_sails")
    city = song in ("neon_gutters","aurora_drift")
    brass = song == "ember_market"
    beats = {
        "sprout_step": (0, 1.5, 2, 3.75), "salt_and_sails": (0, 1.5, 2.75),
        "glass_dunes": (0, 2.5), "neon_gutters": (0, 1.75, 2.5, 3.5),
        "aurora_drift": (0, 2), "low_tide_lofi": (0, 1.5, 2, 3.5),
        "ember_market": (0, .75, 2.5),
    }[song]
    for at in beats:
        if (end and at >= 2) or (j%2==0 and at>3.25):
            continue
        play("kick",0,t+at,.62,(.48 if at==0 else .35)*intensity,0,0)
    for at in ((.75,1.5,3) if island else (1,3)):
        if not end or at<2:
            play("rim",0,t+at,.4,(.087 if island else .136)*intensity,-.17,.27)
            if city or song=="sprout_step":
                play("clap",0,t+at+.018,.46,.13*intensity,.12,.42)
    if island or brass or song=="glass_dunes":
        for n,at in enumerate((.5,1.75,2,2.75,3.5) if brass else (.5,1.25,2.75,3.5)):
            if not end and (n or j%2):
                play("hand", (50,57,50,55,57)[n],t+at,.45,(.16 if n%2 else .095)*intensity,
                     [-.46,.33][n%2],.32)
    for k in range(8):
        if end and k>=4:
            break
        off = k%2
        play("hat",0,t+k*.5,.27,intensity*(.039 if not off else .078),.35,.22)
        if island or song=="sprout_step":
            play("hat",0,t+k*.5+.25,.16,intensity*(.037 if not off else .021),-.31,.13)
    if j in (3,7) and not end:
        play("brush",0,t+3.5,.71,.11*intensity,-.5,.54)


def accompany(play, song, chord, following, t, j, phrase, last, color):
    """Each district has a different ensemble and step."""
    root, keys, _ = chord
    intro = phrase == "I"
    sparse = phrase == "C"
    full = phrase == "B" or last
    end = last and j == 7
    beat = 1 if full else .86
    hushed = sparse or intro and j < 4
    if song in ("verdance_in_bloom", "old_town_at_rest"):
        park = song == "verdance_in_bloom"
        play("cello" if park else "felt",root+12,t,2.41,.189, -.28,.52)
        if park:
            play("guitar",root,t,1.2,.38,0,.2)
            for pos in (1,2):
                for n,k in enumerate(keys):
                    play("felt",k,t+pos+n*.016,.64,.08 if pos==2 else .111,.21,.38)
            if not hushed:
                play("brush",0,t+1.5,.86,.062,-.53,.4)
                play("hand",50,t,.66,.13,.28,.3)
        else:
            play("felt",root,t,2.9,.24,-.05,.55)
            for n,index in enumerate(([0,1,2,3,2,1] if j%2==0 else [0,2,3,1,2,0])):
                if j%4!=3 or n<3:
                    play("felt",keys[index],t+n*.5,1.94,.075 if n%2 else .117,-.43+.16*index,.55)
        if full or j>5 or (park and not intro):
            for n,k in enumerate(keys[1:]):
                play("strings",k,t+.01*n,3.35,.059,-.75+.7*n,.61)
        return
    # Each four-beat score has a unique comp and drum part.
    if not hushed or j>=6:
        rhythm(play,song,t,j,beat * (.62 if intro or sparse else 1),end)
    if not intro or j>=2:
        play("bass",root,t,1.19 if not hushed else 2.85,.36*color,0,0)
        if not hushed:
            if song in ("salt_and_sails","low_tide_lofi"):
                bass = [(1.5,0,.52),(2,7,1.35),(3.5,7,.42)]
            elif song=="neon_gutters":
                bass = [(1.75,12,.52),(2.5,7,.79)]
            elif song=="ember_market":
                bass = [(.75,7,.4),(2,12,.54),(2.75,7,.97)]
            elif song=="aurora_drift":
                bass = [(1,0,.63),(2,0,.91),(3,12,.64)]
            else:
                bass = [(1.5,7,.47),(2,12,.79),(3,7,.44)]
            for dt,offset,length in bass:
                if end and dt>2:
                    continue
                play("bass",root+offset,t+dt,length,.27*color,0,0)
            if j%2 and not end and bass[-1][0]<3.5:
                play("bass",following[0]-1,t+3.57,.36,.184)
    if song in ("salt_and_sails","low_tide_lofi","sprout_step","neon_gutters"):
        inst, rhythm_chords = {
            "salt_and_sails": ("guitar",[(.5,.34),(1.5,.34),(2.5,.46),(3.5,.36)]),
            "sprout_step": ("guitar", [(0,1.32),(.75,.48),(1.5,.72),(2.5,.72),(3.25,.42)]),
            "low_tide_lofi": ("keys",[(0,1.48),(1.5,.84),(2.75,1.1)]),
            "neon_gutters": ("keys",[(0,1.75),(1.75,.55),(2.5,1.18)]),
        }[song]
        for hit,(dt,length) in enumerate(rhythm_chords):
            if (hushed and hit%2) or (end and hit>1):
                continue
            for n,k in enumerate(keys):
                rake = n if hit%2==0 else 3-n
                play(inst,k,t+dt+rake*.018,length,(.112 if not hit else .072)*color,
                     -.44+.11*n,.27)
                if full and song=="sprout_step" and n>0:
                    play("guitar",k+12,t+dt+.04+rake*.014,.36,.032,.54,.31)
        if (full or sparse) and j%2==1 and not end:
            for n,k in enumerate([keys[1],keys[3],keys[2]]):
                play("mallet" if song!="neon_gutters" else "tape",k+12,t+2.5+n*.5,.69,.094,-.59,.50)
    else:
        # Glass, ice and copper each ring with a different figure.
        inst,pattern = {
            "glass_dunes": ("glass",[0,2,3,1,0,3,1,2]),
            "aurora_drift": ("tape",[0,1,2,1,3,2,1,2]),
            "ember_market": ("guitar",[0,2,1,2,0,3,2,1]),
        }[song]
        for n,index in enumerate(pattern):
            if (hushed and n%2) or (end and n>=5):
                continue
            h = keys[index]+(12 if (n in (2,5) and full) else 0)
            play(inst,h,t+n*.5,.69 if inst!="glass" else 1.28,.11 if n%2==0 else .079,
                 -.6 if n%2==0 else .44,.55)
    if full or sparse or song in ("glass_dunes","aurora_drift"):
        for n,k in enumerate(keys[1:]):
            play("strings" if song=="ember_market" else "pad",k,t+n*.035,4.32,
                 .062 if not sparse else .092,-.7+.7*n,.53)


def compose(song, bpm):
    score = SCORES[song]
    bars = read_score(score)
    session = Session(score,bpm)
    play = session.note
    width = score.meter
    # I introduces the hook. C answers it in the second instrument's register.
    seq = [i+(8 if phrase=="B" else 0) for phrase in score.form for i in range(8)]
    for bar, idx in enumerate(seq):
        section,j = divmod(bar,8)
        phrase = score.form[section]
        last = section==len(score.form)-1
        chord = bars[idx]
        following = bars[seq[(bar+1)%len(seq)]]
        t = bar * width
        color = .85 if phrase=="I" else 1
        accompany(play,song,chord,following,t,j,phrase,last,color)
        for n,(dt,k,length) in enumerate(chord[2]):
            if phrase=="I" and ((j<4 and n%2) or j in (0,2)):
                continue
            if phrase=="C" and n%3==1 and j<4:
                continue
            lead = score.reply if phrase=="C" or (phrase=="I" and j<4) else score.lead
            if lead=="cello":
                k -= 12
            held = lead in ("flute","cello","velvet")
            play(lead,k,t+dt,length+.21 if held else length+.105,
                 (.203 if held else .248)*color,.12,.63 if held else .46)
            if (last or (section>=4 and phrase=="B")) and n%2==0 and phrase!="C":
                harmony = k-12 if score.reply=="cello" else k
                play(score.reply,harmony,t+dt+.026,length+.27,.091,-.33,.58)
    t = len(seq)*width
    root,keys,_ = bars[0]
    for n,k in enumerate([root+12]+keys):
        play("felt",k,t+n*.042,5.95,.14,-.38+.18*n,.6)
    play(score.lead,keys[0]+12,t+.268,4.9,.149,.24,.79)
    play("bass",root,t,2.63,.32,0,0)
    long = song in ("glass_dunes","old_town_at_rest","aurora_drift")
    session.room(2.91 if long else 1.32, .26 if long else .103)
    return session


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=SONGS)
    parser.add_argument("tracks",nargs="*")
    args = parser.parse_args()
    args.out.mkdir(exist_ok=True,parents=True)
    songs = json.loads((ROOT/"data"/"songs.json").read_text())["songs"]
    catalog = {s["id"]:s for s in songs}
    for song in args.tracks or SCORES:
        meta = catalog[song]
        music = compose(song,meta["bpm"])
        music.save(args.out/(song+".ogg"),meta["title"])
        print(f"{song}  {meta['bpm']} bpm  {music.length:.2f} seconds",flush=True)
        del music


if __name__ == "__main__":
    main()
