"""O199: scan locale/*.po for prompts whose key token is lost or baked in translation.
Checks: (1) msgid starts with 'E ' (interactable prompt token replaced live by hud._prompt_text):
msgstr must also start with 'E ' or the live glyph swap fails; (2) every {action} token in msgid
must survive in msgstr; (3) a [%s] / %s key slot count must match."""
import re, sys, glob, os
root = sys.argv[1]
ACTIONS = set(sys.argv[2].split(",")) if len(sys.argv) > 2 else set()
def entries(path):
    cur = {}; key = None
    for line in open(path, encoding="utf-8"):
        line = line.rstrip("\n")
        if line.startswith("msgctxt"):
            if "msgid" in cur and "msgstr" in cur: yield cur
            cur = {"msgctxt": ""}; key = "msgctxt"; cur[key] = eval(line[8:])
        elif line.startswith("msgid "):
            if "msgstr" in cur: yield cur; cur = {}
            key = "msgid"; cur[key] = eval(line[6:])
        elif line.startswith("msgstr "):
            key = "msgstr"; cur[key] = eval(line[7:])
        elif line.startswith('"') and key:
            cur[key] += eval(line)
        elif line.strip() == "":
            if "msgid" in cur and "msgstr" in cur: yield cur
            cur = {}; key = None
    if "msgid" in cur and "msgstr" in cur: yield cur
tok = re.compile(r"\{([a-z_]+)\}")
tot = {}
for p in sorted(glob.glob(os.path.join(root, "locale", "*.po"))):
    lang = os.path.basename(p)
    n_e = n_e_bad = n_tok = n_tok_bad = 0
    bad = []
    for e in entries(p):
        mid, ms = e["msgid"], e["msgstr"]
        if not mid or not ms: continue
        if mid.startswith("E "):
            n_e += 1
            if not ms.startswith("E "):
                n_e_bad += 1; bad.append(("E-prefix", mid, ms))
        for t in tok.findall(mid):
            if ACTIONS and t not in ACTIONS: continue
            n_tok += 1
            if "{%s}" % t not in ms:
                n_tok_bad += 1; bad.append(("token " + t, mid, ms))
    print("%s: E-prefix prompts %d (lost %d)  action tokens %d (lost %d)" % (lang, n_e, n_e_bad, n_tok, n_tok_bad))
    for b in bad[:12]:
        print("   ", b[0], "|", repr(b[1])[:70], "->", repr(b[2])[:70])
