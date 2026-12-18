## Contact form handler

import std/[json, strutils]
import qummy
import qummy/ratelimit
import kernel/types
import ./common
import ../db

proc isTrustedProxy(ip: string): bool =
  ip in ["127.0.0.1", "::1", "::ffff:127.0.0.1", "localhost"] or
    ip.startsWith("127.") or
    ip.startsWith("10.88.") or
    ip.startsWith("10.89.")

proc extractClientIp(req: Request): string =
  let remote = req.remoteAddress.strip
  let effectiveRemote = if remote.len > 0: remote else: "127.0.0.1"

  # Hanya percaya header forwarded/cloudflare jika koneksi langsung berasal dari proxy terpercaya
  if isTrustedProxy(effectiveRemote):
    if req.headers.contains("CF-Connecting-IP") and req.headers["CF-Connecting-IP"].strip.len > 0:
      return req.headers["CF-Connecting-IP"].strip
    if req.headers.contains("X-Forwarded-For") and req.headers["X-Forwarded-For"].strip.len > 0:
      let first = req.headers["X-Forwarded-For"].split(',')[0].strip
      if first.len > 0:
        return first
  return effectiveRemote

# Five submissions per five minutes per client, refilled continuously instead
# of resetting at a window boundary. The limiter is bounded (maxKeys) and
# sharded, so a flood of distinct addresses cannot grow it without limit.
let contactLimiter = block:
  var cfg = defaultRateLimitConfig()
  cfg.requestsPerSecond = 5.0 / 300.0
  cfg.burst = 5
  newRateLimiter(cfg)

proc allowContact*(ip: string): bool =
  ## Max 5 contact submissions per 5 minutes per IP.
  contactLimiter.take(ip).allowed

proc handleContact*(db: Database, req: Request) {.gcsafe.} =
  let ip = extractClientIp(req)
  if not allowContact(ip):
    req.respondError(429, "RATE_LIMIT_EXCEEDED", "Too many messages sent. Please try again later.")
    return

  if req.body.len == 0:
    req.respondError(400, "BAD_REQUEST", "Empty request body")
    return

  var jsonBody: JsonNode
  try:
    jsonBody = parseJson(req.body)
  except CatchableError:
    req.respondError(400, "BAD_REQUEST", "Invalid JSON payload")
    return

  let name = jsonBody.getOrDefault("name").getStr("").strip()
  let email = jsonBody.getOrDefault("email").getStr("").strip()
  let subject = jsonBody.getOrDefault("subject").getStr("").strip()
  let message = jsonBody.getOrDefault("message").getStr("").strip()

  if name.len < 2 or email.len < 5 or "@" notin email or subject.len < 2 or message.len < 5:
    req.respondError(400, "VALIDATION_FAILED", "Invalid fields in contact inquiry")
    return

  if name.len > 100 or email.len > 150 or subject.len > 200 or message.len > 5000:
    req.respondError(400, "VALIDATION_FAILED", "Payload fields exceed maximum allowable length")
    return

  var inquiry: ContactInquiry
  try:
    inquiry = db.addInquiry(name, email, subject, message)
  except DbUnavailableError:
    req.respondError(503, "DATABASE_UNAVAILABLE", "Database is temporarily unavailable. Please try again later.")
    return

  let resNode = %*{
    "id": inquiry.id,
    "status": inquiry.status,
    "createdAt": inquiry.createdAt
  }

  req.respondJson(201, resNode)
