#!/usr/bin/env python3
# print hunks of a unified diff that touch a given file path
import sys,re
d,f=sys.argv[1],sys.argv[2]
cur=None;out=False
for l in open(d,errors='replace'):
    if l.startswith('diff --git') or l.startswith('--- '):
        if l.startswith('diff --git'): out = f in l
        elif out is False and f in l: out=True
    if l.startswith('+++ '): out = f in l
    if out: sys.stdout.write(l)
