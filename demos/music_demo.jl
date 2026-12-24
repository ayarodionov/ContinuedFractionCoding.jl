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
#
# There is also a duet in stereo: e on the left, pi an octave higher on the
# right, note against note.
#
# Run with:  julia --project demos/music_demo.jl [output folder]
# It writes one WAV file per number and one for the duet, by default into demos/music/.
using ContinuedFractionCoding
using Printf

const RATE = 44_100                           # samples per second
const STEP = 0.22                             # seconds from note to note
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
    f = Float64(freq(midi(a) + shift))
    partials = isbell(a) ? BELL : PLUCK
    decay = isbell(a) ? Float64(0.5 + 0.1 * log2(a / TOP)) : 0.18
    for i in 0:min(round(Int, 6decay * RATE), length(out) - start)-1
        t = i / RATE
        env = min(t / 0.005, 1) * exp(-t / decay)     # 5 ms attack: no click
        out[start+i+1] += env * sum(w * sinpi(2f * r * t) for (r, w) in partials)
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

setprecision(BigFloat, 2_000)                 # plenty for 48 quotients
const TUNES = [
    ("golden", "golden ratio: always 1, one note forever", (1 + sqrt(big(5))) / 2),
    ("sqrt7", "sqrt(7): periodic, a four-note riff", sqrt(big(7))),
    ("e", "e: Euler's pattern, a steady climb into bells", exp(big(1))),
    ("pi", "pi: noise, with 292 tolling near the start", BigFloat(pi)),
    ("planck", "Planck's h = 6.62607015e-34 J*s: a finite tune (mantissa only)",
     662607015 // big(10)^8),
    ("hbar", "hbar = h/2pi = 1.054571817...e-34 J*s: pi makes it endless again",
     BigFloat(662607015 // big(10)^8) / (2 * BigFloat(pi))),
]

function main(dir)
    mkpath(dir)
    for (file, title, x) in TUNES
        q = quotients(x, 48)
        @assert cf_decode(cf_encode(q)) == q  # each tune is also a CF message
        path = joinpath(dir, file * ".wav")
        samples = synthesize(q)
        write_wav(path, normalized(samples)...)
        println(title)
        head, more = first(q, 16), length(q) > 16 ? " ..." : "  (the end)"
        println("  quotients : ", join(head, " "), more)
        println("  notes     : ", join(label.(head), " "), more)
        @printf("  %s  (%.1f s)\n\n", path, length(samples) / RATE)
    end

    qe, qpi = quotients(exp(big(1)), 48), quotients(BigFloat(pi), 48)
    path = joinpath(dir, "duet_e_pi.wav")
    voices = synthesize(qe), synthesize(qpi; shift = 12)
    write_wav(path, normalized(duet(voices...)...)...)
    println("duet: e (left) and pi (right, an octave higher)")
    println("  e  : ", join(label.(qe[1:16]), " "), " ...")
    println("  pi : ", join(label.(qpi[1:16]; shift = 12), " "), " ...")
    @printf("  %s  (%.1f s)\n", path, length(voices[1]) / RATE)
end

if abspath(PROGRAM_FILE) == @__FILE__
    main(isempty(ARGS) ? joinpath(@__DIR__, "music") : ARGS[1])
end
