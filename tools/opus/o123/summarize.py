"""O123: summarize tools/opus/o123 run output. python3 -I summarize.py OUT.json"""
import json, sys
rows = json.load(open(sys.argv[1]))
bad = 0
print("| profile | mode | case | expect | recon | equal | base: dup planet / Parts delta | adopted: dup / Parts delta |")
print("|---|---|---|---|---|---|---|---|")
pairs = {}
for r in rows:
    b = r["base"]; a = r.get("adopted")
    base_s = "%s / %+g" % ("DUP" if b["dup"] else "no", b.get("parts_delta", 0))
    ad_s = "-" if a is None else ("same as intact" if a["same_as_intact"] and not a["dup"] else
        ("checkpoint receipt %+g" % a["receipt_gap"] if a["consistent"] else "%s / %+g" % ("DUP" if a["dup"] else "DIFF", a.get("parts_delta", 0))))
    if not r["verdict_ok"] or (a is not None and (a["dup"] or not a["consistent"]) and r["expect"] != "undetectable"):
        bad += 1
        flag = " **FAIL**"
    else:
        flag = ""
    if r["case"].startswith("pair:"):
        k = (r["profile"], r["mode"])
        p = pairs.setdefault(k, {"n": 0, "dup": 0, "delta": set(), "recon_equal": 0, "adopt_clean": 0})
        p["n"] += 1; p["dup"] += b["dup"]; p["delta"].add(round(b.get("parts_delta", 0), 3))
        p["recon_equal"] += r["equal"]; p["adopt_clean"] += (a is not None and not a["dup"] and a["same_as_intact"])
        if flag:
            print("|%s|%s|%s|%s|%s|%s|%s|%s|%s" % (r["profile"], r["mode"], r["case"], r["expect"] or "unique", "ok" if r["ok"] else ",".join(r["reasons"]), r["equal"], base_s, ad_s, flag))
        continue
    print("| %s | %s | %s | %s | %s | %s | %s | %s |%s" % (r["profile"], r["mode"], r["case"], r["expect"] or "unique",
        "ok" if r["ok"] else ",".join(sorted(set(r["reasons"]))), r["equal"], base_s, ad_s, flag))
print()
print("| profile pairs (both profile copies damaged) | cases | base second world | base Parts delta | recon equal | adopted clean |")
print("|---|---|---|---|---|---|")
for k, p in pairs.items():
    print("| %s %s | %d | %d | %s | %d | %d |" % (k[0], k[1], p["n"], p["dup"], sorted(p["delta"]), p["recon_equal"], p["adopt_clean"]))
print("\nrows %d, failures %d" % (len(rows), bad))
