export const attackDelay = 120_000;
export const eventDuration = 1_200_000;
export const respawnDelay = 180_000;
const maxRiders = 300;
const speed = 129;
const radius = 68;
const route = [[110, 635], [245, 550], [315, 360], [475, 270], [650, 315],
               [765, 535], [680, 695], [500, 755], [345, 710], [110, 635]];
export const defaultRoyalSettings = { name: 'الملك روق', holdSeconds: 15, prizes: [] };
export const prizeKinds = ['food', 'wood', 'stone', 'coins', 'gold', 'red', 'custom'];
const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
const text = value => String(value ?? '').normalize('NFC').replace(/[\u0000-\u001f\u007f\u202a-\u202e\u2066-\u2069]/gu, '').trim();

function check(condition, message, status = 409) {
  if (!condition) throw Object.assign(new Error(message), {status});
}

export function royalSettings(input) {
  const name = text(input?.name);
  const holdSeconds = input?.holdSeconds;
  check(name && [...name].length <= 28, 'اسم القافلة مطلوب، حتى ٢٨ حرفًا.', 400);
  check(Number.isSafeInteger(holdSeconds) && holdSeconds >= 5 && holdSeconds <= 120,
    'مدة السيطرة من ٥ إلى ١٢٠ ثانية.', 400);
  check(Array.isArray(input.prizes) && input.prizes.length <= 15, 'يمكن إضافة ١٥ جائزة.', 400);
  const prizes = input.prizes.map(prize => {
    check(prizeKinds.includes(prize.kind) && Number.isSafeInteger(prize.quantity) &&
      prize.quantity > 0 && prize.quantity <= 1_000_000, 'نوع الجائزة أو كميتها غير صالح.', 400);
    const label = prize.kind === 'custom' ? text(prize.label) : null;
    check(prize.kind !== 'custom' || label && [...label].length <= 60, 'أدخل اسم الجائزة الإضافية.', 400);
    return {kind: prize.kind, quantity: prize.quantity, ...(label && {label})};
  });
  return {name, holdSeconds, prizes};
}

export function newRoyalRaid(settings, now, id = crypto.randomUUID()) {
  return {
    ...settings, id, startedAt: now, unlockAt: now + attackDelay, endsAt: now + eventDuration,
    status: 'running', winner: null, hold: null, teams: {}, captains: {}, offers: {}, settled: false,
  };
}

export function royalPhase(raid, now) {
  if (!raid) return 'idle';
  if (raid.status !== 'running') return raid.status;
  if (now >= raid.endsAt) return 'expired';
  return now < raid.unlockAt ? 'protected' : 'open';
}

export function royalPosition(raid, now) {
  const segments = route.length - 1;
  const progress = Math.max(0, (now - raid.startedAt) / 420_000 * segments) % segments;
  const point = Math.floor(progress);
  const part = progress - point;
  const [x, y] = route[point];
  const [nextX, nextY] = route[point + 1];
  return { x: x + (nextX - x) * part, y: y + (nextY - y) * part };
}

export function joinRider(identity, now, previous = null) {
  const {uid, tribe, leader, name} = identity;
  const start = identity.spawn;
  const spawn = start && Number.isFinite(start.x) && Number.isFinite(start.y)
    ? {x: Math.max(12, Math.min(988, start.x)), y: Math.max(12, Math.min(988, start.y))}
    : {x: 480, y: 820};
  const rider = previous ?? {id: crypto.randomUUID(), ...spawn, hp: 100, respawnAt: 0,
    facing: 1, strikeAt: 0, slashUntil: 0, arrows: 0, mounted: true, held: false};
  return {...rider, uid, tribe, leader, name, spawn, goal: null, connected: true, lastAt: now};
}

const sideOf = (raid, rider) => raid?.teams[rider.tribe] ?? rider.tribe;
const live = rider => rider.connected && rider.hp > 0 && !rider.held;

export function acceptRoyalSupport(raid, rider, otherTribe, kind, now) {
  check(rider.leader && ['protected', 'open'].includes(royalPhase(raid, now)),
    'تنسيق دعم القبائل متاح لقادتها أثناء الحدث.');
  check(/^[a-zA-Z0-9_-]{1,128}$/.test(otherTribe) && otherTribe !== rider.tribe &&
    raid.captains[otherTribe], 'قائد القبيلة الأخرى غير موجود في الحدث.');
  check(!raid.teams[rider.tribe] && !raid.teams[otherTribe], 'تم تسجيل دعم هذه القبيلة بالفعل.');
  if (kind === 'support') {
    raid.offers[rider.tribe] = otherTribe;
  } else {
    check(raid.offers[otherTribe] === rider.tribe &&
      !Object.values(raid.teams).includes(otherTribe), 'طلب الدعم غير متاح.');
    raid.teams[otherTribe] = rider.tribe;
    delete raid.offers[otherTribe];
    raid.hold = null;
  }
}

