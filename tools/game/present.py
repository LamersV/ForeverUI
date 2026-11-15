import collections
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.chdir(HERE)  # listfile-maps.csv and present.csv are next to this file
from casc import Casc  # noqa: E402
c = Casc(r"D:\Programs\World of Warcraft", "wowf")
present = []
for line in open("listfile-maps.csv", encoding="utf-8"):
    fid, name = line.strip().split(";", 1)
    fid = int(fid)
    if fid in c.by_id:
        enc = any(ck in c.encoding and c.encoding[ck][:9] in c.index for _, _, ck in c.by_id[fid])
        present.append((fid, name, enc))
local = [p for p in present if p[2]]
print("in root:", len(present), "stored locally:", len(local))
folders = collections.Counter()
for fid, name, enc in local:
    parts = name.split("/")
    folders["/".join(parts[:3])] += 1
for k, v in sorted(folders.items()):
    print(v, k)
with open("present.csv", "w", encoding="utf-8") as f:
    for fid, name, enc in local:
        f.write("%d;%s\n" % (fid, name))
