# Fun: listen to continued fractions.  Each partial quotient is one note.
#
#   1, 2, 3, ... 20  -> steps up a C major pentatonic scale from C3 (four
#                       octaves of 5 notes), so 1 = C, 2 = D, 3 = E, 4 = G,
#                       5 = A, 6 = C an octave up, ...
#   above 20         -> a bell: the larger the quotient, the deeper and
#                       longer it rings (one octave down per factor of 16)
#
# The structure of the number becomes audible: the golden ratio repeats one
# note, sqrt(7) loops a riff, e climbs, and pi babbles until 292 tolls.
# Planck's constant h is exact by decree, hence rational: its tune ends.
# hbar = h/2pi is irrational, thanks to pi, and plays on forever.
# The perfect fifth, log2(3/2) octaves, explains the scale all this is played on;
# I0(2)/I1(2) just counts up; the rabbit constant sinks through powers of two; and
# the fraction of a leap day in each year is a calendar four notes long.
# Two are cubic: the size of a hop along the curve y^2 + y = x^3 - x, and cbrt(2), which is
# also the major third of a piano.
#
# Every tune comes in three more versions.  In *_rhythm.wav the quotient sets
# the rhythm too: a is a run of a drum beats, then the drum switches
# (high, low, high, ...), with the note struck at the start of its run.  These
# runs are the number's path in the Stern-Brocot tree: a steps one way, then
# turn.  Above 20 the bell rings alone for a few beats instead of a beats.
#
# The other two play the convergents p/q, the fractions closing in on the number:
#   *_harmony.wav     a drone against a tone p/q times higher: the interval
#                     jumps about, then settles on the number itself
#   *_polyrhythm.wav  p high beats against q low ones in the same bar, for as
#                     long as p is slow enough to count (pi stops at 22 : 7)
#
# There is also a duet in stereo: e on the left, pi an octave higher on the
# right, note against note.  (In the harmony they share the drone, and pi keeps
# its true pitch.)
#
# Run with:  julia --project demos/music_demo.jl [output folder]
# It writes four WAV files per number and four for the duet, by default into demos/music/.
using ContinuedFractionCoding
using Printf

const RATE = 44_100                           # samples per second
const STEP = 0.22                             # seconds from note to note
const PULSE = 0.11                            # seconds from beat to beat
const BELL_PULSES = 8                         # beats a bell lasts in a rhythm
const SCALE = (0, 2, 4, 7, 9)                 # C D E G A, in semitones
const TOP = 20                                # largest quotient on the scale
const NAMES = ("C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B")

# ---- quotient -> pitch (MIDI note number, 60 = middle C) ----
isbell(a) = a > TOP
function midi(a)
    isbell(a) && return max(72 - round(Int, 3 * log2(a / TOP)), 36)
    octave, step = divrem(Int(a) - 1, length(SCALE))
    return 48 + 12octave + SCALE[step+1]
end
freq(note) = 440 * 2.0^((note - 69) / 12)
name(note) = string(NAMES[mod(note, 12)+1], div(note, 12) - 1)
function label(a; shift = 0)
    note = name(midi(a) + shift)
    return isbell(a) ? "($a:$note)" : note
end

# ---- pitch -> sound: decaying partials (frequency ratio, loudness) ----
const PLUCK = [(1.0, 1.0), (2.0, 0.4), (3.0, 0.15), (4.0, 0.06)]
const BELL = [(1.0, 1.0), (2.0, 0.6), (2.4, 0.5), (3.0, 0.35), (4.5, 0.25)]

function add_note!(out, start, a, shift)
    partials = isbell(a) ? BELL : PLUCK
    decay = isbell(a) ? min(Float64(0.5 + 0.1 * log2(a / TOP)), 2.5) : 0.18
    add_tone!(out, start, Float64(freq(midi(a) + shift)), partials, decay, 1.0)
end

