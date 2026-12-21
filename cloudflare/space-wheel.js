import { cabinWeights, drawSpaceWheel, multipliers } from './space-wheel-draw.js';

const roundDuration = 13000;
const spinDuration = 3000;
const tiers = [10, 500, 6000, 30000, 100000];
const startingPoints = 100000;
const maxPicks = 4;
const maxBalance = Number.MAX_SAFE_INTEGER;
const sessionLifetime = 24 * 60 * 60 * 1000;
const protocol = 'roqksa-wheel-v1';

export default {
  fetch(request, env) {
    const path = new URL(request.url).pathname;
    if (path === '/health') return Response.json({
      protocol, maxPicks, draw: env.SPACE_WHEEL_POOL ? 'weighted-pool' : 'uniform',
      cowWeight: cabinWeights[2],
    });
    if (request.method === 'GET' &&
        (path === '/wallet-round' || /^\/wallet-result\/[1-9][0-9]{0,15}$/.test(path))) {
      return env.SPACE_WHEEL.getByName('global').fetch(request);
    }
    if (path !== '/rounds') return new Response(null, { status: 404 });
    if (request.method !== 'GET' ||
        request.headers.get('Upgrade')?.toLowerCase() !== 'websocket') {
      return new Response(null, { status: 426 });
    }
    const origin = request.headers.get('Origin');
    if (origin && origin !== 'https://rooqksa.github.io' &&
        origin !== 'https://rooqksa.pages.dev' &&
        !/^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin)) {
      return new Response(null, { status: 403 });
    }
    return env.SPACE_WHEEL.getByName('global').fetch(request);
  },
};

export class SpaceWheel {
  constructor(ctx, env) {
    this.pool = env?.SPACE_WHEEL_POOL;
    this.ctx = ctx;
    this.storage = ctx.storage;
    this.sql = ctx.storage.sql;
    this.sql.exec(`CREATE TABLE IF NOT EXISTS rounds (
      singleton INTEGER PRIMARY KEY CHECK (singleton = 1),
      id INTEGER NOT NULL, opens_at INTEGER NOT NULL, closes_at INTEGER NOT NULL,
      winner INTEGER,
      pool INTEGER NOT NULL DEFAULT 0
    )`);
    if (!this.sql.exec('PRAGMA table_info(rounds)').toArray().some(column => column.name === 'pool')) {
      this.sql.exec('ALTER TABLE rounds ADD COLUMN pool INTEGER NOT NULL DEFAULT 0');
    }
    this.sql.exec('CREATE TABLE IF NOT EXISTS wheel_reserve (singleton INTEGER PRIMARY KEY, balance TEXT NOT NULL)');
    this.sql.exec('CREATE TABLE IF NOT EXISTS wheel_settings (singleton INTEGER PRIMARY KEY, auto_confirm INTEGER NOT NULL)');
    this.sql.exec('CREATE TABLE IF NOT EXISTS wallet_results (id INTEGER PRIMARY KEY, winner INTEGER NOT NULL)');
    this.sql.exec(`CREATE TABLE IF NOT EXISTS players (
      session TEXT PRIMARY KEY, balance INTEGER NOT NULL, round_id INTEGER,
      cabin INTEGER, stake INTEGER, prize INTEGER NOT NULL DEFAULT 0,
      last_seen INTEGER NOT NULL, picks TEXT
    )`);
    if (!this.sql.exec('PRAGMA table_info(players)').toArray().some(column => column.name === 'picks')) {
      this.sql.exec('ALTER TABLE players ADD COLUMN picks TEXT');
    }
    this.sql.exec('CREATE INDEX IF NOT EXISTS wheel_pending ON players(round_id)');
    this.sql.exec('CREATE INDEX IF NOT EXISTS wheel_expiration ON players(last_seen)');
  }

  autoConfirm() {
    return Boolean(this.sql.exec('SELECT auto_confirm FROM wheel_settings WHERE singleton = 1').toArray()[0]?.auto_confirm);
  }

  settings(input) {
    return this.storage.transactionSync(() => {
      if (input) {
        this.sql.exec('INSERT OR REPLACE INTO wheel_settings VALUES (1, ?)', Number(input.autoConfirm));
        if (input.reserve !== undefined) {
          this.sql.exec('INSERT OR REPLACE INTO wheel_reserve VALUES (1, ?)', input.reserve);
        }
      }
      const reserve = this.sql.exec('SELECT balance FROM wheel_reserve WHERE singleton = 1').toArray()[0];
      return { autoConfirm: this.autoConfirm(), reserve: reserve?.balance ?? '0' };
    });
  }

  currentRound() {
    return this.sql.exec('SELECT * FROM rounds WHERE singleton = 1').toArray()[0];
  }

