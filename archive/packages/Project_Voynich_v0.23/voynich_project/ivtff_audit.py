"""Reference executable comparison; local corpora/tool required, not bundled."""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import subprocess
from h03_structure import read_paragraphs
from voynich import parse, split_name, tokenize

TYPES = "PLCR"
OVERVIEW = {"IT2a": dict(zip(TYPES, (4119, 883, 72, 142))),
            "ZL3b": dict(zip(TYPES, (4130, 1029, 84, 142)))}

def inventory(text):
    result = {}
    for line in text.splitlines():
        if not line.startswith("<f"):
            continue
        head, _, body = line.partition(">")
        key, sep, field = head[1:].partition(",")
        if not sep:
            continue
        if len(field) < 3:
            raise ValueError("Short locator subtype: " + head)
        if key in result:
            raise ValueError("Repeated locator: " + key)
        result[key] = (field[1:3], body.strip())
    return result

def ivtt(binary, path, kind, *opts):
    p = subprocess.run([str(binary.resolve()), "-m0", "-c0", f"+@{kind}",
                        *opts, str(path.resolve())], capture_output=True)
    diagnostic = p.stderr.decode("utf-8", errors="replace")
    if p.returncode not in (0, 3) or "lines written to output" not in diagnostic:
        raise RuntimeError(diagnostic)
    flags = [line.strip() for line in diagnostic.splitlines()
             if re.search("warning|error|invalid locus", line, re.I)]
    return inventory(p.stdout.decode("utf-8-sig")), {"exit_code": p.returncode, "flags":flags}

def structural_reference(p_records):
    # Independent block splitting, using IVTT output; count title endpoints
    # but not title lines as experimental text, matching the specified design.
    pages = {}
    for key, row in p_records.items():
        page, _, index = key.partition(".")
        pages.setdefault(page, []).append((page, index, *row))
    roles = {}
    outside = 0
    paragraphs = 0
    for page_rows in pages.values():
        block = []
        active = False
        for page, index, subtype, body in page_rows:
            body = re.sub(r"<![^>]*>", "", body)
            if "<%>" in body:
                outside += len(block)
                block = []
                active = True
            if subtype != "Pt" and active:
                block.append((page,index))
            elif subtype != "Pt" and not active:
                outside += 1
            if "<$>" in body:
                if block:
                    paragraphs += 1
                    n = len(block)
                    for i, key in enumerate(block):
                        roles[key] = "single" if n == 1 else "first" if i == 0 else "last" if i == n-1 else "middle"
                block = []
                active = False
        outside += len(block)
    return roles, outside, paragraphs

def run(path, binary, label, gap_sensitivity=False):
    raw = path.read_bytes()
    text = raw.decode("utf-8-sig")
    entries = inventory(text)
    ref, diag, comp = {}, {}, {}
    for kind in TYPES:
        data, diag[kind] = ivtt(binary,path,kind)
        local = {k:v for k,v in entries.items() if v[0].startswith(kind)}
        ref[kind] = data
        comp[kind] = {"raw":len(local),"ivtt":len(data),"overview":OVERVIEW[label][kind],
                      "raw_only":sorted(local.keys()-data.keys()),
                      "ivtt_only":sorted(data.keys()-local.keys()),
                      "differing_bodies":sum(local[k] != data[k] for k in local.keys() & data.keys())}
    official = ref["P"]
    legacy = parse(text)
    actual, stats = read_paragraphs(text)
    actual_roles = {(row[0],row[1]):row[6] for row in actual}
    roles, excluded, paras = structural_reference(official)
    tags = {key:re.findall(r"<@H=([^>]+)>",body) for key,(_,body) in official.items()
            if "<@H=" in body}
    gap = [key for key,(_,body) in official.items() if "<~>" in body]
    gaps = {"misaligned_loci":gap,"misaligned_markers":sum(b.count("<~>") for _,b in official.values()),
            "regular_markers":sum(b.count("<->") for _,b in official.values()),
            "misaligned_holdout_loci": [k for k in gap if split_name(k.split(".")[0])=="holdout"],
            "legacy_changed_slot_counts":sum(len(tokenize(official[k][1])) != len(tokenize(official[k][1].replace("<~>","<->"))) for k in gap)}
    v05_tags = {f"{r[0]}.{r[1]}":r[3] for r in actual}
    result = {"source_sha256":hashlib.sha256(raw).hexdigest(),"counts":comp, "ivtt_diagnostics":diag,
            "legacy_locus_order_matches_ivtt": [f"{r.page}.{r.locus}" for r in legacy] == list(official),
            "paragraphs":{"v05":stats,"reference_roles":dict(Counter(roles.values())),
                          "reference_outside":excluded,"reference_complete":paras,
                          "role_differences":sum(roles.get(k)!=actual_roles.get(k) for k in roles.keys()|actual_roles.keys())},
            "hand_tags":{k:{"reference":a,"v05":v05_tags.get(k),"in_holdout":split_name(k.split(".")[0])=="holdout"} for k,a in tags.items()},
            "drawing_gaps":gaps}
    if gap_sensitivity and gap:
        from h03_structure import run as evaluate
        changed = read_paragraphs(text.replace("<~>", "!"))[0]
        keys = ("matched_lines", "tested_edges", "observed", "position_restricted")
        alternate = evaluate([r for r in changed if split_name(r[0])=="holdout"])
        baseline = json.loads((Path(__file__).parent/"reports"/f"{label}_h03_structure.json").read_text())
        if baseline["sha256"] != result["source_sha256"]:
            raise ValueError("Input hash differs from baseline")
        result["gap_sensitivity"] = {
            "v05":{k:baseline["drop"][k] for k in keys},
            "legacy_merge":{k:alternate[k] for k in keys}, "seed":1408, "trials":999}
    return result

if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("ivtt",type=Path); p.add_argument("source",type=Path)
    p.add_argument("label",choices=list(OVERVIEW)); p.add_argument("output",type=Path)
    p.add_argument("--gap-sensitivity", action="store_true")
    a = p.parse_args()
    a.output.write_text(json.dumps(run(a.source,a.ivtt,a.label,a.gap_sensitivity),indent=2)+"\n")
