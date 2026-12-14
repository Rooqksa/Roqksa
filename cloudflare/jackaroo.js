const trackSize = 76;
const starts = [0, 19, 38, 57];
const ranks = ['A', '2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K'];
const suits = ['♠', '♥', '♦', '♣'];
const steps = {A: 1, 2: 2, 3: 3, 4: -4, 5: 5, 6: 6, 8: 8, 9: 9, 10: 10, Q: 12, K: 13};
const seatOf = marble => Math.floor(marble / 4);
const isTrack = progress => progress >= 0 && progress < trackSize;
const mod = position => (position + trackSize) % trackSize;
const cell = (marble, progress) => mod(starts[seatOf(marble)] + progress);
const field = (doc, name) => doc?.fields?.[name];
const string = value => ({stringValue: value});
const allowedActions = new Set(['join', 'leave', 'play', 'burn', 'timeout']);
const turnMs = 90000;
const expiryMs = 15 * 60 * 1000;

function check(condition, message, status = 400) {
  if (!condition) throw Object.assign(new Error(message), {status});
}

function deal(match) {
  if (match.deck.length < 16) {
    match.deck = suits.flatMap(suit => ranks.map(rank => ({rank, suit})))
      .concat([{rank: 'JOKER', suit: '★'}, {rank: 'JOKER', suit: '☆'}]);
    const bytes = new Uint32Array(match.deck.length);
    for (let i = match.deck.length - 1; i > 0; i--) {
      // Rejection sampling keeps the shuffle uniform.
      const bound = 0x100000000 - (0x100000000 % (i + 1));
      do crypto.getRandomValues(bytes.subarray(i, i + 1)); while (bytes[i] >= bound);
      const j = bytes[i] % (i + 1);
      [match.deck[i], match.deck[j]] = [match.deck[j], match.deck[i]];
    }
  }
  match.hands = Array.from({length: 4}, () => match.deck.splice(0, 4));
}

function fresh(now) {
  return {
    id: crypto.randomUUID(), revision: 0, status: 'lobby',
    players: Array(4).fill(null), names: Array(4).fill(null), marble: Array(16).fill(-1),
    hands: [[], [], [], []], handVersions: [0, 0, 0, 0], deck: [], turn: 0, winner: null,
    deadline: null, updated: now, lastAction: 'بانتظار أربعة لاعبين',
  };
}

function controllable(seat, board) {
  return board.slice(seat * 4, seat * 4 + 4).every(progress => progress >= 76)
    ? (seat + 2) % 4 : seat;
}

function occupant(board, marble, precision) {
  return board.findIndex((position, index) => index !== marble &&
    (precision >= 76
      ? seatOf(index) === seatOf(marble) && position === precision
      : isTrack(position) && cell(index, position) === cell(marble, precision)));
}

function takeStep(board, marble, amount, exits = false) {
  const start = board[marble];
  if (start === -1 && !exits) return false;
  let end = start === -1 ? 0 : start + amount;
  if (end > 79 || (start >= 76 && amount < 0)) return false;
  if (end < 0) end = mod(end);
  if (end >= 76) {
    for (let step = Math.max(76, start + 1); step <= end; step++) {
      if (occupant(board, marble, step) >= 0) return false;
    }
  } else {
    const other = occupant(board, marble, end);
    if (other !== -1) {
      if (seatOf(other) % 2 === seatOf(marble) % 2 || board[other] === 0) return false;
      board[other] = -1;
    }
  }
  board[marble] = end;
  return true;
}

