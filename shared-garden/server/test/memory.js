// Stand-ins for Cloudflare's storage, so the server can be tested with plain Node.
import { DatabaseSync } from "node:sqlite";
import { Room, Gate, Directory } from "../src/worker.js";

/** The part of a Durable Object's SQL storage the directory uses. */
function sqlite() {
  const db = new DatabaseSync(":memory:");
  return {
    exec(query, ...values) {
      if (!values.length && query.trim().replace(/;$/, "").includes(";")) {
        db.exec(query);
        return { toArray: () => [] };
      }
      const statement = db.prepare(query);
      const rows = /^\s*select/i.test(query) ? statement.all(...values).map((row) => ({ ...row })) : (statement.run(...values), []);
      return { toArray: () => rows };
    },
  };
}

export function memoryEnv(vars = {}) {
  const objects = new Map(), alarms = new Map();
  const namespace = (kind, make) => ({
    idFromName: (name) => name,
    get(name) {
      const id = `${kind}:${name}`;
      if (!objects.has(id)) objects.set(id, make(name));
      return { fetch: (url, init) => objects.get(id).fetch(new Request(url, init)) };
    },
  });
  const env = {
    ...vars,
    alarms,
    GATES: namespace("gate", () => new Gate()),
    DIRECTORY: namespace("directory", () => new Directory({ storage: { sql: sqlite() } }, env)),
    ROOMS: namespace("room", (name) => {
      const data = new Map();
      return new Room({
        storage: {
          get: async (k) => structuredClone(data.get(k)),
          put: async (k, v) => void data.set(k, structuredClone(v)),
          setAlarm: async (at) => void alarms.set(name, at),
          deleteAlarm: async () => {},
          deleteAll: async () => data.clear(),
        },
      });
    }),
  };
  return env;
}
