"""Random protocols with claims that may be false, as Verum programs, for
scripts/check-verum-false-claims.py.

The same seed gives the same text on each machine and with each Python: only
`random.random()` is used, whose sequence Python promises to keep.

  steps       steps in a row, with block times, waits, and assertions
  invariants  a loop whose invariants may contain `enforce` or `assert`
  maps        a loop with a map, and an invariant with `Map.reduce`
  secrets     `unknowable` about a value that Bob can compute

Each claim has a line of its own, so that a refusal can be matched to it.
Invariants hold at the start: one that is false at once is refused for a
trivial reason, and shows nothing about what happens after a call.

Nothing here says whether a claim is false, except for `secrets`: there it
always is, because of how the program is made.
"""
import random
import re

COMPARE = {"<=": lambda a, b: a <= b, "<": lambda a, b: a < b, ">=": lambda a, b: a >= b, ">": lambda a, b: a > b,
           "==": lambda a, b: a == b, "!=": lambda a, b: a != b}
# The last three are where an implementation could change its mind.
NUMBERS = ["0", "1", "2", "7", "10", "1_000", "18_446_744_073_709_551_615", "18_446_744_073_709_551_616", "UInt.max"]
START = [0, 1, 7, 10]


class Choices:
    def __init__(self, seed):
        self.r = random.Random(seed)

    def below(self, n):
        return int(self.r.random() * n)

    def one(self, xs):
        return xs[self.below(len(xs))]

    def often(self, p):
        return self.r.random() < p


def program(top, body):
    return "\n".join(["verum 0.1", "protocol main {", "  setOptions({ connectors: [ETH] })"] + top + body + ["}"]) + "\n"


# --- Steps in a row

def steps(seed):
    c = Choices(seed)
    count = 2 + c.below(2)
    numbers, times, lines, claims = [], ["t"], [], 0

    def truth():
        op = c.one(list(COMPARE))
        if c.often(0.6):
            a, b = c.one(times), c.one(times)
            return "%s %s %s" % (a, op, b if c.often(0.5) else "%s + %s" % (b, c.one(["1", "2", "10"])))
        return "%s %s %s" % (c.one(numbers), op, c.one(numbers + NUMBERS))

    for i in range(count):
        before = times[-1]
        numbers.append("x%d" % i)
        times.append("t%d" % i)
        lines += ["  call G.s%d(x%d) as k%d {" % (i, i, i), "    let t%d = thisConsensusTime()" % i,
                  # So that adding to a time cannot be out of range
                  "    enforce(t%d <= 1_000_000)" % i]
        if c.often(0.6):
            wait = "t%d >= %s + %s" % (i, before, c.one(["1", "2", "10"]))
            lines.append("    enforce(%s)" % (wait if c.often(0.7) else truth()))
        for _ in range(1 + c.below(2)):
            claims += 1
            lines.append('    assert(%s, "claim %d")' % (truth(), claims))
        lines += ["    k%d(%s)" % (i, c.one(numbers)), "  }"]
    api = "  api G by anyone { %s }" % ", ".join("s%d: (UInt) -> UInt" % i for i in range(count))
    return program(["  participant Host { }", api],
                   ["  Host publishes () {", "    let t = thisConsensusTime()", "    enforce(t <= 1_000_000)", "  }"] + lines)


# --- Loops

def holds(c, state):
    """A comparison that is true in this state."""
    while True:
        a, op, b = c.one(["n", "c"]), c.one(list(COMPARE)), c.one(["n", "c", "0", "1", "7", "10", "1_000"])
        if a != b and COMPARE[op](state[a], state[b] if b in state else int(b)):
            return "%s %s %s" % (a, op, b)