function add_tone!(out, start, f, partials, decay, gain)
    for i in 0:min(round(Int, 6decay * RATE), length(out) - start)-1
        t = i / RATE
        env = min(t / 0.005, 1) * exp(-t / decay)     # 5 ms attack: no click
        out[start+i+1] += gain * env * sum(w * sinpi(2f * r * t) for (r, w) in partials)
    end
end

# one voice, transposed by `shift` semitones
function synthesize(q; shift = 0)
    out = zeros(round(Int, (length(q) * STEP + 2) * RATE))
    for (i, a) in enumerate(q)
        add_note!(out, round(Int, (i - 1) * STEP * RATE), a, shift)
    end
    fade = RATE ÷ 2                           # let the tail end in silence
    out[end-fade+1:end] .*= range(1, 0; length = fade)
    return out
end

# ---- quotient -> rhythm: runs of beats on two alternating drums ----
const DRUM = [(1.0, 1.0)]
const HIGH, LOW = (90, 0.03), (54, 0.06)      # MIDI note, decay; F#: off the scale

pulses(a) = isbell(a) ? BELL_PULSES : Int(a)

# melody plus drums; the first beat of each run is accented
function synthesize_rhythm(q; shift = 0)
    out = zeros(round(Int, (sum(pulses, q) * PULSE + 2) * RATE))
    beat = 0
    for (i, a) in enumerate(q)
        at(b) = round(Int, b * PULSE * RATE)
        add_note!(out, at(beat), a, shift)
        note, decay = isodd(i) ? HIGH : LOW
        for b in 0:(isbell(a) ? 0 : Int(a))-1
            add_tone!(out, at(beat + b), freq(note + shift), DRUM, decay,
                      b == 0 ? 1.0 : 0.6)
        end
        beat += pulses(a)
    end
    fade = RATE ÷ 2
    out[end-fade+1:end] .*= range(1, 0; length = fade)
    return out
end

# ---- convergents -> harmony: a drone and a tone p/q times higher ----
const DRONE = 220.0                           # Hz
const CHORD = 1.5                             # seconds per convergent
const ORGAN = [(1.0, 1.0), (2.0, 0.5), (3.0, 0.33), (4.0, 0.25)]

# a held tone from t0 to t1 seconds, with 30 ms ramps at both ends
function add_held!(out, t0, t1, f, gain)
    for i in round(Int, t0 * RATE):round(Int, t1 * RATE)-1
        t = i / RATE
        env = clamp(min(t - t0, t1 - t) / 0.03, 0, 1)
        out[i+1] += gain * env * sum(w * sinpi(2f * r * t) for (r, w) in ORGAN)
    end
end

function synthesize_harmony(ratios; drone = 1.0)
    len = length(ratios) * CHORD
    out = zeros(round(Int, len * RATE))
    add_held!(out, 0.0, len, DRONE, drone)
    for (i, c) in enumerate(ratios)
        add_held!(out, (i - 1) * CHORD, i * CHORD, DRONE * Float64(c), 0.8)
    end
    return out
end

# ---- convergents -> polyrhythm: p beats against q in one bar ----
const BAR = 3.0                               # seconds
const REPEATS = 2                             # bars per convergent
const MAX_BEATS = 24                          # more per bar is a blur
const MAX_LOW_BEATS = 33                      # room for a calendar: 8 leap years in 33

countable(ratios) =
    filter(c -> 0 < numerator(c) <= MAX_BEATS && denominator(c) <= MAX_LOW_BEATS, ratios)

function synthesize_polyrhythm(ratios; shift = 0)
    out = zeros(round(Int, (length(ratios) * REPEATS * BAR + 1) * RATE))
    for bar in 0:length(ratios)*REPEATS-1
        c = ratios[bar÷REPEATS+1]
        for (n, (note, decay)) in ((numerator(c), HIGH), (denominator(c), LOW))
            for b in 0:Int(n)-1
                add_tone!(out, round(Int, (bar + b / n) * BAR * RATE),
                          freq(note + shift), DRUM, decay, b == 0 ? 1.0 : 0.6)
            end
        end
    end
    return out
end

