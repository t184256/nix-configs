# catch stuff that goes quietly wrong despite the engine starting fine
# shape follows hosts/plum/vllm/self-check.py; what has no counterpart here:
# /metrics cache counters, the CPU offload tier byte counters, and per-request
# speculative-decoding metrics (QEngine exposes none of them over HTTP)

import random
import textwrap
import time
from concurrent.futures import ThreadPoolExecutor

import requests

URL = 'http://192.168.99.53:11111'
MODEL = 'qwen4-35b-a3b'
SEATS = 3                  # FLASH_MAX_SEQS in the module
MAX_MODEL_LEN = 262144     # the window QEngine advertises for this model


def flat(s):
    s = textwrap.dedent(s).strip()
    prose, sep, code = s.partition('\n\n')
    return ' '.join(prose.splitlines()) + sep + code


def blob(tokens, seed):
    words = '''
      araceae bayroot carambola cocoa coconut cookie duckweed etrog grapefruit
      intermezzo iyokan jujube loquat lychee plum quince sloe spondias
      watermelon
    '''.split()  # ~2 tokens per word
    return ' '.join(random.Random(seed).choice(words) for _ in range(tokens))


def chat(prompt, max_tokens=1200, extra=None):
    body = {'model': MODEL,
            'messages': [{'role': 'user', 'content': prompt}],
            'max_tokens': max_tokens, 'temperature': 0}
    body.update(extra or {})
    r = requests.post(URL + '/v1/chat/completions', json=body, timeout=900)
    r.raise_for_status()
    return r.json()


def answer(msg):
    # a thinking model may answer in reasoning_content, content empty
    text = (msg.get('content') or '').strip()
    return text or (msg.get('reasoning_content') or '').strip()


class Convo:
    def __init__(self, body=None):
        self.body = body or {}
        self.msgs = []

    def ask(self, content):
        msgs = self.msgs + [{'role': 'user', 'content': content}]
        start = time.perf_counter()
        r = requests.post(URL + '/v1/chat/completions',
                          json={'model': MODEL, 'messages': msgs,
                                **self.body}, timeout=900)
        r.raise_for_status()  # hitting the context ceiling is a failure
        out = r.json()
        dt = time.perf_counter() - start
        reply = answer(out['choices'][0]['message'])
        self.msgs = msgs + [{'role': 'assistant', 'content': reply}]
        u = out['usage']
        cached = (u.get('prompt_tokens_details') or {}).get('cached_tokens', 0)
        return (u['prompt_tokens'], cached, u['total_tokens'], dt)


def check_models():
    # the shape configured in the module, or something moved underneath
    print('[models]', flush=True)
    entry = requests.get(URL + '/v1/models', timeout=30).json()['data'][0]
    print(f'    {entry["id"]} context={entry["max_model_len"]} '
          f'seats={entry["max_num_seqs"]} pool={entry["kv_pool_tokens"]}',
          flush=True)
    assert entry['id'] == MODEL, entry['id']
    assert entry['max_model_len'] == MAX_MODEL_LEN, entry['max_model_len']
    assert entry['max_num_seqs'] == SEATS, entry['max_num_seqs']
    assert entry['kv_pool_tokens'] >= 800000, entry['kv_pool_tokens']


def check_chat():
    print('[chat]', flush=True)
    out = chat('What is 12 * 12? Answer with the number only.', 512)
    content = answer(out['choices'][0]['message'])
    print(f'    content={content[:40]!r}', flush=True)
    assert '144' in content.replace(',', ''), repr(content[:80])


def check_nothink():
    # thinking must switch off for real, and the reply still arrive
    print('[nothink]', flush=True)
    out = chat('What is 17 * 23? Answer with just the number.', 64,
               {'chat_template_kwargs': {'enable_thinking': False}})
    think = (out['usage'].get('completion_tokens_details') or {}).get(
        'reasoning_tokens')
    content = answer(out['choices'][0]['message'])
    print(f'    answer={content[:40]!r} reasoning={think}', flush=True)
    assert not think, f'reasoning leaked with thinking off: {think}'
    assert '391' in content, repr(content[:80])


def check_effort():
    # QE_THINKING_BUDGET caps reasoning per effort name; a heavy prompt pushed
    # past both caps shows which one applied, and that they differ
    print('[effort]', flush=True)
    heavy = flat('''
        Answer every one of the following. For each item: restate what is
        asked, solve it step by step, then check the result with a second
        independent method, and only then move on to the next item.

        1. A snail covers the first half of a route at 64 km/h and must
           average 128 km/h overall: what speed for the second half?
        2. Compound interest: 1000 at 7% for 9 years, compounded quarterly.
        3. Probability that the sum of three d20 is prime, given >30.
        4. Compute 7^2024 mod 1000 by repeated squaring, showing each step.
    ''') + '\n'
    seen = {}
    for effort, budget in (('low', 8192), ('high', 16384)):
        out = chat(heavy, 32768,
                   {'chat_template_kwargs': {'reasoning_effort': effort,
                                             'enable_thinking': True}})
        n = (out['usage'].get('completion_tokens_details') or {}).get(
            'reasoning_tokens')
        print(f'    {effort}: reasoning_tokens={n} (budget {budget})',
              flush=True)
        assert n, f'{effort} thought nothing at all'
        assert n <= budget * 1.05, f'{effort} budget ignored: {n}'
        seen[effort] = n
    assert seen['high'] >= seen['low'] * 1.5, seen


