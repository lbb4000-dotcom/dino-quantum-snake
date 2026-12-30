"""Original short, softly gated game cues, generated with Python's stdlib."""
from pathlib import Path
from math import sin, pi, exp, tanh
from random import Random
from struct import pack
import wave

ROOT = Path(__file__).resolve().parents[1] / "assets/audio/sfx"
RATE = 22050
SCORES = {
    # seconds, note frequencies, pitch sweep, filtered noise mix
    "gem": (.15, (660, 988), .04, 0),
    "coin": (.23, (784, 1175, 1568), .01, 0),
    "module": (.38, (392, 494, 587, 784), .03, .02),
    "dash": (.23, (175, 247), 1.1, .32),
    "mega": (.69, (196, 294, 392, 494, 587, 784, 988), .025, .04),
    "shield": (.38, (880, 660, 440), -.43, .12),
    "boom": (.43, (125, 87), -.68, .69),
    "egg": (.74, (523, 659, 784, 1047, 1319, 1568), .005, .012),
    "siren": (2.0, (330,440,330,440,330,440), .24, .01),
    "boss_hit": (.15, (180,310), -.4, .26),
    "victory": (.36, (523,659,784,1047), .02, 0),
    "ui": (.10, (440, 554), .04, 0),
    "cut": (.22, (920, 510, 260), -.5, .62),
    "ring": (.48, (523, 784, 1047, 1568, 2093), .42, .18),
    "glitch": (.26, (140, 190, 110, 240), -.15, .82),
    "overdrive": (.62, (392, 523, 659, 784, 1047, 1319, 1568), .045, .015),
    "laser": (.18, (2350, 1750), -1.25, .03),
    "shatter": (.45, (2794, 2093, 1568, 1047), -.55, .14),
    "fanfare": (2.0, (523.25, 659.25, 783.99, 1046.5), .0, 0),
    "star_pop": (.35, (1568, 2093, 2637), .0, 0),
    "firework": (.75, (850, 2350), .0, .20),
    "level_up": (.55, (523.25, 659.25, 783.99, 1046.5), .05, 0),
    "chest_open": (.65, (1046.5, 1318.5, 1568, 2093), .02, .04),
    "boss_warn": (.90, (110, 82.41), -.03, .02),
    # v2.9.2 nature / dinosaur voices: low predator growl, water splash, cheerful herbivore munch.
    "roar": (.55, (104, 68), -.36, .30),
    "splash": (.42, (430, 880), .30, .70),
    "munch": (.24, (196, 246.94, 293.66), .04, .06),
}

def tone(t, start, freq, decay=6.0, attack=0.008, second=2.003):
    u = t - start
    if u <= 0:
        return 0.0
    phase = 2 * pi * freq * u
    return (sin(phase) + .18 * sin(phase * second)) * min(1., u / attack) * exp(-decay * u)

def chord(t, start, freqs, decay=5.0):
    value = 0.0
    for freq in freqs:
        value += tone(t, start, freq, decay)
    return value

