#!/usr/bin/env python3
"""Synthesize the 15 s rain-race stereo effects stem from oscillators and noise.

Usage: python3 sound.py OUTPUT.wav [--engine 1.0] [--weather 1.0]
Requires NumPy and SciPy. No media or other project files are read.
"""

import argparse
from pathlib import Path
import wave

import numpy as np
from scipy import signal
from scipy.ndimage import maximum_filter1d

SR = 48000
LENGTH = 15 * SR
TAU = 2 * np.pi


def racing_stem(engine_gain, weather_gain):
    # Keep the original 30 s oscillator and noise buffers, trimming after
    # synthesis so every seeded droplet stays synchronized to its frame.
    N = 30 * SR
    T = np.arange(N) / SR
    rng = np.random.default_rng(730_641)

    def clock(seconds):
        return np.arange(round(SR * seconds)) / SR

    def bus():
        return np.zeros((N, 2))

    def curve(t, *xy):
        return np.interp(t, xy[0::2], xy[1::2])

    def smooth(t, a, b):
        k = np.clip((t-a)/(b-a), 0, 1)
        return (3-2*k)*k*k

    def gate(t, a, b, c, d):
        return smooth(t, a, b) * (1 - smooth(t, c, d))

    def norm(x):
        return x / (np.sqrt(np.mean(x*x)) + 1e-12)

    def filt(x, hz, mode, order=2):
        sos = signal.butter(order, hz, btype=mode, fs=SR, output="sos")
        return signal.sosfilt(sos, x, axis=0)

    def low(x, hi, order=2):
        return filt(x, hi, 'low', order)

    def high(x, lo, order=2):
        return filt(x, lo, 'high', order)

    def band(x, lo, hi, order=2):
        return filt(x, [lo, hi], 'bandpass', order)

    def fog(t, lo, hi, order=2):
        return norm(band(rng.normal(size=len(t)), lo, hi, order))

    def drift(t, rate):
        return norm(low(rng.normal(size=len(t)), rate))

    def phase(hz):
        return np.cumsum(hz)/SR

    def put(dst, when, x, pan=0., level=1.):
        """Equal power pan, with 0 dB to both channels at the centre."""
        idx = round(when * SR)
        start = max(-idx, 0)
        end = min(len(x), N-idx)
        if end <= start:
            return
        if x.ndim == 1:
            x = x * level
            x = np.stack([x*np.sqrt(1-pan), x*np.sqrt(1+pan)], axis=-1)
        else:
            x = x * level
        dst[idx+start:idx+end] += x[start:end]

    def delay(x, sec):
        n = round(sec * SR)
        return np.pad(x, [(n, 0)] + [(0, 0)]*(x.ndim-1))[:len(x)]

    def reflect(x, rt, first=.024, lo=130, hi=5800):
        # Sparse early reflections give way to two independent late fields.
        t = clock(rt * 1.15)
        x = band(x, lo, hi)
        out = bus()
        for ch in range(2):
            z = rng.normal(size=len(t))*smooth(t, first, first+.025)
            z *= np.exp(-6.91*(t-first)/rt)
            z /= np.sqrt(np.sum(z*z))
            for j in range(7):
                off = first + j*.008 + rng.uniform(-.003, .003)
                z[round(SR*off)] += (-1)**j * .51*np.exp(-j*.25)
            feed = .72*x[:,ch] + .28*x[:,1-ch]
            out[:,ch] = signal.fftconvolve(feed, z)[:N]
        return out

    def pulse_train(cycles, power, n, jitter):
        # Six uneven firing events per 720 degrees. Interpolate fractional ignition times.
        ticks = 6*cycles
        indices = np.arange(1, int(ticks[-1]))
        xy = np.interp(indices, ticks, np.arange(n))
        xy += rng.normal(size=len(xy))*jitter
        valid = (xy >= 0) & (xy < n-1)
        xy, indices = xy[valid], indices[valid]
        pulse = np.asarray(power)[indices % 6] * np.clip(1 + .17*rng.normal(size=len(xy)), .35, 1.5)
        u = xy.astype(int)
        r = xy-u
        out = np.zeros(n)
        np.add.at(out, u, (1-r)*pulse)
        np.add.at(out, u+1, r*pulse)
        return out

    def motor(t, rpm, throttle, colour=1., close=False):
        """Pressure pulses sent through two exhaust banks, intake and driven gears."""
        flutter = .0033*drift(t, 9) + .0025*drift(t, 47)
        cycles = phase(rpm/120 * (1+flutter))
        angle = TAU*cycles
        n = len(t)
        pulse = pulse_train(cycles, [1.18, .56, .94, .77, .79, .65], n, 2.15)
        # Exhaust chamber and collector. The bank balance preserves the half-orders.
        pipe = pulse + .39*delay(pulse, .0013/colour) - .28*delay(pulse, .00265/colour)
        rumble = norm(band(pipe, 76, 340*colour))
        body = norm(band(pipe, 350*colour, 1030*colour))
        bark = norm(band(pipe, 1240*colour, 2900*colour))
        act = 1 + drift(t, 33)*.095 + drift(t, 110)*.04
        dry = (.62*rumble + .52*body + .26*bark*(.35+.7*throttle)) * act
        # Intake and flywheel. The four-stroke cycle is the reference frequency.
        intake = np.sin(angle + .28*np.sin(2*angle)) + .42*np.sin(2*angle+.5)
        intake += .39*np.sin(3*angle+1.)+.2*np.sin(4*angle)
        induction = fog(t, 430, 3940)*(.63 + .37*np.maximum(dry,0))
        air = .11*fog(t, 1950, 7400) * (.8+.38*np.cos(6*angle))
        voice = np.tanh(1.32*dry + .52*intake + .28*induction + air)
        voice = low(voice, 6800*colour)
        if close:
            lash = np.sin(2*angle + .32*np.sin(angle))
            gear = np.sin(8.17*angle + .66*lash) + .54*np.sin(12.26*angle+.5*lash)
            voice += (.070*gear+.10*lash) * (1+drift(t, 18)*.14)
            voice += .070*norm(band(pulse, 2850, 6700)) * throttle
            # Unequal-length bank resonances sharpen under load. Cylinder-rate partials
            # move through a fixed resonant band instead of holding a single tone.
            shell = norm(band(pipe,755,1540,3))
            bark2 = np.tanh(shell + .33*np.sin(9*angle + .5))
            voice += .17*bark2*(.6+.4*throttle)
            voice += .067*np.cos(6*angle+.5*lash)*(1+.33*drift(t,25))*throttle
        return norm(high(voice, 63))*(.41+.59*throttle)

    def pass_car(center, side, delta, speed, paint):
        # Relative speed and abeam distance determine the instantaneous Doppler ratio.
        u = clock(5.2)
        t = u-3.2
        d = np.sqrt(delta**2 + (speed*t)**2)
        doppler = 1/(1 + speed**2*t/(343*d))
        rpm = (10950 + 290*t + 180*np.sin(2.4*t+paint*4))*doppler*paint
        x = motor(u, rpm, .93, paint)
        near = (delta/d)**.59
        x = low(x, 1560)*(1-near) + x*near
        x *= .68+.32*smooth(t,-.08, .02)
        x += .44*fog(t, 90, 875)*near + .21*fog(t,1200,8500)*near
        x *= near*gate(u,0,.55,4.4,5.2)
        pan = side*(.16+.72*(delta/d)**.75)
        v = bus()
        put(v, center-3.2, x, pan, .168)
        return v

    def hero_motor():
        # Curves correspond to lens changes and the sequence of gear changes.
        rpm = curve(T, 0,9010, .54,10850, 1.06,12450, 1.13,10200, 1.82,11750,
                  2.40,12810, 2.48,10490, 3.5,12100, 4,9800, 7.8,10700,
                  9.65,11700, 10.27,12680, 10.34,10350, 11.38,12180, 11.50,11850,
                  11.79,9300, 11.85,10800, 12.14,8670, 12.20,9980, 12.39,9120,
                  12.78,10100, 13.52,12690, 13.59,10410, 14.27,11650,
                  14.91,12590, 14.98,10500, 15.90,11700, 16.7,12500,
                  16.77,10800, 17.88,11960, 18.25,12100, 18.59,10130,
                  18.66,11660, 19.10,9260, 19.17,10950, 19.53,9730, 20.14,10960,
                  20.91,12250, 21.08,12540, 21.15,10370, 21.77,11200,
                  22.06,8960, 22.13,10690, 22.50,8640, 22.57,10310,
                  22.93,8420, 23.00,9760, 23.40,8810, 23.75,9160, 24.68,10720,
                  25.36,12550, 25.43,10260, 26.16,12620, 26.23,10380,
                  27.18,12760, 27.25,10640, 28.49,12900, 28.56,10710, 30,12500)
        # Camera accelerates past the exhaust then aims back at the nose.
        rpm *= curve(T, 0,1, 3.4,1.006, 9.8,1.02, 11.47,1, 11.94,.92,
                     12.52,1.018, 14.48,1.048, 15.13,.956, 16.7,.984, 18,1,
                     20.85,1.022, 21.61,1.063, 21.81,1, 30,1)
        throttle = curve(T, 0,.81, .8,1, 11.43,1, 11.6,.11, 12.36,.1, 12.63,.89,
                     13,1, 16.74,1, 17.45,.8, 18.23,.95,18.39,.15, 19.37,.16,
                     19.65,.85, 20.,1, 21.62,1, 21.95,.12, 23.39,.11, 23.65,.74, 24.85,1)
        cut = np.ones(N)
        down = [11.79,12.14,18.59,19.10,22.06,22.50,22.93]
        up = [1.06,2.40,10.27,13.52,14.91,16.70,21.08,25.36,26.16,27.18,28.49]
        for at in down:
            throttle += .71*gate(T, at-.031, at+.006, at+.067, at+.143)
            cut -= .29*gate(T, at-.06, at-.03, at-.012, at+.004)
        for at in up:
            cut -= .84*gate(T,at-.018,at+.004,at+.053,at+.1)
        near = curve(T,0,.79, 3.46,1, 3.53,0, 9.10,.13, 10.28,1, 14.63,1, 16.66,.19,
                     19.4,.33, 21.68,.91, 21.94,.63, 23.7,.72, 25.4,.95, 30,1)
        x = motor(T, rpm, throttle, close=True)
        x = low(x, 1220)*(1-near) + x*near
        x *= cut
        main = bus()
        steering = curve(T,0,.05,1.21,-.06,3.46,.45,7,.08,9.55,-.25,10.88,.22,
                         11.83,.43,13.53,.68,14.66,.72,15.94,.34,16.8,.03,18.63,-.17,
                         19.62,.29,20.84,.02,21.7,-.25,22.07,-.38,23.25,.31,24.73,.04,26.5,-.14,28.62,.1,30,-.06)
        put(main,0,x,steering)
        # Front intake, turbo impeller and chain whine. Let the air carry the tone.
        turbo = np.sqrt(np.maximum(0,low(throttle,2.35)))
        whirl = phase(820+turbo*(rpm*.073)+16*drift(T,21))
        bleed = (fog(T,920,2780)*.39 + .14*np.sin(TAU*whirl))*turbo
        put(main,0,bleed*(.44+.3*(1-near)),steering*.64)
        main[:,0] += .22*delay(x,.0037)
        main[:,1] += .18*delay(x,.0051)
        overrun = gate(T,11.49,11.62,12.33,12.50) + gate(T,18.29,18.45,19.39,19.62)
        overrun += gate(T,21.89,21.98,23.37,23.59)
        rasp = np.tanh(fog(T,210,850)*.9 + fog(T,950,2550)*.41)
        rasp *= (1+.8*drift(T,41)) * overrun
        put(main,0,rasp,-.29,.31)
        put(main,0,delay(rasp,.0087),.72,.19)
        for at in up + down:
            t = clock(.34)
            z = .55*fog(t, 240, 2700)*np.exp(-t/.024) + .75*fog(t, 100, 520)*np.exp(-t/.042)
            z += np.sin(TAU*(69*t+2.4*(1-np.exp(-t/.017))))*np.exp(-t/.043)
            gain = rng.uniform(.81,1.21) if at in down else 1.78
            put(main, at, np.tanh(1.42*z)*smooth(t,0,.0007), .15, gain)
            z = (.63*fog(t,820,3400)+.31*fog(t,3650,9390)) * gate(t,0,.017,.053,.243)
            z *= (1+.25*drift(t,48))
            put(main, at-.014, z, -.39, gain*.49)
            for _ in range(3 if at in down else 2):
                p = fog(t,310,4200)*np.exp(-t/rng.uniform(.003,.017))
                put(main,at+rng.uniform(.01,.089), p*smooth(t,0,.0004), .19, .7)
        for at in np.r_[rng.uniform(11.55,12.33,9),rng.uniform(18.4,19.43,7),rng.uniform(21.86,23.44,16)]:
            t = clock(.13)
            z = np.tanh(fog(t,240,3950)) * np.exp(-t/.015)*smooth(t,0,.0002)
            put(main,at,z,rng.uniform(-.26,.26),rng.uniform(.16,.91))
        amp = curve(T, 0,.116, 1.86,.132,3.41,.152, 3.49,.12,3.55,0,7.5,0,9.20,.022,
                    9.84,.087,10.50,.121,11.77,.136,12.21,.094,12.54,.122,14.77,.145,
                    15.51,.097,16.53,.061,17.70,.076,19.44,.091,20.87,.112,21.68,.14,
                    21.81,.102,23.1,.126,24.3,.099,24.99,.121,27.89,.109,29.64,.12)
        # Carbon floor and undertray buzz at the camera during wheel and nose passes.
        baffle = .43*norm(band(x,156,390)) + .22*fog(T,73,158)
        fill = gate(T,2.48,3.26,3.45,3.49) + gate(T,10.13,11.39,11.77,11.83)
        fill += gate(T,13.58,14.64,14.86,15.23) + gate(T,21.10,21.6,21.7,21.75)
        put(main,0,baffle*fill,steering*.79)
        return main * amp[:,None]

    def spray(dst, onset, length, count, level, pan=0., spread=1.0, burst=False):
        # Tiny discontinuous impacts, each with a different droplet resonance.
        for _ in range(count):
            t = clock(rng.uniform(.011, .066))
            start = rng.uniform(0, length)
            if burst:
                start = (start/length)**2 * length
            freq = rng.uniform(920,4800)
            env = smooth(t,0,.00023)*np.exp(-t/(t[-1]*.157))
            x = (.38*np.sin(TAU*freq*(t+12*t*t)) + .67*rng.normal(size=len(t)))*env
            put(dst, onset+start, x, pan + spread*rng.uniform(-1,1),
                level*rng.lognormal(-.4,.58)*(.93-.72*start/length if burst else 1))

    def wet_road():
        out = bus()
        speed = curve(T,0,.84,3.44,1,3.55,.26,4.7,.52,7.5,1,11.76,.95,12.19,.48,13,.79,
                      14.79,1,17,.71,19.21,.66,21.7,.93,23.36,.58,25,.93,28,1)
        contact = curve(T,0,.68,3.46,1.31,3.55,0,7,.0,8.2,.38,9.8,.61,11.73,1.34,
                        12.2,.84,14.5,1,16.75,.25,21.67,.8,22.12,.54,24.89,.8,25.17,.54)
        wheel = TAU*phase(37*speed)
        for ch in range(2):
            weather = .017*fog(T,850,6550)+.006*fog(T,2850,12600)+.021*fog(T,190,1100)
            weather *= (.91+.11*drift(T,2))*curve(T,0,.62,3.57,.67,4.34,.98,7.42,.61,24.92,.57,25.12,.12)
            air = .037*fog(T,64,210) + .032*fog(T,242,1020) + .015*fog(T,1450,5500)
            air *= (1 + .19*drift(T,4) + .07*drift(T,24)) * speed
            road = .022*fog(T,2800,11600) + .027*fog(T,810,3700)
            road *= 1 + .19*np.sin(wheel + .37*ch) + .17*drift(T,15) + .075*drift(T,65)
            out[:,ch] = weather + air + road*contact
            t = T-11.78-.009*ch
            slap = .128*fog(T,106,740) * gate(t,-.023,.009,.045,.245)
            foam = .076*fog(T,680,3400)*gate(t,-.035,.031,.095,.372)
            haze = .053*fog(T,3500,11700)*gate(t,.019,.064,.17,.54)
            out[:,ch] += (slap+foam+haze) * (1+.25*drift(T,22))
        spray(out,.007,24.98,2790,.020)
        spray(out,2.7,.81,236,.032,pan=.38,spread=.55)
        spray(out,10.18,1.58,267,.029,pan=.38,spread=.55)
        spray(out,11.78,.65,390,.083,burst=True)
        # Resonant water cavities in the wake, followed by spatters on the lens.
        for i in range(68):
            t = clock(.16)
            offset = .035 + .65*rng.random()**1.5
            f = rng.uniform(260,1780)
            tau = rng.uniform(.004,.019)
            tone = np.sin(TAU*f*(t+4.6*t*t)) + .37*fog(t,730,3100)
            plop = tone*smooth(t,0,.001)*np.exp(-t/tau)
            put(out,11.78+offset,plop,rng.uniform(-.95,.95),rng.uniform(.025,.088))
        for t0 in [3.38,11.74,14.81]:
            t = clock(.48)
            z = .53*fog(t,70,300) + .24*fog(t,320,1460)
            z += np.sin(TAU*(62*t-2.1*np.exp(-t/.025)))
            put(out,t0,z*gate(t,0,.036,.058,.4)*np.exp(-t/.101),.21,.119)
        for t0, pan in [(11.48,.41),(18.44,-.39),(22.06,.25),(22.81,-.24)]:
            t = clock(.74)
            z = .34*fog(t,1040,1170,3)+.19*fog(t,1880,2230)+.64*fog(t,360,3180)
            put(out,t0, z*(1+.27*drift(t,18))*gate(t,0,.08,.18,.68),pan,.039)
        for at,side,level in [(3.46,1,1.4),(4.9,-1,.55),(5.95,1,.73),(6.89,-1,.91),
                              (14.79,1,1.42),(21.72,-1,1.41),(24.96,1,1.2)] + [
                                  (25.39+.49*i-.010*i*i,(-1)**i,.54) for i in range(13)]:
            t=clock(.85)-.51
            near=np.exp(-np.abs(t)*16)
            z = .066*fog(t,85,465)+.034*fog(t,520,3300)+.018*fog(t,2700,6800)
            put(out,at-.51,z*near,side*(.22+.61*near),level)
        return out

    def track():
        sea = wet_road()
        distant = bus()
        for i in range(3):
            t = clock(5.8)
            rpm = rng.uniform(8900,10700) + t*590 - 1930*smooth(t,2.9+i*.42,3+i*.42)
            x = low(motor(t,rpm,.95, .93+i*.07), 930+i*182)
            put(distant,3.5,x*curve(t,0,.0,.15,.005,1.88,.012,3.64,.027,4.46,.022,5.35,0), -.55+i*.55)
        cars = bus()
        for args in [(7.65,1,3.8,51,.915),(8.10,-1,3.6,57,1.03),
                     (8.55,1,3.9,58,.984),(9.10,-1,3.5,51,1.067),(9.55,1,3.3,60,.947)]:
            cars += pass_car(*args)
        harbour = reflect(.71*distant + .26*cars,1.49, .051,120,3350)
        hero = hero_motor()
        # Maintain the seeded early-reflection sequence at the original cue positions.
        # The tunnel IR is outside this cut. Advance only its random stream.
        for _ in range(2):
            rng.normal(size=round(SR * (1.18 * 1.15)))
            rng.uniform(-.003, .003, size=7)
        occlusion = gate(T,11.8,11.92,12.11,12.45)[:,None]
        hero = hero*(1-.92*occlusion) + low(hero,290)*occlusion*.81
        motors = distant + harbour + cars + hero
        motors += reflect(hero,.82,.032,180,3200)*.136
        x = weather_gain * sea + engine_gain * motors
        window = (gate(T,3.48,3.56,3.75,4.1)*.76 + gate(T,12,12.19,12.37,12.52)*.41)[:,None]
        return x*(1-window) + low(x,370)*.39*window

    def prepare(x):
        x = high(x,24)
        # Centre the deepest bass for mono compatibility.
        side = low((x[:,0]-x[:,1])*.5,93)
        x[:,0] -= side
        x[:,1] += side
        return x

    # The master bus is calibrated before the additional camera effects.
    return prepare(track()[:LENGTH]) * .696914 * smooth(T[:LENGTH],0,.009)[:,None]


