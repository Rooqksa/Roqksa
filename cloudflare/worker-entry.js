import { WorkerEntrypoint } from 'cloudflare:workers';
import { sealWheelPool } from './worker.js';

export { default } from './worker.js';
export * from './worker.js';

export class SpaceWheelPool extends WorkerEntrypoint {
  seal(id, closesAt) {
    return sealWheelPool(this.env, id, closesAt);
  }
}
