#!/usr/bin/env python3
"""arr-configurator: idempotent wiring of qBittorrent, Sonarr, Radarr, Prowlarr,
Jellyfin and Jellyseerr. Standard library only (no pip, no image build)."""
import http.cookiejar
import json
import os
import sys
import time
import tomllib
import urllib.error
import urllib.parse
import urllib.request

CONFIG = os.environ.get("CONFIG_FILE", "/app/config.toml")
WAIT_TIMEOUT = int(os.environ.get("WAIT_TIMEOUT", "600"))


def log(msg):
    print(msg, flush=True)


def env(key):
    val = os.environ.get(key)
    if not val:
        raise RuntimeError(f"missing environment variable {key}")
    return val


class Client:
    def __init__(self, base, headers=None, cookies=False):
        self.base = base.rstrip("/")
        self.headers = headers or {}
        handlers = [urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar())] if cookies else []
        self.opener = urllib.request.build_opener(*handlers)

    def request(self, method, path, json_body=None, form=None, params=None, headers=None):
        url = self.base + path  # plain concat: keeps any URL base path
        if params:
            url += "?" + urllib.parse.urlencode(params)
        h = {"Accept": "application/json", **self.headers, **(headers or {})}
        data = None
        if json_body is not None:
            data = json.dumps(json_body).encode()
            h["Content-Type"] = "application/json"
        elif form is not None:
            data = urllib.parse.urlencode(form).encode()
            h["Content-Type"] = "application/x-www-form-urlencoded"
        req = urllib.request.Request(url, data=data, method=method, headers=h)
        try:
            with self.opener.open(req, timeout=30) as r:
                status, raw = r.status, r.read()
        except urllib.error.HTTPError as e:
            status, raw = e.code, e.read()
        text = raw.decode(errors="replace")
        try:
            body = json.loads(text) if text else None
        except ValueError:
            body = text
        return status, body

    def ok(self, method, path, **kw):
        status, body = self.request(method, path, **kw)
        if status >= 400:
            raise RuntimeError(f"{method} {self.base}{path} -> {status}: {str(body)[:300]}")
        return body


def wait_ready(name, client, path):
    deadline = time.time() + WAIT_TIMEOUT
    while True:
        try:
            status, _ = client.request("GET", path)
            if status < 500:
                log(f"{name}: ready")
                return
        except OSError:
            pass
        if time.time() > deadline:
            raise RuntimeError(f"{name}: not ready after {WAIT_TIMEOUT}s")
        time.sleep(5)


def ensure_from_schema(c, api, resource, name, implementation, overrides, top=None):
    """Create a Servarr resource from its live schema (robust to version changes)."""
    if any(e["name"] == name for e in c.ok("GET", f"{api}/{resource}")):
        log(f"  {resource} '{name}' already present")
        return
    schema = c.ok("GET", f"{api}/{resource}/schema")
    tpl = next((s for s in schema if s["implementation"].lower() == implementation.lower()), None)
    if tpl is None:
        raise RuntimeError(f"{implementation} not in {resource} schema: {[s['implementation'] for s in schema]}")
    tpl["name"] = name
    tpl.update(top or {})
    known = {f["name"] for f in tpl["fields"]}
    for field in tpl["fields"]:
        if field["name"] in overrides:
            field["value"] = overrides[field["name"]]
    for k in overrides:
        if k not in known:
            log(f"  WARN: field '{k}' not in {implementation} schema, ignored")
    c.ok("POST", f"{api}/{resource}", json_body=tpl)
    log(f"  {resource} '{name}' created")


def arr_client(a):
    return Client(a["url"], {"X-Api-Key": env(a["key_env"])})


