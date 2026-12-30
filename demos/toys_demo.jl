# Fun: hang continued fractions on a Christmas tree.  The pictures of picture_demo.jl
# become ornaments you can print in 3D, four toys for each of the thirteen numbers.
#
#   *_icicle.stl  The barcode, turned on a lathe: up to 16 beads, one per quotient,
#                 integer part first.  The larger the quotient the bigger the bead (it grows
#                 with the logarithm, or the 292 of pi would be all there is).
#   *_gifts.stl   The squares of Euclid's algorithm as presents: a cube for each.
#   *_bauble.stl  The sunflower, wrapped round a ball: each seed x turns further on.
#   *_knot.stl    A convergent p/q wound on a doughnut, in one closed strand.
#
# The tree is a sunflower too: branches, lights and toys sit one golden angle apart.
# On top is a pentagram, whose points are golden ratios.
#
# Run with:  julia --project demos/toys_demo.jl [output folder]
# It writes 52 STL files (in millimetres) and index.html, by default into demos/toys/.
include("picture_demo.jl")
using Base64

const Point = NTuple{3,Float64}
const Face = NTuple{3,Int}

# a solid made of closed shells that may overlap; colour 1 is the toy's, 2 its trimming
struct Solid
    points::Vector{Point}
    faces::NTuple{2,Vector{Face}}
end
Solid() = Solid(Point[], (Face[], Face[]))

cross3(a, b) = (a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1])
dot3(a, b) = sum(a .* b)
unit(a) = a ./ sqrt(dot3(a, a))
volume(points, faces) = sum(dot3(points[a], cross3(points[b], points[c])) for (a, b, c) in faces) / 6

# add a closed shell, faces turned outwards; `colour(i)` is the colour of face i
function add!(s::Solid, points, faces, colour = i -> 1)
    flip, n = volume(points, faces) < 0, length(s.points)
    append!(s.points, points)
    for (i, (a, b, c)) in enumerate(faces)
        push!(s.faces[colour(i)], flip ? (n + a, n + c, n + b) : (n + a, n + b, n + c))
    end
    return s
end

# ---- the three kinds of shell ----

# turn a profile of (radius, height) pairs round the vertical; it starts and ends on the axis
function lathe!(s, profile, sides; at = (0.0, 0.0, 0.0), colour = k -> 1)
    points, faces, bands = Point[at .+ (0.0, profile[1][2], 0.0)], Face[], Int[]
    for (r, y) in profile[2:end-1], j in 0:sides-1
        push!(points, at .+ (r * cospi(2j / sides), y, r * sinpi(2j / sides)))
    end
    push!(points, at .+ (0.0, profile[end][2], 0.0))
    id(k, j) = 2 + (k - 2) * sides + mod(j, sides)        # point j of ring k
    face(k, f...) = (push!(faces, f); push!(bands, k))
    last = length(profile) - 1
    for j in 0:sides-1
        face(1, 1, id(2, j), id(2, j + 1))
        for k in 2:last-1
            face(k, id(k, j), id(k + 1, j), id(k + 1, j + 1))
            face(k, id(k, j), id(k + 1, j + 1), id(k, j + 1))
        end
        face(last, length(points), id(last, j + 1), id(last, j))
    end
    add!(s, points, faces, i -> colour(bands[i]))
end

ball!(s, at, r; sides = 7, rings = 4, colour = 1) =
    lathe!(s, [(r * sinpi(k / rings), r * cospi(k / rings)) for k in 0:rings], sides;
           at, colour = k -> colour)

# a tube along a closed path; normals[i] is square to the path at path[i]
function tube!(s, path, normals, r, sides; colour = 1)
    n, points, faces = length(path), Point[], Face[]
    for i in 1:n
        along = unit(path[mod1(i + 1, n)] .- path[mod1(i - 1, n)])
        u = unit(normals[i] .- dot3(normals[i], along) .* along)
        v = cross3(along, u)
        for j in 0:sides-1
            push!(points, path[i] .+ (r * cospi(2j / sides)) .* u .+ (r * sinpi(2j / sides)) .* v)
        end
    end
    id(i, j) = mod(i - 1, n) * sides + mod(j, sides) + 1
    for i in 1:n, j in 0:sides-1
        push!(faces, (id(i, j), id(i + 1, j), id(i + 1, j + 1)), (id(i, j), id(i + 1, j + 1), id(i, j + 1)))
    end
    add!(s, points, faces, i -> colour)
end

# a box between two corners; its faces share no points, so that its edges look sharp
function box!(s, lo, hi; colour = 1)
    points, faces = Point[], Face[]
    for axis in 1:3, top in (false, true)
        b, c = mod1(axis + 1, 3), mod1(axis + 2, 3)
        n = length(points)
        for (i, j) in ((0, 0), (1, 0), (1, 1), (0, 1))
            p = zeros(3)
            p[axis] = (top ? hi : lo)[axis]
            p[b], p[c] = (lo, hi)[i+1][b], (lo, hi)[j+1][c]
            push!(points, Tuple(p))
        end
        append!(faces, top ? [(n + 1, n + 2, n + 3), (n + 1, n + 3, n + 4)] :
                             [(n + 1, n + 3, n + 2), (n + 1, n + 4, n + 3)])
    end
    add!(s, points, faces, i -> colour)
