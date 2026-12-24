# Demo: would a ternary computer (digits 0, 1, 2 -- "trits") compress better
# than a binary one, because 3 is closer to e than 2 is?
# Run with:  julia --project demos/ternary_demo.jl
#
# Short answer: the "closest to e" argument is about *hardware cost*
# (radix economy), not about compression.  Information is base-independent:
# a source with entropy H bits needs H / log2(3) trits, which is exactly the
# same amount of information.  A ternary machine wins only where the coder
# rounds to whole digits and the source happens to fit powers of 3 better
# than powers of 2 -- and good coding (blocking, arithmetic/CF coding) makes
# that difference vanish.  Each section below measures one of these effects.
using ContinuedFractionCoding
using Random, Printf

const LOG2_3 = log2(3)                      # bits per trit, 1.58496...

rng = MersenneTwister(2026)

# ------------------------------------------------------------------------
# 1. Radix economy: where e actually comes from.
#    Holding N distinct values in base b takes d = ceil(log_b N) digits, and
#    if a digit with b states costs ~b (b voltage levels, b wires, ...) the
#    hardware costs b * d ~ (b / ln b) * ln N.  b / ln b is minimised at
#    b = e, and 3 is the best integer.  This is a statement about circuits.
# ------------------------------------------------------------------------
println("1. Radix economy  E(b) = b / ln b   (hardware cost per nat of range)")
for b in (2, ℯ, 3, 4, 10)
    @printf("   b = %-6s E = %.4f   (%+.2f%% vs binary)\n",
            b isa Integer ? string(b) : "e", b / log(b),
            100 * (b / log(b) / (2 / log(2)) - 1))
end
println("   cost  b * digits  to hold N distinct values:")
for N in (big(10)^6, big(10)^9, big(2)^64, big(10)^100)
    d2, d3 = ndigits(N - 1; base = 2), ndigits(N - 1; base = 3)
    @printf("   N = %-8s binary %4d bits  -> cost %4d   ternary %4d trits -> cost %4d  (%+.1f%%)\n",
            N == big(2)^64 ? "2^64" : "10^$(ndigits(N) - 1)",
            d2, 2d2, d3, 3d3, 100 * (3d3 / (2d2) - 1))
end
println("   => ternary saves ~5% of *hardware*, but stores the same information.\n")

# ------------------------------------------------------------------------
# 2. Information does not depend on the base.
#    Store n symbols of a uniform 3-valued source (entropy log2 3 bits) on
#    each machine, and n fair coin flips (entropy 1 bit) likewise.  Cost is
#    always reported in bits (1 trit = log2 3 bits) so the machines compare.
# ------------------------------------------------------------------------
println("2. Storage cost in bits per symbol (1 trit counted as log2 3 = 1.585 bits)")
println("   source: uniform over {0,1,2}, entropy 1.5850 bits/sym")
@printf("     binary,  2 bits per symbol            : %.4f  (+%.1f%%)\n",
        2.0, 100 * (2 / LOG2_3 - 1))
@printf("     binary,  5 symbols per byte (243<=256): %.4f  (+%.2f%%)\n",
        8 / 5, 100 * (8 / 5 / LOG2_3 - 1))
k = 41                                      # 3^41 < 2^65: 64.98 bits fit in 65
b = ndigits(big(3)^k - 1; base = 2)
@printf("     binary, %d symbols in %d bits          : %.4f  (+%.2f%%)\n",
        k, b, b / k, 100 * (b / k / LOG2_3 - 1))
@printf("     ternary, 1 trit per symbol            : %.4f  (exact)\n", LOG2_3)
println("   source: fair bits, entropy 1 bit/sym")
@printf("     binary,  1 bit per symbol             : %.4f  (exact)\n", 1.0)
@printf("     ternary, 1 trit per bit (wastes '2')  : %.4f  (+%.1f%%)\n",
        LOG2_3, 100 * (LOG2_3 - 1))
@printf("     ternary, 3 bits in 2 trits (8<=9)     : %.4f  (+%.2f%%)\n",
        2LOG2_3 / 3, 100 * (2LOG2_3 / 3 - 1))
@printf("     ternary, 19 bits in 12 trits          : %.4f  (+%.2f%%)\n",
        12LOG2_3 / 19, 100 * (12LOG2_3 / 19 - 1))
println("   => mismatch costs both ways and blocking removes it on both machines.\n")

# ------------------------------------------------------------------------
# 3. Integer-length prefix codes (Huffman) in base D.
#    A D-ary Huffman code's redundancy is < 1 *digit* per symbol, i.e. < 1
#    bit in binary but < 1.585 bits in ternary.  Ternary wins on sources
#    whose probabilities are powers of 1/3, binary on powers of 1/2; on
#    "typical" sources the coarser trit tends to round worse.
# ------------------------------------------------------------------------

# codeword lengths of a D-ary Huffman code for probabilities p
function huffman_lengths(p::AbstractVector{<:Real}, D::Integer)
    n = length(p)
    n == 1 && return [1]
    pad = mod(-(n - 1), D - 1)              # dummy zero-probability leaves
    nodes =[(Float64(q), i <= n ? [i] : Int[]) for (i, q) in
             enumerate(vcat(p, zeros(pad)))]
    len = zeros(Int, n)
    while length(nodes) > 1
        sort!(nodes; by = first)
        group = nodes[1:D]
        nodes = nodes[D+1:end]
        leaves = reduce(vcat, last.(group))
        len[leaves] .+= 1
        push!(nodes, (sum(first.(group)), leaves))
    end
    return len
end

