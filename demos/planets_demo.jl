# Fun: the music of the spheres.  Each planet's year is divided by the year of
# the next planet in, and the continued fraction of that ratio is played the
# way music_demo.jl plays numbers.
#
# The periods are measured, not exact: they are rounded to 0.001 day, so only
# the first few quotients of each ratio mean anything.  We play just those that
# stay the same however the rounding went; the rest would be noise.
#
# The convergents are the near-resonances astronomers know: 13 Venus years are
# close to 8 Earth years, and 5 Jupiter years to 2 Saturn years.
#
# The seven ratios are played one after another, from Venus : Mercury out to
# Neptune : Uranus.  Unlike in music_demo.jl the integer part is played too,
# as the first note.
#
# Run with:  julia --project demos/planets_demo.jl [output folder]
# It writes planets{,_rhythm,_harmony,_polyrhythm}.wav, by default into demos/music/.
include("music_demo.jl")

# Sidereal orbital periods in days, from the NASA planetary fact sheets
# (https://nssdc.gsfc.nasa.gov/planetary/factsheet/), in thousandths of a day.
const PERIODS = [
    ("Mercury", 87_969), ("Venus", 224_701), ("Earth", 365_256),
    ("Mars", 686_980), ("Jupiter", 4_332_589), ("Saturn", 10_755_699),
    ("Uranus", 30_685_400), ("Neptune", 60_189_018),
]
const ROUNDING = 1 // 2                       # each period is this uncertain

# all quotients of x, integer part first
expansion(x) = [floor(BigInt, x); quotients(x, 100)]

# The quotients shared by both ends of the range the ratio can lie in.  All
# numbers starting with given quotients form an interval, so whatever the two
# ends share, everything between them shares as well.
function certain_quotients(outer, inner)
    lo = expansion(big(outer - ROUNDING) / (inner + ROUNDING))
    hi = expansion(big(outer + ROUNDING) / (inner - ROUNDING))
    n = findfirst(i -> lo[i] != hi[i], 1:min(length(lo), length(hi)))
    return lo[1:something(n, min(length(lo), length(hi)) + 1)-1]
end

prefix_values(q) = [q[1] + cf_value(q[2:k]) for k in 1:length(q)]

silence(seconds) = zeros(round(Int, seconds * RATE))

function planets(dir)
    mkpath(dir)
    melody, rhythm, harmony, polyrhythm = (Float64[] for _ in 1:4)
    for ((inner, t), (outer, T)) in zip(PERIODS, PERIODS[2:end])
        q = certain_quotients(T, t)
        c = prefix_values(q)
        beats = countable(c)
        @printf("%s : %s = %.3f / %.3f days = %.6f\n",
                outer, inner, T / 1000, t / 1000, T / t)
        println("  quotients   : ", join(q, " "))
        println("  notes       : ", join(label.(q), " "))
        println("  convergents : ", join(ratio.(c), " "))
        println("  polyrhythm  : ", join(ratio.(beats), " "))
        append!(melody, synthesize(q))
        append!(rhythm, synthesize_rhythm(q))
        append!(harmony, synthesize_harmony(c), silence(0.7))
        append!(polyrhythm, synthesize_polyrhythm(beats))
    end
    println()
    save(joinpath(dir, "planets.wav"), melody)
    save(joinpath(dir, "planets_rhythm.wav"), rhythm)
    save(joinpath(dir, "planets_harmony.wav"), harmony)
    save(joinpath(dir, "planets_polyrhythm.wav"), polyrhythm)
end

if abspath(PROGRAM_FILE) == @__FILE__
    planets(isempty(ARGS) ? joinpath(@__DIR__, "music") : ARGS[1])
end
