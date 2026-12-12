# catch stuff that goes quietly wrong on the QEngine-served Inkling 2 Mini
# (health, chat, prefix reuse, advertised context), env vars not required.

import random
import textwrap

import requests

URL = 'http://192.168.99.53:11111'
MODEL = 'inkling-2-mini'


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
    r = requests.post(URL + '/v1/chat/completions', json=body, timeout=600)
    r.raise_for_status()
    return r.json()


def check_health():
    r = requests.get(URL + '/health', timeout=30)
    r.raise_for_status()
    assert r.json().get('status') == 'ok'
    print('[health] ok', flush=True)


def check_chat():
    out = chat('What is 12 * 12? Answer with the number only.', 512)
    msg = out['choices'][0]['message']
    content = (msg.get('content') or '').strip()
    print(f'[chat] content={content[:40]!r}', flush=True)
    assert content, f'empty answer: {out!r}'
    u = out['usage']
    assert u['prompt_tokens'] > 0 and u['completion_tokens'] > 0, f'{u}'
    assert u.get('total_tokens') == u['prompt_tokens'] + u['completion_tokens']
    print(f'    usage: in={u["prompt_tokens"]} out={u["completion_tokens"]}',
          flush=True)


def check_advertised_context():
    r = requests.get(URL + '/v1/models', timeout=30)
    r.raise_for_status()
    info = r.json()['data'][0]
    lim = info.get('max_model_len')
    print(f'[context] model={info.get("id")} max_model_len={lim} '
          f'max_num_seqs={info.get("max_num_seqs")}', flush=True)
    assert isinstance(lim, int) and lim >= 131072, f'{lim}'


def check_prefix_reuse():
    # a warm prompt should come back cached
    print('[prefix]', flush=True)
    text = blob(2000, 20261019) + '\n\nReply with the single word: ok'
    chat(text, 8)  # warm the cache
    out = chat(text, 8)
    u = out['usage']
    ptok = int(u['prompt_tokens'])
    cached = int((u.get('prompt_tokens_details') or {})
                 .get('cached_tokens', 0))
    ratio = cached / ptok if ptok else 0.0
    print(f'    prompt_tokens={ptok} cached_tokens={cached} '
          f'({100 * ratio:.0f}% reused)', flush=True)
    assert ratio >= 0.8, f'{cached}/{ptok} cached'


def check_tool_call():
    # a well-formed tool call must parse back to a call (or at least not 500)
    print('[tool-call]', flush=True)
    out = chat('Emit a tool call: name=recall, arguments={"q": "plum"}',
               512, {
                   'tools': [{
                       'type': 'function',
                       'function': {
                           'name': 'recall',
                           'description': 'Recall a value',
                           'parameters': {
                               'type': 'object',
                               'properties': {'q': {'type': 'string'}},
                               'required': ['q'],
                           },
                       },
                   }],
                   'tool_choice': 'auto',
               })
    msg = out['choices'][0]['message']
    calls = msg.get('tool_calls') or []
    if calls:
        fn = calls[0].get('function', {}).get('name')
        print(f'    tool_calls={len(calls)} name={fn}', flush=True)
        assert fn == 'recall', f'{calls}'
    else:
        # not every prompt yields a call; require no server error at least
        content = (msg.get('content') or '').strip()
        print(f'    no call (content={content[:40]!r})', flush=True)
        assert content, f'empty answer: {out!r}'


def check_two_streams():
    # two requests back to back; nothing must wedge or 500
    print('[two-streams]', flush=True)
    for i in range(2):
        out = chat(f'Summary of {i} + 41 in one word.', 64)
        msg = out['choices'][0]['message']
        assert (msg.get('content') or '').strip(), f'{out!r}'
        print(f'    stream {i} ok', flush=True)


check_health()
check_advertised_context()
check_chat()
check_prefix_reuse()
check_tool_call()
check_two_streams()
print('PASS')
