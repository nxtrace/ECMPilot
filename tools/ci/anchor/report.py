# SPDX-License-Identifier: GPL-3.0-only
"""Cross-check guest counters against both sides of each synthetic NAT."""
import json
from pathlib import Path
import re
from statistics import mean, median


def require(condition, message):
    if not condition:
        raise ValueError(message)


def rows(path):
    with path.open() as stream:
        for line in stream:
            yield line.split()


def packets(path):
    for t, direction, port, service, seq, ack, flags, size, payload in rows(path):
        yield int(t), direction, int(port), int(service), int(seq), int(flags), int(size), int(payload)


def path_evidence(directory, link, diagnostic=True):
    # A source NAT rewrites addresses/ports, not the initial TCP sequence number.
    public = {(service, seq): port
              for _, direction, port, service, seq, flags, _, _ in packets(directory/f'outside{link}.log')
              if direction == '>' and flags & 18 == 2}
    pins, seen, starts, checks = {}, set(), [], []
    keepalives = traffic = 0
    for t, direction, port, service, seq, flags, size, payload in packets(directory/f'inside{link}.log'):
        key = service, seq
        new = direction == '>' and flags & 18 == 2
        if new:
            if key in seen:
                continue
            seen.add(key)
        if service in (34125, 34127):
            traffic += size
            key = service, port
            if new:
                pins[key] = {'public': public.get((service, seq)), 'next': (seq + 1) % 2**32, 'up': False}
            pin = pins.get(key)
            if pin is None:
                continue
            if direction == '<' and flags & 18 == 18:
                pin['up'] = True
            if direction == '>' and payload:
                pin['next'] = (seq + payload) % 2**32
            if direction == '>' and flags == 16 and not payload and (seq + 1) % 2**32 == pin['next']:
                keepalives += 1
            if flags & 5:
                pins.pop(key)
        elif new and key in public:
            # Different anchor groups may bind the same local port.
            anchor = 34127 if service in (444, 447) else 34125
            pin = pins.get((anchor, port), {})
            active = pin.get('public') if pin.get('up') else None
            if service == 34126:
                checks.append((t, port, active, public[key]))
            else:
                starts.append((t, service, port, active, public[key]))

    require(keepalives > 0, 'Missing TCP keepalive')
    if not diagnostic:
        return starts, dict(keepalive_probes=keepalives, anchor_ip_bytes=traffic)
    cold = [row for row in starts if row[1] == 443 and row[2] >= 61000][:96]
    require(len(cold) == 96 and all(row[3] for row in cold), 'Discovery without matching live anchor')
    require(all((row[3] == row[4]) == (link == 0) for row in cold), 'Unexpected upstream mapping')
    require(len(checks) == 3 and len({row[1] for row in checks}) == 1, 'Wrong diagnostic sample set')
    require(all(row[2] and (row[2] == row[3]) == (link == 0) for row in checks), 'Wrong check endpoint')
    offsets = [round((t - checks[0][0])/1e6, 3) for t, _, _, _ in checks]
    require(offsets[1] >= 129 and offsets[2]-offsets[1] >= 169, 'Premature repeat check')
    return starts, dict(initial=len(cold), same_public_port=sum(r[3] == r[4] for r in cold),
                        check_offsets_s=offsets, keepalive_probes=keepalives, anchor_ip_bytes=traffic)


def business(directory, paths, name):
    rtt = []
    selected = reused = 0
    for t, link, local, dest, peer, session, heartbeat, delay in rows(directory/f'{name}.log'):
        if heartbeat != '1':
            continue
        remote, port = peer.split(':')
        require(remote == ('198.51.100.129' if link == '0' else '198.51.100.133'), 'Wrong uplink')
        service = int(dest.split(':')[1])
        candidates = paths[int(link)]
        event = next((row for row in candidates if row[1] == service and row[4] == int(port)
                      and 0 <= row[0]-int(t) < 4_000_000), None)
        require(event, f'No matching WAN SYN for {name}')
        if event[2] >= 61000:
            selected += 1
            prior = [r for r in candidates if r[1:3] == event[1:3] and r[0] < event[0]]
            if prior and prior[-1][4] == event[4]:
                reused += 1
        rtt.append(int(delay)/1000)
    require(rtt, f'Missing client response for {name}')
    return dict(n=len(rtt), selected=selected, same_as_previous=reused,
                mean_ms=round(mean(rtt), 3), median_ms=round(median(rtt), 3))


