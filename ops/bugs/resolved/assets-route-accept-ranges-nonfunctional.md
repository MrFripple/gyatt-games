# Bug: Accept-Ranges header advertised but range requests not actually handled

## Severity -- **Low**
The `/assets/*` route sets `Accept-Ranges: bytes` for audio files but does not implement range request handling (HTTP 206 Partial Content). Clients that attempt range requests will receive the full file body with a 200 status instead of the requested byte range.

## Symptom
When a client sends a `Range: bytes=0-1023` header to an audio asset URL, the server responds with a 200 and the complete file body instead of a 206 with only the requested byte range. The `Accept-Ranges: bytes` header falsely advertises support for partial content.

## Root Cause
In `worker/src/index.ts:128-135`, the route sets `Accept-Ranges: bytes` but never checks the incoming `Range` header or constructs a 206 Partial Content response:

```ts
if (isAudio) {
  headers.set('Accept-Ranges', 'bytes')
}
return new Response(object.body, { headers })  // Always returns full body with 200
```

The R2 `get()` API does support range requests via `R2GetOptions.range`, but the route does not pass the request's Range header through to R2.

## Category -- backend

## Fix
Either implement range request handling or remove the `Accept-Ranges` header to avoid misleading clients.

- **Size:** Small (1 file)
- **Suggested approach:** Parse the `Range` header and pass it to `c.env.ART_BUCKET.get(key, { range })`. If a range is requested, return a 206 with `Content-Range` header. Alternatively, remove `Accept-Ranges: bytes` since R2 public access handles range requests natively and the Worker layer may not need to.

Note: This is low severity because audio files in this system are small (under 25KB per clip). Range requests would only matter for very large files or streaming scenarios that are unlikely at this file size.

## Relevant Files
- `worker/src/index.ts:109-136` -- the `/assets/*` route handler
- Related tickets: none

## Discovered By
QA Agent -- 2026-02-14

## Reproduction Steps
1. Upload a test audio file to R2 at `assets/audio/test.opus`
2. Send `GET /assets/audio/test.opus` with header `Range: bytes=0-1023`
3. Expected: 206 Partial Content with only the first 1024 bytes
4. Actual: 200 OK with the complete file body

## Resolution
- **Fixed by:** Bug Fixer Agent -- 2026-02-14
- **Changes made:**
  - `worker/src/index.ts:131-134` -- Removed the misleading `Accept-Ranges: bytes` header and its surrounding `if (isAudio)` block. Since the route does not implement HTTP 206 Partial Content, advertising range request support is incorrect. Audio files in this system are small (under 25KB per clip), so range request support is unnecessary. If range requests are needed in the future, they should be implemented fully (parsing the Range header, passing it to R2's `get()` options, returning 206 with Content-Range).
- **Verification:** typecheck pass, all 414 tests pass
