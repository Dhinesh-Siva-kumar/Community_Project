// A minimal in-memory, path-style S3 server: just enough for the R2 driver, so its
// requests are exercised through the real AWS SDK without a network or credentials.
// It does not check signatures and is not a substitute for a run against real R2.
import http from 'http';
import type { AddressInfo } from 'net';

export interface FakeObject {
  body: Buffer;
  headers: Record<string, string>;
}

export interface FakeS3 {
  url: string;
  objects: Map<string, FakeObject>;
  /** Make every request fail, as with revoked credentials. */
  denyAll: boolean;
  /** Allow reading and listing only, as with a read-only token. */
  denyWrites: boolean;
  requests: string[];
  close(): Promise<void>;
}

const STORED_HEADERS = ['content-type', 'cache-control', 'content-disposition'];

const xml = (value: string): string => value.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

const storedHeaders = (req: http.IncomingMessage): Record<string, string> =>
  Object.fromEntries(
    Object.entries(req.headers)
      .filter(([name]) => STORED_HEADERS.includes(name) || name.startsWith('x-amz-meta-'))
      .map(([name, value]) => [name, String(value)]),
  );

export async function startFakeS3(pageSize = 2): Promise<FakeS3> {
  const objects = new Map<string, FakeObject>();
  const uploads = new Map<string, { headers: Record<string, string>; parts: Map<number, Buffer> }>();
  const state = { denyAll: false, denyWrites: false, requests: [] as string[] };

  const server = http.createServer((req, res) => {
    const chunks: Buffer[] = [];
    req.on('data', (c: Buffer) => chunks.push(c));
    req.on('end', () => {
      const body = Buffer.concat(chunks);
      const url = new URL(req.url ?? '/', 'http://localhost');
      const [bucket = '', ...rest] = url.pathname.slice(1).split('/').map(decodeURIComponent);
      const key = rest.join('/');
      const id = `${bucket}/${key}`;
      state.requests.push(`${req.method} ${id}${url.search}`);

      const send = (status: number, payload: string | Buffer = '', headers: Record<string, string> = {}) => {
        res.writeHead(status, { 'content-length': String(Buffer.byteLength(payload)), ...headers });
        res.end(req.method === 'HEAD' ? undefined : payload);
      };
      const fail = (status: number, code: string) =>
        send(status, `<Error><Code>${code}</Code><Message>${code}</Message></Error>`, { 'content-type': 'application/xml' });

      const reading = req.method === 'GET' || req.method === 'HEAD';
      if (state.denyAll || (state.denyWrites && !reading)) return fail(403, 'AccessDenied');

      if (req.method === 'GET' && !key) {
        const prefix = `${bucket}/${url.searchParams.get('prefix') ?? ''}`;
        const all = [...objects.keys()].filter((k) => k.startsWith(prefix)).sort();
        const start = Number(url.searchParams.get('continuation-token') ?? 0);
        const page = all.slice(start, start + pageSize);
        const more = start + pageSize < all.length;
        const contents = page
          .map((k) => `<Contents><Key>${xml(k.slice(bucket.length + 1))}</Key><Size>${objects.get(k)!.body.length}</Size>` +
            `<LastModified>${new Date().toISOString()}</LastModified></Contents>`)
          .join('');
        return send(
          200,
          `<ListBucketResult>${contents}<IsTruncated>${more}</IsTruncated>` +
            `${more ? `<NextContinuationToken>${start + pageSize}</NextContinuationToken>` : ''}</ListBucketResult>`,
          { 'content-type': 'application/xml' },
        );
      }

      if (req.method === 'POST' && url.searchParams.has('uploads')) {
        const uploadId = `upload-${uploads.size + 1}`;
        uploads.set(uploadId, { headers: storedHeaders(req), parts: new Map() });
        return send(200, `<InitiateMultipartUploadResult><UploadId>${uploadId}</UploadId></InitiateMultipartUploadResult>`);
      }

      const uploadId = url.searchParams.get('uploadId');
      if (uploadId) {
        const upload = uploads.get(uploadId);
        if (!upload) return fail(404, 'NoSuchUpload');
        if (req.method === 'PUT') {
          upload.parts.set(Number(url.searchParams.get('partNumber')), body);
          return send(200, '', { etag: `"part-${url.searchParams.get('partNumber')}"` });
        }
        if (req.method === 'POST') {
          const ordered = [...upload.parts.entries()].sort(([a], [b]) => a - b).map(([, b]) => b);
          objects.set(id, { body: Buffer.concat(ordered), headers: upload.headers });
          return send(200, '<CompleteMultipartUploadResult><ETag>"done"</ETag></CompleteMultipartUploadResult>');
        }
        uploads.delete(uploadId);
        return send(204);
      }

      if (req.method === 'PUT') {
        const copySource = req.headers['x-amz-copy-source'];
        if (copySource) {
          const source = objects.get(decodeURIComponent(String(copySource)).replace(/^\//, ''));
          if (!source) return fail(404, 'NoSuchKey');
          objects.set(id, { body: source.body, headers: storedHeaders(req) });
          return send(200, '<CopyObjectResult><ETag>"copy"</ETag></CopyObjectResult>');
        }
        objects.set(id, { body, headers: storedHeaders(req) });
        return send(200, '', { etag: '"put"' });
      }

      if (req.method === 'DELETE') {
        objects.delete(id);
        return send(204);
      }

      const object = objects.get(id);
      if (!object) return fail(404, 'NoSuchKey');
      res.writeHead(200, {
        ...object.headers,
        'content-length': String(object.body.length),
        'last-modified': new Date().toUTCString(),
      });
      res.end(req.method === 'HEAD' ? undefined : object.body);
    });
  });

  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));

  return {
    url: `http://127.0.0.1:${(server.address() as AddressInfo).port}`,
    objects,
    get denyAll() { return state.denyAll; },
    set denyAll(value: boolean) { state.denyAll = value; },
    get denyWrites() { return state.denyWrites; },
    set denyWrites(value: boolean) { state.denyWrites = value; },
    requests: state.requests,
    close: () => new Promise<void>((resolve) => { server.closeAllConnections(); server.close(() => resolve()); }),
  };
}
