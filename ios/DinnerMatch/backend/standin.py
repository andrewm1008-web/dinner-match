"""A stand-in for the Supabase functions in schema.sql, for testing on this Mac.
Run: python3 backend/standin.py   (listens on http://localhost:8787, keeps data in memory)"""
import json, re
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

members = {}  # code -> {member: name}
swipes = {}   # (code, member) -> {recipe: verdict}
lists = {}    # code -> {"data": {...}, "version": n}

def dm_join(p_code, p_member, p_name, p_create):
    if not re.fullmatch(r'[A-Z2-9]{6}', p_code or ''): return 'bad_code'
    m = members.get(p_code, {})
    if p_create and m and p_member not in m: return 'taken'
    if not p_create and not m: return 'not_found'
    if len(m) >= 2 and p_member not in m: return 'full'
    members.setdefault(p_code, {})[p_member] = (p_name or '')[:40]
    return 'ok'

def dm_swipe(p_code, p_member, p_swipes):
    if p_member not in members.get(p_code, {}): return None
    mine = swipes.setdefault((p_code, p_member), {})
    for s in p_swipes:
        if s.get('verdict') is None: mine.pop(s['recipe'], None)
        else: mine[s['recipe']] = s['verdict']
    return None

def dm_state(p_code, p_member):
    m = members.get(p_code, {})
    if p_member not in m: return None
    other = next((k for k in m if k != p_member), None)
    return {'partner': m.get(other), 'swipes': swipes.get((p_code, other), {}) if other else {}}

def dm_leave(p_code, p_member):
    members.get(p_code, {}).pop(p_member, None)
    swipes.pop((p_code, p_member), None)
    if not members.get(p_code): members.pop(p_code, None); lists.pop(p_code, None)

def dm_list_get(p_code, p_member):
    if p_member not in members.get(p_code, {}): return None
    return lists.get(p_code, {"data": {}, "version": 0})

def dm_list_put(p_code, p_member, p_data, p_base):
    if p_member not in members.get(p_code, {}): return None
    cur = lists.setdefault(p_code, {"data": {}, "version": 0})
    if cur["version"] != p_base: return {"ok": False, "data": cur["data"], "version": cur["version"]}
    cur["data"] = p_data; cur["version"] += 1
    return {"ok": True, "version": cur["version"]}

FUNCS = {f.__name__: f for f in (dm_join, dm_swipe, dm_state, dm_leave, dm_list_get, dm_list_put)}

class H(BaseHTTPRequestHandler):
    def do_POST(self):
        name = self.path.rsplit('/', 1)[-1]
        body = json.loads(self.rfile.read(int(self.headers.get('Content-Length', 0))) or b'{}')
        if name not in FUNCS or not self.path.startswith('/rest/v1/rpc/'):
            self.send_response(404); self.end_headers(); return
        result = FUNCS[name](**body)
        print(name, json.dumps(body)[:160], '->', json.dumps(result)[:160], flush=True)
        if result is None and name in ('dm_swipe', 'dm_leave'):
            self.send_response(204); self.end_headers(); return
        out = json.dumps(result).encode()
        self.send_response(200); self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(out))); self.end_headers(); self.wfile.write(out)
    def log_message(self, *a): pass

ThreadingHTTPServer(('127.0.0.1', 8787), H).serve_forever()
