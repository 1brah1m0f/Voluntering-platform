"""AI Council: Claude, Codex and Gemini work on one task in parallel.

Each round all agents run at the same time in their own git worktree. From round 2
on, every agent sees what the others said in the previous round. With --apply each
agent then implements the task on its own branch. Progress is shown live in the
terminal and in a browser dashboard (council_ui.html), with token and cost stats.

    python council.py                      # dashboard: type tasks in the browser
    python council.py --task "Add pagination to the jobs list"
    python council.py --task "..." --rounds 3 --apply --agents claude,codex
    python council.py --demo --task "UI preview without spending tokens"
"""
import argparse, json, os, random, re, secrets, shutil, subprocess, sys, threading, time, webbrowser
from concurrent.futures import ThreadPoolExecutor
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

HERE = Path(__file__).resolve().parent
UI_FILE = HERE / 'council_ui.html'
WIN = os.name == 'nt'
STDIN_HINT = 'Follow the instructions given on stdin.'

# Prompts always go through stdin: Windows .cmd shims mangle long multi-line arguments.
AGENTS = {
    'claude': {'exe': 'claude', 'color': 209,
               'discuss': ['-p', '--output-format', 'stream-json', '--verbose', '--permission-mode', 'plan'],
               'apply': ['-p', '--output-format', 'stream-json', '--verbose', '--permission-mode', 'acceptEdits']},
    'codex': {'exe': 'codex', 'color': 42,
              'discuss': ['exec', '--json', '-s', 'read-only', '--skip-git-repo-check', '-'],
              'apply': ['exec', '--json', '-s', 'workspace-write', '--skip-git-repo-check', '-']},
    'gemini': {'exe': 'gemini', 'color': 75,
               'discuss': ['-p', STDIN_HINT, '-o', 'stream-json', '--approval-mode', 'plan', '--skip-trust'],
               'apply': ['-p', STDIN_HINT, '-o', 'stream-json', '--approval-mode', 'yolo', '--skip-trust']},
}


def find_git():
    found = shutil.which('git')
    if found: return found
    fallback = Path(os.environ.get('LOCALAPPDATA', '')) / 'Programs/Git/cmd/git.exe'
    if fallback.exists(): return str(fallback)
    sys.exit('git executable not found')


GIT = find_git()


def git(repo, *args, check=True):
    p = subprocess.run([GIT, '-C', str(repo), *args], text=True, capture_output=True, encoding='utf-8', errors='replace')
    if check and p.returncode: raise RuntimeError(f'git {" ".join(args)}\n{p.stderr[-2000:]}')
    return p.stdout.strip()


def kill_tree(proc):
    if proc.poll() is not None: return
    if WIN: subprocess.run(['taskkill', '/F', '/T', '/PID', str(proc.pid)], capture_output=True)
    else: proc.kill()


# ---------------------------------------------------------------- output parsers

def _num(v):
    return v if isinstance(v, (int, float)) else 0


class Parser:
    """Turns an agent's JSON event stream into text, activity and token counts on a call record."""

    def __init__(self, call):
        self.call = call
        self.parts = []
        self.usage = {}

    def activity(self, text):
        text = ' '.join(str(text).split())
        if text:
            self.call['activity'].append({'t': time.time(), 'text': text[:220]})
            del self.call['activity'][:-40]

    def finish(self, raw_stdout, stderr):
        c = self.call
        if not c['text']: c['text'] = '\n\n'.join(p for p in self.parts if p).strip()
        if not c['text']:
            lines = [l for l in raw_stdout.splitlines() if not l.lstrip().startswith('{')]
            c['text'] = '\n'.join(lines).strip()
        if not c['text'] and c['exit_code']:
            c['error'] = (stderr.strip().splitlines() or ['no output'])[-1][:500]
            m = re.search(r'(\w*Error[^\n]{0,300})', stderr)
            if m: c['error'] = m.group(1)


