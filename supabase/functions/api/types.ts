/** The signed-in user making the request, verified from their access token. */
export interface Caller {
  uid: string;
  email: string | null;
}

/** The request body's `data` object (validated by each handler). */
export type Payload = Record<string, unknown>;

export type Handler = (caller: Caller, data: Payload) => Promise<unknown>;