end

# a loop to hang the toy by, standing on the point `at`; then move the toy so that
# the middle of the loop is the origin
const LOOP, WIRE = 3.6, 1.0                   # mm
function hang(s, at)
    middle = at .+ (0.0, LOOP - 0.4, 0.0)
    ring = [(LOOP * cospi(k / 12), LOOP * sinpi(k / 12), 0.0) for k in 0:23]
    tube!(s, [middle .+ p for p in ring], ring, WIRE, 8; colour = 2)
    map!(p -> p .- middle, s.points, s.points)
    return s
end

# ---- the toys ----
const BEADS = 16

function icicle(q)
    sizes = [(0.6 + log2(1 + Float64(a))) * (1 - 0.6 * (i - 1) / BEADS) for (i, a) in enumerate(first(q, BEADS))]
    scale, rod = 100 / sum(sizes), 1.3        # 100 mm long, never thinner than the rod
    profile, bead, y = [(0.0, 0.0)], Int[], 0.0
    for (i, size) in enumerate(sizes), k in 1:10
        push!(profile, (max(rod, 0.5 * scale * size * sinpi(k / 10)), y - scale * size * k / 10))
        push!(bead, i)
        k == 10 && (y -= scale * size)
    end
    profile[end] = (0.0, y)                   # a point at the end
    hang(lathe!(Solid(), profile, 20; colour = k -> 2 - mod(bead[k], 2)), (0.0, 0.0, 0.0))
end

# mm per unit: as long or as wide as fits the tree
gift_scale(x) = x < 1 ? 70.0 : min(80 / Float64(x), 45)

function gifts(x, q)
    s, scale = Solid(), gift_scale(x)
    for (left, top, side, _) in squares(x, q, 2 / scale)
        a = side * scale
        lo = ((top - 0.5) * scale, -left * scale - a, 0.0)
        hi = lo .+ a
        box!(s, lo .- (0.1, 0.1, 0.0), hi .+ (0.1, 0.1, 0.0))     # overlap, to hold together
        a < 6 && continue
        mid, w, up = (lo .+ hi) ./ 2, 0.08a, 0.6                  # two ribbons, flat at the back
        box!(s, (mid[1] - w, lo[2] - up, 0.0), (mid[1] + w, hi[2] + up, a + up); colour = 2)
        box!(s, (lo[1] - up, mid[2] - w, 0.0), (hi[1] + up, mid[2] + w, a + up); colour = 2)
    end
    return hang(s, (0.0, 0.6, scale * min(1, Float64(x)) / 2))
end

const BAUBLE_SEEDS = 200
function bauble(x)
    s, R = Solid(), 28.0
    ball!(s, (0.0, 0.0, 0.0), R; sides = 40, rings = 20)
    for n in 0:BAUBLE_SEEDS-1
        y = 1 - (2n + 1) / BAUBLE_SEEDS       # equal steps down are equal areas of the ball
        r, turn = sqrt(1 - y^2), Float64(mod(n * x, 1))
        ball!(s, R .* (r * cospi(2turn), y, r * sinpi(2turn)), 2.4; colour = 2)
    end
    lathe!(s, [(0.0, R - 1), (4.5, R - 1), (4.5, R + 4), (0.0, R + 4)], 20; colour = k -> 2)
    return hang(s, (0.0, R + 4, 0.0))
end

# the convergent that winds closest to 20 times, round the tube or the hole
toy_ratio(x) = argmin(c -> abs(log(winds(c) / 20)), filter(c -> numerator(c) > 0, convergents(x, 10)))

function knot_toy(c)
    p, q = Int(numerator(c)), Int(denominator(c))
    s, R, n = Solid(), 25.0, (q > p ? 40q : 18p)
    path, normals = Point[], Point[]
    for i in 0:n-1
        x, y, z = knot_point(p, q, i / n)
        middle = (cospi(2q * i / n), sinpi(2q * i / n), 0.0)      # of the tube
        out = (x, y, z) .- middle
        push!(path, R .* (-y, x, z))          # a quarter turn: the strand starts at the top
        push!(normals, (-out[2], out[1], out[3]))
    end
    r = clamp(32 / crowding(p, q), 1.1, 2.0)
    tube!(s, path, normals, r, 7)
    return hang(s, (0.0, R * (1 + TUBE) + r, 0.0))
end

# ---- the tree they hang on (for the page only) ----
const TREE_HEIGHT, TREE_RADIUS = 900.0, 330.0
const GOLDEN = (1 + sqrt(5)) / 2

