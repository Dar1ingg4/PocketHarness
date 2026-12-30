// Minimal OpenAI-compatible mock server used by the adapter tests.
import http from 'node:http';

function json(res, status, obj) {
  if (res.writableEnded || res.destroyed) return;
  const body = Buffer.from(JSON.stringify(obj));
  res.writeHead(status, { 'Content-Type': 'application/json', 'Content-Length': body.length });
  res.end(body);
}

export function startMockOpenAi() {
  const requests = [];
  const server = http.createServer(async (req, res) => {
    const u = new URL(req.url || '/', 'http://localhost');
    if (req.method === 'GET' && u.pathname === '/v1/models') {
      json(res, 200, { object: 'list', data: [{ id: 'mock-deepseek' }, { id: 'mock-qwen' }] });
      return;
    }
    if (req.method === 'POST' && u.pathname === '/v1/chat/completions') {
      let body = '';
      for await (const c of req) body += c;
      let j = {};
      try { j = JSON.parse(body); } catch {}
      requests.push(j);
      const msgs = Array.isArray(j.messages) ? j.messages : [];
      const last = [...msgs].reverse().find((m) => m.role === 'user');
      const raw = last && last.content;
      const text = typeof raw === 'string' ? raw
        : Array.isArray(raw) ? raw.filter((x) => x && x.type === 'text').map((x) => x.text || '').join(' ') : '';
      const slow = text.match(/slow(?: (\d+))?/);
      if (slow) await new Promise((r) => setTimeout(r, slow[1] ? Number(slow[1]) : 6000));
      if (text.includes('fail')) {
        json(res, 500, { error: { message: 'mock upstream failure' } });
        return;
      }
      json(res, 200, {
        id: 'cmpl-mock',
        object: 'chat.completion',
        model: j.model || 'mock-deepseek',
        choices: [{
          index: 0,
          message: {
            role: 'assistant',
            content: `Mock reply to: ${text}`,
            reasoning_content: 'Mock reasoning trace',
          },
          finish_reason: 'stop',
        }],
        usage: { prompt_tokens: 10, completion_tokens: 5, total_tokens: 15 },
      });
      return;
    }
    json(res, 404, { error: 'not found' });
  });
  return new Promise((resolve) => {
    server.listen(0, '127.0.0.1', () => resolve({ server, port: server.address().port, requests }));
  });
}