def cut(effects, engine_gain, weather_gain):
    sr, n, tau = SR, LENGTH, TAU
    t = np.arange(n)/sr
    rng = np.random.default_rng(779831)

    def smooth(x):
        r=np.clip(x,0,1)
        return r*r*(3-2*r)

    def rise(a,b):
        return smooth((t-a)/(b-a))

    def window(a,b,c,d):
        return rise(a,b)*(1-rise(c,d))

    def cols(x):
        return np.asarray(x)[...,None]

    def filt(x,lo,hi=None):
        if hi is not None:
            p=signal.butter(2,[lo,hi],btype='bandpass',fs=sr,output='sos')
        else:
            p=signal.butter(2,lo,fs=sr,output='sos')
        return signal.sosfiltfilt(p,x,axis=0)

    def noise(lo,hi,size=n):
        x=filt(rng.standard_normal(size),lo,hi)
        return x/np.std(x)

    def side(x,p):
        return np.column_stack((x*np.sqrt(1-p),x*np.sqrt(1+p)))

    def rain_take():
        sr, n = 48000, 120000
        t = np.arange(n)/sr + 10.5
        rand = np.random.default_rng(128632)
        def ease(x):
            a = np.clip(x,0,1)
            return a*a*(3-2*a)
        def gate(a,b,c,d):
            return ease((t-a)/(b-a))*ease((d-t)/(d-c))
        def band(x,l,h):
            sos = signal.butter(2,[l,h],btype='bandpass',output='sos',fs=sr)
            return signal.sosfilt(sos,x,axis=0)
        def wind(l,h):
            a = band(rand.normal(size=n),l,h)
            return a/np.std(a)
        def pan(x,p):
            return np.stack((x*np.sqrt(1-p), x*np.sqrt(1+p)),axis=-1)

        car = effects[504000:624000]
        # The original track already includes high frequency droplet impacts. Soften
        # the leading edge when the follow camera enters the mist, leaving low body.
        soak = gate(11.755,11.825,11.966,12.315)
        veiled = signal.sosfiltfilt(signal.butter(2,5100,output='sos',fs=sr),car,axis=0)
        direct = car + (veiled-car)*(.07+.54*soak[:,None])
        scene = np.zeros_like(car)

        # Tyre pitch and spray follow distance travelled along the braking curve.
        rot = np.cumsum((45-12*ease((t-10.5)/2.5))/(sr*.36))
        near = gate(10.35,11.44,11.77,12.46)
        for side in (-1,1):
            edge = .009*wind(460,1220) + .012*wind(1730,3980) + .006*wind(4100,7800)
            pressure = 1+.105*np.sin(rot+side)+.17*wind(3,21)+.084*wind(22,117)
            scene += pan(edge*pressure*(.32+.59*near-.19*side*near),.60*side+.18*near)
            # Small near-mic eddies decorrelate above 110 Hz, low pressure remains centred.
            scene += pan(.008*wind(115,318)*(.87+.19*wind(1,13)),.65*side)
        scene += pan(.012*wind(45,121)*(1+.19*wind(2,10))*(1+.56*near),0.)

        # Water reaches the left rear contact patch, travels up the sidewall and
        # then crosses the camera before the tail of the original impact decays.
        rise = gate(11.705,11.754,11.767,11.89)
        hit = gate(11.759,11.807,11.827,11.964)
        wash = gate(11.795,11.859,11.921,12.29)
        scene += pan((.043*wind(95,390)+.024*wind(510,1860)+.014*wind(3000,6820))*rise,-.71)
        scene += pan((.046*wind(41,93)+.021*wind(120,440))*hit,.03)
        scene += pan((.017*wind(350,2140)+.011*wind(1700,5310))*wash*(1+.32*wind(3,49)),.46)
        # Close splashes on the housing, damped resonances with an upward chirp.
        for a in [11.735,11.772,11.801,11.818,11.845,11.899,11.933,12.041]:
            u = np.arange(1728)/sr
            tau = rand.uniform(.0021,.0052)
            f = rand.uniform(395,1140)
            lobe = np.sin(2*np.pi*f*u*(1+12*u))+.63*band(rand.normal(size=len(u)),450,7400)
            drip = lobe*ease(u/.00027)*np.exp(-u/tau)*rand.uniform(.046,.105)
            m = round(sr*(a-10.5))
            scene[m:m+len(u)] += pan(drip,rand.uniform(-.85,.37))

        # Equal gain across channels, true-peak safety for AAC, 6 ms / 16 ms handles.
        scene = direct + weather_gain * scene
        scene *= (ease((t-10.5)/.006)*ease((t[-1]-t)/.016))[:,None]
        # Fixed chase-camera calibration preserves the mix ratio when either bus is attenuated.
        scene *= 1.2866883794
        peak = maximum_filter1d(abs(scene).max(axis=1),size=1536)
        gain = signal.fftconvolve(np.minimum(1,.788/(peak+1e-9))-1,np.hanning(1153)/576,'same')+1
        scene *= gain[:,None]
        return scene

    # Pass from the dry carbon / blueprint stage to an unfiltered, stereo wheel chase.
    hi=effects-filt(effects,1850)
    engine=effects-cols(.76*(1-rise(.79,2.35)))*hi
    weight=.58+.61*rise(.06,1.80)
    weight-=.25*rise(2.93,3.4)
    weight+=.22*rise(3.51,6.7)
    weight+=.035*rise(8.98,10.16)
    engine*=cols(weight)
    # The final tyre leaves with a falling pitch and rapidly closing bandwidth.
    late=np.maximum(t-14.34,0)
    src=t-.239*(late-.049*(1-np.exp(-late/.049)))
    engine=np.column_stack([np.interp(src,t,x) for x in engine.T])
    engine+=cols(.86*rise(14.38,14.57))*(filt(engine,1300)-engine)
    engine*=cols(1-.88*rise(14.356,14.53)-.12*rise(14.49,14.85))
    foley=np.zeros((n,2))
    # Grip and wheel spray, wide hiss with a common low-frequency pressure component.
    ground=window(.62,2.11,3.4,3.56)+window(6.84,8.56,14.34,14.54)
    for i in [-1,1]:
        slip=.009*noise(460,1240)+.012*noise(1760,3920)+.006*noise(4150,7890)
        flutter=1+.11*np.sin(tau*19.7*t+i)+.17*noise(3,21)+.083*noise(22,117)
        foley+=side(slip*flutter*ground*(.49+.39*window(13.35,13.95,14.36,14.56)),.61*i)
        foley+=side(.008*noise(115,318)*(.86+.20*noise(1,13))*ground,.65*i)
    foley+=side(.012*noise(45,121)*(1+.19*noise(2,10))*ground,0.)
    # First wet glint and the diagonal pressure wave, sweeping right to left.
    flood=window(.96,1.45,1.99,2.67)
    rush=window(1.71,2.076,2.11,2.49)
    jet=.017*noise(250,1220)+.025*noise(1580,5600)+.009*noise(5100,13300)
    jet*=flood*(1+.22*noise(6,29))*(.46+.87*rush)
    foley+=side(jet,.83-1.72*rise(1.07,2.28))
    foley+=side((.045*noise(67,306)+.023*noise(490,1940))*rush,-.27)
    for j in range(96):
        a=rng.uniform(1.10,2.57)
        size=1920
        x=np.arange(size)/sr
        resonance=rng.uniform(750,3030)
        y=np.sin(tau*resonance*x*(1+x*5.7))*.63+.51*noise(730,5600,size)
        y*=np.exp(-x/rng.uniform(.0017,.0061))*smooth(x/.00035)*rng.uniform(.018,.078)
        ix=int(sr*a)
        foley[ix:ix+size]+=side(y,np.clip(.75-1.2*(a-1.10)+rng.uniform(-.33,.33),-.96,.96))
    # Near wheel sweeps across the lens, then a quiet top-of-dive release.
    u=t-3.424
    foley+=side((.054*noise(58,198)+.029*noise(350,1900))*np.exp(-abs(u)*15),-.52*np.tanh(u*18.))
    foley+=side(.038*noise(38,87)*window(3.385,3.445,3.49,3.684),0.)
    fall=window(3.56,6.20,6.88,7.60)
    for i in [-1,1]:
        foley+=side((.009*noise(101,361)+.008*noise(450,1850)+.004*noise(3335,7760))*
                    fall*(1+.19*noise(2,10)),.71*i)
    foley+=side(.018*noise(40,94)*fall,0)
    # The main track has five distinct car passes. Add the three less prominent
    # runners in the opposite lanes, each with a separate Doppler trajectory.
    foley *= weather_gain
    for when,s,base,rate,accent in [(7.20,-1,170.,33.,.053),(7.67,-1,186.,42.,.037),(8.56,-1,168.,37.,.028)]:
        u=t-when
        d=np.hypot(3.22,u*rate)
        doppler=1/(1+rate*rate*u/(343*d))
        phi=tau*np.cumsum(doppler*(base+4.3*np.sin(1.3*t)+.28*noise(4,19)))/sr
        near=(3.22/d)**.86*window(when-1.12,when-.59,when+.55,when+.98)
        eng=(.84*np.sin(3*phi)+.54*np.sin(6*phi+.5)+.37*np.sin(4.51*phi))
        eng+=near*(.43*noise(103,638)+.26*noise(1111,6900)+.16*np.sin(9*phi))
        foley+=engine_gain*side(eng*near*accent,s*(.20+.65*near))
    # Last macro pass: damped wheel cavity, outer wind and sudden fly-away.
    u=t-14.402
    burst=np.exp(-abs(u)*16)*window(13.78,14.03,14.55,14.83)
    foley+=weather_gain*side(burst*(.067*noise(67,246)+.033*noise(421,1775)+.027*noise(1460,6680)),
                  .63*np.tanh(19*u))
    # Reflection decay on the tail only, with no buzz after the cut.
    for ix,gain in [(2140,.146),(3338,.123),(6189,.077),(9230,.066)]:
        foley[ix:]+=filt(engine[:-ix],156,4800)*cols(window(14.38,14.465,14.67,14.817)[ix:])*gain
    mix=(engine+foley)*cols(rise(0,.009)*(1-rise(14.859,t[-1])))
    peak=maximum_filter1d(abs(mix).max(axis=1),size=1680)
    look=signal.fftconvolve(np.minimum(1,.772/(peak+1e-12))-1,np.hanning(1217)/608,'same')+1
    mix*=cols(look)
    # Match the original retake handles at 10.5 and 13 s.
    orig=rain_take()
    start=504000
    sl=slice(start,start+120000)
    local=np.arange(120000)/sr
    a=smooth((local-.001)/.005)*smooth((local[-1]-local-.001)/.015)
    handles=smooth(local/.006)*smooth((local[-1]-local)/.016)
    mix[sl]=mix[sl]*cols(1-a)+orig*cols(a/np.maximum(.02,handles))
    return mix


