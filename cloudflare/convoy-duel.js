const matchLength = 120_000;
const maxQueue = 64;
const bounds = { xMin: 55, xMax: 945, yMin: 105, yMax: 365 };
const bracket = (value, low, high) => Math.min(high, Math.max(low, value));

export function createDuel(now) {
  return { until: now + matchLength, fighters: [createFighter(255, 1, now), createFighter(745, -1, now)], result: null, escort: null, projectiles: [] };
}

function createFighter(x, facing, now) {
  return {
    x, y: 254, hp: 100, facing, dx: 0, dy: 0, inputAt: now,
    strikeAt: 0, specialAt: 0, shieldAt: 0, blockingUntil: 0,
    effect: null, effectUntil: 0, mounted: true, arrowHits: 0, fallenUntil: 0, rangedAt: 0,
  };
}

export function applyDuelInput(duel, player, input, now) {
  if (duel.result || now >= duel.until) return;
  const own = duel.fighters[player];
  const opponent = duel.escort
    ? player === duel.escort.captor ? duel.escort.rescuer : duel.escort.captor
    : 1 - player;
  const other = duel.fighters[opponent];
  if (!own?.hp || (duel.escort && duel.escort.captive === player)) return;
  if (input.kind === 'move') {
    const { x, y } = input;
    if (!Number.isFinite(x) || !Number.isFinite(y)) return;
    const divisor = Math.max(1, Math.hypot(x, y));
    own.dx = x / divisor;
    own.dy = y / divisor;
    own.inputAt = now;
    if (Math.abs(x) > .05) own.facing = Math.sign(x);
    return;
  }
  if (now < own.fallenUntil) return;
  if (input.kind === 'shield') {
    if (now < own.shieldAt) return;
    own.shieldAt = now + 1900;
    own.blockingUntil = now + 850;
    return;
  }
  if (!other || other.hp === 0) return;
  if (input.kind === 'arrow' || input.kind === 'chain') {
    if (now < own.rangedAt) return;
    const distance = Math.hypot(other.x - own.x, other.y - own.y);
    if (distance < 1) return;
    const x = (other.x - own.x) / distance;
    const y = (other.y - own.y) / distance;
    own.rangedAt = now + (input.kind === 'chain' ? 2300 : 450);
    if (Math.abs(x) > .05) own.facing = Math.sign(x);
    duel.projectiles.push({ type: input.kind, player, target: opponent, x: own.x, y: own.y, dx: x, dy: y, until: now + 1500 });
    return;
  }
  const special = input.kind === 'special';
  if (!special && input.kind !== 'sword') return;
  if (now < own.strikeAt || (special && now < own.specialAt)) return;
  own.strikeAt = now + 550;
  if (special) own.specialAt = now + 2500;
  if (other.x !== own.x) own.facing = Math.sign(other.x - own.x);
  own.effect = special ? 'special' : 'sword';
  own.effectUntil = now + 250;
  const distance = Math.hypot(other.x - own.x, other.y - own.y);
  if (distance > (special ? 150 : 106)) return;
  const damage = special ? 24 : 13;
  other.hp = Math.max(0, other.hp - (other.blockingUntil > now ? Math.ceil(damage / 4) : damage));
  if (!other.hp) capture(duel, player, opponent, now);
}

function capture(duel, captor, captive, now) {
  const previous = duel.escort;
  if (previous && captor === previous.captor) return;
  if (previous) {
    const freed = duel.fighters[previous.captive];
    freed.hp = Math.max(25, freed.hp);
    freed.inputAt = 0;
    freed.dx = 0;
    freed.dy = 0;
  }
  duel.escort = { captor, captive, rescuer: null, reversed: Boolean(previous) };
  duel.until = now + 45_000;
  duel.projectiles = [];
  duel.fighters[captor].dx = 0;
  duel.fighters[captor].dy = 0;
}

export function joinAmbush(duel, now) {
  if (!duel.escort || duel.escort.rescuer !== null || duel.escort.reversed || duel.result) return null;
  const leader = duel.fighters[duel.escort.captor];
  const side = duel.fighters.length;
  duel.fighters.push(createFighter(leader.x > 500 ? 650 : 350, 1, now));
  duel.escort.rescuer = side;
  return side;
}

function advanceProjectiles(duel, now, seconds) {
  duel.projectiles = duel.projectiles.filter(projectile => {
    if (duel.escort && projectile.target === duel.escort.captive) return false;
    if (now >= projectile.until) return false;
    const target = duel.fighters[projectile.target];
    const distance = (projectile.type === 'arrow' ? 630 : 350) * seconds;
    const dx = target.x - projectile.x;
    const dy = target.y - projectile.y;
    const closest = bracket(dx * projectile.dx + dy * projectile.dy, 0, distance);
    const hit = Math.hypot(dx - closest * projectile.dx, dy - closest * projectile.dy) <= 25;
    if (hit && target.hp > 0) {
      if (target.blockingUntil > now) return false;
      if (projectile.type === 'chain') {
        capture(duel, projectile.player, projectile.target, now);
      } else if (target.mounted && ++target.arrowHits === 10) {
        target.mounted = false;
        target.fallenUntil = now + 900;
      }
      return false;
    }
    projectile.x += projectile.dx * distance;
    projectile.y += projectile.dy * distance;
    return projectile.x >= 0 && projectile.x <= 1000 && projectile.y >= 0 && projectile.y <= 420;
  });

}