export function royalStep(world, now, elapsed) {
  for (const rider of world.riders.values()) {
    if (!rider.connected || rider.held) continue;
    if (rider.hp <= 0 && now >= rider.respawnAt) {
      Object.assign(rider, rider.spawn, {hp: 100, arrows: 0, mounted: true, goal: null});
    }
    if (!live(rider) || !rider.goal) continue;
    const d = dist(rider, rider.goal);
    const step = (rider.mounted ? speed : speed * .68) * Math.min(elapsed, 300) / 1000;
    if (d <= step) { Object.assign(rider, rider.goal); rider.goal = null; continue; }
    const dx = (rider.goal.x - rider.x) * step / d;
    rider.x += dx;
    rider.y += (rider.goal.y - rider.y) * step / d;
    if (Math.abs(dx) > .05) rider.facing = Math.sign(dx);
  }
  const raid = world.raid;
  if (!raid || raid.status !== 'running') return;
  const phase = royalPhase(raid, now);
  if (phase === 'expired') {
    raid.status = 'expired';
    raid.hold = null;
    return;
  }
  if (phase !== 'open') return;
  const position = royalPosition(raid, now);
  const near = [...world.riders.values()].filter(r => live(r) && dist(r, position) <= radius);
  const sides = new Set(near.map(r => sideOf(raid, r)));
  if (sides.size !== 1) { raid.hold = null; return; }
  const [team] = sides;
  if (raid.hold?.tribe !== team) raid.hold = {tribe: team, since: now};
  if (now - raid.hold.since < raid.holdSeconds * 1000) return;
  const captain = raid.captains[team];
  const claimant = captain ?? near.find(r => r.tribe === team)?.uid;
  if (!claimant) { raid.hold = null; return; }
  raid.winner = {tribe: team, uid: claimant};
  raid.status = 'won';
}

export function royalAction(world, rider, cmd, now) {
  if (!live(rider)) return null;
  if (cmd.kind === 'move') {
    if (Number.isFinite(cmd.x) && Number.isFinite(cmd.y)) {
      rider.goal = {x: Math.min(988, Math.max(12, cmd.x)), y: Math.min(988, Math.max(12, cmd.y))};
    }
    return null;
  }
  const raid = world.raid;
  if (cmd.kind === 'support' || cmd.kind === 'accept') {
    if (raid) acceptRoyalSupport(raid, rider, cmd.tribe, cmd.kind, now);
    return null;
  }
  const phase = royalPhase(raid, now);
  if (phase === 'protected' || now < rider.strikeAt ||
    !['strike', 'arrow', 'capture'].includes(cmd.kind)) return null;
  const target = [...world.riders.values()].find(r => r.id === cmd.target);
  if (!target || target === rider || !live(target) || target.tribe === rider.tribe ||
    phase === 'open' && sideOf(raid, target) === sideOf(raid, rider)) return null;
  const range = cmd.kind === 'arrow' ? 98 : 42;
  if (dist(rider, target) > range) return null;
  if (cmd.kind === 'capture' && (phase === 'open' || target.hp > 28)) return null;
  rider.strikeAt = now + (cmd.kind === 'arrow' ? 720 : 540);
  rider.slashUntil = now + 280;
  if (target.x !== rider.x) rider.facing = Math.sign(target.x - rider.x);
  if (cmd.kind === 'arrow' && target.mounted) {
    target.arrows++;
    if (target.arrows >= 10) target.mounted = false;
    return null;
  }
  if (cmd.kind === 'capture') {
    target.held = true;
    target.goal = null;
    world.escorts.set(rider.uid, {id: crypto.randomUUID(), captive: target.uid, until: now + 120_000});
    return null;
  }
  target.hp = Math.max(0, target.hp - (cmd.kind === 'arrow' ? 8 : 20));
  if (target.hp > 0) return null;
  target.goal = null;
  target.respawnAt = now + respawnDelay;
  return target;
}

function raidView(raid, now) {
  if (!raid) return null;
  const {id, name, startedAt, unlockAt, endsAt, prizes, hold, holdSeconds, winner, settled} = raid;
  return {id, name, startedAt, unlockAt, endsAt, prizes, hold, holdSeconds,
    winner: winner?.tribe ?? null, settled, phase: royalPhase(raid, now),
    position: royalPosition(raid, now), radius};
}

function riderView(r, now) {
  return {id: r.id, x: Math.round(r.x), y: Math.round(r.y), tribe: r.tribe, name: r.name,
    hp: r.hp, respawnAt: r.respawnAt, mounted: r.mounted, held: r.held, facing: r.facing,
    striking: r.slashUntil > now, leader: r.leader};
}

