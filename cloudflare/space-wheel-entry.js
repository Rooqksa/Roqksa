import { DurableObject, WorkerEntrypoint } from 'cloudflare:workers';
import { SpaceWheel as WheelRounds } from './space-wheel.js';

export { default } from './space-wheel.js';

export class SpaceWheel extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.rounds = new WheelRounds(ctx, env);
  }

  fetch(request) {
    return this.rounds.fetch(request);
  }

  alarm() {
    return this.rounds.alarm();
  }

  webSocketMessage(socket, message) {
    return this.rounds.webSocketMessage(socket, message);
  }

  reserveState() {
    return this.rounds.reserveState();
  }

  async setReserve(actor, amount, revision) {
    const response = this.rounds.setReserve(actor, amount, revision);
    return { status: response.status, data: await response.json() };
  }
}

export class SpaceWheelAdmin extends WorkerEntrypoint {
  state() {
    return this.env.SPACE_WHEEL.getByName('global').reserveState();
  }

  set(actor, amount, revision) {
    return this.env.SPACE_WHEEL.getByName('global').setReserve(actor, amount, revision);
  }
}
