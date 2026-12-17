import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

export type Handler = (event: unknown, ctx: unknown) => unknown;

export interface FakePi {
  handlers: Map<string, Handler>;
}

function noop(): void {
  // The fake pi has nothing to unsubscribe.
}

/**
Registers `extension` on a fake pi that records every event handler instead of running it.
*/
export function registerOnFakePi(extension: (pi: ExtensionAPI) => void): FakePi {
  const handlers = new Map<string, Handler>();
  const pi = {
    on: (name: string, handler: Handler) => {
      if (handlers.has(name)) {
        throw new Error(`the extension registered a second ${name} handler`);
      }
      handlers.set(name, handler);
      return noop;
    },
  };
  extension(pi as unknown as ExtensionAPI);
  return { handlers };
}
