# ContinuedFractionCoding.jl

[![CI](https://github.com/ayarodionov/ContinuedFractionCoding.jl/actions/workflows/CI.yml/badge.svg)](https://github.com/ayarodionov/ContinuedFractionCoding.jl/actions/workflows/CI.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Julia](https://img.shields.io/badge/Julia-1.10%2B-9558B2.svg)](https://julialang.org)

Continued-fraction coding — a just-for-fun companion to
[PadicCoding.jl](https://github.com/ayarodionov/PadicCoding.jl).

Arithmetic coding needs a number system whose representation prefixes
correspond to nested intervals. Base-P expansions have this property, but so
do continued fractions: the reals whose expansion starts with quotients
`a1, ..., an` form an interval — a cylinder of the Gauss map
`x -> 1/x - floor(1/x)`. This package codes in that number system:

- **Encoder**: reads the message symbols (integers `>= 1`) as the partial
  quotients of `x = [0; a1, ..., an]`, computes the cylinder interval from
  the convergents `h_n/k_n` and the mediant
  `(h_n + h_{n-1})/(k_n + k_{n-1})`, and emits the binary expansion of a
  shortest dyadic rational strictly inside it (the CF analogue of
  `selectPoint`), after an Elias-gamma length header.
- **Decoder**: reconstructs the dyadic rational and extracts the quotients
  by iterating the Gauss map in exact `BigInt` arithmetic.

## Animation

Click an animation to open the interactive version, where you can step back and forth, type your own
quotients (or text in quotes) or code, and try the π, e and golden-ratio examples. It is also listed at
<https://ayarodionov.github.io/ContinuedFractionCoding.jl/>.

<table>
<tr><th>Encode</th><th>Decode</th></tr>
<tr>
<td><a href="https://ayarodionov.github.io/ContinuedFractionCoding.jl/cf.html"><img src="docs/img/cf-enc.gif" alt="Continued-fraction encoder animation" width="400"></a></td>
<td><a href="https://ayarodionov.github.io/ContinuedFractionCoding.jl/cf.html"><img src="docs/img/cf-dec.gif" alt="Continued-fraction decoder animation" width="400"></a></td></tr>
</table>

The top bar is `[0, 1)` with the current cylinder; the middle bar magnifies the cylinder, split into one
piece per possible next quotient; the bottom bar is the Gauss coordinate `t = T^n(x)`, where quotient `a`
always owns `(1/(a+1), 1/a]`. The grey lines carry each piece from `t` to `x` and cross at odd depth, where
the order flips. Encoding ends by picking the dyadic point and writing the Elias-gamma header and its bits;
decoding reads them and runs the Gauss map. The page is plain HTML with no build step, so it also works when
opened from a clone (`docs/cf.html`).

## Why this is (only) a fixed code

By the Lévy and Rokhlin/Gauss–Kuzmin theorems, a CF digit of a
Lebesgue-random real both carries and costs `pi^2 / (6 ln^2 2) ~ 3.4237`
bits on average (`GK_ENTROPY`). CF coding is therefore the zero-redundancy
arithmetic code for exactly one source: memoryless positive integers with
the Gauss–Kuzmin distribution `P(a = k) = log2(1 + 1/(k(k+2)))` — a
Zipf-like law with a `1/k^2` tail. For that source it has no per-symbol
overhead, the way base-2 arithmetic coding is exact for dyadic models. For
any other source it is a fixed (non-adaptive) code. `demo.jl` shows both
regimes:

```
Gauss-Kuzmin source, n = 20000
  entropy rate : 3.4237 bits/sym
  CF code rate : 3.4356 bits/sym  (overhead 0.346%)

uniform 1..8              entropy 3.000, CF rate 4.0881 bits/sym
all ones (golden ratio)   entropy 0.000, CF rate 1.3900 bits/sym
```

(The all-ones rate is `2 log2(phi) ~ 1.3885` bits/symbol — Lévy's constant
for the slowest-converging continued fraction.)

## Installing Julia

You need Julia 1.10 or later. The official installer, `juliaup`, sets it up,
and `juliaup update` updates it later:

```
curl -fsSL https://install.julialang.org | sh                 # macOS, Linux
winget install --name Julia --id 9NJNWW8PVKMN -e -s msstore   # Windows
```

Open a new terminal and check with `julia --version`. Other options are on
the [Julia install page](https://julialang.org/install/).

## Usage

```julia
using ContinuedFractionCoding

msg  = [rand_gauss_kuzmin() for _ in 1:1000]   # its natural source
bits = cf_encode(msg)                          # BitVector
@assert cf_decode(bits) == msg
```

Strings work too — each UTF-8 code unit `b` becomes the quotient `b + 1`:

```julia
bits = cf_encode("garçon")            # BitVector
@assert cf_decode_string(bits) == "garçon"
```

(A quotient of size `k` costs about `2 log2(k)` bits, so ASCII text runs
at ~13 bits/char — CF coding is spectacularly mismatched to text, which
is part of the fun.)

To see the continued fraction a message becomes, use `cf_show` (or the
pieces: `cf_string`, `cf_value`, `cf_interval`, `cf_point`):

```julia
julia> cf_show([3, 1, 2])
message  : [0; 3, 1, 2]
value    : 3//11 = 0.2727272727272727
cylinder : (4//15, 3//11), width 0.006060606060606061
point    : 69/2^8 = 0.01000101_2
code     : 0010001000101  (13 bits: gamma header + point)
```

Exports: `cf_encode`, `cf_decode`, `cf_decode_string`, `cf_show`,
`cf_string`, `cf_value`, `cf_interval`, `cf_point`, `gauss_kuzmin_prob`,
`rand_gauss_kuzmin`, `GK_ENTROPY`.

## Decoding π and e

To a CF decoder, the binary digits of a real number *are* a code stream:
prepend a length header and `cf_decode` extracts the partial quotients.
`pi_demo.jl` does this to 20,000 binary digits of π − 3:

```
pi = [3; 7, 15, 1, 292, 1, 1, 1, 2, 1, 3, 1, 14, 2, 1, 1, 2, 2, 2, 2, 1, 84, ...]

as a message: "nm □   e t ue  eeee Ye  mtc ae"  -- alas, pi keeps its secrets
(□ = quotient above 95)

5000 quotients of pi re-encoded: 3.4124 bits/quotient
Gauss-Kuzmin entropy rate    : 3.4237 bits/quotient
largest quotient seen        : 20776 (at position 431)
```

π is (conjecturally) a typical real: its quotients are statistically
Gauss–Kuzmin, so the coder finds them incompressible — the re-encoding
rate lands within 0.3% of `GK_ENTROPY`. Spelled in the 95 printable
ASCII characters (1 = space, 2 = "e", 3 = "t", ... by English letter
frequency), the message is noise; the quotient 292 is too large for the
alphabet and shows as □.

`e_demo.jl` is the mirror image. By Euler's 1737 result
`e = [2; 1, 2, 1, 1, 4, 1, 1, 6, 1, 1, 8, ...]` — the quotient `2k` at
every position `3k − 1` — so e is as *atypical* as a real can be:

```
e = [2; 1, 2, 1, 1, 4, 1, 1, 6, 1, 1, 8, 1, 1, 10, 1, 1, 12, ...]

as a message: " e  a  i  s  r  l  u  w  g  p  v  j  q  !  #  %  '  )  +  -  /  1  3  5  7  9  ;  =  ?  A  C  E  G  I  K  M  O  Q  S  U  W  Y  [  ]  _  {  }  □  □  □ "
(□ = quotient above 95)
-- e politely recites every second letter of the alphabet, then only □

5000 quotients of e re-encoded : 7.5180 bits/quotient
Gauss-Kuzmin entropy rate      : 3.4237 bits/quotient (pi got 3.4124)
true entropy of the pattern    : 0 bits/quotient -- it's deterministic
```

The growing quotients cost about `2 log2(2k)` bits each, so e re-encodes
at more than double the typical rate — while the true entropy of its
digit stream is zero. e is simultaneously the most expensive number for a
CF coder and infinitely compressible for anyone who knows the formula.
(It also needs 50,000 binary digits for 5,000 quotients where π needs
~17,000: Lévy's constant only holds for typical reals.)

`collatz_demo.jl` plays the same game with 3n+1 trajectories: the orbit
of `n` becomes the continued fraction `[0; n, c1, c2, ..., 1]` — a real
number that *is* the trajectory. Start 27 (112 steps, peak 9232) is a
rational with a 278-digit denominator whose message, in the same
alphabet, is mostly □ (values above 95) until the orbit comes down:
`B□{3kK(□:□U-prowsae `. Starts 27 and 88 both end in `prowsae `, the
shared descent 40, 20, 10, 5, 16, 8, 4, 2, 1; start 75 (`P□□□□Z□□E%wsae `)
joins it only at 16. The punchline: the CF code spends 8–17 bits per step on a
trajectory whose true entropy is just `log2(n)` — the start number
determines everything. Collatz orbits are even worse for a CF coder than
e: Kolmogorov complexity versus what any digit-based coder can see.

`planck_demo.jl` closes the trilogy of number types. Since the 2019 SI
redefinition, Planck's constant is *exact by decree* — `h = 6.62607015e-34`
is rational, so its continued fraction terminates: the quantum of action
is a finite message of 15 quotients, 58 bits. The reduced constant
`hbar = h/2pi` inherits pi's irrationality and re-encodes at 3.43
bits/quotient, indistinguishable from Gauss–Kuzmin noise. By decree h is
a finite message; hbar talks forever and says nothing.

`constants_demo.jl` adds three more constants, three more morals.
Champernowne's `0.123456789101112...` is provably normal in base 10, yet
its CF hides a 166-digit quotient that overflows the decoder's `Int64` —
typical in one number system, pathological in another. Khinchin's theorem
(the geometric mean of almost every real's quotients converges to
K = 2.6854...) is checked live on π's quotients — while whether K obeys
its own theorem remains open. And the fine-structure constant
`1/alpha = 137.035999177(21)`: recomputing the CF at both ends of the
error bar shows only 6 quotients survive the experimental uncertainty —
h is exact by decree, π by mathematics, but α's continued fraction ends
at the precision of experiment.

`ternary_demo.jl` asks whether a ternary computer would compress better,
since 3 is closer to e than 2 is. It would not: that argument is about
hardware cost (radix economy, about 5% in ternary's favour), while
compression is bounded by entropy in any base. The base matters only when
a code rounds to whole digits, as Huffman coding does. With CF coding, the
binary and ternary versions differ by a few bits per message, not per
symbol.

A measured head-to-head against PadicCoding.jl — where each coder wins
and why — is in [compare/README.md](compare/README.md)
(`compare/compare.jl` reproduces it).

Run tests and demos with

```
julia --project -e 'using Pkg; Pkg.test()'
julia --project demos/demo.jl
julia --project demos/pi_demo.jl
julia --project demos/e_demo.jl
julia --project demos/collatz_demo.jl
julia --project demos/planck_demo.jl
julia --project demos/constants_demo.jl
julia --project demos/ternary_demo.jl
julia --project demos/music_demo.jl
julia --project demos/planets_demo.jl
julia --project demos/picture_demo.jl
julia --project demos/toys_demo.jl
```

## Music

`music_demo.jl` turns continued fractions into sound: the golden ratio, √7,
e, π, π + e, Planck's h and ħ, the perfect fifth, I₀(2)/I₁(2), the rabbit constant,
leap years, a cubic curve and ∛2, plus a stereo duet of e and π.
**[▶ Play them all in the browser](https://ayarodionov.github.io/ContinuedFractionCoding.jl/duet.html)**
(saved in `docs/audio/`), or make the files yourself:

```
julia --project demos/music_demo.jl
```

This writes 56 WAV files to `demos/music/`, which git ignores: four versions
of each tune.

| File | What you hear |
|---|---|
| `pi.wav` | **Pitch.** Each quotient is a note: 1 to 20 climb a C major pentatonic scale, and anything larger rings a bell, deeper and longer the larger it is. |
| `pi_rhythm.wav` | **Rhythm.** A quotient `a` also lasts `a` drum beats, then the drum switches. Above 20 the bell rings alone. |
| `pi_harmony.wav` | **Harmony.** Each convergent `p/q` is an interval: a tone `p/q` times higher than a steady drone. |
| `pi_polyrhythm.wav` | **Polyrhythm.** Each convergent is `p` beats against `q` in the same bar, up to 24 beats against 33. |

The structure of each number becomes audible. The golden ratio repeats one
note, and its polyrhythms are ratios of Fibonacci numbers: 3:2, 5:3, 8:5. √7
loops a four-note riff. e climbs steadily into bells. π wanders until 292
tolls on the fourth note, and its polyrhythm gets only as far as 22:7. π + e
wanders too, and since nobody has proved it irrational, its tune might even end.
Planck's h is a tune of 15 notes that simply ends, while ħ would play on
forever.

Six numbers have a story of their own:

- **Perfect fifth**, log₂(3/2) = [0; 1, 1, 2, 2, 3, 1, 5, …], the interval measured
  in octaves. Its convergents are the scales that fit it: 3/5 is the five-note
  scale these tunes are played on, and 7/12 the keys of a piano.
- **I₀(2)/I₁(2)** = [1; 2, 3, 4, 5, …], a ratio of Bessel functions that simply counts.
- **Rabbit constant** = [0; 1, 2, 2, 4, 8, 32, 256, …], powers of 2 whose exponents are
  the Fibonacci numbers. The demo stops after ten.
- **Leap years**, 31/128 = [0; 4, 7, 1, 3], the part of a day left over each year. Its
  convergents are calendars: a leap year 1 time in 4 (Julius Caesar's), 7 in 29,
  8 in 33. 31 in 128 would be off by a quarter of a second a year; ours, 97 in
  400, is off by 27 seconds.
- **Cubic curve**, 0.37891… = [0; 2, 1, 1, 1, 3, 2, 1, 2, 1, 83, …]. Keep adding the point
  (1, 0) to itself on y² + y = x³ − x, and this is how far each hop goes round the
  curve, as part of a turn.
- **∛2** = [1; 3, 1, 5, 1, 1, 4, …], the major third of a piano, four semitones of
  twelve. Its convergents include the pure third, 5/4. Nobody has found a pattern in its
  quotients, or proved whether they stay bounded.

`planets_demo.jl` plays the solar system the same way. Each planet's year is
divided by the year of the next planet in, using the
[NASA fact sheets](https://nssdc.gsfc.nasa.gov/planetary/factsheet/), and the
seven ratios are played in turn from Venus : Mercury to Neptune : Uranus:

```
julia --project demos/planets_demo.jl
```

The convergents are the near-resonances astronomers know. Earth : Venus starts
1, 1, 1, 1 like the golden ratio and reaches 13:8. Saturn : Jupiter is close to
5:2, so a large quotient, 13, follows. Neptune : Uranus is close to 2:1, and
the quotient after that, 24, rings a bell. The periods are known only to 0.001
day, so the demo plays just the 5 to 7 quotients per ratio that rounding cannot
change.

## Pictures

`picture_demo.jl` draws the thirteen numbers of `music_demo.jl` in one, two and
three dimensions.
**[▶ See them all, with knots you can turn and play](https://ayarodionov.github.io/ContinuedFractionCoding.jl/pictures/)**

| | Golden ratio | e | π |
|---|---|---|---|
| **Barcode** (1D) | <img src="docs/pictures/golden_strip.svg" alt="Golden ratio barcode: even, thin stripes" width="220"> | <img src="docs/pictures/e_strip.svg" alt="e barcode: stripes that slowly widen" width="220"> | <img src="docs/pictures/pi_strip.svg" alt="π barcode: a few stripes, then one that fills the rest" width="220"> |
| **Squares** (2D) | <img src="docs/pictures/golden_squares.svg" alt="Golden ratio: a spiral of single squares" width="220"> | <img src="docs/pictures/e_squares.svg" alt="e: runs of 2, 1, 2, 1, 1, 4 squares" width="220"> | <img src="docs/pictures/pi_squares.svg" alt="π: 3 big squares, then 7 small ones" width="220"> |
| **Sunflower** (2D) | <img src="docs/pictures/golden_sunflower.svg" alt="Golden ratio sunflower: evenly spread seeds" width="220"> | <img src="docs/pictures/e_sunflower.svg" alt="e sunflower: 71 curved arms" width="220"> | <img src="docs/pictures/pi_sunflower.svg" alt="π sunflower: 7 arms that turn into 113 rays" width="220"> |
| **Knot** (3D) | <img src="docs/pictures/golden_knot.svg" alt="34/21 knot on a doughnut" width="220"> | <img src="docs/pictures/e_knot.svg" alt="19/7 knot on a doughnut" width="220"> | <img src="docs/pictures/pi_knot.svg" alt="22/7 knot on a doughnut" width="220"> |

- **Barcode.** A quotient `a` is a stripe `a` units wide, then the colour
  switches. The 292 of π swallows the rest of its strip.
- **Squares.** Cut the biggest squares that fit off an `x`-by-1 rectangle, then
  off what is left, and so on. The quotients count the squares of each size.
- **Sunflower.** Each seed sits `x` turns further round than the last. The seeds
  line up in arms, and the denominators of good fractions for `x` say how many:
  π starts with 7 (22/7) and ends with 113 (355/113).
- **Knot.** A convergent `p/q` winds round a doughnut, `p` times round the tube
  and `q` times round the hole, and always closes into a single strand. On the
  web page a bead can run along it and play it: `p` notes against `q`,
  tuned `p/q` apart.

One more picture shows where the cubic curve's number comes from:

<img src="docs/pictures/curve_hops.svg" alt="Left, a cubic curve with 29 points scattered along it. Right, the same points stepping evenly round a circle" width="700">

On the left are the first 29 hops along the curve, with the whole plane squeezed into a
disc whose rim is infinity. On the right the curve is closed up into the loop it
really is, and every hop is the same. Hops 1, 2, 3, 5, 8 and 29 each land further out than
all before them, and those are the denominators of the convergents 1/2, 1/3, 2/5, 3/8, 11/29.

To draw them yourself, into `demos/pictures/`, which git ignores:

```
julia --project demos/picture_demo.jl
```

## Christmas tree toys

<a href="https://ayarodionov.github.io/ContinuedFractionCoding.jl/toys/"><img src="docs/img/tree.png" alt="A Christmas tree hung with icicles, presents, baubles and knots made from continued fractions" width="360"></a>

`toys_demo.jl` turns the pictures into ornaments, four for each of the thirteen
numbers, and hangs them on a tree.
**[▶ Turn the tree, and click a toy to hear its number's tune](https://ayarodionov.github.io/ContinuedFractionCoding.jl/toys/)**

- **Icicle.** One bead for each quotient, up to 16 of them, bigger for a bigger
  quotient. Planck's h has exactly 16, so its icicle is complete.
- **Presents.** The squares cut from an `x`-by-1 rectangle, as gift-wrapped cubes.
- **Bauble.** 200 seeds wound round a ball, each `x` turns after the last. Those of
  π form 7 garlands.
- **Knot.** A fraction `p/q` close to the number, wound round a doughnut: 22/7 for π.

The tree's branches, lights and toys each sit one golden angle after the last, and
the star on top is a pentagram, whose lines cut one another in the golden ratio.

Each toy can be saved from the page as an STL file for 3D printing. To make all
52 at once, in millimetres, into `demos/toys/`, which git ignores:

```
julia --project demos/toys_demo.jl
```

They are closed solids 3 to 11 cm tall with a loop to hang them by, but nobody
has test-printed them yet. Expect to need supports for all but the presents.

## Continued fractions for arithmetic

[ApproxRationals.jl](https://github.com/ayarodionov/ApproxRationals.jl) puts
continued fractions to a practical use: rational arithmetic whose numbers do
not grow without limit. After every operation it expands the exact result as a
continued fraction and stops before the denominator exceeds a chosen bound.
The last convergent that fits, or a semiconvergent (a fraction between
convergents) if that is closer, is the best approximation the bound allows. For
π and denominators up to 113 that is 355/113, the convergent just before the
quotient 292. Here the quotients carry a message, so all of them are kept;
there the later ones are dropped as unneeded precision.

## Notes

- The whole message is coded as one continued fraction with exact `BigInt`
  convergents (`k_n` grows like `e^(n pi^2 / 12)`), so this is a batch
  coder, not a streaming one — no PR/AR-style renormalization. Fine for
  fun-sized messages; encoding 20,000 symbols takes well under a second.
- The emitted dyadic point is within one bit of the shortest one in the
  cylinder: the encoder takes the first grid level finer than the cylinder
  width and then strips trailing zero bits.
- No external dependencies (only `Random`, `Printf`, `Test` from the
  standard library).
