# Root Cause Patterns

Reference patterns for identifying the root cause of slow platform-backend requests.
Use alongside `analyze-deltas.py` output: match the `before` / `after` messages to a pattern below.

---

## Kinesis Slowness (most common)

- **Signal**: `Pushing message to Kinesis queue` followed by a large time gap
- **Explicit marker**: `Kinesis request took a longer time than expected`
- **Streams involved**: `message-events-stream` (event fanout) or `chat-gateway-stream` (push updates)
- **Example**:
  ```
  16:31:08.571Z  Event X will be pushed to Kinesis stream ao-de-message-events-stream
  16:31:08.571Z  Pushing message to Kinesis queue
  16:31:21.636Z  Kinesis request took a longer time than expected        ← 13 s gap
  16:31:21.636Z  Pushing message to Kinesis queue finished
  ```
- **Note**: A single request can push to Kinesis multiple times (one per event dispatched).
  Check whether the total slowness is the sum of multiple slow Kinesis calls.

---

## Channel / Entity Resolution Slowness

- **Signal**: `Request GET/POST ...` followed by a large gap before the first business-logic message
- **No explicit slow marker** — visible only from the timestamp gap
- **Example**:
  ```
  16:59:59.864Z  Request GET .../channels/chat_ef676b70...
  17:00:12.474Z  Channel chat_ef676b70 in brand 1096 was resolved as ONLINE.  ← 12.6 s gap
  ```
- Indicates the channel (or another entity) lookup was slow.

---

## Slow Endpoint Handling (general)

- **Signal**: The `Request PUT/POST/GET ...` message shows which API endpoint is being called.
  If the gap is at the very start (between `Request ...` and the next message), the whole
  endpoint processing is slow with no finer-grained signal available.

---

## External HTTP / Guzzle Calls

- **Signal**: Messages like `HTTP request to ...` or Guzzle-related messages with a gap
  before the response confirmation.

---

## Confidence Levels

After reviewing sampled requests, assign a confidence level to the identified root cause:

| Level | Criteria |
|-------|----------|
| **High** | Same pattern present in ≥ 60% of sampled requests |
| **Medium** | Pattern present in 30–60% of sampled requests |
| **Low** | Pattern present in < 30% of sampled requests, or insufficient log data |
