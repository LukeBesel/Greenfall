#!/usr/bin/env python3
"""O120: summarize a GUT JUnit file from tests/test_opus_120.gd as one line per case.

Usage: python3 -I summarize.py results.xml [static_status_file]
Prints lines "Cnn<TAB>PASS|FAIL<TAB>asserts<TAB>test names" (sorted) and, last, "SIG<TAB><signature>",
a stable digest of every test's status and assertion count (times excluded) used for repeatability.
The optional static file holds lines "C09<TAB>PASS|FAIL<TAB>detail" from the static checks.
"""
import hashlib, re, sys
import xml.etree.ElementTree as ET

cases = {}
rows = []
for tc in ET.parse(sys.argv[1]).getroot().iter("testcase"):
    name = tc.get("name", "")
    status = tc.get("status", "")
    failed = status != "pass" or tc.find("failure") is not None
    m = re.match(r"test_c(\d+)_", name)
    cid = "C%02d" % int(m.group(1)) if m else "C00"
    c = cases.setdefault(cid, {"fail": False, "asserts": 0, "tests": []})
    c["fail"] |= failed
    c["asserts"] += int(tc.get("assertions", "0") or 0)
    c["tests"].append(name)
    rows.append("%s|%s|%s|%s" % (tc.get("classname"), name, "FAIL" if failed else "PASS", tc.get("assertions")))
if len(sys.argv) > 2:
    for line in open(sys.argv[2]):
        p = line.rstrip("\n").split("\t")
        if len(p) >= 2:
            cases[p[0]] = {"fail": p[1] != "PASS", "asserts": 0, "tests": [p[2] if len(p) > 2 else "static"]}
            rows.append("|".join(p[:2]))
for cid in sorted(cases):
    c = cases[cid]
    print("%s\t%s\t%d\t%s" % (cid, "FAIL" if c["fail"] else "PASS", c["asserts"], ",".join(c["tests"])))
print("SIG\t" + hashlib.sha256("\n".join(sorted(rows)).encode()).hexdigest()[:16])
