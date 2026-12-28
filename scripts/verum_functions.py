"""Random functions on two numbers, as Verum programs, for
scripts/verum-lean-fixtures.py.

The same seed gives the same text on each machine and with each Python: only
`random.random()` is used, whose sequence Python promises to keep.

There are three kinds. The functions of `claims` can fail, so the verifier must
refuse them. In a program with `guards`, a `checking` block refuses exactly the
arguments for which something would fail, so the verifier must accept it, and
the contract can be run. Those of `called` are guarded too, and have calls of
other functions and assertions, so that these are run on a contract as well.

Nothing here says what a function gives. That is for the implementations.
"""
import random

MAX = ("max",)
NUMBERS = ["0", "1", "2", "3", "7", "10", "0x10", "1_000"]


class Functions:
    def __init__(self, seed):
        self.r = random.Random(seed)

    def below(self, n):
        return int(self.r.random() * n)

    def one(self, xs):
        return xs[self.below(len(xs))]

    def number(self, depth, names, calls):
        """An expression of type UInt. `names` can be used, and `calls`."""
        k = self.below(12) if depth > 0 else self.below(3)
        if depth == 0 or k == 0:
            return ("name", self.one(names)) if self.below(4) else MAX if self.below(6) == 0 else ("number", self.one(NUMBERS))
        if k == 1:
            return ("if", self.truth(depth - 1, names, calls), self.number(depth - 1, names, calls),
                    self.number(depth - 1, names, calls))
        if k == 2 and calls:
            return ("call", self.one(calls), self.number(depth - 1, names, calls), self.number(depth - 1, names, calls))
        return (self.one(["+", "-", "*", "/", "%"]), self.number(depth - 1, names, calls), self.number(depth - 1, names, calls))

    def truth(self, depth, names, calls):
        """An expression of type Bool."""
        k = self.below(10)
        if depth > 0 and k < 4:
            if k == 0:
                return ("not", self.truth(depth - 1, names, calls))
            op = self.one(["and", "or"]) if k < 3 else self.one(["==", "!="])
            return (op, self.truth(depth - 1, names, calls), self.truth(depth - 1, names, calls))
        d = max(0, depth - 1)
        return (self.one(["<", "<=", ">", ">=", "==", "!="]), self.number(d, names, calls), self.number(d, names, calls))


def show(e):
    """The text. Operands are in parentheses if they are operations."""
    def inner(x):
        return show(x) if x[0] in ("name", "number", "max", "call", "if") else "(%s)" % show(x)

    k = e[0]
    if k in ("name", "number"):
        return e[1]
    if k == "max":
        return "UInt.max"
    if k == "not":
        return "not %s" % inner(e[1])
    if k == "if":
        return "(if %s { %s } else { %s })" % (show(e[1]), show(e[2]), show(e[3]))
    if k == "call":
        return "%s(%s, %s)" % (e[1], show(e[2]), show(e[3]))
    return "%s %s %s" % (inner(e[1]), k, inner(e[2]))


def bare(e):
    """The text without parentheses that change nothing: which operator binds
    first is then for the parser to say. Only for `*`, `/`, `%` in `+` and `-`,
    and for comparisons in `and` and `or`, and these in `or`."""
    level = {"or": 1, "and": 2, "not": 3, "==": 4, "!=": 4, "<": 4, "<=": 4, ">": 4, ">=": 4, "+": 5, "-": 5, "*": 6, "/": 6, "%": 6}

    def at(x, least):
        text = bare(x)
        return text if level.get(x[0], 9) >= least else "(%s)" % text

    k = e[0]
    if k == "not":
        return "not " + at(e[1], 3)
    if k == "if":
        return "(if %s { %s } else { %s })" % (bare(e[1]), bare(e[2]), bare(e[3]))
    if k == "call":
        return "%s(%s, %s)" % (e[1], bare(e[2]), bare(e[3]))
    if k in level:
        # They group to the left, and comparisons do not chain.
        n = level[k]
        return "%s %s %s" % (at(e[1], n + (n == 4)), k, at(e[2], n + 1))
    return show(e)