class ClaudeParser(Parser):
    def feed(self, ev):
        c, t = self.call, ev.get('type')
        if t == 'system' and ev.get('subtype') == 'init':
            c['model'] = ev.get('model') or c['model']
        elif t == 'assistant':
            msg = ev.get('message') or {}
            c['model'] = msg.get('model') or c['model']
            if msg.get('usage'): self.usage[msg.get('id')] = msg['usage']
            u = list(self.usage.values())
            c['tokens'] = {'in': sum(_num(x.get('input_tokens')) + _num(x.get('cache_read_input_tokens')) + _num(x.get('cache_creation_input_tokens')) for x in u),
                           'cached': sum(_num(x.get('cache_read_input_tokens')) for x in u),
                           'out': sum(_num(x.get('output_tokens')) for x in u)}
            for block in msg.get('content') or []:
                if block.get('type') == 'text' and block.get('text'):
                    self.parts.append(block['text'])
                    self.activity('💬 ' + block['text'][:160])
                elif block.get('type') == 'tool_use':
                    inp = block.get('input') or {}
                    target = inp.get('file_path') or inp.get('path') or inp.get('pattern') or inp.get('command') or inp.get('description') or ''
                    self.activity(f"🔧 {block.get('name')} {target}")
        elif t == 'result':
            c['text'] = (ev.get('result') or '').strip() or c['text']
            c['cost'] = ev.get('total_cost_usd') or c['cost']
            c['turns'] = ev.get('num_turns')
            models = ev.get('modelUsage') or {}
            if models:
                c['tokens'] = {'in': sum(_num(m.get('inputTokens')) + _num(m.get('cacheReadInputTokens')) + _num(m.get('cacheCreationInputTokens')) for m in models.values()),
                               'cached': sum(_num(m.get('cacheReadInputTokens')) for m in models.values()),
                               'out': sum(_num(m.get('outputTokens')) for m in models.values())}
            if ev.get('is_error'): c['error'] = c['text'][:500] or ev.get('subtype')


class CodexParser(Parser):
    def feed(self, ev):
        c, t = self.call, ev.get('type')
        item = ev.get('item') or {}
        kind = item.get('type')
        if t == 'item.completed' and kind == 'agent_message':
            self.parts = [item.get('text', '')]  # the last agent message is the answer
            self.activity('💬 ' + item.get('text', '')[:160])
        elif t == 'item.started' and kind == 'command_execution':
            self.activity('🔧 ' + str(item.get('command', '')))
        elif t == 'item.completed' and kind == 'reasoning':
            self.activity('🧠 ' + item.get('text', '')[:160])
        elif t == 'item.completed' and kind == 'file_change':
            self.activity('✏️ ' + ', '.join(ch.get('path', '') for ch in item.get('changes') or []))
        elif t == 'turn.completed':
            u = ev.get('usage') or {}
            tok = c['tokens']
            tok['in'] += _num(u.get('input_tokens'))
            tok['cached'] += _num(u.get('cached_input_tokens'))
            tok['out'] += _num(u.get('output_tokens')) + _num(u.get('reasoning_output_tokens'))
        elif t in ('turn.failed', 'error'):
            c['error'] = str((ev.get('error') or {}).get('message') or ev.get('message') or ev)[:500]


class GeminiParser(Parser):
    def feed(self, ev):
        c, t = self.call, ev.get('type')
        if t == 'init':
            c['model'] = ev.get('model') or c['model']
        elif t == 'message' and ev.get('role') == 'assistant':
            if ev.get('delta') and self.parts: self.parts[-1] += ev.get('content', '')
            else: self.parts.append(ev.get('content', ''))
            self.activity('💬 ' + self.parts[-1][-160:])
        elif t == 'tool_use':
            params = ev.get('parameters') or {}
            self.activity(f"🔧 {ev.get('tool_name')} {params.get('file_path') or params.get('path') or params.get('command') or ''}")
        elif t == 'result':
            s = ev.get('stats') or {}
            if 'input_tokens' in s or 'total_tokens' in s:
                c['tokens'] = {'in': _num(s.get('input_tokens')), 'cached': _num(s.get('cached')), 'out': _num(s.get('output_tokens'))}
            if ev.get('status') == 'error': c['error'] = str(ev.get('error'))[:500]
        elif t == 'error':
            c['error'] = str(ev.get('message') or ev)[:500]
        elif 'response' in ev:  # plain --output-format json
            c['text'] = ev.get('response') or ''
            models = (ev.get('stats') or {}).get('models') or {}
            toks = [m.get('tokens') or {} for m in models.values()]
            c['tokens'] = {'in': sum(_num(x.get('prompt')) for x in toks), 'cached': sum(_num(x.get('cached')) for x in toks),
                           'out': sum(_num(x.get('candidates')) + _num(x.get('thoughts')) for x in toks)}


