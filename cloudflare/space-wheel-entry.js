import { DurableObject, WorkerEntrypoint } from 'cloudflare:workers';

import worker, { SpaceWheel as Wheel } from './space-wheel.js';

export default class SpaceWheelWorker extends WorkerEntrypoint {
  fetch(request) {
    return worker.fetch(request, this.env);
  }

  preview(roundId) {
    return this.env.SPACE_WHEEL.getByName('global').preview(roundId);
  }

  settings(input) {
    return this.env.SPACE_WHEEL.getByName('global').settings(input);
  }
}

export class SpaceWheel extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.wheel = new Wheel(ctx, env);
  }

  fetch(request) { return this.wheel.fetch(request); }
  alarm() { return this.wheel.alarm(); }
  webSocketMessage(socket, message) { return this.wheel.webSocketMessage(socket, message); }
  settings(input) { return this.wheel.settings(input); }
  preview(roundId) { return this.wheel.preview(roundId); }
}