def metrics(samples):
    frames = [s['status'] for s in samples if 'status' in s]
    require(frames, 'No service status samples')
    cpu = [s['system']['ServiceCPU'] for s in frames]
    anchors = [t['anchor'] for s in frames for t in s['targets'].values() if 'anchor' in t]
    require(anchors, 'No anchor metrics')
    require(all(a['global_open'] <= a['global_limit'] and a['wan_open'] <= a['wan_limit']
                and a['open'] <= a['limit'] for a in anchors), 'Exceeded configured capacity')
    first = {}
    for frame in frames:
        for name, target in frame['targets'].items():
            if target.get('available'):
                first.setdefault(name, frame['updated'] - frame['started'])
    return dict(frames=len(frames), first_stock_s=first, cpu_mean_pct=round(mean(cpu), 3),
                cpu_peak_pct=max(cpu), service_peak_kib=max(s['system']['ServiceRSSKiB'] for s in frames),
                peak_fds=max(a['fd_used'] for a in anchors), peak_open=max(a['global_open'] for a in anchors),
                peak_wan=max(a['wan_open'] for a in anchors), peak_conntrack=max(a['conntrack'] for a in anchors),
                peak_system_tcp_kib=max((a['socket_kib'] for a in anchors if a.get('socket_kib') is not None), default=None),
                peak_anchor_object_bytes=max((a['socket_base_bytes'] for a in anchors
                                              if a.get('socket_base_bytes') is not None), default=None),
                peak_conflicts=max(t['conflicts'] for s in frames for t in s['targets'].values()))


def silent_evidence(directory, stages, samples):
    def status(phase):
        return json.loads((directory/f'{phase}.json').read_text())

    def published(phase, name):
        text = (directory/f'{phase}-nft.txt').read_text()
        section = text.split('map ports_'+name+' {', 1)[1].split('}', 1)[0]
        return set(map(int, re.findall(r'\b(?:0x[0-9a-fA-F]+|\d+)\s*:\s*(\d+)', section)))

    before, after, down = [status(s)['targets'] for s in ('joint', 'withdrawn', 'group_down')]
    victim = int((directory/'victim.txt').read_text())
    drops = sum(map(int, re.findall(r'packets (\d+)', (directory/'drops.txt').read_text())))
    require(drops > 0, 'No silent packet loss')
    detected = status('withdrawn')['updated'] - stages['silence']
    require(0 < detected <= 82, 'Unexpected detection time')
    paths = [path_evidence(directory, i, diagnostic=False)[0] for i in range(2)]
    for name, dest in [('one', 446), ('shared', 448)]:
        require(victim in published('joint', name) and victim not in published('withdrawn', name),
                'Missing shared-key withdrawal')
        require(any(service == dest and port == victim and pin == public and t < stages['silence'] * 1e6
                    for t, service, port, pin, public in paths[0]), 'Shared port was never probed')
        require(after[name]['anchor']['lost'] == before[name]['anchor']['lost'] + 1 and
                after[name]['available'] and not after[name]['pause'], 'Unexpected group-wide outage')
        require(not down[name]['available'] and not down[name]['anchor']['open'], 'Stale group inventory')
    for name in ('two', 'three'):
        require(down[name]['anchor']['lost'] == before[name]['anchor']['lost'] and
                not down[name]['pause'], 'Lost independent group')
    traffic = {name: business(directory, paths, name) for name in
               ('second-wan', 'other-group', 'first-survivors', 'shared-survivors',
                'first-fallback', 'shared-fallback')}
    for name in ('first', 'shared'):
        require(traffic[name+'-survivors']['selected'] and not traffic[name+'-fallback']['selected'],
                'Wrong behavior on partial or group loss')
    require(traffic['second-wan']['selected'] == 3 and traffic['other-group']['selected'],
            'Unrelated link lost eligibility')
    frames = [s['status'] for s in samples if 'status' in s and s['at'] <= stages['silence']]
    learning = {}
    for name in before:
        first = max((s['targets'][name]['stats']['explore']['Attempted'] for s in frames
                     if name in s['targets'] and s['targets'][name]['batch'] == 1), default=0)
        learning[name] = [first, before[name]['stats']['explore']['Attempted']]
    require(any(last > first > 0 for first, last in learning.values()), 'No additional discovery')
    return dict(detection_s=detected, dropped=drops, discoveries_first_and_pre_loss=learning, traffic=traffic)


