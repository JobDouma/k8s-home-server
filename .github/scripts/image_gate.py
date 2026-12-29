import json, subprocess, sys, yaml

base, head = sys.argv[1:3]

def git(*args):
    return subprocess.run(["git", *args], capture_output=True, text=True).stdout

def walk(node, out):
    if isinstance(node, dict):
        if isinstance(node.get("image"), str) and "{{" not in node["image"]:
            out.add(node["image"].strip())
        repo, tag = node.get("repository"), node.get("tag")
        if isinstance(repo, str) and tag:
            reg = node.get("registry")
            out.add(f"{reg}/{repo}:{tag}" if reg else f"{repo}:{tag}")
        for v in node.values():
            walk(v, out)
    elif isinstance(node, list):
        for v in node:
            walk(v, out)

def images(rev, files):
    out = set()
    for f in files:
        try:
            for doc in yaml.safe_load_all(git("show", f"{rev}:{f}")):
                walk(doc, out)
        except yaml.YAMLError as e:
            print(f"::warning::Could not parse {f}: {e}")
    return out

def name(ref):
    ref = ref.split("@")[0]
    head_part, _, last = ref.rpartition("/")
    return f"{head_part}/{last.split(':')[0]}"

def scan(ref):
    r = subprocess.run(["grype", f"registry:{ref}", "-o", "json"], capture_output=True, text=True)
    if r.returncode:
        print(f"::warning::Could not scan {ref}: {r.stderr[-300:]}")
        return None
    return [m["vulnerability"] for m in json.loads(r.stdout)["matches"]
            if m["vulnerability"].get("knownExploited")]

start = git("merge-base", base, head).strip()
files = git("diff", "--name-only", "--diff-filter=AMR", start, head, "--", "*.yaml", "*.yml").split()
old, new = images(start, files), images(head, files)
failed = False

for ref in sorted(new - old):
    print(f"Scanning {ref}", flush=True)
    found = scan(ref)
    if found is None:
        continue
    known = set()
    for prev in (o for o in old if name(o) == name(ref)):
        known |= {v["id"] for v in scan(prev) or []}
    bad = sorted({v["id"] for v in found
                  if v.get("fix", {}).get("state") == "fixed" and v["id"] not in known})
    if bad:
        failed = True
        print(f"::error::{ref} introduces exploited vulnerabilities: {', '.join(bad)}")

sys.exit(1 if failed else 0)
