export class Pool {
  constructor() {
    throw new Error('no pg in audit');
  }
}
export class Client {
  constructor() {
    throw new Error('no pg in audit');
  }
}
export default { Pool, Client, types: { setTypeParser() {} } };
export const types = { setTypeParser() {} };
