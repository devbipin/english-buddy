import json, glob, os, re, sys
here = os.path.dirname(os.path.abspath(__file__))
out = os.path.join(here, "..", "..", "assets", "content")
os.makedirs(out, exist_ok=True)
DISPLAY = {"orange colour":"orange","light colour":"light","light weight":"light","star shape":"star","heart organ":"heart","egg food":"egg"}
cats, words, seen = [], [], set()
catmap = {}
for f in sorted(glob.glob(os.path.join(here, "vocab_part*.txt"))):
    cur = None
    for line in open(f, encoding="utf-8"):
        line = line.rstrip("\n")
        if not line.strip(): continue
        if line.startswith("# "):
            cid, name, mr, emo = line[2:].split("|")
            if cid not in catmap:
                catmap[cid] = dict(id=cid, name=name, marathiName=mr, emoji=emo)
                cats.append(catmap[cid])
            cur = cid; continue
        parts = line.split("|")
        assert len(parts) == 6, (f, line)
        key, mr, emo, syl, sen, mrsen = parts
        wid = re.sub(r"[^a-z0-9]+", "_", key.lower()).strip("_")
        assert wid not in seen, wid
        seen.add(wid)
        disp = DISPLAY.get(key, key)
        words.append(dict(id=wid, word=disp, marathi=mr, emoji=emo, category=cur,
            syllables=syl.split("-") if "-" in syl else [disp], sentence=sen, marathiSentence=mrsen))
ns = {}
for f in ["stories.py", "grammar.py", "phonics_speaking.py"]:
    exec(open(os.path.join(here, f), encoding="utf-8").read(), ns)
# attach story vocabulary from verified word list
lookup = {w["word"].lower(): w["id"] for w in words}
for st in ns["S"]:
    toks = re.findall(r"[A-Za-z']+", st["text"].lower())
    vocab = []
    for t in toks:
        for cand in (t, t[:-1] if t.endswith("s") else None, t[:-2] if t.endswith("es") else None):
            if cand and cand in lookup and lookup[cand] not in vocab:
                vocab.append(lookup[cand]); break
    st["vocabulary"] = vocab[:8]
def dump(name, data):
    with open(os.path.join(out, name), "w", encoding="utf-8") as fh:
        json.dump(data, fh, ensure_ascii=False, indent=0)
dump("vocabulary.json", dict(categories=cats, words=words))
dump("stories.json", ns["S"])
dump("grammar.json", ns["G"])
dump("phonics.json", ns["P"])
dump("speaking.json", dict(scenarios=ns["SP"], marathiToEnglish=[dict(marathi=m, english=e) for m, e in ns["MR2EN"]]))
print(len(cats), "categories", len(words), "words", len(ns["S"]), "stories", len(ns["G"]), "grammar", len(ns["P"]), "phonics levels", len(ns["SP"]), "scenarios")