export function moveJackaroo(board, seat, card, move) {
  const first = move.marble, second = move.other;
  const own = controllable(seat, board);
  if (!Number.isInteger(first) || first < 0 || first >= 16 || seatOf(first) !== own) return null;
  const next = [...board];
  const rank = card.rank;
  if (board[first] === -1) {
    return ['A', 'K', 'JOKER'].includes(rank) && takeStep(next, first, 0, true) ? next : null;
  }
  if (rank === 'J') {
    if (!Number.isInteger(second) || second < 0 || second >= 16 ||
        seatOf(second) % 2 === seat % 2 ||
        !isTrack(board[first]) || !isTrack(board[second]) ||
        board[first] === 0 || board[second] === 0) return null;
    next[first] = mod(cell(second, board[second]) - starts[own]);
    next[second] = mod(cell(first, board[first]) - starts[seatOf(second)]);
    return next;
  }
  if (rank === '7') {
    const split = move.split;
    if (split == null) return takeStep(next, first, 7) ? next : null;
    if (!Number.isInteger(split) || split < 1 || split > 6 || !Number.isInteger(second) ||
        second === first || second < own * 4 || second >= own * 4 + 4) return null;
    return takeStep(next, first, split) && takeStep(next, second, 7 - split) ? next : null;
  }
  return steps[rank] && takeStep(next, first, steps[rank]) ? next : null;
}

function hasMove(board, seat, hand) {
  const own = controllable(seat, board);
  for (const card of hand) {
    for (let marble = own * 4; marble < own * 4 + 4; marble++) {
      if (moveJackaroo(board, seat, card, {marble})) return true;
      if (card.rank === 'J') {
        for (let other = 0; other < 16; other++) {
          if (moveJackaroo(board, seat, card, {marble, other})) return true;
        }
      } else if (card.rank === '7') {
        for (let other = own * 4; other < own * 4 + 4; other++) {
          for (let split = 1; split <= 6; split++) {
            if (moveJackaroo(board, seat, card, {marble, other, split})) return true;
          }
        }
      }
    }
  }
  return false;
}

function advance(match, now) {
  const scores = [0, 0];
  match.marble.forEach((progress, index) => {
    if (progress >= 76) scores[seatOf(index) % 2]++;
  });
  const winningTeam = scores.indexOf(8);
  if (winningTeam !== -1) {
    match.winner = winningTeam;
    match.status = 'finished';
    match.deadline = null;
    return;
  }
  if (match.hands.every(hand => !hand.length)) deal(match);
  do match.turn = (match.turn + 1) % 4; while (!match.hands[match.turn].length);
  match.deadline = now + turnMs;
}

async function authorizeRoom(db, roomId, uid, action, now) {
  if (!roomId) return;
  const path = 'rooms/' + roomId;
  const [room, control, presence] = await Promise.all([
    db.read(path),
    db.read(path + '/moderation/' + encodeURIComponent(uid)),
    db.read(path + '/participants/' + encodeURIComponent(uid)),
  ]);
  const members = field(room, 'memberIds')?.arrayValue?.values ?? [];
  const visibility = field(room, 'visibility')?.stringValue;
  check(field(room, 'active')?.booleanValue === true &&
    (!visibility || visibility === 'public' || field(room, 'hostId')?.stringValue === uid ||
      members.some(member => member.stringValue === uid)) &&
    field(control, 'kicked')?.booleanValue !== true &&
    (action === 'leave' || Date.parse(field(presence, 'lastSeenAt')?.timestampValue) > now - 100000),
  'ادخل الروم أولًا لتلعب جاكارو.', 403);
}

