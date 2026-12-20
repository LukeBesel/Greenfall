"""[O075] JSONL from probe.gd -> the markdown result table. python3 -I table.py run.jsonl"""
import json, sys
print("| Case | Card | Machine (reach, metric) | Beam shown → anchor | In (d, E) | Out (d, E) | At beam (d, E, HUD prompt) | Ring in/out of 8 | Verdict |")
print("|---|---|---|---|---|---|---|---|---|")
for line in open(sys.argv[1]):
    r = json.loads(line)
    if "in" not in r:
        print(f"| {r['case']} | {r.get('card','')} | – | – | – | – | – | – | {r.get('error','')} |")
        continue
    def s(k):
        x = r.get(k)
        if not x:
            return "–"
        e = x["e_owner"] or "nothing"
        return f"{x['d']:.2f} m, {'HIT' if x['hit'] else 'miss'} ({e})"
    b = r.get("beam")
    bt = f"{b['d']:.2f} m, {'HIT' if b['hit'] else 'miss'} ({b['e_owner'] or 'nothing'}), '{b['prompt'].strip()}'" if b else "–"
    print(f"| {r['case']} | {r['card']} | {r['machine']} ({r['reach']} m, {r['metric']}) | {r.get('shown_to_anchor','–')} m | {s('in')} | {s('out')} | {bt} | {r.get('ring_in_hits','?')}/{r.get('ring_out_hits','?')} | {r['verdict']} |")
