# Fun: look at continued fractions, in one, two and three dimensions.  These are
# the pictures that go with music_demo.jl, and the numbers are the same.
#
#   1D  *_strip.svg      A barcode.  Quotient a is a stripe a units wide, then the
#                        colour switches: the number's path in the Stern-Brocot
#                        tree, and the drum part of *_rhythm.wav.
#   2D  *_squares.svg    Euclid's algorithm.  Cut the biggest possible squares off
#                        an x-by-1 rectangle, then off what is left, and so on: the
#                        quotients count the squares of each size.
#   2D  *_sunflower.svg  Seed n sits x turns further round than seed n-1.  The seeds
#                        line up in arms, and convergents p/q say how many: q.
#   3D  *_knot.svg       A convergent p/q wound on a doughnut: p times round the
#                        tube while going q times round the hole.  p/q is in lowest
#                        terms, so it is always one closed strand.  This is the
#                        p:q bar of *_polyrhythm.wav, bent into a loop.
#
# index.html shows them all, with knots you can turn and play: a bead runs along the
# strand, p notes against q, tuned p/q apart.
#
# Run with:  julia --project demos/picture_demo.jl [output folder]
# It writes 44 SVG files and index.html, by default into demos/pictures/.
include("music_demo.jl")

const GROUND = "#101821"                      # behind every picture
const INKS = ("#f0b43c", "#2fa79b", "#e5644e", "#5a86dd", "#efe6d2")

# name of the files, name on the page, and what to see in the barcode and the squares
const CAPTIONS = [
    ("golden", "Golden ratio", "All ones, the finest stripes there can be.",
     "One square of each size, spiralling in for ever."),
    ("sqrt7", "√7", "1, 1, 1, 4 for ever: three thin stripes, one wide.",
     "The same four steps again and again, ever smaller."),
    ("e", "e", "Every third quotient climbs, 2, 4, 6, 8, so the stripes slowly open out.",
     "Runs of 2, 1, 2, 1, 1, 4 squares."),
    ("pi", "π", "The 292 swallows the rest of the strip.",
     "3 squares, then 7. The 15 after that are already a hairline: 22/7 is that good."),
    ("pi_plus_e", "π + e", "No pattern anyone knows. The widest early stripe is 21.",
     "5 squares, 1, then 6."),
    ("planck", "Planck's h", "Exactly 6.62607015, a fraction, so its stripes run out.",
     "The squares run out too: the last ones fill the rectangle, too small to see."),
    ("hbar", "ħ = h/2π", "The first quotient is 1 and the next is 18.",
     "Just above 1, so one square and a sliver of 18."),
    ("fifth", "Perfect fifth", "log₂(3/2), the most harmonious interval after the octave, measured in octaves. The stripes look like chance.",
     "1 square, 1, 2, 2, 3. Stop after a run and you get the scales: 3/5, then 7/12."),
    ("bessel", "I₀(2)/I₁(2)", "It simply counts: 1, 2, 3, 4, 5, …",
     "1 square, then 2, then 3, then 4."),
    ("rabbit", "Rabbit constant", "Powers of 2 whose exponents are the Fibonacci numbers, so the stripes explode.",
     "1 square, 2, 2, 4, 8: each run doubles and redoubles."),
    ("leap", "Leap years", "The part of a day left over each year: 1 in 4, 7 in 29, 8 in 33, 31 in 128.",
     "4 squares are the leap year every 4 years. The 7 slivers say that is a little too often."),
]

r2(v) = string(round(Float64(v); digits = 2))

function write_svg(path, w, h, body)
    write(path, """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $w $h">
<rect width="$w" height="$h" fill="$GROUND"/>
$body</svg>
""")
end

expansion(x, n) = [floor(BigInt, x); quotients(x, n)]

# ---- 1D: runs of the Stern-Brocot path ----
const STRIP = 200                             # steps shown