  async advance(now) {
    const current = this.currentRound();
    if (current && now < current.closes_at) return current;
    if (!this.advancing) {
      this.advancing = this.finishRound(current, now).finally(() => { this.advancing = undefined; });
    }
    return this.advancing;
  }

  async finishRound(previous, now) {
    const stakes = previous?.pool
      ? (await this.pool.seal(previous.id, previous.closes_at)).map(BigInt)
      : null;
    return this.storage.transactionSync(() => {
      const current = this.currentRound();
      if (current?.id !== previous?.id) return current;
      let winner = null;
      if (stakes) {
        const stored = this.sql.exec('SELECT balance FROM wheel_reserve WHERE singleton = 1').toArray()[0];
        const draw = drawSpaceWheel(stakes, BigInt(stored?.balance ?? '0'));
        winner = draw.winner;
        this.sql.exec('INSERT OR REPLACE INTO wheel_reserve VALUES (1, ?)', String(draw.reserve));
      } else if (previous) {
        winner = crypto.getRandomValues(new Uint8Array(1))[0] % multipliers.length;
      }
      if (previous) {
        this.sql.exec('INSERT INTO wallet_results VALUES (?, ?)', previous.id, winner);
        const reward = `min(?, coalesce(json_extract(picks, ?),
          CASE WHEN cabin = ? THEN stake ELSE 0 END) * ?)`;
        const rewardArgs = [maxBalance, '$.' + winner, winner, multipliers[winner]];
        this.sql.exec(`UPDATE players SET
          balance = min(?, balance - stake + ${reward}),
          prize = ${reward},
          round_id = NULL, cabin = NULL, stake = NULL, picks = NULL
          WHERE round_id = ?`, maxBalance, ...rewardArgs, ...rewardArgs, previous.id);
      }
      const readyAt = stakes ? Date.now() : now;
      const opensAt = previous ? readyAt + spinDuration : readyAt;
      const round = { id: (previous?.id ?? 0) + 1, opens_at: opensAt,
        closes_at: opensAt + roundDuration, winner, pool: this.pool ? 1 : 0 };
      this.sql.exec('INSERT OR REPLACE INTO rounds (singleton, id, opens_at, closes_at, winner, pool) VALUES (1, ?, ?, ?, ?, ?)',
        round.id, round.opens_at, round.closes_at, winner, round.pool);
      return round;
    });
  }

  preview(roundId, now = Date.now()) {
    const round = this.currentRound();
    if (!round || round.id !== roundId || round.winner === null || now >= round.opens_at) return null;
    return { id: round.id, winner: round.winner };
  }

  async fetch(request) {
    const path = new URL(request.url).pathname;
    if (path !== '/rounds') {
      const previousId = this.currentRound()?.id;
      const round = await this.advance(Date.now());
      if (previousId !== round.id && this.ctx.getWebSockets().length) {
        await this.schedule(round);
        this.broadcast(round);
      }
      if (path === '/wallet-round' && round.pool && request.headers.get('x-space-wheel-pool') !== '1') {
        return new Response(null, { status: 409 });
      }
      const resultId = Number(path.split('/').at(-1));
      const unrevealed = resultId === round.id - 1 && Date.now() < round.opens_at;
      const payload = path === '/wallet-round'
        ? { id: round.id, opensAt: round.opens_at, closesAt: round.closes_at, pool: Boolean(round.pool) }
        : unrevealed ? null : this.sql.exec('SELECT id, winner FROM wallet_results WHERE id = ?', resultId).toArray()[0];
      return Response.json(payload ?? {}, {
        status: payload ? 200 : 404, headers: { 'cache-control': 'no-store' },
      });
    }
    const protocols = request.headers.get('Sec-WebSocket-Protocol')?.split(',').map(p => p.trim());
    const session = protocols?.find(p => /^session\.[a-f0-9]{32}$/.test(p));
    if (!session || !protocols.includes(protocol)) return new Response(null, { status: 400 });
    const [client, socket] = Object.values(new WebSocketPair());
    socket.serializeAttachment(session.slice('session.'.length));
    this.ctx.acceptWebSocket(socket, [session]);
    const previousId = this.currentRound()?.id;
    const round = await this.advance(Date.now());
    await this.schedule(round);
    if (previousId === round.id) this.send(socket, round);
    else this.broadcast(round);
    return new Response(null, { status: 101, webSocket: client,
      headers: { 'Sec-WebSocket-Protocol': protocol } });
  }

  async schedule(round) {
    const next = await this.storage.getAlarm();
    const deadline = Date.now() < round.opens_at ? round.opens_at : round.closes_at;
    if (next !== deadline && this.currentRound()?.id === round.id) {
      await this.storage.setAlarm(deadline);
    }
  }

