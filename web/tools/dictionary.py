"""Build the autocorrect dictionary: ~40k common English words grouped by how often they're used.

Source: Hermit Dave's FrequencyWords, en_50k.txt (word counts from OpenSubtitles 2018, so it leans toward
everyday conversational English, which suits texting). https://github.com/hermitdave/FrequencyWords
The word list content is licensed CC BY-SA 4.0.

Usage: python -I dictionary.py en_50k.txt > dictionary.json
Output: {"<log share of all words, rounded to 0.5>": "word word ...", ...}
"""
import sys, re, math, json

TWO = set("""am an as at be by do go he hi if in is it me my no of oh ok on or so to up us we ya yo ow
ad ax ex ox tv pm uh um""".split())
# The lab has no apostrophe key, so contractions are stored without one (the subtitle list splits them apart).
CONTRACTIONS = """dont cant wont im ive youre theyre isnt didnt doesnt wasnt arent couldnt wouldnt shouldnt
havent hasnt ill id youll thats whats lets""".split()

# Two words run together in the subtitles ("inthe", "ofthe"): left out, so autocorrect splits them instead.
RUN_TOGETHER = set("""ifyou ofthe forthe foryou areyou doyou ifwe notjust ofthis ofyou ofyour ajob forthat forthis foryour ifhe
ijust itjust knowwhat noone ofcourse ofhere ofhis ofthat ofthem overthere thatyou upto whatyou afterthe butyou goingto
haveto ifthe ifthey inthe itto itwas knowthat madea offthe ofher ofit overthe theis thinkyou tobe togo toyou wantto
wejust atthe comeon forjust havea hejust ifit iwill knowyou meto ofhim ofmy ofthese ofthose talkto wasjust youto
thankyou alot allright iive godown""".split())

counts = {}
for line in open(sys.argv[1], encoding="utf-8"):
    w, c = line.split()
    if re.fullmatch("[a-z]+", w):
        counts[w] = counts.get(w, 0) + int(c)
total = sum(counts.values())

def keep(w):
    if w in RUN_TOGETHER: return False
    if len(w) == 1: return w in ("a", "i")
    if len(w) == 2: return w in TWO
    if not re.search("[aeiouy]", w): return False           # "thr", "cbs", ...: abbreviations and typos
    if len(w) == 3 and counts[w] / total < math.exp(-13): return False  # rare 3-letter entries are mostly names and junk
    return True

words = [w for w in sorted(counts, key=lambda w: -counts[w])[:40000] if keep(w)]
for w in CONTRACTIONS:
    counts[w] = max(counts.get(w, 0), 1_000_000)
    if w not in words: words.append(w)

groups = {}
for w in words:
    groups.setdefault(round(math.log(counts[w] / total) * 2) / 2, []).append(w)
print(json.dumps({str(b): " ".join(sorted(ws)) for b, ws in sorted(groups.items(), reverse=True)}, separators=(",", ":")))