export class RoyalConvoyArena {
  constructor(context, env) {
    this.context = context;
    this.env = env;
    this.tickets = new Map();
    this.peers = new Map();
    this.world = {raid: null, riders: new Map(), escorts: new Map()};
    this.timer = null;
    this.processing = false;
    this.lastTick = Date.now();
    context.blockConcurrencyWhile(async () => {
      this.settings = await context.storage.get('settings') ?? defaultRoyalSettings;
      this.world.raid = await context.storage.get('raid') ?? null;
    });
  }

  send(socket, message) {
    try { socket.send(JSON.stringify(message)); } catch {}
  }

  view() {
    return {raid: raidView(this.world.raid, Date.now()), now: Date.now()};
  }

  async fetch(request) {
    try {
      return await this.dispatch(request);
    } catch (error) {
      return Response.json({error: error.status ? error.message : 'تعذّر تحميل قافلة المملكة.'},
        {status: error.status ?? 503});
    }
  }

  async dispatch(request) {
    const url = new URL(request.url);
    const now = Date.now();
    if (url.pathname === '/announcement') return Response.json(this.view());
    if (url.pathname === '/settings') {
      if (request.method === 'POST') {
        this.settings = royalSettings(await request.json());
        await this.context.storage.put('settings', this.settings);
      }
      return Response.json({...this.view(), settings: this.settings});
    }
    if (url.pathname === '/start' && request.method === 'POST') {
      const settings = royalSettings(await request.json());
      check(!['protected', 'open'].includes(royalPhase(this.world.raid, now)) &&
        !this.processing && !(this.world.raid?.winner && !this.world.raid.settled),
        'هناك قافلة جارية أو مكافأة قيد التسوية.');
      const raid = newRoyalRaid(settings, Date.now());
      this.settings = {name: raid.name, holdSeconds: raid.holdSeconds, prizes: raid.prizes};
      this.world.raid = raid;
      for (const rider of this.world.riders.values()) {
        if (rider.connected && rider.leader) raid.captains[rider.tribe] = rider.uid;
      }
      await this.context.storage.put({raid, settings: this.settings});
      await this.context.storage.setAlarm(raid.endsAt);
      return Response.json(this.view());
    }
    if (url.pathname === '/participant' && request.method === 'POST') {
      const {uid} = await request.json();
      return Response.json({ ...this.view(), playing: this.peers.has(uid) });
    }
    if (url.pathname === '/ticket' && request.method === 'POST') {
      const identity = await request.json();
      for (const [key, ticket] of this.tickets) {
        if (ticket.until <= now || ticket.identity.uid === identity.uid) this.tickets.delete(key);
      }
      check(this.tickets.size < maxRiders * 2, 'السيرفر مزدحم، جرّب بعد قليل.', 429);
      const ticket = crypto.randomUUID();
      this.tickets.set(ticket, {identity, until: now + 30_000});
      return Response.json({ticket});
    }
    check(url.pathname === '/play' && request.headers.get('Upgrade')?.toLowerCase() === 'websocket',
      'يتطلب الاتصال المباشر.', 426);
    const key = url.searchParams.get('ticket');
    const ticket = this.tickets.get(key);
    check(ticket?.until > now, 'انتهت صلاحية الاتصال.', 401);
    this.tickets.delete(key);
    const {identity} = ticket;
    const event = this.world.raid;
    if (identity.spawn && event && ['protected', 'open'].includes(royalPhase(event, now)) &&
      dist(identity.spawn, royalPosition(event, now)) <= radius * 2) identity.spawn = null;
    check(this.peers.has(identity.uid) || this.peers.size < maxRiders, 'السيرفر ممتلئ.', 429);
    const respawnAt = await this.context.storage.get('respawn:' + identity.uid) ?? 0;
    const [client, server] = Object.values(new WebSocketPair());
    server.accept();
    const rider = joinRider(identity, now, this.world.riders.get(identity.uid));
    if (respawnAt > now) Object.assign(rider, {hp: 0, respawnAt});
    const oldPeer = this.peers.get(identity.uid);
    this.peers.set(identity.uid, server);
    this.world.riders.set(identity.uid, rider);
    if (rider.leader && this.world.raid?.status === 'running') {
      this.world.raid.captains[rider.tribe] = rider.uid;
    }
    if (oldPeer) oldPeer.close(1000, 'Reconnected');
    server.addEventListener('message', event => this.receive(rider, server, event.data));
    const close = () => {
      if (this.peers.get(rider.uid) !== server) return;
      this.peers.delete(rider.uid);
      rider.connected = false;
      rider.lastAt = Date.now();
      rider.goal = null;
      if (!this.peers.size && this.timer) {
        clearInterval(this.timer);
        this.timer = null;
      }
    };
    server.addEventListener('close', close);
    server.addEventListener('error', close);
    this.send(server, {type: 'hello', self: rider.id});
    this.timer ??= setInterval(() => this.tick(), 180);
    return new Response(null, {status: 101, webSocket: client});
  }