def hard(e):
    """How many products and quotients have a name on both sides. Z3 has no
    complete method for these, and may need minutes for two of them."""
    if not isinstance(e, tuple) or e[0] in ("name", "number", "max"):
        return 0
    def fixed(x):
        return x[0] in ("number", "max")
    here = e[0] == "*" and not (fixed(e[1]) or fixed(e[2])) or e[0] in "/%" and not fixed(e[2])
    return here + sum(hard(x) for x in e[1:])


def replace(e, name, by):
    if e == ("name", name):
        return by
    return tuple(replace(x, name, by) if isinstance(x, tuple) else x for x in e)


def inline(e, functions):
    """`e` with the body of each function in place of its calls. What the
    arguments need is not there if the body does not use them: see `needs`."""
    if not isinstance(e, tuple) or e[0] in ("name", "number", "max"):
        return e
    parts = tuple(inline(x, functions) if isinstance(x, tuple) else x for x in e[1:])
    if e[0] != "call":
        return (e[0],) + parts
    name, x, y = parts
    # First to names that no program has: an argument can have a name of the body.
    body = replace(replace(functions[name], "a", ("name", "<a>")), "b", ("name", "<b>"))
    return replace(replace(body, "<a>", x), "<b>", y)


def needs(e, functions):
    """As `guards`, for an expression with calls: the arguments are evaluated
    first, whether the function uses them or not."""
    k = e[0]
    if k in ("name", "number", "max"):
        return []
    if k == "call":
        return needs(e[2], functions) + needs(e[3], functions) + guards(inline(e, functions))
    if k == "not":
        return needs(e[1], functions)
    if k in ("if", "and", "or"):
        c = inline(e[1], functions)
        found = needs(e[1], functions)
        if k != "or":
            found += [("or", ("not", c), g) for g in needs(e[2], functions)]
        if k != "and":
            found += [("or", c, g) for g in needs(e[3] if k == "if" else e[2], functions)]
        return found
    return needs(e[1], functions) + needs(e[2], functions) + guards(inline(e, functions))


def guards(e):
    """What must hold for nothing to fail in `e`, in the order in which it is
    evaluated: each condition can itself be evaluated if those before it hold."""
    k = e[0]
    if k in ("name", "number", "max"):
        return []
    if k == "not":
        return guards(e[1])
    if k == "if":
        return (guards(e[1]) + [("or", ("not", e[1]), g) for g in guards(e[2])]
                + [("or", e[1], g) for g in guards(e[3])])
    if k == "and":
        return guards(e[1]) + [("or", ("not", e[1]), g) for g in guards(e[2])]
    if k == "or":
        return guards(e[1]) + [("or", e[1], g) for g in guards(e[2])]
    x, y = e[1], e[2]
    zero = ("number", "0")
    own = {"+": [("<=", x, ("-", MAX, y))], "-": [("<=", y, x)], "*": [("or", ("==", y, zero), ("<=", x, ("/", MAX, y)))],
           "/": [(">", y, zero)], "%": [(">", y, zero)]}.get(k, [])
    return guards(x) + guards(y) + own


def program(comment, top, types, cases):
    lines = ["verum 0.1"] + ["// " + c for c in comment] + [""] + top + [""] * bool(top)
    lines += ["protocol main {", "  setOptions({ connectors: [ETH] })", "  participant Owner { }", "  api Ops by anyone {"]
    lines += ["    %s: (UInt, UInt) -> %s" % t for t in types]
    lines += ["  }", "", "  Owner publishes () {", "    reduce ()", "      invariant balance() == 0", "      while true {"]
    lines += ["        " + c for c in cases]
    return "\n".join(lines + ["      }", "  }", "}", ""])