PARSERS = {'claude': ClaudeParser, 'codex': CodexParser, 'gemini': GeminiParser}


# ---------------------------------------------------------------- shared state

class Council:
    def __init__(self, args, agents):
        self.args = args
        self.lock = threading.RLock()
        self.procs = {}
        self.cancelled = False
        self.state = {
            'id': None, 'task': args.task, 'repo': '', 'base': '', 'output': '', 'demo': args.demo,
            'started': time.time(), 'finished': None, 'phase': 'setup', 'round': 0,
            'rounds': args.rounds, 'apply': args.apply, 'ui_url': None,
            'agents': {a: {'status': 'idle', 'enabled': True, 'note': '', 'model': ''} for a in agents},
            'calls': [], 'log': [], 'branches': {},
        }

    def snapshot(self):
        with self.lock:
            return json.loads(json.dumps(self.state, ensure_ascii=False))

    def log(self, msg, level='info'):
        with self.lock:
            self.state['log'].append({'t': time.time(), 'level': level, 'msg': msg})
            del self.state['log'][:-200]
        TERM.log(msg, level)

    def enabled(self):
        return [a for a, s in self.state['agents'].items() if s['enabled']]

    # one agent invocation -------------------------------------------------
    def run_call(self, agent, phase, rnd, prompt, cwd):
        call = {'id': None, 'agent': agent, 'phase': phase, 'round': rnd,
                'status': 'running', 'started': time.time(), 'ended': None, 'exit_code': None,
                'text': '', 'error': '', 'activity': [], 'model': '', 'turns': None,
                'tokens': {'in': 0, 'cached': 0, 'out': 0}, 'cost': 0.0}
        with self.lock:
            call['id'] = len(self.state['calls'])
            self.state['calls'].append(call)
            self.state['agents'][agent]['status'] = 'running'
        parser = PARSERS[agent](call)
        if self.cancelled:
            pass
        elif self.args.demo:
            demo_call(self, call, parser)
        else:
            self._exec(agent, phase, prompt, cwd, call, parser)
        with self.lock:
            call['ended'] = time.time()
            failed = (call['exit_code'] not in (0, None)) or not call['text']
            call['status'] = 'cancelled' if self.cancelled else 'failed' if failed else 'done'
            st = self.state['agents'][agent]
            st['status'] = call['status']
            st['model'] = call['model'] or st['model']
        tok = call['tokens']
        self.log(f"{agent} {'implementation' if phase == 'apply' else f'round {rnd}'} {call['status']} in {fmt_dur(call['ended'] - call['started'])} "
                 f"(in {fmt_n(tok['in'])}, out {fmt_n(tok['out'])}{', $%.3f' % call['cost'] if call['cost'] else ''})"
                 + (f" — {call['error']}" if call['status'] == 'failed' and call['error'] else ''),
                 'ok' if call['status'] == 'done' else 'error')
        return call

    def _exec(self, agent, phase, prompt, cwd, call, parser):
        spec = AGENTS[agent]
        cmd = [shutil.which(spec['exe']), *spec[phase]]
        env = {**os.environ, 'GEMINI_CLI_TRUST_WORKSPACE': 'true'}
        proc = subprocess.Popen(cmd, cwd=cwd, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                stderr=subprocess.PIPE, text=True, encoding='utf-8', errors='replace')
        self.procs[call['id']] = proc
        err_chunks, raw = [], []
        threading.Thread(target=lambda: err_chunks.append(proc.stderr.read()), daemon=True).start()
        timer = threading.Timer(self.args.timeout, lambda: (call.__setitem__('error', f'timeout after {self.args.timeout}s'), kill_tree(proc)))
        timer.start()
        try:
            proc.stdin.write(prompt)
            proc.stdin.close()
        except OSError:
            pass
        for line in proc.stdout:
            raw.append(line)
            try:
                ev = json.loads(line)
            except ValueError:
                continue
            if isinstance(ev, dict):
                with self.lock: parser.feed(ev)
        call['exit_code'] = proc.wait()
        timer.cancel()
        self.procs.pop(call['id'], None)
        time.sleep(0.05)
        with self.lock: parser.finish(''.join(raw), ''.join(err_chunks))
        if call['error'].startswith('timeout'): call['exit_code'] = call['exit_code'] or -1

    def cancel(self):
        self.cancelled = True
        for p in list(self.procs.values()): kill_tree(p)


