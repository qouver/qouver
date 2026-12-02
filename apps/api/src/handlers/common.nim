## Common HTTP helpers for handlers

import std/json
import qummy

proc respondJson*(req: Request, status: int, body: JsonNode) =
  ## CORS headers are the router middleware's job; this only sets the type.
  var headers: HttpHeaders
  headers["Content-Type"] = "application/json"
  req.respond(status, headers, $body)

proc respondError*(req: Request, status: int, err: string, message: string) =
  let body = %*{
    "error": err,
    "message": message
  }
  req.respondJson(status, body)
