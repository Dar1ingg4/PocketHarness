/*
 * Adapter-facing HTTP errors: adapters throw adapterError(status, code, message)
 * and the gateway turns it into the standard JSON error response.
 */

export class AdapterError extends Error {
  constructor(status, code, message) {
    super(message || code);
    this.name = 'AdapterError';
    this.status = status;
    this.code = code;
  }
}

export function adapterError(status, code, message) {
  return new AdapterError(status, code, message);
}