function tree()
    s = Solid()
    lathe!(s, [(0.0, 5.0), (9.0, 5.0), (38.0, -TREE_HEIGHT - 90), (0.0, -TREE_HEIGHT - 90)], 12;
           colour = k -> 2)
    branches = 1500
    for n in 0:branches-1
        down = sqrt((n + 0.5) / branches)     # equal areas of the cone again
        turn = mod(n * GOLDEN, 1)
        out, side = (cospi(2turn), 0.0, sinpi(2turn)), (-sinpi(2turn), 0.0, cospi(2turn))
        r, y, w = TREE_RADIUS * down, -TREE_HEIGHT * down, 9 + 11down
        base = (0.45r) .* out .+ (0.0, y + 0.1r + 14, 0.0)
        tip = (r + 14) .* out .+ (0.0, y - 12, 0.0)
        add!(s, [tip, base .+ w .* side, base .- w .* side, base .+ (0.0, 1.3w, 0.0), base .- (0.0, 0.5w, 0.0)],
             [(1, 2, 4), (1, 4, 3), (1, 3, 5), (1, 5, 2), (2, 3, 4), (3, 2, 5)])
    end
    return s
end

# a pentagram: its inner corners are golden^2 times closer to the middle
function star()
    rim = [(r = isodd(k) ? 70 / GOLDEN^2 : 70.0; (r * sinpi(k / 5), 48 + r * cospi(k / 5), 0.0)) for k in 0:9]
    points, faces = Point[], Face[]           # no shared points: sharp edges
    for k in 0:9, z in (-16.0, 16.0)
        push!(points, rim[k+1], rim[mod(k + 1, 10)+1], (0.0, 48.0, z))
        n = length(points)
        push!(faces, z > 0 ? (n - 2, n, n - 1) : (n - 2, n - 1, n))
    end
    return add!(Solid(), points, faces)
end

# ---- output ----
function write_stl(path, s)
    open(path, "w") do io
        faces = [s.faces[1]; s.faces[2]]
        write(io, rpad("ContinuedFractionCoding.jl toys_demo.jl, millimetres", 80), htol(UInt32(length(faces))))
        for (a, b, c) in faces
            u, v, w = s.points[a], s.points[b], s.points[c]
            normal = cross3(v .- u, w .- u)
            size = sqrt(dot3(normal, normal))
            for p in (size > 0 ? normal ./ size : normal, u, v, w), t in p
                write(io, htol(Float32(t)))
            end
            write(io, UInt16(0))
        end
    end
end

# points in 1/16 mm as 16-bit integers, then faces, for the page to unpack
function packed(s)
    points = [round(Int16, 16t) for p in s.points for t in p]
    faces = [UInt16(i - 1) for part in s.faces for f in part for i in f]
    string("{p:\"", base64encode(htol.(points)), "\",f:\"", base64encode(htol.(faces)),
           "\",first:", 3length(s.faces[1]), "}")
end

const COUNT = ["One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten",
               "Eleven", "Twelve", "Thirteen", "Fourteen", "Fifteen", "Sixteen"]
counted(q) = join((string(a) for a in q), ", ")

function toys(dir)
    mkpath(dir)
    rows = String[]
    for (file, title, _, _) in CAPTIONS
        x = TUNES[findfirst(t -> t[1] == file, TUNES)][3]
        q, c = expansion(x, 200), toy_ratio(x)
        beads = first(filter(>(0), q), BEADS)     # no bead for an integer part of 0
        rest = length(q) > BEADS || file == "rabbit" ? " and so on" : ", and that is all of them"
        cubes = squares(x, q, 2 / gift_scale(x))
        runs = filter(>(0), [count(s -> s[4] == i, cubes) for i in 1:Int(cubes[end][4])])
        made = [
            ("icicle", icicle(beads), "$(COUNT[length(beads)]) beads, one per quotient: $(counted(beads))$rest."),
            ("gifts", gifts(x, q), "Runs of $(counted(runs)) presents, each run cut from what the last one left over."),
            ("bauble", bauble(x), "$BAUBLE_SEEDS seeds, each $(@sprintf("%.4f", Float64(x))) turns after the last."),
            ("knot", knot_toy(c), "One strand, $(numerator(c)) times round the tube and $(denominator(c)) times round the hole: $(ratio(c))."),
        ]
        for (kind, s, _) in made
            write_stl(joinpath(dir, "$(file)_$kind.stl"), s)
        end
        println(rpad(title, 17), join(("$kind $(sum(length, s.faces)) faces" for (kind, s, _) in made), ", "),
                ", knot is ", ratio(c))
        notes = [(midi(a), isbell(a) ? 1 : 0) for a in quotients(x, 16)]
        push!(rows, """{file:"$file",name:"$title",notes:[$(join(("[$m,$b]" for (m, b) in notes), ","))],toys:[
$(join(("{kind:\"$kind\",about:\"$about\",mesh:$(packed(s))}" for (kind, s, about) in made), ",\n"))]}""")
    end
    html = read(joinpath(@__DIR__, "toys_page.html"), String)
    write(joinpath(dir, "index.html"),
          replace(html, "{{NUMBERS}}" => join(rows, ",\n"), "{{TREE}}" => packed(tree()), "{{STAR}}" => packed(star()),
                  "{{HEIGHT}}" => TREE_HEIGHT, "{{RADIUS}}" => TREE_RADIUS))
    println("\nNow open ", joinpath(dir, "index.html"))
end

if abspath(PROGRAM_FILE) == @__FILE__
    toys(isempty(ARGS) ? joinpath(@__DIR__, "toys") : ARGS[1])
end