  receive(rider, socket, raw) {
    if (this.peers.get(rider.uid) !== socket || typeof raw !== 'string' || raw.length > 256) return;
    const now = Date.now();
    if (now - rider.lastAt < 45) return;
    rider.lastAt = now;
    try {
      const cmd = JSON.parse(raw);
      if (!cmd || typeof cmd.kind !== 'string') return;
      const down = royalAction(this.world, rider, cmd, now);
      if (down) this.context.waitUntil(this.saveRespawn(down));
    } catch (error) {
      if (error.status) this.send(socket, {type: 'error', message: error.message});
    }
  }

  async saveRespawn(rider) {
    await this.context.storage.put('respawn:' + rider.uid, rider.respawnAt);
    const alarm = await this.context.storage.getAlarm();
    if (alarm === null || alarm > rider.respawnAt) await this.context.storage.setAlarm(rider.respawnAt);
  }

  tick() {
    const now = Date.now();
    const status = this.world.raid?.status;
    royalStep(this.world, now, now - this.lastTick);
    this.lastTick = now;
    const raid = this.world.raid;
    if (raid && status !== raid.status) {
      this.context.waitUntil(this.persistOutcome(raid));
    }
    for (const [uid, escort] of this.world.escorts) {
      const leader = this.world.riders.get(uid);
      const captive = this.world.riders.get(escort.captive);
      if (!leader || !captive || !live(leader) || now >= escort.until ||
        royalPhase(raid, now) === 'protected') {
        if (captive) captive.held = false;
        this.world.escorts.delete(uid);
      } else {
        captive.x = leader.x - 12 * leader.facing;
        captive.y = leader.y + 12;
        if (dist(leader, leader.spawn) <= 24 && !escort.saving) {
          escort.saving = true;
          this.context.waitUntil(this.finishFreeCapture(leader, captive, escort, now));
        }
      }
    }
    for (const [uid, rider] of this.world.riders) {
      if (!rider.connected && !rider.held && now - rider.lastAt > respawnDelay) this.world.riders.delete(uid);
    }
    const riders = [...this.world.riders.values()].filter(r => r.connected || r.held);
    const positions = new Map(riders.map(r => [r.uid, riderView(r, now)]));
    const common = this.view();
    for (const [uid, socket] of this.peers) {
      const own = this.world.riders.get(uid);
      const visible = riders.filter(r => r === own || dist(r, own) < 285).map(r => positions.get(r.uid));
      const offers = raid && own.leader ? Object.entries(raid.offers)
        .filter(([, tribe]) => tribe === own.tribe).map(([tribe]) => tribe) : [];
      this.send(socket, {type: 'frame', ...common, riders: visible, offers,
        escort: this.world.escorts.has(uid), home: own.spawn});
    }
  }

  async finishFreeCapture(leader, captive, escort, now) {
    try {
      await this.capture({id: escort.id, capturedAt: now,
        captor: {uid: leader.uid, tribe: leader.tribe},
        captive: {uid: captive.uid, tribe: captive.tribe}});
      this.send(this.peers.get(captive.uid), {type: 'prison'});
      this.peers.get(captive.uid)?.close(1000, 'Captive');
    } catch {
      this.send(this.peers.get(leader.uid), {type: 'error', message: 'تعذّر حفظ الأسر.'});
    } finally {
      captive.held = false;
      this.world.escorts.delete(leader.uid);
    }
  }

  async persistOutcome(raid) {
    if (this.processing) return;
    this.processing = true;
    try {
      await this.context.storage.put('raid', raid);
      if (raid.status !== 'won' || raid.settled) return;
      await this.award(raid);
      raid.settled = true;
      await this.context.storage.put('raid', raid);
    } catch (error) {
      console.error('Royal convoy outcome:', error.message);
      await this.context.storage.setAlarm(Date.now() + 30_000);
    } finally {
      this.processing = false;
    }
  }

  async alarm() {
    const now = Date.now();
    const raid = this.world.raid;
    if (raid && raid.status === 'running' && now >= raid.endsAt) {
      royalStep(this.world, now, 0);
      await this.persistOutcome(raid);
    } else if (raid?.status === 'won' && !raid.settled) {
      await this.persistOutcome(raid);
    }
    const cooldowns = await this.context.storage.list({prefix: 'respawn:'});
    let next = raid?.status === 'running' ? raid.endsAt :
      raid?.status === 'won' && !raid.settled ? now + 30_000 : Infinity;
    for (const [key, until] of cooldowns) {
      if (until <= now) await this.context.storage.delete(key);
      else next = Math.min(next, until);
    }
    if (Number.isFinite(next)) await this.context.storage.setAlarm(next);
  }
}