export function advanceDuel(duel, now, elapsedMs) {
  if (duel.result) return;
  if (now >= duel.until) {
    duel.result = { winner: null, reason: 'timeout' };
    return;
  }
  const seconds = bracket(elapsedMs, 0, 150) / 1000;
  for (const [index, fighter] of duel.fighters.entries()) {
    if (duel.escort?.captive === index || !fighter.hp || now < fighter.fallenUntil || now - fighter.inputAt > 350) continue;
    const speed = duel.escort ? 145 : fighter.mounted ? 230 : 175;
    fighter.x = bracket(fighter.x + fighter.dx * speed * seconds, bounds.xMin, bounds.xMax);
    fighter.y = bracket(fighter.y + fighter.dy * speed * seconds, bounds.yMin, bounds.yMax);
  }
  advanceProjectiles(duel, now, seconds);
  if (duel.escort) {
    const { captor, captive } = duel.escort;
    const leader = duel.fighters[captor];
    const prisoner = duel.fighters[captive];
    const gap = Math.hypot(leader.x - prisoner.x, leader.y - prisoner.y);
    if (gap > 55) {
      const ratio = Math.min(gap - 55, 210 * seconds) / gap;
      prisoner.x += (leader.x - prisoner.x) * ratio;
      prisoner.y += (leader.y - prisoner.y) * ratio;
    }
    const atGate = duel.escort.reversed
      ? leader.x <= 110 && prisoner.x <= 175
      : leader.x >= 890 && prisoner.x >= 825;
    if (atGate && Math.abs(leader.y - 254) <= 58) {
      duel.result = { winner: captor, reason: 'capture' };
    }
  }
}

export function duelSnapshot(duel, now) {
  return {
    remaining: Math.max(0, duel.until - now),
    result: duel.result,
    escort: duel.escort,
    projectiles: duel.projectiles.map(({ type, x, y, dx, dy }) => ({ type, x, y, dx, dy })),
    fighters: duel.fighters.map(({ x, y, hp, facing, blockingUntil, effect, effectUntil, mounted, arrowHits, fallenUntil }) => ({
      x: Math.round(x), y: Math.round(y), hp, facing, mounted, arrowHits, fallen: fallenUntil > now,
      shield: blockingUntil > now,
      effect: effectUntil > now ? effect : null,
    })),
  };
}

export class ConvoyDuelRoom {
  constructor(context, env) {
    this.context = context;
    this.env = env;
    this.tickets = new Map();
    this.peers = new Map();
    this.queue = [];
    this.matches = new Set();
    this.timer = null;
  }

  send(peer, payload) {
    try { peer.socket.send(JSON.stringify(payload)); } catch {}
  }