def generate():
    ROOT.mkdir(exist_ok=True, parents=True)
    rng = Random(107)
    for name, (duration, notes, bend, noise) in SCORES.items():
        data = bytearray()
        low = 0.
        for n in range(round(duration * RATE)):
            t = n / RATE
            mix = 0.
            for j, freq in enumerate(notes):
                start = duration * j * .68 / len(notes)
                u = (t-start)/(duration-start)
                if u <= 0:
                    continue
                phase = 2*pi*freq*(t-start)*(1+.5*bend*u)
                env = min(1., (t-start)/.009) * exp(-4*u) * (1-u)
                mix += (sin(phase)+.17*sin(phase*2.003))*env
            low += .24*(rng.uniform(-1,1)-low)
            sample = mix*(1-noise) + 2.8*low*noise*min(1,t/.016)*exp(-4*t/duration)
            if name == "boom":
                sample *= min(1.,t/.048)**2
            elif name == "cut":
                sample = tanh(sample*1.9)*.85+.15*sin(2*pi*1230*t)*exp(-24*t)
            elif name == "glitch":
                sample *= .55+.45*(1 if int(t*46)%3 else -1)
            elif name == "laser":
                sample = tanh(sample*2.6)*.82+.18*sin(2*pi*2900*t)*exp(-46*t)
            elif name == "shatter":
                sample = tanh(sample*1.5)*.78+.22*sin(2*pi*3520*t)*exp(-14*t)*(0.6+0.4*abs(sin(2*pi*63*t)))
            elif name == "fanfare":
                sample = .55*chord(t,0.0,(523.25,659.25,783.99),6.0)
                sample += .55*chord(t,0.22,(783.99,987.77,1174.66),5.5)
                sample += .75*chord(t,0.44,(523.25,659.25,783.99,1046.5),1.65)
                sample += .16*tone(t,0.44,2093.0,4.5)+.10*tone(t,0.50,2637.0,6.0)
                sample *= 1.12
            elif name == "star_pop":
                sample = .55*tone(t,0.0,1568.0,10.0)+.40*tone(t,0.012,2093.0,12.0)
                sample += .30*tone(t,0.028,2637.0,14.0)+.18*tone(t,0.045,3136.0,18.0)
            elif name == "firework":
                sample = 0.0
                if t < .38:
                    u = t / .38
                    phase = 2*pi*(850.0*t + 1500.0*.38*u*u*u/3.0)
                    sample = .32*sin(phase)*min(1.,t/.03)*min(1.,(.38-t)/.04)
                pop_t = t - .31
                if pop_t > 0:
                    sample += .55*sin(2*pi*72.0*pop_t)*exp(-16.0*pop_t)*min(1.,pop_t/.012)
                    sample += .50*low*exp(-6.0*pop_t)*min(1.,pop_t/.01)
                    sample += .12*sin(2*pi*2800.0*t)*exp(-14.0*pop_t)*(0.5+0.5*abs(sin(2*pi*55.0*t)))
            elif name == "level_up":
                sample = .60*tone(t,0.0,523.25,3.0)+.60*tone(t,0.09,659.25,3.0)
                sample += .65*tone(t,0.18,783.99,3.2)+.80*tone(t,0.27,1046.5,1.8)
                sample += .18*tone(t,0.27,2093.0,4.5)
            elif name == "chest_open":
                sample = .34*sin(2*pi*1900.0*t)*exp(-55.0*t)*min(1.,t/.004)
                sample += .18*low*exp(-35.0*t)
                sample += .50*tone(t,0.05,1046.5,5.5)+.50*tone(t,0.12,1318.5,5.0)
                sample += .55*tone(t,0.19,1568.0,4.5)+.65*tone(t,0.26,2093.0,2.2)
            elif name == "boss_warn":
                f = 110.0 if t < .45 else 82.41
                start = 0.0 if t < .45 else .45
                u = t - start
                if 0.0 < u < .43:
                    phase = 2*pi*f*u
                    horn = sin(phase)+.38*sin(2*phase)+.18*sin(3*phase)+.10*sin(4*phase)
                    env = min(1.,u/.04)*min(1.,(.43-u)/.07)*exp(-1.8*u)
                    sample = .55*horn*env
                else:
                    sample = 0.0
            elif name == "roar":
                # Low, expressive predator growl: a descending fundamental with throat roughness
                # and a soft low-passed breath. No harsh highs; the tail closes gently.
                u = t / duration
                env = min(1., t / .045)**1.4 * min(1., (duration - t) / .12) * (1.0 - .28 * u)
                phase = 2 * pi * 104.0 * (t - .36 * t * t / (2 * duration))
                roll = .55 * sin(2 * pi * 30.0 * t) + .22 * sin(2 * pi * 47.0 * t)
                growl = sin(phase + roll) + .42 * sin(2 * phase + .3) + .22 * sin(3 * phase) + .10 * sin(4 * phase)
                throat = .64 + .36 * sin(2 * pi * 27.0 * t + .4)**2
                sample = (.44 * growl * throat + .34 * low) * env
            elif name == "splash":
                # Mosasaurus tail-slap: dark water burst, bright spray and four rising bubbles.
                u = t / duration
                raw = rng.uniform(-1, 1)
                env = min(1., t / .020) * (1.0 - u)**1.55
                sample = .78 * low * env + .11 * (raw - low) * env * (.55 + .45 * exp(-5.0 * t))
                sample += .20 * sin(2 * pi * 148.0 * t) * exp(-15.0 * t) * min(1., t / .014)
                for start, fa, fb, amp, decay in ((.012, 430., 880., .32, 15.), (.085, 620., 1180., .26, 18.), (.155, 820., 1560., .22, 22.), (.235, 1080., 1900., .14, 26.)):
                    v = t - start
                    if v > 0:
                        bubble = 2 * pi * (fa * v + (fb - fa) * v * v / .24)
                        sample += amp * sin(bubble) * min(1., v / .006) * exp(-decay * v)
            elif name == "munch":
                # Gentle, cheerful herbivore nibble: three soft crunches on G-B-D with airy grass.
                raw = rng.uniform(-1, 1)
                sample = 0.0
                for start, freq, gain in ((0.0, 196.0, .52), (.078, 246.94, .57), (.156, 293.66, .63)):
                    v = t - start
                    if v > 0:
                        bite = min(1., v / .006) * exp(-27.0 * v) * min(1., max(0., .088 - v) / .026)
                        crisp = .58 * sin(2 * pi * freq * v) + .13 * sin(4 * pi * freq * v) + .17 * low
                        sample += gain * bite * (crisp + .07 * raw * (1.0 + .3 * sin(2 * pi * 41.0 * t)))
                sample += .10 * low * min(1., t / .02) * min(1., (duration - t) / .04)
            data.extend(pack("<h",round(11000*tanh(sample)*min(1,(duration-t)/.015))))
        with wave.open(str(ROOT/(name+".wav")), "wb") as w:
            w.setparams((1,2,RATE,0,"NONE","not compressed"))
            w.writeframes(data)

if __name__ == "__main__":
    generate()