# ---------------------------------------------------------------- demo mode

LOREM = ['Read src/pages/Jobs.tsx', 'Grep "useQuery" src/', 'Read server/routes/jobs.ts', 'Bash npm test -- jobs',
         'Read supabase/migrations/', 'Glob src/**/*.tsx', 'Read src/lib/api.ts']


def demo_call(council, call, parser):
    steps = random.randint(5, 10)
    call['model'] = {'claude': 'claude-opus-5-5', 'codex': 'gpt-5-codex', 'gemini': 'gemini-3-pro'}[call['agent']]
    for i in range(steps):
        if council.cancelled: break
        time.sleep(random.uniform(0.4, 1.4))
        with council.lock:
            parser.activity('🔧 ' + random.choice(LOREM))
            call['tokens']['in'] += random.randint(3000, 12000)
            call['tokens']['cached'] += random.randint(1000, 6000)
            call['tokens']['out'] += random.randint(80, 600)
            if call['agent'] == 'claude': call['cost'] += random.uniform(0.01, 0.05)
    if call['agent'] == 'gemini' and call['round'] == 1 and random.random() < 0.3:
        call['exit_code'], call['error'] = 1, 'IneligibleTierError: demo failure'
        return
    call['exit_code'] = 0
    call['text'] = (f"## {call['agent']} — round {call['round']}\n\n"
                    "**Findings**\n- `src/pages/Jobs.tsx` loads every row at once.\n- The API has no `limit`/`offset`.\n\n"
                    "**Proposal**\n1. Add cursor pagination in `server/routes/jobs.ts`.\n2. Use `useInfiniteQuery` on the client.\n\n"
                    "```ts\nconst PAGE_SIZE = 20\n```\n\nRisk: existing filters must keep working.")


# ---------------------------------------------------------------- terminal dashboard

def fmt_n(n):
    return f'{n / 1e6:.2f}M' if n >= 1e6 else f'{n / 1e3:.1f}k' if n >= 1e3 else str(int(n))


def fmt_dur(s):
    s = int(s)
    return f'{s // 60:02d}:{s % 60:02d}'


class Terminal:
    SPIN = '⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'
    ICON = {'idle': ('·', 245), 'running': (None, 220), 'done': ('✓', 42), 'failed': ('✗', 203),
            'cancelled': ('■', 245), 'skipped': ('–', 245)}

    def __init__(self):
        self.council = None
        self.url = None
        self.lines = 0
        self.lock = threading.Lock()
        self.tty = sys.stdout.isatty()
        self.frame = 0
        if WIN: os.system('')  # enables ANSI escape handling in the Windows console

    def c(self, code, s):
        return f'\033[38;5;{code}m{s}\033[0m' if self.tty else s

    def log(self, msg, level='info'):
        color = {'ok': 42, 'error': 203, 'warn': 220}.get(level, 245)
        with self.lock:
            self._clear()
            print(self.c(color, f"[{time.strftime('%H:%M:%S')}] ") + msg, flush=True)
            self._draw()

    def _clear(self):
        if self.tty and self.lines:
            sys.stdout.write(f'\033[{self.lines}F\033[J')
            self.lines = 0

    def _draw(self):
        if not self.tty: return
        if not self.council:
            if self.url:
                sys.stdout.write(self.c(213, '◆ AI COUNCIL') + '  waiting for a task → ' + self.c(75, self.url) + '\n')
                self.lines = 1
            return
        s = self.council.snapshot()
        width = min(shutil.get_terminal_size((100, 20)).columns, 140) - 1
        self.frame += 1
        latest = {}
        for call in s['calls']: latest[call['agent']] = call
        tin = sum(c['tokens']['in'] for c in s['calls'])
        tout = sum(c['tokens']['out'] for c in s['calls'])
        cost = sum(c['cost'] for c in s['calls'])
        phase = {'discuss': f"round {s['round']}/{s['rounds']}", 'apply': 'implementing'}.get(s['phase'], s['phase'])
        rows = [self.c(213, '◆ AI COUNCIL') + f'  {phase}  ' + self.c(245, fmt_dur((s['finished'] or time.time()) - s['started']))
                + ('  ' + self.c(220, 'DEMO') if s['demo'] else ''),
                self.c(240, '─' * width)]
        for name, ag in s['agents'].items():
            call = latest.get(name)
            status = ag['status'] if ag['enabled'] or ag['status'] == 'failed' else 'skipped'
            icon, col = self.ICON.get(status, ('?', 245))
            icon = icon or self.SPIN[self.frame % len(self.SPIN)]
            dur = fmt_dur((call['ended'] or time.time()) - call['started']) if call else '--:--'
            tok = call['tokens'] if call else {'in': 0, 'out': 0}
            cost_s = f"${call['cost']:.3f}" if call and call['cost'] else ''
            head = f" {icon} {name:<7} {status:<9} {dur}  in {fmt_n(tok['in']):>7}  out {fmt_n(tok['out']):>6}  {cost_s:<7} "
            act = (call['error'] if call and call['status'] == 'failed' else (call['activity'][-1]['text'] if call and call['activity'] else ag['note']))
            act = act[:max(0, width - len(head) - 2)]
            rows.append(self.c(AGENTS[name]['color'], head[:3]) + self.c(col, head[3:]) + self.c(245, act))
        rows.append(self.c(240, '─' * width))
        rows.append(f" total  in {self.c(255, fmt_n(tin))}  out {self.c(255, fmt_n(tout))}  cost {self.c(255, f'${cost:.3f}')}"
                    + (f"   dashboard {self.c(75, self.url)}" if self.url else '')
                    + (self.c(42, '   ready for the next task') if s['finished'] and self.url else ''))
        sys.stdout.write('\n'.join(rows) + '\n')
        sys.stdout.flush()
        self.lines = len(rows)

    def refresh(self):
        with self.lock:
            self._clear()
            self._draw()

    def loop(self, stop):
        while not stop.wait(0.25):
            self.refresh()