# ---------- qBittorrent ----------
def qbittorrent(cfg):
    q = cfg["qbittorrent"]
    c = Client(q["url"], {"Referer": q["url"]}, cookies=True)
    wait_ready("qBittorrent", c, "/")
    status, body = c.request("POST", "/api/v2/auth/login",
                             form={"username": env("QBIT_USER"), "password": env("QBIT_PASS")})
    if status != 200 or str(body).strip() != "Ok.":  # wrong creds still return 200 "Fails."
        raise RuntimeError(f"qBittorrent login failed: {status} {body}")
    if q.get("preferences"):
        c.ok("POST", "/api/v2/app/setPreferences", form={"json": json.dumps(q["preferences"])})
    have = c.ok("GET", "/api/v2/torrents/categories") or {}
    for cat in q["categories"]:
        path = f"{q['download_root'].rstrip('/')}/{cat}"
        if cat not in have:
            c.ok("POST", "/api/v2/torrents/createCategory", form={"category": cat, "savePath": path})
            log(f"  category '{cat}' created")
        elif have[cat].get("savePath") != path:
            c.ok("POST", "/api/v2/torrents/editCategory", form={"category": cat, "savePath": path})
            log(f"  category '{cat}' savePath updated")
        else:
            log(f"  category '{cat}' already correct")


# ---------- Sonarr / Radarr ----------
def arr_app(cfg, a):
    c = arr_client(a)
    wait_ready(a["name"], c, "/ping")
    q = cfg["qbittorrent"]
    u = urllib.parse.urlparse(q["url"])
    ensure_from_schema(
        c, "/api/v3", "downloadclient", "qBittorrent", "QBittorrent",
        {"host": u.hostname, "port": u.port or 8080, "useSsl": u.scheme == "https",
         "username": env("QBIT_USER"), "password": env("QBIT_PASS"),
         a["category_field"]: a["category"]},
        top={"enable": True},
    )
    if not any(r["path"].rstrip("/") == a["root_folder"].rstrip("/") for r in c.ok("GET", "/api/v3/rootfolder")):
        c.ok("POST", "/api/v3/rootfolder", json_body={"path": a["root_folder"]})
        log(f"  root folder {a['root_folder']} added")


# ---------- Prowlarr ----------
def prowlarr(cfg):
    p = cfg["prowlarr"]
    c = Client(p["url"], {"X-Api-Key": env(p["key_env"])})
    wait_ready("Prowlarr", c, "/ping")
    for a in cfg["arr"]:
        ensure_from_schema(
            c, "/api/v1", "applications", a["name"], a["kind"],
            {"baseUrl": a["url"], "apiKey": env(a["key_env"]), "prowlarrUrl": p["url"]},
            top={"syncLevel": "fullSync"},
        )


# ---------- Jellyfin ----------
def jellyfin(cfg):
    j = cfg["jellyfin"]
    user, pw = env("JELLYFIN_ADMIN_USER"), env("JELLYFIN_ADMIN_PASS")
    c = Client(j["url"])
    wait_ready("Jellyfin", c, "/health")
    if not c.ok("GET", "/System/Info/Public").get("StartupWizardCompleted"):
        c.ok("POST", "/Startup/Configuration", json_body={
            "UICulture": j.get("ui_culture", "en-US"),
            "MetadataCountryCode": j.get("metadata_country", "NL"),
            "PreferredMetadataLanguage": j.get("metadata_language", "en")})
        c.ok("GET", "/Startup/User")  # initialises the default user record
        c.ok("POST", "/Startup/User", json_body={"Name": user, "Password": pw})
        c.ok("POST", "/Startup/RemoteAccess",
             json_body={"EnableRemoteAccess": True, "EnableAutomaticPortMapping": False})
        c.ok("POST", "/Startup/Complete")
        log("  startup wizard completed")
    auth = c.ok("POST", "/Users/AuthenticateByName", json_body={"Username": user, "Pw": pw}, headers={
        "Authorization": 'MediaBrowser Client="arr-configurator", Device="k8s-job", '
                         'DeviceId="arr-configurator", Version="1"'})
    h = {"Authorization": f'MediaBrowser Token="{auth["AccessToken"]}"'}
    have = {f["Name"] for f in c.ok("GET", "/Library/VirtualFolders", headers=h)}
    for lib in j["libraries"]:
        if lib["name"] in have:
            continue
        c.ok("POST", "/Library/VirtualFolders", headers=h,
             params={"name": lib["name"], "collectionType": lib["type"], "refreshLibrary": "true"},
             json_body={"LibraryOptions": {"PathInfos": [{"Path": lib["path"]}]}})
        log(f"  library '{lib['name']}' added")