def gain(value):
    x = float(value)
    if not 0 <= x <= 3:
        raise argparse.ArgumentTypeError("gain must be between 0 and 3")
    return x


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="15 s stereo 48 kHz 24-bit PCM WAV")
    parser.add_argument("--engine", type=gain, default=1.0,
                        help="engine, gearbox and passing cars, 0–3 (default 1)")
    parser.add_argument("--weather", type=gain, default=1.0,
                        help="wind, wet road, spray and lens impacts, 0–3 (default 1)")
    parser.add_argument("--force", action="store_true", help="replace an existing output WAV")
    args = parser.parse_args()
    if args.output.suffix.lower() != ".wav":
        parser.error("output must have a .wav extension")
    if args.output.exists() and not args.force:
        parser.error("output already exists, choose another name or pass --force")
    if args.weather == 0 and args.engine == 0:
        parser.error("both gains are zero")
    effects = racing_stem(args.engine, args.weather)
    mix = cut(effects, args.engine, args.weather)
    tp = abs(signal.resample_poly(mix, 4, 1, axis=0)).max()
    if not np.isfinite(tp) or tp <= 0 or mix.shape != (LENGTH, 2):
        raise ValueError("unexpected audio level or shape")
    safety = min(1., .845/tp)
    mix *= safety
    rng = np.random.default_rng(83507)
    dither = rng.triangular(-1., 0., 1., mix.shape)
    bits = np.rint(mix*8388607 + dither).astype('<i4').view(np.uint8).reshape(-1, 4)
    pcm = np.ascontiguousarray(bits[:, :3]).reshape(-1, 6)
    pcm[0] = pcm[-1] = 0
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("wb" if args.force else "xb") as file:
        with wave.open(file, "wb") as w:
            w.setparams((2, 3, SR, LENGTH, "NONE", ""))
            w.writeframes(pcm.tobytes())
    print(f"{args.output} | {LENGTH} frames | estimated peak {20*np.log10(tp*safety):.2f} dBTP")


if __name__ == "__main__":
    main()