TERM = Terminal()


# ---------------------------------------------------------------- web dashboard

class App:
    """Holds every council run of this process and starts new ones from the dashboard."""

    def __init__(self, args, repo, interactive):
        self.args, self.repo, self.interactive = args, repo, interactive
        self.runs = []
        self.lock = threading.Lock()
        self.token = secrets.token_urlsafe(24)
        self.url = None
        self.available = [a for a in AGENTS if args.demo or shutil.which(AGENTS[a]['exe'])]

    def busy(self):
        return any(r.state['finished'] is None for r in self.runs)

    def add(self, council):
        council.state['id'] = len(self.runs) + 1
        council.state['ui_url'] = self.url
        self.runs.append(council)
        TERM.council = council

    def start(self, opts):
        with self.lock:
            if not self.interactive: raise ValueError('Started with --task; restart without it to queue tasks here')
            if self.busy(): raise ValueError('A council is already running — stop it first')
            task = str(opts.get('task') or '').strip()
            if not task: raise ValueError('Write a task first')
            agents = [a for a in AGENTS if a in (opts.get('agents') or []) and a in self.available]
            if not agents: raise ValueError('Pick at least one installed agent')
            try:
                rounds = int(opts.get('rounds') or 2)
            except (TypeError, ValueError):
                raise ValueError('Rounds must be a number')
            if not 1 <= rounds <= 6: raise ValueError('Rounds must be 1..6')
            run_args = argparse.Namespace(**{**vars(self.args), 'task': task, 'rounds': rounds,
                                             'apply': bool(opts.get('apply')), 'demo': self.args.demo or bool(opts.get('demo'))})
            council = Council(run_args, agents)
            self.add(council)
        threading.Thread(target=execute, args=(council, self.repo), daemon=True).start()
        return council

    def cancel(self):
        for r in self.runs:
            if r.state['finished'] is None: r.cancel()

    def state(self, run_id=None):
        run = next((r for r in self.runs if r.state['id'] == run_id), self.runs[-1] if self.runs else None)
        runs = []
        for r in reversed(self.runs):
            with r.lock:
                s = r.state
                runs.append({'id': s['id'], 'task': s['task'], 'phase': s['phase'], 'started': s['started'],
                             'finished': s['finished'], 'demo': s['demo'], 'cost': sum(c['cost'] for c in s['calls']),
                             'tokens': sum(c['tokens']['in'] + c['tokens']['out'] for c in s['calls'])})
        return {'server': {'interactive': self.interactive, 'busy': self.busy(), 'available': self.available,
                           'agents': list(AGENTS), 'repo': str(self.repo), 'demo': self.args.demo,
                           'defaults': {'rounds': self.args.rounds, 'apply': self.args.apply,
                                        'agents': [a for a in self.args.agents.split(',') if a in self.available]},
                           'runs': runs},
                'run': run.snapshot() if run else None}