entropy2(p) = -sum(q * log2(q) for q in p if q > 0)
bits_per_sym(p, D) = sum(p .* huffman_lengths(p, D)) * log2(D)

normalize(v) = v ./ sum(v)
gk64 = normalize([gauss_kuzmin_prob(k) for k in 1:64])
# relative letter frequencies of English text, a..z
english = normalize([8.2, 1.5, 2.8, 4.3, 12.7, 2.2, 2.0, 6.1, 7.0, 0.15, 0.77,
                     4.0, 2.4, 6.7, 7.5, 1.9, 0.095, 6.0, 6.3, 9.1, 2.8, 0.98,
                     2.4, 0.15, 2.0, 0.074])

println("3. Huffman codes: bits per symbol (redundancy over entropy)")
@printf("   %-28s %8s %18s %18s\n", "source", "entropy", "binary Huffman",
        "ternary Huffman")
for (name, p) in (("uniform over 3", fill(1 / 3, 3)),
                  ("uniform over 9", fill(1 / 9, 9)),
                  ("dyadic 1/2,1/4,1/8,1/8", [0.5, 0.25, 0.125, 0.125]),
                  ("uniform over 4", fill(1 / 4, 4)),
                  ("English letters", english),
                  ("Gauss-Kuzmin, k <= 64", gk64))
    H = entropy2(p)
    b2, b3 = bits_per_sym(p, 2), bits_per_sym(p, 3)
    @printf("   %-28s %8.4f %9.4f (%+6.2f%%) %9.4f (%+6.2f%%)\n",
            name, H, b2, 100 * (b2 / H - 1), b3, 100 * (b3 / H - 1))
end
let trials = 2000, n = 26, w2 = 0, r2 = 0.0, r3 = 0.0
    for _ in 1:trials
        p = normalize(-log.(rand(rng, n)))  # uniform random distribution
        H = entropy2(p)
        d2, d3 = bits_per_sym(p, 2) - H, bits_per_sym(p, 3) - H
        r2 += d2; r3 += d3; w2 += d2 < d3
    end
    @printf("   %d random 26-symbol sources: mean redundancy binary %.4f, ternary %.4f bits/sym;\n",
            trials, r2 / trials, r3 / trials)
    @printf("   binary is better on %.1f%% of them.\n", 100 * w2 / trials)
end
println("   => with whole-digit codes the base matters, but not in ternary's favour",
        "\n      in general: a trit is a coarser unit to round to.\n")

# ------------------------------------------------------------------------
# 4. Arithmetic coding: the base disappears.
#    CF coding (this package) narrows the message to a cylinder interval and
#    then names one point inside it.  The package names a dyadic point m/2^j;
#    a ternary computer would name a triadic point m/3^j.  The interval and
#    hence the information are the same; only the O(1) cost of naming a
#    point, plus the length header, depend on the base.
# ------------------------------------------------------------------------

# shortest triadic point m / 3^j strictly inside the open cylinder of msg
function triadic_point(msg)
    lo, hi = cf_interval(msg)
    ln, ld, hn, hd = numerator(lo), denominator(lo), numerator(hi), denominator(hi)
    gapn, gapd = hn * ld - ln * hd, hd * ld
    j = max(ndigits(gapd; base = 3) - ndigits(gapn; base = 3) - 1, 0)
    while true
        p = big(3)^j
        m = fld(ln * p, ld) + 1             # smallest triadic above lo
        m * hd < hn * p && return m, j      # ... and it is below hi
        j += 1
    end
end

# ternary Elias-gamma: (L-1) zero trits, then the L base-3 digits of N
# (leading digit 1 or 2, so the decoder knows where the zeros stop)
gamma3_trits(N) = 2ndigits(N; base = 3) - 1

function ternary_encode(msg)
    m, j = triadic_point(msg)
    return gamma3_trits(length(msg) + 1) + j, m, j     # total trits
end

# decode from the triadic point: Gauss map in exact arithmetic
function ternary_decode(m, j, n)
    num, den = big(m), big(3)^j
    out = Int[]
    for _ in 1:n
        a, r = fldmod(den, num)
        push!(out, Int(a))
        num, den = r, num
    end
    return out
end

println("4. Continued-fraction (arithmetic) coding, Gauss-Kuzmin source")
@printf("   entropy %.4f bits/sym = %.4f trits/sym = %.4f nats/sym\n",
        GK_ENTROPY, GK_ENTROPY / LOG2_3, GK_ENTROPY * log(2))
@printf("   %7s %12s %22s %10s\n", "n", "binary bits", "ternary trits (=bits)",
        "difference")
for n in (1, 3, 10, 100, 1000, 10_000)
    totb, tott = 0, 0
    reps = n <= 100 ? 200 : 5
    for _ in 1:reps
        msg = [rand_gauss_kuzmin(rng) for _ in 1:n]
        bits = cf_encode(msg)
        trits, m, j = ternary_encode(msg)
        @assert ternary_decode(m, j, n) == msg
        totb += length(bits)
        tott += trits
    end
    bb, t = totb / reps, tott / reps
    @printf("   %7d %12.1f %10.1f (%9.1f) %+10.2f bits\n",
            n, bb, t, t * LOG2_3, t * LOG2_3 - bb)
end
println("   => per-symbol rates both converge to the entropy; the bases differ",
        "\n      only by a few bits of termination and header per *message*.\n")

println("Summary: 3 is closer to e, so ternary hardware is ~5% cheaper per value",
        "\nstored.  Compression is bounded by entropy in any base; ternary helps only",
        "\nfor sources built from 1/3's, and only for whole-digit codes.")