def loop(functions, state, invariants, cases, with_map):
    top = ["  participant Host { }", "  api G by anyone { put: (UInt) -> UInt, set: (UInt) -> UInt, del: () -> UInt }"]
    lines = ["  Host publishes () {"] + ["    " + x for x in functions]
    if with_map:
        lines.append("    let m = Map.new(UInt)")
    lines.append("    reduce (n = %d, c = %d)" % (state["n"], state["c"]))
    lines += ["      invariant " + x for x in ["balance() == 0"] + invariants]
    lines.append("      while true {")
    for head, check, body, (n, c) in cases:
        lines.append("        on api G.%s" % head)
        if check:
            lines.append("          checking { check(%s) }" % check)
        lines += ["          as k {"] + ["            " + x for x in body]
        lines += ["            k(n)", "            next (%s, %s)" % (n, c), "          }"]
    return program(top, lines + ["      }", "  }"])


def invariants(seed):
    c = Choices(seed)
    state = {"n": c.one(START), "c": c.one(START)}
    functions, claims, asserted = [], [], holds(c, state)
    if c.often(0.8):
        # `enforce` in an invariant is not in the contract, so it must be proved.
        functions = ["fn holds(n: UInt, c: UInt) -> Bool {", '  %s(%s, "in the invariant")' % (c.one(["enforce", "enforce", "enforce", "assert"]), asserted),
                     "  true", "}"]
        claims.append("holds(n, c)")
    if not claims or c.often(0.15):
        claims.append(holds(c, state) if claims else asserted)
    # Mostly one case alone can make an invariant false, and the others check
    # that they do not. Otherwise a refusal because of one case could hide that
    # another is wrongly proved.
    cases, alone = [], c.one([0, 0, 1, 1, 2]) if c.often(0.8) else None
    for number, head in enumerate(["put(x)", "set(x)", "del()"]):
        names = ["n", "c"] + (["x"] if "x" in head else [])
        check = "x %s %s" % (c.one(["<=", "<", ">=", "!="]), c.one(["n", "c", "7"])) if "x" in head and c.often(0.6) else None
        body = ['assert(%s, "claim %d")' % (asserted if c.often(0.9) else holds(c, state), number)] if c.often(0.5) else []
        after = [c.one(names + ["n", "7"]), c.one(names + ["c", "0"])]
        if alone == number and "x" in head:
            after = [c.one(["x", "x", "c", "7"]), c.one(["x", "x", "n", "0"])]
        if alone not in (None, number):
            body += ["let n1 = " + after[0], "let c1 = " + after[1]]
            body += ["enforce(%s)" % re.sub(r"\b([nc])\b", r"\g<1>1", x) for x in dict.fromkeys([asserted] + claims) if "holds" not in x]
            after = ["n1", "c1"]
        cases.append((head, check, body, after))
    return loop(functions, state, claims, cases, False)


# The first two depend on the order in which the entries are taken, and so does
# "first or" for more than one entry. The others do not.
REDUCTIONS = {
    "last": "b",
    "last or": "if b == 0 { a } else { b }",
    "first or": "if a == 0 { b } else { a }",
    "least": "if a < b { a } else { b }",
    "greatest": "if a > b { a } else { b }",
    "sum": "if b <= UInt.max and a <= UInt.max - b { a + b } else { UInt.max }",
}