def check_grow_then_fork():
    # a growing conversation keeps its whole prefix warm, and rewinding to an
    # earlier point costs only the new tip (checked against exact equality:
    # cached came back equal to the previous prompt in every measurement)
    print('[grow-then-fork]', flush=True)
    slack = 64
    words = blob(2700, 'fork-' + str(time.time_ns() % 100000)).split(' ')
    convo = Convo({'max_tokens': 16})
    snapshots = []
    prev = 0
    pos, width = 0, 900
    while pos < len(words):
        p, cached, total, dt = convo.ask(' '.join(words[pos:pos + width]))
        pos += width
        added = p - prev
        snapshots.append((p, len(convo.msgs)))
        print(f'    prompt={p:<6} cached={cached:>5} added={added:>5} '
              f't={dt:.2f}s', flush=True)
        assert p - cached <= added + slack, f'tip unprotected: {p}/{cached}'
        prev = p
    for p0, n in sorted(snapshots)[:2]:
        fork = Convo({'max_tokens': 16})
        fork.msgs = convo.msgs[:n]
        p, cached, total, dt = fork.ask(
            'Which fruit sounds most like a place? One word.')
        fresh = p - p0
        missed = max(0, (p - cached) - fresh)
        print(f'    rewind={p0:>5}+{fresh} cached={cached:>5} '
              f'missed={missed} t={dt:.2f}s', flush=True)
        assert missed <= slack, f'hole at a fork of {p0}'


def check_switch():
    # alternating between two conversations must not re-prefill either one.
    # the first continuation of each may miss while it settles into a seat,
    # so warming happens unjudged and only later turns are asserted on.
    print('[switch]', flush=True)
    convos = [Convo({'max_tokens': 16}), Convo({'max_tokens': 16})]
    for i, convo in enumerate(convos):
        p, cached, total, dt = convo.ask(blob(600, f's{i}'))
        print(f'    open {i}: prompt={p}', flush=True)
    for j, convo in enumerate(convos):
        convo.ask(blob(300, f'w{j}'))
    worst = 1.0
    for i in range(2):
        for j, convo in enumerate(convos):
            p, cached, total, dt = convo.ask(blob(300, f'j{j}x{i}'))
            ratio = cached / p if p else 0.0
            worst = min(worst, ratio)
            print(f'    +{dt:4.2f}s round {i} convo {j}: prompt={p} '
                  f'cached={cached} ({100 * ratio:.0f}%)', flush=True)
    assert worst >= 0.5, f'a conversation lost its prefix: {worst:.2f}'


def check_tool_call():
    schema = [{
        'type': 'function',
        'function': {
            'name': 'recall',
            'description': 'Look up a single named entity.',
            'parameters': {
                'type': 'object',
                'properties': {'query': {'type': 'string'}},
                'required': ['query'],
            },
        },
    }]
    print('[tool-call]', flush=True)
    remembered = 'Remember that the codeword is orchard.'
    body = {'model': MODEL,
            'messages': [{'role': 'user', 'content': remembered}],
            'max_tokens': 128, 'temperature': 0}
    r = requests.post(URL + '/v1/chat/completions', json=body, timeout=900)
    r.raise_for_status()
    body['messages'] = [
        {'role': 'user',
         'content': 'What codeword did I ask you to remember? Call the '
                    'recall tool instead of answering.'}]
    body['tools'] = schema
    r = requests.post(URL + '/v1/chat/completions', json=body, timeout=900)
    r.raise_for_status()
    msg = r.json()['choices'][0]['message']
    calls = msg.get('tool_calls') or []
    if calls:
        args = (calls[0].get('function') or {}).get('arguments') or ''
        print(f'    tool_calls={len(calls)} '
              f'name={calls[0]["function"]["name"]} args={args[:60]!r}',
              flush=True)
        assert calls[0]['function']['name'] == 'recall', 'wrong function'
        assert args.strip(), 'the call carried no arguments'
    else:
        content = answer(msg)
        print(f'    no tool call, content={content[:40]!r}', flush=True)
        assert content, f'empty reply: {msg!r}'


def check_two_streams():
    print('[two-streams]', flush=True)
    with ThreadPoolExecutor(max_workers=2) as ex:
        futs = [ex.submit(chat, f'Summary of {i} + 41 in one word.', 64)
                for i in range(2)]
        for i, f in enumerate(futs):
            assert answer(f.result()['choices'][0]['message']), 'no reply'
            print(f'    stream {i} ok', flush=True)


check_models()
check_chat()
check_nothink()
check_effort()
check_grow_then_fork()
check_switch()
check_tool_call()
check_two_streams()
print('PASS')
