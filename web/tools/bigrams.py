"""Build a 27x27 letter-pair log-probability table (a-z + space) from English prose files.
Usage: python -I bigrams.py <file-or-dir>... > bigrams.json"""
import sys, os, re, json, math
texts = []
for root in sys.argv[1:]:
    paths = [root] if os.path.isfile(root) else [os.path.join(d, f) for d, _, fs in os.walk(root) for f in fs if f.lower() == "readme.md"]
    for p in paths:
        try: t = open(p, encoding="utf-8", errors="ignore").read()
        except OSError: continue
        t = re.sub(r"```.*?```", " ", t, flags=re.S)          # code blocks
        t = re.sub(r"`[^`]*`|https?://\S+|<[^>]+>|\[[^\]]*\]\([^)]*\)", " ", t)
        lines = [l for l in t.splitlines() if len(re.findall(r"[A-Za-z]{2,}", l)) >= 6]  # prose-ish lines only
        texts.append(" ".join(lines))
s = re.sub(r"[^a-z]+", " ", " ".join(texts).lower())
s = re.sub(r" +", " ", s)
A = "abcdefghijklmnopqrstuvwxyz "
idx = {c: i for i, c in enumerate(A)}
cnt = [[1.0] * 27 for _ in range(27)]  # add-one smoothing
for a, b in zip(s, s[1:]):
    cnt[idx[a]][idx[b]] += 1
cnt[26][26] = 1.0  # double space never intended
out = [[round(math.log(c / sum(row)), 2) for c in row] for row in cnt]
print(json.dumps({"chars": len(s), "alphabet": A, "logp": out}, separators=(",", ":")))