def start_ui(app, port):
    class Handler(BaseHTTPRequestHandler):
        def _local(self):
            # Blocks DNS rebinding: only answer requests addressed to the loopback host.
            p = self.server.server_address[1]
            return self.headers.get('Host') in (f'127.0.0.1:{p}', f'localhost:{p}')

        def _send(self, code, body, ctype='application/json'):
            if isinstance(body, (dict, list)): body = json.dumps(body, ensure_ascii=False)
            if isinstance(body, str): body = body.encode('utf-8')
            self.send_response(code)
            self.send_header('Content-Type', ctype)
            self.send_header('Cache-Control', 'no-store')
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            if not self._local(): return self._send(403, {'error': 'forbidden'})
            url = urlparse(self.path)
            if url.path == '/api/state':
                run = parse_qs(url.query).get('run', [''])[0]
                return self._send(200, app.state(int(run) if run.isdigit() else None))
            if url.path in ('/', '/index.html'):
                html = UI_FILE.read_text(encoding='utf-8').replace(
                    '</head>', f'<script>window.__COUNCIL_TOKEN__={json.dumps(app.token)};</script>\n</head>', 1)
                return self._send(200, html, 'text/html; charset=utf-8')
            self._send(404, {'error': 'not found'})

        def do_POST(self):
            # The token only exists in the served page, so other websites cannot start agents.
            if not self._local() or self.headers.get('X-Council-Token') != app.token:
                return self._send(403, {'error': 'forbidden'})
            try:
                body = json.loads(self.rfile.read(int(self.headers.get('Content-Length') or 0)) or b'{}')
                if self.path == '/api/start':
                    return self._send(200, {'id': app.start(body).state['id']})
                if self.path == '/api/cancel':
                    app.cancel()
                    return self._send(200, {'ok': True})
                self._send(404, {'error': 'not found'})
            except ValueError as exc:
                self._send(400, {'error': str(exc)})

        def log_message(self, *a): pass

    for p in range(port, port + 20):
        try:
            server = ThreadingHTTPServer(('127.0.0.1', p), Handler)
            break
        except OSError:
            continue
    else:
        return None
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return f'http://127.0.0.1:{server.server_address[1]}'


def write_reports(council, output):
    s = council.snapshot()
    (output / 'state.json').write_text(json.dumps(s, ensure_ascii=False, indent=2), encoding='utf-8')
    if UI_FILE.exists():
        data = json.dumps(s, ensure_ascii=False).replace('</', '<\\/')
        html = UI_FILE.read_text(encoding='utf-8').replace('</head>', f'<script>window.__COUNCIL_STATE__={data};</script>\n</head>', 1)
        (output / 'report.html').write_text(html, encoding='utf-8')
    lines = ['# AI Council Results', '', f"Task: {s['task']}", '', f"Base commit: `{s['base']}`", '']
    for call in s['calls']:
        tok = call['tokens']
        lines += [f"## {call['phase']} {call['round']} — {call['agent']} ({call['status']}, in {tok['in']}, out {tok['out']}, ${call['cost']:.3f})",
                  '', call['text'] or call['error'] or '(no output)', '']
    if s['branches']:
        lines += ['## Branches', '']
        for a, b in s['branches'].items():
            lines += [f"### {a}: `{b['branch']}`", f"`{b['path']}`", '```', b['diffstat'] or '(no committed changes)', '```', '']
        lines += ['Review each branch and run tests before merging. Nothing was pushed or merged.']
    (output / 'REPORT.md').write_text('\n'.join(lines), encoding='utf-8')


# ---------------------------------------------------------------- prompts