# in a duet, the voice that runs out of convergents holds its last one
held(ratios, n) = [ratios[min(i, end)] for i in 1:n]

# the shorter voice of a duet waits in silence for the longer one
function padded(a, b)
    n = max(length(a), length(b))
    return [a; zeros(n - length(a))], [b; zeros(n - length(b))]
end

# scale all channels together to 90% of full volume
function normalized(channels...)
    peak = maximum(c -> maximum(abs, c), channels)
    return map(c -> c .* (0.9 / peak), channels)
end

# two voices in stereo, each mostly on its own side
const NEAR, FAR = 0.8, 0.3
duet(left, right) = (NEAR .* left .+ FAR .* right, FAR .* left .+ NEAR .* right)

# 16-bit PCM, one vector of samples per channel; WAV is little-endian
function write_wav(path, channels...)
    nch = length(channels)
    pcm = round.(Int16, 32767 .* vec(permutedims(hcat(channels...))))
    open(path, "w") do io
        put(xs...) = foreach(x -> write(io, x isa String ? x : htol(x)), xs)
        put("RIFF", UInt32(36 + 2length(pcm)), "WAVE")
        put("fmt ", UInt32(16), UInt16(1), UInt16(nch), UInt32(RATE),
            UInt32(2nch * RATE), UInt16(2nch), UInt16(16))
        put("data", UInt32(2length(pcm)))
        write(io, htol.(pcm))
    end
end

# ---- the numbers: first n quotients after the integer part ----
# (fewer if x is a Rational whose continued fraction ends sooner)
function quotients(x::Real, n)
    num, den = let r = Rational{BigInt}(x - floor(x))
        numerator(r), denominator(r)
    end
    out = BigInt[]
    while num > 0 && length(out) < n
        a, r = fldmod(den, num)
        push!(out, a)
        num, den = r, num
    end
    return out
end

# the first n convergents of x, starting with its integer part
convergents(x, n) =
    [floor(BigInt, x) + cf_value(q) for q in
     (quotients(x, k) for k in 0:min(n - 1, length(quotients(x, n))))]

# I_n(2), a modified Bessel function: its series is 1/(k! (k+n)!)
bessel(n) = sum(1 / BigFloat(factorial(big(k)) * factorial(big(k + n))) for k in 0:250)

# The rabbit constant 0.1011010110110..., binary digits that breed like Fibonacci's
# rabbits, has the quotients 2^0, 2^1, 2^1, 2^2, 2^3, 2^5, ..., Fibonacci powers of
# two.  We stop after ten: the 48th would have about a billion digits.
fibonacci(n) = n < 2 ? n : fibonacci(n - 1) + fibonacci(n - 2)
const RABBIT = cf_value([big(2)^fibonacci(n) for n in 0:9])

# The year is 365.24219 days, so a calendar needs a leap day in 0.24219 of its years.
# 31 in 128 misses that by a quarter of a second a year; the year itself is less steady.
const LEAP = 31 // big(128)

# Points on the cubic curve y^2 + y = x^3 - x can be added.  Its unbounded branch, closed
# up at infinity, is then a circle, and adding Q = (1, 0) turns it by a fixed part of a
# turn, however far apart the points look.  That part comes from an elliptic integral, by
# Gauss's arithmetic-geometric mean; e1 > e2 > e3 are where the curve is vertical.
function curve_hop()
    e1, e2, e3 = (2 / sqrt(big(3)) * cos((acos(-3sqrt(big(3)) / 8) - 2k * BigFloat(pi)) / 3)
                  for k in (0, 1, 2))
    a, b, c = sqrt(e1 - e3), sqrt(e1 - e2), sqrt(1 - e3)      # the 1 is Q's x
    while a - b > eps(a) * 8
        a, b, c = (a + b) / 2, sqrt(a * b), (c + sqrt(c^2 + b^2 - a^2)) / 2
    end
    return asin(a / c) / BigFloat(pi)
end

