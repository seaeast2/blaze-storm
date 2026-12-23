#!/usr/bin/env python3
"""Offline score and instruments for Blaze Storm. Run with Python 3 and ffmpeg."""
import array
import functools
import math
import os
from pathlib import Path
import random
import subprocess
import sys

RATE = 22050
OUT = Path(__file__).resolve().parents[1] / "assets" / "music"
# Two four-bar phrases. Negative roots are minor triads. Zero extends the previous note.
songs = [
    ("Afterburn", 136, [-38,34,41,36,34,36,-33,-38],
     [74,0,77,76,74,0,69,72, 74,0,70,0,65,69,70,72,
      77,0,76,77,81,0,79,77, 76,0,72,74,0,0,69,72],
     [82,0,81,77,74,0,77,81, 79,0,76,0,72,74,76,79,
      81,0,76,72,69,0,72,76, 77,76,74,0,0,69,72,73],
     [0,4,8,12], [0,3,6,8,11,14]),
    ("Neon Relay", 148, [-40,-43,36,38,-45,36,-40,35],
     [0,71,76,0,79,76,0,74, 79,0,74,79,81,82,81,79,
      76,0,72,0,76,79,83,0, 81,0,74,0,78,76,74,71],
     [72,76,81,0,0,79,76,72, 79,0,83,84,0,83,79,76,
      83,0,79,76,0,74,76,79, 78,75,71,0,0,66,71,75],
     [0,3,7,10,14], [0,2,3,6,9,10,13,14]),
    ("Sandglass", 122, [-40,41,-40,-38,-45,41,35,-40],
     [76,77,76,0,71,0,67,71, 72,0,69,72,77,0,76,72,
      71,0,67,71,76,79,77,76, 74,0,69,0,65,69,72,74],
     [81,0,76,79,81,84,83,81, 77,0,72,0,69,72,76,77,
      78,0,75,71,0,72,71,66, 67,71,76,0,0,0,71,75],
     [0,6,8,11], [0,3,6,8,11,12,15]),
    ("Drift Signal", 128, [-42,38,33,40,-35,-42,38,40],
     [73,0,0,69,76,0,73,0, 74,0,69,0,66,0,69,73,
      76,0,81,0,83,81,76,73, 71,0,0,68,71,0,73,76],
     [78,0,81,78,74,0,71,0, 73,0,69,73,78,0,76,73,
      74,0,78,81,85,0,81,78, 76,0,71,0,0,68,71,73],
     [0,4,8,12], [0,2,6,8,10,14]),
    ("Critical Mass", 166, [-38,39,-38,33,34,-43,39,33],
     [74,69,74,0,77,0,76,74, 75,70,75,0,79,0,77,75,
      74,69,74,77,81,77,76,74, 73,0,69,0,64,69,73,76],
     [82,0,77,74,70,74,77,82, 79,0,74,70,67,70,74,79,
      82,0,79,75,70,75,79,82, 81,0,76,73,69,0,73,76],
     [0,2,6,8,10,14], [0,2,4,6,7,8,10,12,14,15]),
]

sin, exp, tau = math.sin, math.exp, math.tau

@functools.lru_cache(None)
def sound(kind, pitch, size):
    rng = random.Random(pitch + size)
    raw = array.array('f')
    freq = tau * 440 * 2**((pitch-69)/12)
    old = smooth = 0
    for i in range(size):
        t = i/RATE
        x = t*freq
        env = min(1, i/100, (size-i)/450)
        if kind == 'kick':
            y = sin(tau*(49*t+3.8*(1-exp(-t*44))))*exp(-t*13)
            y = math.tanh(y*1.9)*min(1,i/12)
        elif kind in ('hat','snare','crash'):
            n = rng.uniform(-1,1)
            smooth = .58*smooth+.42*n
            if kind == 'snare':
                y = (.48*sin(tau*186*t)*exp(-t*29)+(n-smooth)*exp(-t*17))
            else:
                y = (n-old)*exp(-t*(65 if kind=='hat' else 5))
            old = n
        elif kind == 'bass':
            y = (.82*sin(x)+.34*sin(2*x)+.20*sin(3*x)*exp(-9*t))*exp(-2.6*t)
        elif kind == 'pad':
            y = (sin(x*.997)+sin(x*1.003)+.33*sin(2*x))*.44
            env = min(1,t*6,(size-i)/7600)
        elif kind == 'arp':
            y = (sin(x+.75*exp(-8*t)*sin(3*x))+.2*sin(2*x))*exp(-9*t)
        else:
            x += .037*sin(tau*5.4*t)*min(1,t*5)
            if kind == 0:
                y = .60*sin(x)+.31*sin(1.005*x)+.25*sin(2*x)+.12*sin(3*x)
            elif kind == 1:
                y = .72*sin(x+.5*sin(2*x))+.23*sin(x*.994)+.15*sin(4*x)
            elif kind == 2:
                y = sin(x+1.6*exp(-10*t)*sin(x))+.19*sin(3*x)
            elif kind == 3:
                y = sin(x+.55*exp(-4*t)*sin(3*x))+.21*sin(x*2.006)
            else:
                y = math.tanh(1.45*sin(x)+.45*sin(2*x))+.18*sin(x*1.007)
            y *= .55+.45*exp(-5*t)
        raw.append(y*(env if kind not in ('kick','hat','snare','crash') else min(1,(size-i)/240)))
    return raw