def discuss_prompt(agent, task, rnd, rounds, previous):
    others = '\n\n'.join(f"--- {c['agent']} (round {c['round']}) ---\n{c['text'][:7000]}" for c in previous) or 'None yet.'
    stage = ('This is the first round: analyse the repository and propose an approach independently.' if rnd == 1 else
             'This is the final round: converge on one concrete implementation plan, noting what you still disagree with.' if rnd == rounds else
             'Respond to the other members: agree, challenge unsupported claims, and refine the plan.')
    return (f'You are {agent}, one of the members of a software engineering council (Claude, Codex, Gemini) working in parallel.\n'
            f'Task: {task}\n\nRound {rnd} of {rounds}. {stage}\n'
            'Inspect the repository locally. Do NOT modify any files and do not run destructive commands. '
            'Cite file paths, name risks, and keep the answer focused (findings, rebuttals, proposed steps).\n\n'
            f'Previous round from the council:\n{others}\n')


def apply_prompt(task, previous):
    debate = '\n\n'.join(f"--- {c['agent']} ---\n{c['text'][:6000]}" for c in previous)
    return (f'Implement this task in the current repository: {task}\n'
            'Follow the plan the council converged on below. Make safe, focused changes and run relevant tests if possible. '
            'Do not push, merge, delete unrelated files or read secrets. Your working tree is an isolated git worktree. '
            'Finish with a short summary of what you changed.\n\n' + debate)


# ---------------------------------------------------------------- main flow

def run_round(council, phase, rnd, make_prompt, worktrees):
    agents = council.enabled()
    with council.lock:
        council.state['phase'], council.state['round'] = phase, rnd
        for a in agents: council.state['agents'][a]['status'] = 'running'
    with ThreadPoolExecutor(max_workers=len(agents) or 1) as pool:
        futures = {a: pool.submit(council.run_call, a, phase, rnd, make_prompt(a), worktrees[a][0]) for a in agents}
        calls = {a: f.result() for a, f in futures.items()}
    for a, call in calls.items():
        if call['status'] == 'failed':
            with council.lock:
                council.state['agents'][a]['enabled'] = False
                council.state['agents'][a]['note'] = 'dropped after failure'
            council.log(f'{a} dropped from the council after failing', 'warn')
    return [c for c in calls.values() if c['status'] == 'done']


def execute(council, repo):
    """Runs one council from worktree setup to reports. Returns a process exit code."""
    args = council.args
    output = None
    code = 0
    worktrees = {}
    try:
        if git(repo, 'status', '--porcelain'):
            council.log('Uncommitted changes are NOT visible to the agents (worktrees start from HEAD).', 'warn')
        stamp = time.strftime('%Y%m%d-%H%M%S')
        output = repo.parent / f'{repo.name}-council-{stamp}'
        output.mkdir()
        base = git(repo, 'rev-parse', 'HEAD')
        with council.lock:
            council.state.update(repo=str(repo), base=base, output=str(output))
        council.log(f"Council #{council.state['id']} started: {', '.join(council.enabled())} · "
                    f"{args.rounds} round(s){' + apply' if args.apply else ''} — {args.task[:80]}")
        council.log(f'Output: {output}')

        for a in council.enabled():
            branch = f'council/{stamp}/{a}'
            git(repo, 'worktree', 'add', '-q', '-b', branch, str(output / a), base)
            worktrees[a] = (output / a, branch)

        previous = []
        for rnd in range(1, args.rounds + 1):
            if council.cancelled or not council.enabled(): break
            council.log(f'Round {rnd}/{args.rounds}: {len(council.enabled())} agents in parallel')
            done = run_round(council, 'discuss', rnd,
                             lambda a: discuss_prompt(a, args.task, rnd, args.rounds, previous), worktrees)
            previous = done or previous
            write_reports(council, output)
            for a in council.enabled():
                path = worktrees[a][0]
                if git(path, 'status', '--porcelain'):
                    council.log(f'{a} modified files during discussion; reverting its worktree', 'warn')
                    git(path, 'reset', '-q', '--hard', base)
                    git(path, 'clean', '-qfd')

        if args.apply and previous and council.enabled() and not council.cancelled:
            council.log('Implementation: every agent works on its own branch in parallel')
            run_round(council, 'apply', 0, lambda a: apply_prompt(args.task, previous), worktrees)
            for a, (path, branch) in worktrees.items():
                if git(path, 'status', '--porcelain'):
                    git(path, 'add', '-A')
                    git(path, '-c', 'user.name=AI Council', '-c', 'user.email=ai-council@localhost', 'commit', '-q', '-m', f'council: {a} implementation')
        for a, (path, branch) in worktrees.items():
            council.state['branches'][a] = {'branch': branch, 'path': str(path),
                                            'diffstat': git(path, 'diff', '--stat', base, 'HEAD', check=False)}
        council.state['phase'] = 'cancelled' if council.cancelled else 'done'
        if council.cancelled: code = 130
    except KeyboardInterrupt:
        council.cancel()
        council.state['phase'] = 'cancelled'
        council.log('Cancelled by user, agent processes killed', 'warn')
        code = 130
    except (RuntimeError, OSError) as exc:
        council.state['phase'] = 'error'
        council.log(f'ERROR: {exc}', 'error')
        code = 1
    finally:
        council.state['finished'] = time.time()
        if output: write_reports(council, output)
    if output:
        council.log(f"Council #{council.state['id']} {council.state['phase']}. Report: {output / 'report.html'}",
                    'ok' if code == 0 else 'warn')
    return code