# the widths of the stripes, the last one cut off where the strip ends
function stripes(q)
    out, left = Int[], STRIP
    for a in q
        left == 0 && break
        push!(out, min(a, left))
        left -= out[end]
    end
    return out
end

function strip(path, q)
    io, x = IOBuffer(), 0
    for (i, a) in enumerate(stripes(q))
        a == 0 && continue
        println(io, """<rect x="$(5x)" width="$(5a)" height="60" fill="$(INKS[isodd(i) ? 1 : 2])"/>""")
        x += a
    end
    write_svg(path, 5STRIP, 60, String(take!(io)))
end

# ---- 2D: squares cut from a rectangle ----

# (x, y, side, round) of each square of side >= smallest in a w-by-1 rectangle,
# cut from the left, top, right, bottom, left, ... so that they spiral inwards
function squares(x, q, smallest)
    left, top, w, h = big(0.0), big(0.0), BigFloat(x), big(1.0)
    out = NTuple{4,Float64}[]
    for (i, a) in enumerate(q)
        s = min(w, h)
        s < smallest && break
        side = mod(i - 1, 4)
        for _ in 1:a
            push!(out, (side == 2 ? left + w - s : left,
                        side == 3 ? top + h - s : top, s, i))
            iseven(side) ? (w -= s) : (h -= s)
            side == 0 && (left += s)
            side == 1 && (top += s)
        end
    end
    return out
end

function squares_picture(path, x, q)
    W, H, M = 640, 420, 20
    scale = min((W - 2M) / Float64(x), H - 2M)
    x0, y0 = (W - scale * Float64(x)) / 2, (H - scale) / 2
    io = IOBuffer()
    for (l, t, s, i) in squares(x, q, 0.3 / scale)
        gap = min(1.0, 0.12 * s * scale)      # a thin line between squares
        println(io, """<rect x="$(r2(x0 + l * scale + gap / 2))" y="$(r2(y0 + t * scale + gap / 2))" """,
                """width="$(r2(s * scale - gap))" height="$(r2(s * scale - gap))" fill="$(INKS[mod1(Int(i), 5)])"/>""")
    end
    write_svg(path, W, H, String(take!(io)))
end

# ---- 2D: sunflower ----
const SEEDS = 1500

# How many arms the seeds form at the rim: seed n's nearest neighbour is seed n-q.
function arms(x, n = SEEDS)
    distance2(q) = (sqrt(n) - sqrt(n - q))^2 +
                   4n * sinpi(Float64(rem(q * x, 1, RoundNearest)))^2
    return argmin(distance2, 1:n÷2)
end

function sunflower(path, x)
    q = arms(x)
    p = round(Int, q * x)
    R = 300
    io = IOBuffer()
    for n in 1:SEEDS
        turn = Float64(mod(n * x, 1))
        r = (R - 12) * sqrt(n / SEEDS)
        k = mod(n * p, q)                     # which arm, counted round the rim
        ink = isodd(q) && k == q - 1 ? 3 : 1 + mod(k, 2)
        println(io, """<circle cx="$(r2(R + r * cospi(2turn)))" cy="$(r2(R - r * sinpi(2turn)))" """,
                """r="$(r2(2.2 + 1.8 * n / SEEDS))" fill="$(INKS[ink])"/>""")
    end
    write_svg(path, 2R, 2R, String(take!(io)))
end

# ---- 3D: torus knots ----
const TUBE = 0.42                             # radius of the tube; the ring's is 1
const MAX_WINDS = 42                          # for the still pictures
const MAX_PAGE_WINDS = 400                    # for the ones you can turn

function knot_point(p, q, t)                  # t from 0 to 1
    ring = 1 + TUBE * cospi(2p * t)
    return ring * cospi(2q * t), ring * sinpi(2q * t), TUBE * sinpi(2p * t)
end

# strands crowd round the tube as well when q > p
crowding(p, q) = q > p ? 1.5q : p
winds(c) = max(numerator(c), denominator(c))