def render(slot, song):
    name, bpm, chords, verse, hook, kicks, pulses = song
    print(name, bpm, flush=True)
    step = RATE*15/bpm
    length = round(512*step)
    mix = [0.0]*length
    def add(row, kind, pitch, seconds, gain):
        data = sound(kind,pitch,round(seconds*RATE))
        at = round(row*step)%length
        for i,v in enumerate(data):
            mix[at] += gain*v
            at += 1
            if at == length:
                at = 0
    for bar in range(32):
        # A, A with harmony, half-time breakdown, B and a four-bar reprise.
        root = chords[bar%8]
        third = 3 if root < 0 else 4
        root = abs(root)
        chord = [root,root+third,root+7,root+12]
        base = bar*16
        quiet = 16<=bar<20
        fill = bar%8==7
        melody = verse if bar%8<4 else hook
        for n in chord[:3]:
            add(base,'pad',n+12,16*step/RATE+.31,.114 if quiet else .091)
        if bar%8==0:
            add(base,'crash',0,1.1,.15)
        for tick in range(16):
            pos = base+tick
            if tick in ([0,10] if quiet else kicks):
                add(pos,'kick',0,.34,.70)
            if tick in ([8] if quiet else [4,12]) or (fill and tick in [10,14,15]):
                add(pos,'snare',0,.30,.42 if tick%4==0 else .28)
            if not quiet and (tick%2==0 or (bar%4==3 and tick>8)):
                add(pos,'hat',0,.11,.13 if tick%4==2 else .066)
            if tick in ([0,8] if quiet else pulses):
                n = root+(12 if tick in [6,11] else 7 if tick==14 else 0)
                if tick==15: n = abs(chords[(bar+1)%8])-1
                add(pos,'bass',n,step/RATE*(3.9 if quiet else 1.88),.49)
            if tick%2==1 or (bar>=8 and not quiet and tick%4==2):
                k = [0,2,1,3,2,1,3,2][(tick//2+slot+bar//8)%8]
                add(pos,'arp',chord[k]+24,.44,.112 if tick%2 else .069)
                add(pos+3,'arp',chord[k]+24,.41,.042)
        for j in range(8):
            idx = bar%4*8+j
            n = melody[idx]
            if not n or (quiet and bar%2==0): continue
            pos = base+j*2
            if slot==1 and j in [2,6]: pos -= .75
            if slot==2 and j in [1,5]: pos += .26
            span = 1
            while idx+span<32 and not melody[idx+span]: span += 1
            dur = (span*2-.09)*step/RATE
            if quiet: n -= 12
            for offset,volume in [(0,.36),(3,.107),(6,.046)]:
                add(pos+offset,slot,n,dur,volume)
            if (8<=bar<16 or bar>=24) and j%2==0:
                add(pos,slot,n-12,dur,.15)
    power = math.sqrt(sum(v*v for v in mix)/length)
    pcm = array.array('h',(round(28500*math.tanh(v*.32/power)) for v in mix))
    if sys.byteorder!='little': pcm.byteswap()
    subprocess.run([os.getenv('FFMPEG','ffmpeg'),'-v','error','-y','-f','s16le','-ar',str(RATE),
                    '-ac','1','-i','pipe:0','-c:a','libvorbis','-q:a','0','-metadata','title='+name,
                    '-metadata','album=Blaze Storm',str(OUT/(name.lower().replace(' ','_')+'.ogg'))],
                   input=pcm.tobytes(),check=True)
    sound.cache_clear()

if __name__ == '__main__':
    OUT.mkdir(parents=True,exist_ok=True)
    for i,song in enumerate(songs):
        render(i,song)