def main():
    if hasattr(sys.stdout, 'reconfigure'): sys.stdout.reconfigure(encoding='utf-8', errors='replace')
    ap = argparse.ArgumentParser(description='Parallel coding council: Claude, Codex, Gemini. '
                                             'Without --task it starts the dashboard where you type tasks.')
    ap.add_argument('--task', help='run a single task from the terminal and exit')
    ap.add_argument('--repo', default='.')
    ap.add_argument('--rounds', type=int, default=2)
    ap.add_argument('--agents', default=','.join(AGENTS), help='comma separated subset of: ' + ', '.join(AGENTS))
    ap.add_argument('--timeout', type=int, default=900, help='seconds per agent call')
    ap.add_argument('--apply', action='store_true', help='after the debate, each agent implements the task on its own branch')
    ap.add_argument('--port', type=int, default=8765)
    ap.add_argument('--no-ui', action='store_true', help='with --task: do not start the browser dashboard')
    ap.add_argument('--no-browser', action='store_true', help='start the dashboard but do not open it')
    ap.add_argument('--demo', action='store_true', help='simulate agents (no CLI calls, no tokens) to preview the UI')
    args = ap.parse_args()
    if not 1 <= args.rounds <= 6: ap.error('rounds must be 1..6')
    agents = [a.strip() for a in args.agents.split(',') if a.strip()]
    unknown = [a for a in agents if a not in AGENTS]
    if unknown: ap.error('unknown agents: ' + ', '.join(unknown))

    repo = Path(git(Path(args.repo), 'rev-parse', '--show-toplevel')).resolve()
    interactive = args.task is None
    app = App(args, repo, interactive)
    if interactive or not args.no_ui:
        app.url = start_ui(app, args.port)
        if interactive and not app.url: sys.exit(f'Could not open a port near {args.port}')
        TERM.url = app.url
        if app.url and not args.no_browser: webbrowser.open(app.url)
    stop = threading.Event()
    threading.Thread(target=TERM.loop, args=(stop,), daemon=True).start()

    if interactive:
        TERM.log(f"Dashboard: {app.url} — type tasks there. Agents found: {', '.join(app.available) or 'none'}. Ctrl+C to quit.", 'ok')
        try:
            while not stop.wait(0.5):
                pass
        except KeyboardInterrupt:
            if app.busy():
                app.cancel()
                TERM.log('Stopping the running council…', 'warn')
                for _ in range(40):
                    if not app.busy(): break
                    stop.wait(0.25)
        stop.set()
        TERM.refresh()
        return

    council = Council(args, agents)
    app.add(council)
    if not args.demo:
        for a in agents:
            if a not in app.available:
                council.state['agents'][a].update(enabled=False, status='skipped', note='CLI not installed')
                council.log(f'{a}: `{AGENTS[a]["exe"]}` not found on PATH, skipping', 'warn')
    if not council.enabled(): sys.exit('No agent CLIs available.')
    code = execute(council, repo)
    stop.set()
    TERM.refresh()
    print(f"Worktrees kept in {council.state['output']}  (remove with: git worktree remove <path>)")
    if app.url and code == 0 and sys.stdin.isatty():
        try:
            input(f'Dashboard still live at {app.url} — press Enter to exit. ')
        except (KeyboardInterrupt, EOFError):
            pass
    sys.exit(code)


if __name__ == '__main__':
    main()