mix(a, b, t) = "#" * join(string(round(Int, (1 - t) * parse(Int, a[i:i+1]; base = 16) +
    t * parse(Int, b[i:i+1]; base = 16)); base = 16, pad = 2) for i in 2:2:6)

# far strands first; each carries a dark edge so that crossings read as over/under
function knot(path, c)
    p, q = Int(numerator(c)), Int(denominator(c))
    R, n, tilt = 300, 40 * max(p, q, 8), 0.95
    points = map(0:n) do i
        x, y, z = knot_point(p, q, i / n)
        (R + 200x, R - 200 * (y * cos(tilt) + z * sin(tilt)), z * cos(tilt) - y * sin(tilt))
    end
    segments = sort!(collect(zip(points, points[2:end])); by = s -> s[1][3] + s[2][3])
    io, width = IOBuffer(), clamp(110 / crowding(p, q), 2.5, 9)
    for (a, b) in segments
        near = clamp((a[3] + 1.3) / 2.6, 0, 1)
        d = "M$(r2(a[1])) $(r2(a[2]))L$(r2(b[1])) $(r2(b[2]))"
        println(io, """<path d="$d" stroke="$GROUND" stroke-width="$(r2(width * 1.8))"/>""",
                """<path d="$d" stroke="$(mix(GROUND, INKS[1], 0.2 + 0.8near))" stroke-width="$(r2(width))" stroke-linecap="round"/>""")
    end
    write_svg(path, 2R, 2R, String(take!(io)))
end

# ---- the page ----
function page(path, rows)
    figure(r, kind, alt, note) = """
<figure><img src="$(r.file)_$kind.svg" alt="$(r.name): $alt"><figcaption><b>$(r.name)</b> $note</figcaption></figure>"""
    strips = join((figure(r, "strip", "barcode", "$(r.quotients)<br>$(r.stripes)") for r in rows), "\n")
    rects = join((figure(r, "squares", "squares", r.cuts) for r in rows), "\n")
    flowers = join((figure(r, "sunflower", "sunflower", "$(r.arms) arms at the rim") for r in rows), "\n")
    data = join(("{name:\"$(r.name)\",knots:[$(join(("[$(numerator(c)),$(denominator(c))]" for c in r.knots), ","))],start:$(r.start - 1)}"
                 for r in rows), ",")
    html = read(joinpath(@__DIR__, "picture_page.html"), String)
    write(path, replace(html, "{{STRIPS}}" => strips, "{{SQUARES}}" => rects,
                        "{{FLOWERS}}" => flowers, "{{DATA}}" => data, "{{TUBE}}" => TUBE))
end

function pictures(dir)
    mkpath(dir)
    rows = map(CAPTIONS) do (file, title, stripes, cuts)
        x = TUNES[findfirst(t -> t[1] == file, TUNES)][3]
        q = expansion(x, 200)
        knots = unique(filter(c -> numerator(c) > 0 && winds(c) <= MAX_PAGE_WINDS, convergents(x, 16)))
        start = findlast(c -> winds(c) <= MAX_WINDS, knots)
        strip(joinpath(dir, "$(file)_strip.svg"), q)
        squares_picture(joinpath(dir, "$(file)_squares.svg"), x, q)
        sunflower(joinpath(dir, "$(file)_sunflower.svg"), x)
        knot(joinpath(dir, "$(file)_knot.svg"), knots[start])
        shown = join(q[1:min(end, 14)], " ") * (length(q) > 14 ? " …" : "")
        @printf("%-16s %s\n                 %d arms, knots %s\n", title, shown, arms(x),
                join(ratio.(knots), " "))
        (; file, name = title, stripes, cuts, quotients = shown, arms = arms(x), knots, start)
    end
    page(joinpath(dir, "index.html"), rows)
    println("\nNow open ", joinpath(dir, "index.html"))
end

if abspath(PROGRAM_FILE) == @__FILE__
    pictures(isempty(ARGS) ? joinpath(@__DIR__, "pictures") : ARGS[1])
end