setprecision(BigFloat, 2_000)                 # plenty for 48 quotients
const TUNES = [
    ("golden", "golden ratio: always 1, one note forever", (1 + sqrt(big(5))) / 2),
    ("sqrt7", "sqrt(7): periodic, a four-note riff", sqrt(big(7))),
    ("e", "e: Euler's pattern, a steady climb into bells", exp(big(1))),
    ("pi", "pi: noise, with 292 tolling near the start", BigFloat(pi)),
    ("pi_plus_e", "pi + e: nobody has proved it irrational, so the tune might end",
     BigFloat(pi) + exp(big(1))),
    ("planck", "Planck's h = 6.62607015e-34 J*s: a finite tune (mantissa only)",
     662607015 // big(10)^8),
    ("hbar", "hbar = h/2pi = 1.054571817...e-34 J*s: pi makes it endless again",
     BigFloat(662607015 // big(10)^8) / (2 * BigFloat(pi))),
    ("fifth", "log2(3/2), a perfect fifth in octaves: why scales have 5 or 12 notes",
     log2(big(3) / 2)),
    ("bessel", "I0(2)/I1(2): it simply counts, 1, 2, 3, 4, ...", bessel(0) / bessel(1)),
    ("rabbit", "rabbit constant: powers of two with Fibonacci exponents (ten of them)", RABBIT),
    ("leap", "leap years: 1 in 4, 7 in 29, 8 in 33, 31 in 128", LEAP),
    ("curve", "cubic curve: one hop along y^2 + y = x^3 - x, as part of a turn", curve_hop()),
    ("cbrt2", "cbrt(2), a piano's major third: no pattern known", cbrt(big(2))),
]

function save(path, channels...)
    write_wav(path, normalized(channels...)...)
    @printf("  %s  (%.1f s)\n", path, length(channels[1]) / RATE)
end

ratio(c) = "$(numerator(c))/$(denominator(c))"

function main(dir)
    mkpath(dir)
    for (file, title, x) in TUNES
        q = quotients(x, 48)
        @assert cf_decode(cf_encode(q)) == q  # each tune is also a CF message
        c = convergents(x, 8)
        println(title)
        head, more = first(q, 16), length(q) > 16 ? " ..." : "  (the end)"
        println("  quotients   : ", join(head, " "), more)
        println("  notes       : ", join(label.(head), " "), more)
        println("  convergents : ", join(ratio.(c), " "), " ...")
        save(joinpath(dir, "$(file).wav"), synthesize(q))
        save(joinpath(dir, "$(file)_rhythm.wav"), synthesize_rhythm(q))
        save(joinpath(dir, "$(file)_harmony.wav"), synthesize_harmony(c))
        save(joinpath(dir, "$(file)_polyrhythm.wav"),
             synthesize_polyrhythm(countable(c)))
        println()
    end

    e, pi_ = exp(big(1)), BigFloat(pi)
    qe, qpi = quotients(e, 48), quotients(pi_, 48)
    ce, cpi = convergents(e, 8), convergents(pi_, 8)
    println("duet: e (left) and pi (right, an octave higher)")
    println("  e  : ", join(label.(qe[1:16]), " "), " ...")
    println("  pi : ", join(label.(qpi[1:16]; shift = 12), " "), " ...")
    be, bpi = countable(ce), countable(cpi)
    n = max(length(be), length(bpi))
    for (kind, left, right) in (
            ("", synthesize(qe), synthesize(qpi; shift = 12)),
            ("_rhythm", synthesize_rhythm(qe), synthesize_rhythm(qpi; shift = 12)),
            ("_harmony", synthesize_harmony(ce; drone = 0.5),
             synthesize_harmony(cpi; drone = 0.5)),
            ("_polyrhythm", synthesize_polyrhythm(held(be, n)),
             synthesize_polyrhythm(held(bpi, n); shift = 12)))
        save(joinpath(dir, "duet_e_pi$kind.wav"), duet(padded(left, right)...)...)
    end
end

if abspath(PROGRAM_FILE) == @__FILE__
    main(isempty(ARGS) ? joinpath(@__DIR__, "music") : ARGS[1])
end
