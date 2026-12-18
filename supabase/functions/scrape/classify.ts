// Which classes (8-12) a circular is about. Port of stude_core NoticeClassifier.
const NUM = "(?:viii|xii|xi|ix|x|\\d{1,2}(?:st|nd|rd|th)?)";
const CLASS_LIST = new RegExp(
  "\\bclass(?:es)?\\b[\\s:.\\-]*(" + NUM + "(?:\\s*(?:,|&|and|to|-|–|/)\\s*" + NUM + ")*)(?![a-z0-9])",
  "g",
);
const BARE_ROMAN = /\b(viii|xii|xi|ix)\b/g;
const BARE_ORD = /\b(8|9|10|11|12)th\b/g;
const X_NEXT =
  /\bx\b\s*(?:&|and|,|\/|to|-|–)\s*(?:xii|xi|ix|viii)\b|\b(?:xii|xi|ix|viii)\b\s*(?:&|and|,|\/|to|-|–)\s*x\b/;
const ROMAN: Record<string, number> = { viii: 8, ix: 9, x: 10, xi: 11, xii: 12 };

const value = (t: string) => ROMAN[t] ?? parseInt(t.replace(/[^0-9]/g, ""), 10);

function parseList(s: string): Set<number> {
  const out = new Set<number>();
  let prev: number | null = null;
  let range = false;
  for (const m of s.matchAll(new RegExp("(" + NUM + ")|(\\bto\\b|-|–)", "g"))) {
    if (m[1]) {
      const v = value(m[1]);
      if (range && prev !== null) {
        for (let c = Math.min(prev, v); c <= Math.max(prev, v); c++) out.add(c);
      } else out.add(v);
      prev = v;
      range = false;
    } else range = true;
  }
  return out;
}

export function classesFor(title: string): number[] {
  const t = title.toLowerCase();
  const found = new Set<number>();
  for (const m of t.matchAll(CLASS_LIST)) parseList(m[1]).forEach((c) => found.add(c));
  for (const m of t.matchAll(BARE_ROMAN)) found.add(value(m[1]));
  for (const m of t.matchAll(BARE_ORD)) found.add(parseInt(m[1], 10));
  if (X_NEXT.test(t)) found.add(10);
  let rest = t;
  const take = (phrases: string[], classes: number[]) => {
    let hit = false;
    for (const p of phrases) {
      if (rest.includes(p)) {
        hit = true;
        rest = rest.split(p).join(" ");
      }
    }
    if (hit) classes.forEach((c) => found.add(c));
  };
  take(["senior secondary", "sr. secondary", "sr secondary"], [11, 12]);
  take(["aissce", "senior school certificate"], [12]);
  take(["aisse", "secondary school examination"], [10]);
  if (/\bsecondary\b/.test(rest)) [9, 10].forEach((c) => found.add(c));
  return [...found].filter((c) => c >= 8 && c <= 12).sort((a, b) => a - b);
}