export async function handleJackaroo(action, uid, body, db, now = Date.now()) {
  check(allowedActions.has(action), 'أمر غير معروف.', 404);
  const roomId = body?.roomId ?? '';
  check(typeof roomId === 'string' && (roomId === '' || /^[\w-]{1,128}$/.test(roomId)),
    'معرّف الروم غير صالح.');
  const key = roomId ? 'room-' + roomId : 'popular';
  const publicPath = roomId ? 'rooms/' + roomId + '/jackaroo/live' : 'jackarooTables/popular';
  const privatePath = 'jackarooSecrets/' + key;
  await authorizeRoom(db, roomId, uid, action, now);
  const [secret, listing] = await Promise.all([db.read(privatePath), db.read(publicPath)]);
  const saved = field(secret, 'state')?.stringValue;
  let match = saved ? JSON.parse(saved) : null;
  if (action === 'join' && (!match || match.status === 'closed' ||
      match.status === 'finished' || now - match.updated > expiryMs)) match = fresh(now);
  check(match && now - match.updated <= expiryMs, 'انتهت صلاحية الطاولة. انضم لطاولة جديدة.', 409);
  const mine = match.players.indexOf(uid);
  let changedHands = new Set();
  if (action === 'join') {
    if (mine >= 0) return {ok: true};
    check(match.status === 'lobby', 'المباراة بدأت. يمكنك مشاهدتها.');
    const seat = body.seat;
    check(Number.isInteger(seat) && seat >= 0 && seat < 4 && !match.players[seat],
      'هذا المقعد غير متاح.', 409);
    const profile = await db.read('publicProfiles/' + encodeURIComponent(uid));
    match.players[seat] = uid;
    match.names[seat] = field(profile, 'displayName')?.stringValue?.trim().slice(0, 40) || 'لاعب ' + (seat + 1);
    if (match.players.every(Boolean)) {
      deal(match);
      changedHands = new Set([0, 1, 2, 3]);
      match.status = 'playing';
      match.deadline = now + turnMs;
      match.lastAction = 'بدأت المباراة';
    }
  } else {
    check(body.id === match.id && body.revision === match.revision,
      'تغيّرت المباراة. حاول مرة أخرى.', 409);
    check(mine >= 0, 'أنت لا تشغل مقعدًا في المباراة.', 403);
    if (action === 'leave') {
      if (match.status === 'lobby') {
        match.players[mine] = null;
        match.names[mine] = null;
      }
      else {
        check(match.status === 'playing', 'المباراة منتهية.', 409);
        match.status = 'closed';
        match.deadline = null;
        match.lastAction = 'انتهت المباراة بمغادرة أحد اللاعبين';
      }
    } else {
      check(match.status === 'playing', 'المباراة غير نشطة.', 409);
      const turn = match.turn;
      const hand = match.hands[turn];
      if (action === 'timeout') {
        check(now >= match.deadline, 'لم ينته وقت الدور بعد.', 409);
        hand.shift();
        match.lastAction = 'انتهى وقت اللاعب ' + (turn + 1);
      } else {
        check(mine === turn && now < match.deadline, 'ليس دورك الآن.', 409);
        const index = body.card;
        check(Number.isInteger(index) && index >= 0 && index < hand.length, 'الورقة غير صالحة.');
        const card = hand[index];
        if (action === 'play') {
          const board = moveJackaroo(match.marble, mine, card, body);
          check(board, 'الحركة غير مسموحة. جرّب حجرًا أو ورقة أخرى.');
          match.marble = board;
          match.lastAction = 'لعب اللاعب ' + (mine + 1) + ' ورقة ' + card.rank + card.suit;
        } else {
          check(!hasMove(match.marble, mine, hand), 'توجد حركة صالحة في أوراقك.');
          match.lastAction = 'حرق اللاعب ' + (mine + 1) + ' ورقة ' + card.rank + card.suit;
        }
        hand.splice(index, 1);
      }
      changedHands = hand.length === 0 && match.hands.every(h => !h.length)
        ? new Set([0, 1, 2, 3]) : new Set([turn]);
      advance(match, now);
    }
  }
  match.revision++;
  match.updated = now;
  for (const seat of changedHands) match.handVersions[seat]++;
  const {deck, hands, ...publicState} = match;
  const writes = [
    db.write(privatePath, secret, {state: string(JSON.stringify(match))}),
    db.write(publicPath, listing, {roomId: string(roomId), state: string(JSON.stringify(publicState))}),
  ];
  for (const seat of changedHands) {
    const handPath = publicPath + '/hands/' + encodeURIComponent(match.players[seat]);
    writes.push(db.write(handPath, await db.read(handPath), {
      id: string(match.id), cards: string(JSON.stringify(hands[seat])),
      version: {integerValue: String(match.handVersions[seat])},
    }));
  }
  await db.commit(writes);
  return {ok: true};
}