def summarize(directory: Path):
    def read(name):
        return json.loads((directory/f'{name}.json').read_text())

    require(not (directory/'oom.log').read_text().strip(), 'OOM in guest')
    stages = {name: int(t) for t, name in rows(directory/'stages.txt')}
    case = read('inputs')['case']
    result = {'case': case, 'instruction_time': '-icount' in read('qemu')}
    if case in ('unit', 'topology'):
        return result
    with (directory/'samples.jsonl').open() as stream:
        samples = [json.loads(line) for line in stream]
    if 'reduced_limits' in stages:
        reduced = read('joint' if case == 'silent' else 'reduced')['targets']
        result['limited'] = metrics([s for s in samples if s['at'] >= stages['reduced_limits']])
        result['limited']['explored'] = {k: t['stats']['explore']['Attempted'] for k, t in reduced.items()}
        if (directory/'slab.txt').is_file():
            sizes = {k: int(n) for k, n in rows(directory/'slab.txt')}
            result['limited']['kernel_object_bytes'] = sizes
        if case != 'silent':
            stock = read('supplied')['targets']
            require(all(t['available'] and t['anchor']['limit'] == 8 for t in stock.values()),
                    'Low capacity failed to supply every target')
            paths = [path_evidence(directory, link, diagnostic=False)[0] for link in range(2)]
            deliveries = [business(directory, paths, f'limited{i}') for i in range(4)]
            require(all(t['selected'] == t['same_as_previous'] == 1 for t in deliveries),
                    'Low capacity lost a selected mapping')
            result['limited']['deliveries'] = deliveries
    if case == 'silent':
        result['silent'] = silent_evidence(directory, stages, samples)
    if 'start' not in stages:
        return result
    result['normal'] = metrics([s for s in samples if stages['start'] <= s['at'] < stages['disconnect']])
    served, checked = read('served')['targets'], read('checked')['targets']
    require('anchor' not in served['baseline'], 'Stored endpoint implicitly enabled anchoring')
    require(checked['baseline']['anchor']['mode'] == 'idle', 'Idle mode not applied')
    paths = []
    for link, name in enumerate(('stable', 'other')):
        events, evidence = path_evidence(directory, link)
        paths.append(events)
        result[name] = evidence
        check = checked[name]['anchor']['check']
        expected = 'consistent' if link == 0 else 'changed'
        require(check['state'] == expected and check['completed'] == 3, f'Wrong diagnostic: {name}')
    traffic = {name: business(directory, paths, name) for name in
               ('cold', 'stable', 'disabled', 'random', 'other', 'changed', 'lost-fallback',
                'during-backoff', 'unaffected', 'after', 'guard-fallback')}
    result['traffic'] = traffic
    require(traffic['stable']['same_as_previous'] == 12, 'Stable mapping lost in forwarded traffic')
    require(traffic['changed']['selected'] and not traffic['changed']['same_as_previous'], 'NAT did not rebind')
    require(all(not traffic[name]['selected'] for name in
                ('cold', 'lost-fallback', 'during-backoff', 'guard-fallback')),
            'No ordinary fallback')
    require(traffic['after']['same_as_previous'] == 1, 'No recovery')
    lost, recovered = read('lost'), read('recovered')
    retry = lost['targets']['stable']['retry_after']
    require(lost['started'] == recovered['started'] and retry - lost['updated'] >= 895
            and recovered['updated'] >= retry, 'Interrupted or early automatic recovery')
    result['recovery_s'] = recovered['updated'] - lost['updated']
    stopped, guarded = read('stopped'), read('guarded')
    require(stopped['guard'] == 'memory' and guarded['probe_limit'] == 0 and
            guarded['probe_starts'] == stopped['probe_starts'], 'Missing memory protection')
    result['heartbeats'] = {}
    for idx, name in enumerate(('original', 'preferred')):
        lines = list(rows(directory/f'{name}.log'))
        require(lines and all(row[:6] == lines[0][:6] and int(row[6]) == n
                              for n, row in enumerate(lines, 1)), 'Interrupted heartbeat')
        counts = [int((directory/f'{mark}-beats.txt').read_text().split()[idx])
                  for mark in ('served', 'reconnect', 'reissued', 'stop')]
        require(all(a < b for a, b in zip(counts, counts[1:])), 'Heartbeat stopped')
        result['heartbeats'][name] = len(lines)
    return result