def claims(seed, count):
    """A program that the verifier must refuse, with a function on each line."""
    f, top, types, cases = Functions(seed), [], [], []
    calls = []
    for i in range(3):
        top.append("fn h%d(a: UInt, b: UInt) -> UInt = %s" % (i, bare(f.number(2, ["a", "b"], calls))))
        calls.append("h%d" % i)
    while len(cases) < count:
        i = len(cases)
        names, steps, many = ["a", "b"], "", 0
        rule = "checking { check(%s) } " % bare(f.truth(1, names, [])) if f.below(4) == 0 else ""
        for j in range(f.below(3)):
            e = f.number(1, names, calls)
            many += hard(e)
            steps += "let s%d = %s; " % (j, bare(e))
            names = names + ["s%d" % j]
        if f.below(4) == 0:
            steps += "assert(%s); " % bare(f.truth(1, names, []))
        result, make = ("Bool", f.truth) if f.below(4) == 0 else ("UInt", f.number)
        e = make(3, names, calls)
        if many + hard(e) > 1:
            continue
        types.append(("f%d" % i, result))
        cases.append("on api Ops.f%d(a, b) %sas k { %sk(%s); next () }" % (i, rule, steps, bare(e)))
    return program(["Random functions, some of which can fail: the verifier refuses this program.",
                    "Made by scripts/verum_functions.py. Do not edit it."], top, types, cases)


def guarded(seed, count):
    """A program that the verifier must accept."""
    f, types, cases = Functions(seed), [], []
    while len(cases) < count:
        i = len(cases)
        first = f.number(1, ["a", "b"], []) if f.below(2) else None
        result, make = ("Bool", f.truth) if f.below(4) == 0 else ("UInt", f.number)
        e = make(2, ["a", "b"] + ["s"] * (first is not None), [])
        whole = e if first is None else replace(e, "s", first)
        conditions = (guards(first) if first else []) + guards(whole)
        conditions = [c for n, c in enumerate(conditions) if c not in conditions[:n]]
        if not conditions or hard(whole) > 1:
            continue
        types.append(("g%d" % i, result))
        cases.append("on api Ops.g%d(a, b) checking { %s } as k { %sk(%s); next () }" % (
            i, "; ".join("check(%s)" % show(c) for c in conditions),
            "let s = %s; " % show(first) if first else "", show(e)))
    return program(["Random functions that refuse the arguments for which something would fail:",
                    "the verifier accepts this program. Made by scripts/verum_functions.py. Do not edit it."], [], types, cases)


def called(seed, count):
    """As `guarded`, with calls of functions at the top, and assertions. An
    assertion is `c or t`, where `c` was checked, and `t` can be false or fail:
    it is not evaluated, because `c` holds."""
    f, functions, top, types, cases = Functions(seed), {}, [], [], []
    while len(functions) < 3:
        i = len(functions)
        e = f.number(2, ["a", "b"], sorted(functions))
        if hard(inline(e, functions)) > 1:
            continue
        functions["h%d" % i] = inline(e, functions)
        top.append("fn h%d(a: UInt, b: UInt) -> UInt = %s" % (i, bare(e)))
    while len(cases) < count:
        i, calls = len(cases), sorted(functions)
        first = ("call", f.one(calls), f.number(1, ["a", "b"], []), f.number(1, ["a", "b"], [])) if f.below(2) else None
        result, make = ("Bool", f.truth) if f.below(4) == 0 else ("UInt", f.number)
        e = make(2, ["a", "b"] + ["s"] * (first is not None), calls)
        whole = e if first is None else replace(e, "s", first)
        conditions = (needs(first, functions) if first else []) + needs(whole, functions)
        conditions = [c for n, c in enumerate(conditions) if c not in conditions[:n]]
        text = "; ".join("check(%s)" % show(c) for c in conditions)
        if not conditions or "(call" in text or hard(inline(whole, functions)) > 1 or len(text) > 800:
            continue
        if "call" not in repr(whole):
            continue
        known = f.one(conditions)
        claim = "assert(%s); " % show(("or", known, f.truth(1, ["a", "b"], []))) if f.below(2) else ""
        types.append(("c%d" % i, result))
        cases.append("on api Ops.c%d(a, b) checking { %s } as k { %s%sk(%s); next () }" % (
            i, text, claim, "let s = %s; " % show(first) if first else "", show(e)))
    return program(["Random functions with calls and assertions, that refuse the arguments for",
                    "which something would fail: the verifier accepts this program.",
                    "Made by scripts/verum_functions.py. Do not edit it."], top, types, cases)
