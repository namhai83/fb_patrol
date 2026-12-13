import type { ServerResponse } from 'node:http';

interface SseClient {
  id: number;
  res: ServerResponse;
}

class SseHub {
  private nextId = 1;
  private clients = new Map<number, SseClient>();

  subscribe(res: ServerResponse): number {
    const id = this.nextId++;
    this.clients.set(id, { id, res });
    res.write(`event: connected\ndata: ${JSON.stringify({ clientId: id, time: new Date().toISOString() })}\n\n`);
    return id;
  }

  unsubscribe(id: number): void {
    this.clients.delete(id);
  }

  broadcast(event: string, data: Record<string, unknown>): void {
    const payload = `event: ${event}\ndata: ${JSON.stringify(data)}\n\n`;
    for (const [id, client] of this.clients.entries()) {
      try {
        client.res.write(payload);
      } catch {
        this.clients.delete(id);
      }
    }
  }
}

export const sseHub = new SseHub();
