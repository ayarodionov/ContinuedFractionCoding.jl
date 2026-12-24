# Shared by the demos: spell partial quotients as text.
#
# The alphabet is the 95 printable ASCII characters, commonest English letters
# first since small quotients are the commonest: 1 = space, 2 = 'e', 3 = 't',
# ...  Larger quotients have no letter and are shown as TOO_BIG.
const LETTERS = " etaoinshrdlcumwfgypbvkjxqz"
const ALPHABET = vcat(collect(LETTERS), setdiff(' ':'~', LETTERS))
const TOO_BIG = '□'

to_char(a) = a <= length(ALPHABET) ? ALPHABET[a] : TOO_BIG
as_text(q) = join(map(to_char, q))
const TOO_BIG_NOTE = "($TOO_BIG = quotient above $(length(ALPHABET)))"
