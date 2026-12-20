"""O013: compact summary of a race.gd sweep JSON (python3 -I summarize.py IN.json OUT.json)."""
import json
import sys


def ranges(ks):
    out = []
    for k in ks:
        if out and k - out[-1][1] <= 2:
            out[-1][1] = k
        else:
            out.append([k, k])
    return out


def main(src, dst):
    d = json.load(open(src))
    ref = d["ref"]
    cases = d["cases"]
    rer = [c for c in cases if str(c["recycled_ids"]) != str(ref["recycled_ids"])]
    out = {
        "variant": d.get("variant", "A"), "godot": d["godot"], "seed": d["seed"],
        "frames": [d.get("from"), d.get("to"), d.get("step")], "cases": d["n"], "failing": d["bad"],
        "failing_k": [c["k"] for c in cases if c["fails"]],
        "rerouted": len(rer), "rerouted_k": ranges([c["k"] for c in rer]),
        "rerouted_examples": [{"k": c["k"], "at_save": c["at_save"]["holdings"], "recycled": c["recycled_ids"],
                               "cubes": c["cubes"], "parts": c["parts"]} for c in rer[:1] + rer[-1:]],
        "reference": {k: ref[k] for k in ["cubes", "parts", "cubes_cashed", "bales_recycled", "fates", "holdings", "frames"]},
        "outcomes": sorted({json.dumps([c["recycled_ids"], c["cubes"], c["parts"]]) for c in cases}),
        "ms": d["ms"],
    }
    json.dump(out, open(dst, "w"), indent=1)
    print(json.dumps({k: out[k] for k in ["variant", "cases", "failing", "rerouted", "rerouted_k"]}))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
