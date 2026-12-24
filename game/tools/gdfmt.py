"""Expand `a; b; if c: d; e` one-liners into conventional indented GDScript. Idempotent."""
import re, sys
KW = re.compile(r"(if|elif|else|for|while|func|static func|get)\b")
def split(s):
    """Yield (kind, text): statements split at top-level ';' and at the ':' that opens an inline suite."""
    out, d, q, st, i = [], 0, None, 0, 0
    def head(t): return KW.match(t.lstrip())
    while i < len(s):
        c = s[i]
        if q:
            if c == "\\": i += 1
            elif c == q: q = None
        elif c in "\"'": q = c
        elif c == "#": break
        elif c in "([{": d += 1
        elif c in ")]}": d -= 1
        elif c == ";" and d == 0: out.append(("s", s[st:i].strip())); st = i + 1
        elif c == ":" and d == 0 and head(s[st:i + 1]) and s[i + 1:i + 2] != "=":
            t = s[st:i].strip()
            if not (t.startswith(("func", "static func")) and ")" not in t): out.append(("h", s[st:i + 1].strip())); st = i + 1
        i += 1
    t = s[st:i].strip(); cm = s[i:].strip() if i < len(s) else ""
    if t: out.append(("s", t))
    return out, cm
def fmt(src):
    res, ml = [], False
    for line in src.split("\n"):
        ind = len(line) - len(line.lstrip("\t")); body = line.strip()
        if not body or body.startswith(("#", "@")) or body.count('"""') == 1 or ml: res.append(line.rstrip()); ml ^= body.count('"""') == 1; continue
        parts, cm = split(body)
        if len(parts) <= 1: res.append(line.rstrip()); continue
        if cm: res.append("\t" * ind + cm)
        lvl, stack = ind, []
        for k, t in parts:
            if re.match(r"(else|elif)\b", t) and stack: lvl = stack.pop()
            res.append("\t" * lvl + t)
            if k == "h": stack.append(lvl); lvl += 1
    return "\n".join(res)
for f in sys.argv[1:]:
    s = open(f).read(); open(f, "w").write(fmt(s))