def maps(seed):
    c = Choices(seed)
    state = {"n": c.one(START), "c": c.one(START)}
    v = c.one(["n", "c"])
    functions, k = [], c.below(4)
    if k < 2:
        # With most others, writing an entry again makes the claim false for
        # another reason, so "last" says the most about the order.
        f = REDUCTIONS[c.one(["last"] * 5 + list(REDUCTIONS))]
        functions = ["fn step(a: UInt, b: UInt) -> UInt = " + f]
        claim = "Map.reduce(m, %d, step) == %s" % (state[v], v)
    elif k == 2:
        # The function mentions a loop variable, and that can change.
        claim = "Map.reduce(m, true, fn(a, b) => a and b <= %s)" % v
    else:
        # And here the value to start with does.
        claim = "Map.reduce(m, %s, fn(a, b) => a) == %d" % (v, state[v])
    other = {"n": "c", "c": "n"}[v]
    if k < 2:
        # Mostly, the variable is what the reduction gives if the entry that is
        # written comes last. Then the claim is wrong only about the order.
        # Otherwise one case alone makes it wrong.
        wrong = c.one(["put", "set", "del", "delete"]) if c.often(0.4) else None
        put = "step(%s, x)" % v if wrong != "put" else c.one(["x", other])
        kept = {"set": "x" if wrong == "set" else v, "del": other if wrong == "del" else v}
        delete = wrong == "delete"
    else:
        wrong = c.one(["set", "set", "del"])
        put, kept, delete = v, {"set": "x" if wrong == "set" else v, "del": other if wrong == "del" else v}, c.often(0.4)
    cases = [
        ("put(x)", "x <= " + v if k == 2 or c.often(0.2) else None, ["m[this] = x"], {v: put, other: other}),
        ("set(x)", "x %s %s" % (c.one(["<=", ">="]), v) if c.often(0.4) else None, [], {v: kept["set"], other: c.one(["x", other])}),
        ("del()", None, ["delete m[this]"] if delete else [], {v: kept["del"], other: other}),
    ]
    return loop(functions, state, [claim], [(h, check, body, (s["n"], s["c"])) for h, check, body, s in cases], True)


# --- Secrets

def secrets(seed):
    c = Choices(seed)

    def expression(names):
        a, b, k = c.one(names), c.one(names), c.below(6)
        if k == 0:
            return "%s %% %s" % (a, c.one(["2", "7", "256"]))
        if k == 1:
            return "%s / %s" % (a, c.one(["2", "3"]))
        if k == 2:
            return "if %s < %s { %s } else { %s }" % (a, b, a, b)
        if k == 3:
            return "if %s == %s { 1 } else { 0 }" % (a, b)
        if k == 4:
            return "%s %% 10 + 1" % a
        return c.one(["7", "0"])

    def called(name, e):
        """The language wants `_` in front of what is computed from a secret, and
        nowhere else."""
        return "_" + name if re.search(r"\b_", e) else name

    def chain(names, made, least):
        """More values, each computed from `names` or an earlier one."""
        names, lines = list(names), []
        for i in range(least + c.below(4)):
            e = c.one(made) if made and c.often(0.3) else expression(names)
            made.append(e)
            names.append(called("z%d" % i, e))
            lines.append("    let %s = %s" % (names[-1], e))
        if c.often(0.25):
            e = "digest(%s)" % names[-1]
            names.append(called("d", e))
            lines.append("    let %s = %s" % (names[-1], e))
        return lines, names

    top = ["  participant Alice {", "    p: UInt, q: UInt }", "  participant Bob { }"]
    if c.often(0.5):
        # Everything is computed from `p` and `q`, which Alice publishes.
        lines, names = chain(["p", "q"], [], 1)
        body = ["  at Alice {", "    let (p, q) = reveal((interact.p, interact.q))", "  }"]
        if c.often(0.5):
            body += ["  Alice publishes (p, q)", "  at Alice {"] + lines + ["  }"]
        else:
            body += ["  Alice publishes (p, q) {"] + lines + ["  }"]
        known = names[2:]
    else:
        # A secret is not published, but something computed from it is, and the
        # same is computed again: Bob knows that, and what follows from it.
        e = c.one(["_s % 10", "_s / 2", "if _s < 7 { 0 } else { 1 }", "_s % 256"])
        lines, names = chain(["_again"], [], 0)
        body = ["  at Alice {", "    let _s = interact.p", "    let _first = " + e]
        again = ["    let _again = " + e] + lines
        if c.often(0.5):
            body += again + ["    let p = reveal(_first)", "  }", "  Alice publishes p"]
        else:
            body += ["    let p = reveal(_first)", "  }", "  Alice publishes p", "  at Alice {"] + again + ["  }"]
        known = names
    return program(top, body + ["  unknowable(Bob, Alice(%s))" % c.one(known), "  Bob publishes ()"])


KINDS = {"steps": steps, "invariants": invariants, "maps": maps, "secrets": secrets}