# ---------- Jellyseerr ----------
def jellyseerr(cfg):
    s = cfg["jellyseerr"]
    user, pw = env("JELLYFIN_ADMIN_USER"), env("JELLYFIN_ADMIN_PASS")
    c = Client(s["url"], cookies=True)
    wait_ready("Jellyseerr", c, "/api/v1/status")
    initialized = c.ok("GET", "/api/v1/settings/public").get("initialized")
    ju = urllib.parse.urlparse(cfg["jellyfin"]["url"])
    login = {"username": user, "password": pw}
    full = {**login, "hostname": ju.hostname, "port": ju.port or 8096,
            "useSsl": ju.scheme == "https", "urlBase": "", "email": s["admin_email"], "serverType": 2}
    # Jellyseerr rejects a hostname once Jellyfin is configured, so on re-runs just log in
    status, body = c.request("POST", "/api/v1/auth/jellyfin", json_body=login if initialized else full)
    if status == 500 and "already configured" in str(body):
        status, body = c.request("POST", "/api/v1/auth/jellyfin", json_body=login)
    if status >= 400:
        raise RuntimeError(f"Jellyseerr login failed: {status} {str(body)[:200]}")
    libs = c.ok("GET", "/api/v1/settings/jellyfin/library", params={"sync": "true"})
    c.ok("GET", "/api/v1/settings/jellyfin/library", params={"enable": ",".join(l["id"] for l in libs)})
    for a in cfg["arr"]:
        kind = a["kind"].lower()
        if any(e["name"] == a["name"] for e in c.ok("GET", f"/api/v1/settings/{kind}")):
            log(f"  {a['name']} already present")
            continue
        u = urllib.parse.urlparse(a["url"])
        probe = {"hostname": u.hostname, "port": u.port, "apiKey": env(a["key_env"]),
                 "useSsl": u.scheme == "https", "baseUrl": ""}
        t = c.ok("POST", f"/api/v1/settings/{kind}/test", json_body=probe)
        profiles = t["profiles"]
        prof = next((p for p in profiles if p["name"] == a.get("quality_profile")), None)
        if prof is None:
            prof = profiles[0]
            log(f"  WARN: profile '{a.get('quality_profile')}' not found, using '{prof['name']}'")
        body = {**probe, "name": a["name"], "is4k": False, "isDefault": True,
                "activeProfileId": prof["id"], "activeProfileName": prof["name"],
                "activeDirectory": a["root_folder"], "syncEnabled": False, "preventSearch": False}
        body.update({"enableSeasonFolders": True} if kind == "sonarr" else {"minimumAvailability": "released"})
        c.ok("POST", f"/api/v1/settings/{kind}", json_body=body)
        log(f"  {a['name']} added")
    if not initialized:
        c.ok("POST", "/api/v1/settings/initialize")
        log("  setup marked complete")


def main():
    with open(CONFIG, "rb") as f:
        cfg = tomllib.load(f)
    steps = [("qBittorrent", qbittorrent)]
    steps += [(a["name"], lambda c, a=a: arr_app(c, a)) for a in cfg["arr"]]
    steps += [("Prowlarr", prowlarr), ("Jellyfin", jellyfin), ("Jellyseerr", jellyseerr)]
    failed = []
    for name, fn in steps:
        log(f"== {name}")
        try:
            fn(cfg)
        except Exception as e:  # keep going, report at the end
            log(f"  FAILED: {e}")
            failed.append(name)
    if failed:
        sys.exit(f"failed: {', '.join(failed)}")  # non-zero => Job retries
    log("Configuration complete.")


if __name__ == "__main__":
    main()