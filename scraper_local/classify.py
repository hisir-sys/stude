"""Which classes (8-12) a circular is about. Port of stude_core NoticeClassifier.
Empty set means general (show to everyone)."""
import re

_NUM = r"(?:viii|xii|xi|ix|x|\d{1,2}(?:st|nd|rd|th)?)"
_CLASS_LIST = re.compile(
    r"\bclass(?:es)?\b[\s:.\-]*(" + _NUM + r"(?:\s*(?:,|&|and|to|-|–|/)\s*" + _NUM + r")*)(?![a-z0-9])"
)
_BARE_ROMAN = re.compile(r"\b(viii|xii|xi|ix)\b")
_BARE_ORD = re.compile(r"\b(8|9|10|11|12)th\b")
_X_NEXT = re.compile(
    r"\bx\b\s*(?:&|and|,|/|to|-|–)\s*(?:xii|xi|ix|viii)\b|\b(?:xii|xi|ix|viii)\b\s*(?:&|and|,|/|to|-|–)\s*x\b"
)
_ROMAN = {"viii": 8, "ix": 9, "x": 10, "xi": 11, "xii": 12}


def _value(tok: str) -> int:
    return _ROMAN.get(tok) or int(re.sub(r"[^0-9]", "", tok))


def _parse_list(s: str) -> set:
    out, prev, rng = set(), None, False
    for m in re.finditer(r"(" + _NUM + r")|(\bto\b|-|–)", s):
        if m.group(1):
            v = _value(m.group(1))
            if rng and prev is not None:
                out.update(range(min(prev, v), max(prev, v) + 1))
            else:
                out.add(v)
            prev, rng = v, False
        else:
            rng = True
    return out


def classes_for(title: str) -> list:
    t = title.lower()
    found = set()
    for m in _CLASS_LIST.finditer(t):
        found |= _parse_list(m.group(1))
    found |= {_value(m.group(1)) for m in _BARE_ROMAN.finditer(t)}
    found |= {int(m.group(1)) for m in _BARE_ORD.finditer(t)}
    if _X_NEXT.search(t):
        found.add(10)
    rest = t

    def take(phrases, classes):
        nonlocal rest
        hit = False
        for p in phrases:
            if p in rest:
                hit = True
                rest = rest.replace(p, " ")
        if hit:
            found.update(classes)

    take(["senior secondary", "sr. secondary", "sr secondary"], {11, 12})
    take(["aissce", "senior school certificate"], {12})
    take(["aisse", "secondary school examination"], {10})
    if re.search(r"\bsecondary\b", rest):
        found.update({9, 10})
    return sorted(c for c in found if 8 <= c <= 12)