  send(socket, round, error, requestId, now = Date.now(), history) {
    const spinning = now < round.opens_at;
    history ??= this.recentResults(round.id - Number(spinning));
    const session = socket.deserializeAttachment();
    const player = this.sql.exec('SELECT balance, round_id, cabin, stake, prize, picks FROM players WHERE session = ?', session).toArray()[0];
    const picked = player?.round_id === round.id;
    const picks = !picked ? {} : player.picks
      ? JSON.parse(player.picks) : { [player.cabin]: player.stake };
    try {
      socket.send(JSON.stringify({
        id: round.id, now, opensAt: round.opens_at, closesAt: round.closes_at,
        spinDuration, winner: spinning ? null : round.winner,
        balance: spinning ? null : player?.balance ?? startingPoints,
        cabin: picked ? player.cabin : null, stake: picked ? player.stake : null,
        prize: spinning ? null : player?.prize ?? 0, picks, error, requestId, history, autoConfirm: this.autoConfirm(),
      }));
    } catch {
      // A client can disconnect between enumerating sockets and sending.
    }
  }

  broadcast(round) {
    const now = Date.now();
    const history = this.recentResults(round.id - Number(now < round.opens_at));
    for (const socket of this.ctx.getWebSockets()) this.send(socket, round, undefined, undefined, now, history);
  }

  recentResults(nextRoundId) {
    return this.sql.exec('SELECT winner FROM wallet_results WHERE id < ? ORDER BY id DESC LIMIT 8',
      nextRoundId).toArray().map(result => result.winner);
  }

  async alarm() {
    const now = Date.now();
    let round;
    try {
      round = await this.advance(now);
    } catch {
      await this.storage.setAlarm(Date.now() + 2000);
      return;
    }
    // Expire abandoned practice sessions in capped batches.
    this.sql.exec('DELETE FROM players WHERE session IN (SELECT session FROM players WHERE last_seen < ? LIMIT 100)',
      now - sessionLifetime);
    if (this.ctx.getWebSockets().some(socket => socket.readyState === 1)) {
      await this.schedule(round);
      this.broadcast(round);
    }
  }

  async webSocketMessage(socket, message) {
    if (typeof message !== 'string' || message.length > 320) return;
    let command;
    try { command = JSON.parse(message); } catch { return; }
    if (!command || (!['pick', 'distribute', 'refill'].includes(command.type))) return;
    const now = Date.now();
    const previousId = this.currentRound()?.id;
    const round = await this.advance(now);
    if (previousId !== round.id) {
      this.broadcast(round);
      await this.schedule(round);
    }
    const session = socket.deserializeAttachment();
    const player = this.sql.exec('SELECT balance FROM players WHERE session = ?', session).toArray()[0];
    const balance = player?.balance ?? startingPoints;
    if (command.type === 'refill') {
      if (balance < tiers[0]) {
        this.sql.exec('UPDATE players SET balance = ?, last_seen = ? WHERE session = ?',
          startingPoints, now, session);
      }
    } else {
      const { id, cabin, stake } = command;
      const requestId = Number.isSafeInteger(command.requestId) ? command.requestId : undefined;
      if (id !== round.id || now < round.opens_at || Date.now() >= round.closes_at) {
        this.send(socket, round, 'انتهى وقت الاختيار. جرّب في الجولة الجديدة.', requestId);
        await this.schedule(round);
        return;
      }
      let picks;
      if (command.type === 'pick') {
        if (Number.isInteger(cabin) && cabin >= 0 && cabin < multipliers.length && tiers.includes(stake)) {
          picks = { [cabin]: stake };
        }
      } else if (command.picks && typeof command.picks === 'object' && !Array.isArray(command.picks)) {
        picks = command.picks;
      }
      const entries = picks ? Object.entries(picks) : [];
      const total = entries.reduce((sum, [, amount]) => sum + (Number.isSafeInteger(amount) ? amount : 0), 0);
      if (!picks || entries.length > maxPicks || entries.some(([key, amount]) =>
        !/^[0-7]$/.test(key) || !Number.isSafeInteger(amount) || amount < 1) ||
        !Number.isSafeInteger(total) || total > balance) {
        this.send(socket, round, 'اختر حتى أربع كبائن ضمن رصيدك.', requestId);
        return;
      }
      this.sql.exec(`INSERT INTO players (session, balance, round_id, cabin, stake, last_seen, picks)
        VALUES (?, ?, ?, ?, ?, ?, ?) ON CONFLICT(session) DO UPDATE SET
        round_id = excluded.round_id, cabin = excluded.cabin, stake = excluded.stake,
        last_seen = excluded.last_seen, picks = excluded.picks`, session, startingPoints,
        total ? round.id : null, entries.length === 1 ? Number(entries[0][0]) : null,
        total, now, JSON.stringify(picks));
      this.send(socket, round, undefined, requestId);
      await this.schedule(round);
      return;
    }
    this.send(socket, round);
    await this.schedule(round);
  }
}