  async fetch(request) {
    const url = new URL(request.url);
    const now = Date.now();
    if (url.pathname === '/escorts' && request.method === 'GET') {
      return Response.json([...this.matches]
        .filter(({ duel }) => duel.escort && !duel.result && !duel.escort.reversed && duel.escort.rescuer === null)
        .slice(0, 24)
        .map(match => {
          const captive = match.peers[match.duel.escort.captive];
          return { matchId: match.id, uid: captive.uid, tribe: captive.tribe };
        }));
    }
    if (url.pathname === '/ticket' && request.method === 'POST') {
      for (const [key, value] of this.tickets) {
        if (value.until < now) this.tickets.delete(key);
      }
      const identity = await request.json();
      for (const [key, value] of this.tickets) {
        if (value.uid === identity.uid) this.tickets.delete(key);
      }
      if (this.tickets.size >= maxQueue * 3) {
        return Response.json({ error: 'القافلة مزدحمة الآن.' }, { status: 429 });
      }
      const token = crypto.randomUUID();
      this.tickets.set(token, { ...identity, until: now + 30_000 });
      return Response.json({ ticket: token }, { headers: { 'Cache-Control': 'no-store' } });
    }
    if (url.pathname !== '/play' ||
        request.headers.get('Upgrade')?.toLowerCase() !== 'websocket') {
      return new Response(null, { status: 426 });
    }
    const token = url.searchParams.get('ticket');
    const identity = this.tickets.get(token);
    if (!identity || identity.until < now) return new Response(null, { status: 401 });
    this.tickets.delete(token);
    if (this.peers.has(identity.uid) || (!identity.ambush && this.queue.length >= maxQueue)) {
      return new Response(null, { status: 409 });
    }

    const [client, socket] = Object.values(new WebSocketPair());
    socket.accept();
    const peer = { ...identity, socket, queuedAt: now, lastInput: 0, match: null, number: null };
    this.peers.set(peer.uid, peer);
    socket.addEventListener('message', event => this.receive(peer, event.data));
    socket.addEventListener('close', () => this.disconnect(peer));
    socket.addEventListener('error', () => this.disconnect(peer));
    if (peer.ambush) {
      const match = [...this.matches].find(candidate => {
        const escort = candidate.duel.escort;
        return escort && !escort.reversed && escort.rescuer === null &&
          (candidate.peers[escort.captive].tribe === peer.tribe ||
            peer.friendEscorts?.includes(candidate.id));
      });
      const number = match ? joinAmbush(match.duel, now) : null;
      if (number === null) {
        this.send(peer, { type: 'finished', reason: 'no_escort', result: null });
        this.disconnect(peer);
        socket.close(1000, 'No escort');
      } else {
        peer.match = match;
        peer.number = number;
        match.peers.push(peer);
        this.send(peer, { type: 'start', you: number, ...duelSnapshot(match.duel, now) });
      }
      return new Response(null, { status: 101, webSocket: client });
    }
    const opponentIndex = this.queue.findIndex(candidate => candidate.tribe !== peer.tribe);
    if (opponentIndex < 0) {
      this.queue.push(peer);
      this.send(peer, { type: 'waiting' });
    } else {
      const [opponent] = this.queue.splice(opponentIndex, 1);
      const match = { id: crypto.randomUUID(), duel: createDuel(now), peers: [opponent, peer], lastFrame: now };
      this.matches.add(match);
      match.peers.forEach((player, index) => {
        player.match = match;
        player.number = index;
        this.send(player, { type: 'start', you: index, ...duelSnapshot(match.duel, now) });
      });
    }
    this.timer ??= setInterval(() => this.tick(), 80);
    return new Response(null, { status: 101, webSocket: client });
  }

  receive(peer, data) {
    const match = peer.match;
    if (!match || typeof data !== 'string' || data.length > 256) return;
    const now = Date.now();
    if (now - peer.lastInput < 20) return;
    peer.lastInput = now;
    let input;
    try { input = JSON.parse(data); } catch { return; }
    if (!input || typeof input.kind !== 'string') return;
    applyDuelInput(match.duel, peer.number, input, now);
  }

  finish(match, reason, custody = null) {
    this.matches.delete(match);
    for (const player of match.peers) {
      player.match = null;
      this.send(player, { type: 'finished', reason, custody, ...duelSnapshot(match.duel, Date.now()) });
      this.disconnect(player);
      try { player.socket.close(1000, 'Round finished'); } catch {}
    }
  }

  disconnect(peer) {
    if (this.peers.get(peer.uid) !== peer) return;
    this.peers.delete(peer.uid);
    const index = this.queue.indexOf(peer);
    if (index >= 0) this.queue.splice(index, 1);
    const match = peer.match;
    if (match && peer.number === match.duel.escort?.rescuer) {
      const fighter = match.duel.fighters[peer.number];
      fighter.hp = 0;
      fighter.dx = 0;
      fighter.dy = 0;
      match.duel.projectiles = match.duel.projectiles.filter(shot => shot.player !== peer.number);
    } else if (match && !match.saving) {
      this.finish(match, 'disconnect');
    }
    if (this.peers.size === 0 && this.timer !== null) {
      clearInterval(this.timer);
      this.timer = null;
    }
  }

  async finishCapture(match, now) {
    const { captor, captive } = match.duel.escort;
    const identity = index => {
      const { uid, tribe } = match.peers[index];
      return { uid, tribe };
    };
    try {
      const state = await this.recordCapture({
        id: match.id, captor: identity(captor), captive: identity(captive), capturedAt: now,
      });
      this.finish(match, 'capture', { id: state.id, deadline: state.deadline });
    } catch (error) {
      console.error('Convoy capture:', error.message);
      this.finish(match, 'custody_failed');
    }
  }

  tick() {
    const now = Date.now();
    for (const peer of [...this.queue]) {
      if (now - peer.queuedAt < 90_000) continue;
      this.send(peer, { type: 'finished', reason: 'no_opponent', result: null });
      this.disconnect(peer);
      try { peer.socket.close(1000, 'Queue expired'); } catch {}
    }
    for (const match of this.matches) {
      advanceDuel(match.duel, now, now - match.lastFrame);
      match.lastFrame = now;
      if (match.duel.result?.reason === 'capture') {
        this.matches.delete(match);
        match.saving = true;
        this.context.waitUntil(this.finishCapture(match, now));
      } else if (match.duel.result) this.finish(match, match.duel.result.reason);
      else {
        const update = { type: 'frame', ...duelSnapshot(match.duel, now) };
        for (const peer of match.peers) this.send(peer, update);
      }
    }
  }
}
