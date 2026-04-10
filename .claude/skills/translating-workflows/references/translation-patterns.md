# n8n Node-to-Code Translation Patterns

Quick reference for translating n8n node types to Python/FastAPI constructs.
Consult `migration-state/learned-nodes.json` for project-specific additions.

---

## Triggers

| n8n Node | Python Equivalent | Notes |
|---|---|---|
| Webhook | `@router.post("/webhook/<name>")` async handler | Extract HTTP method, path, auth from parameters. Add auth via `Depends()`. |
| Schedule Trigger / Cron | APScheduler `CronTrigger` with explicit `timezone=` | Extract cron from parameters. Register at startup via lifespan event. **n8n weekday numbering**: 0=Sun, 1=Mon, 2=Tue, 3=Wed, 4=Thu, 5=Fri, 6=Sat — APScheduler uses string day names. **ALWAYS pass `timezone=`** explicitly (APScheduler defaults to UTC even inside a non-UTC container). |
| Manual Trigger | `@router.post("/admin/trigger/<name>")` | Simple POST for manual/test invocation. Bearer-token guarded. |
| Error Trigger | `@app.exception_handler()` | Global exception handler middleware. |
| Chat Trigger | WebSocket endpoint or long-polling route | Depends on integration (Telegram uses webhooks). |

## Logic and Control Flow

| n8n Node | Python Equivalent | Notes |
|---|---|---|
| IF | `if/else` block | Extract conditions from `parameters.conditions`. Convert `={{ }}` expressions. |
| Switch | Dict dispatcher `{"value": handler_fn}` | Prefer dict dispatch over if/elif chains. |
| Merge | Depends on `parameters.mode` | Append → `list1 + list2`. By Index → `zip()`. By Key → dict join on key field. |
| Split In Batches | `async for batch in chunked(items, size)` | Async generator yielding batches. |
| Wait | `await asyncio.sleep(seconds)` | Extract delay from parameters. In background tasks only — never block a request. **If a Wait sits inside a SplitInBatches loop, do NOT optimize it away** — it's almost always there for rate limiting (Aladhan, Telegram Bot API, etc.). Keep the sleep between iterations or you'll hit upstream limits. |
| Loop Over Items | `for item in items:` or `[fn(i) for i in items]` | Direct iteration. No n8n Loop node fragility. |
| No Operation | `pass` with comment | `# no-op: <original node name>` — preserve for traceability. |
| Execute Workflow | Function call to the sub-workflow's entry function | Import and call directly. No HTTP overhead. |

## Data Transformation

| n8n Node | Python Equivalent | Notes |
|---|---|---|
| Set / Edit Fields | Pydantic model construction or dict comprehension | Map `parameters.values` to dict keys with types. |
| Code (JavaScript) | Python function | `.map()` → list comp. `===` → `==`. `let/const` → assignment. `console.log` → `logger.info`. |
| Code (Python) | Direct copy with review | n8n 2.0 uses Task Runners. Check for `$env` usage (blocked by default). |
| Item Lists | `sorted()`, `filter()`, `set()` | Map `parameters.operation` to the specific list operation. |
| DateTime | `datetime` + `dateutil` | Map `parameters.action` to the right datetime operation. |
| Crypto | `hashlib` / `hmac` | Map algorithm from parameters. |
| HTML Extract | `beautifulsoup4` | Parse and extract with CSS selectors. |
| Markdown | `markdown` library | Convert between formats as needed. |
| XML | `xmltodict` | Parse XML to dict for processing. |

## External Requests

| n8n Node | Python Equivalent | Notes |
|---|---|---|
| HTTP Request | `httpx.AsyncClient` + `@backoff.on_exception` | Extract method, URL, headers, body, auth. Handle pagination if `parameters.options.pagination` exists. **Strip None from outgoing JSON** — many APIs reject `null` for optional fields. |
| Respond to Webhook (end of chain) | `return JSONResponse(...)` | Plain FastAPI return value from the route handler. |
| Respond to Webhook (mid-chain) | `BackgroundTasks` + immediate return | Return `JSONResponse({"ok": True})` immediately, then `background_tasks.add_task(continue_chain, payload)` for the rest. This is the critical pattern that turns synchronous n8n webhooks into sub-100ms acks. |
| GraphQL | `httpx` POST with `{"query": "..."}` body | Extract query and variables from parameters. |

## Database

| n8n Node | Python Equivalent | Notes |
|---|---|---|
| Postgres | `asyncpg` via connection pool | ALWAYS parameterize queries. Extract operation type and SQL from parameters. |
| MySQL | **Flag for migration** | n8n 2.0 dropped MySQL. Convert to PostgreSQL equivalent. |
| MongoDB | `motor` async client | Map CRUD from `parameters.operation`. |
| Redis | `redis.asyncio` | Map command from parameters. |
| SQLite | `aiosqlite` | Rare in production. Consider migrating to Postgres. |

## Messaging and Services

| n8n Node | Python Equivalent | Notes |
|---|---|---|
| Telegram | `httpx` to Bot API or `aiogram` | Extract method (sendMessage, etc.) and params. Use test bot token. |
| Slack | `httpx` to Slack API | Extract method and payload. |
| Discord | `httpx` to Discord API | Extract endpoint and payload. |
| Email (Send) | `aiosmtplib` or API-based (SendGrid, etc.) | Extract SMTP config or API key from credentials. |
| Google Sheets | `gspread` + `google-auth` | Service account recommended. |

## AI and LLM Nodes

| n8n Node | Python Equivalent | Notes |
|---|---|---|
| OpenAI Chat | `httpx` to OpenAI API or `openai` library | Extract model, messages, temperature from parameters. |
| AI Agent (`@n8n/n8n-nodes-langchain.agent`) | Manual tool-use loop | Call `chat_completion(messages, tools=TOOLS)`; if response has `tool_calls`, execute each, append a `tool` role message, loop again until plain content. Translate every Tool subnode (postgresTool, calculator, code) as a TOOLS entry — these are easy to drop. |
| Postgres Tool (`postgresTool`, agent subnode) | OpenAI tool-schema entry + parameterized SQL | Define a function under TOOLS with the right JSON schema; `execute_tool()` runs parameterized asyncpg queries. Coerce numeric args to `int`/`float` BEFORE binding (asyncpg won't accept stringified numbers). Re-fetch user-visible state after writes so the LLM sees the side effect. |
| LangChain Postgres Memory (`memoryPostgresChat`) | `asyncpg` INSERT into `n8n_chat_histories` | Schema: `(id serial pk, session_id text, message jsonb)`. `message` is `{"type": "human"\|"ai", "data": {"content": "..."}}`. `INSERT INTO n8n_chat_histories (session_id, message) VALUES ($1, $2::jsonb)` with `json.dumps({...})`. Reads unwrap `message["data"]["content"]`. **NEVER assume `(role, content)`.** |
| Groq Chat (`lmChatGroq`) | `httpx` POST to `https://api.groq.com/openai/v1/chat/completions` | Groq is OpenAI-compatible — same payload shape as OpenAI/OpenRouter. Reuse the same chat-completion wrapper, swap base URL + API key. |
| OpenRouter Chat (`lmChatOpenRouter`) | `httpx` POST to `https://openrouter.ai/api/v1/chat/completions` | Same payload shape as OpenAI. Pass `HTTP-Referer` and `X-Title` headers if you want analytics attribution. |
| Model Selector (`modelSelector`) | Plain Python `if/else` picking a model string | No strategy pattern needed — `model = 'groq/llama-3' if X else 'openrouter/...'` then drive the wrapper from that string. |
| Basic LLM Chain | Sequential API calls | Chain prompt → LLM → parse response → next step. |
| Embeddings | `httpx` to embeddings API | Extract model and input from parameters. |
| Vector Store | Integration-specific client | Pinecone, Qdrant, Weaviate — use their Python clients. |

## Error Handling

| n8n Pattern | Python Equivalent |
|---|---|
| Error output branch on a node | `try/except` wrapping the function, route exception to error handler |
| Error Trigger workflow | `@app.exception_handler(Exception)` global handler |
| Continue on Fail | `try/except` with logging, return empty list to continue chain |
| Retry on Fail | `@backoff.on_exception` decorator |

---

## Data Flow Convention

n8n passes data between nodes as:

```json
[
  {"json": {"key": "value", "count": 5}, "binary": {}},
  {"json": {"key": "other", "count": 3}, "binary": {}}
]
```

In pure code, translate this to:

**Standard function signature:**

```python
async def node_name(items: list[dict]) -> list[dict]:
    """Each item is the inner 'json' dict. Binary handled separately."""
    results = []
    for item in items:
        # process item
        results.append({"key": item["key"], "count": item["count"] + 1})
    return results
```

**Rules:**
- Strip the outer `{"json": ..., "binary": ...}` wrapper. Functions receive and return `list[dict]`.
- Binary data (file uploads, images) is handled via `bytes` or file paths in a separate parameter. Never mix binary into the dict flow.
- If a node outputs to multiple branches (IF, Switch), return a tagged result:

```python
async def check_condition(items: list[dict]) -> dict:
    results = {"true_branch": [], "false_branch": []}
    for item in items:
        if item.get("is_active"):
            results["true_branch"].append(item)
        else:
            results["false_branch"].append(item)
    return results
```

- If a node receives from multiple inputs (Merge), accept multiple lists:

```python
async def merge_data(input_a: list[dict], input_b: list[dict]) -> list[dict]:
    # Mode: Merge By Key
    b_lookup = {item["id"]: item for item in input_b}
    return [{**a, **b_lookup.get(a["id"], {})} for a in input_a]
```

---

## Expression Translation Reference

n8n uses `={{ expression }}` syntax inside node parameters. These MUST be
translated to Python carefully — they are the #1 source of silent bugs.

| n8n Expression | Python Equivalent |
|---|---|
| `{{ $json.fieldName }}` | `item["fieldName"]` |
| `{{ $json["field"]["nested"] }}` | `item["field"]["nested"]` |
| `{{ $json.field ?? "default" }}` | `item.get("field", "default")` |
| `{{ $json.items.length }}` | `len(item["items"])` |
| `{{ $json.name.toUpperCase() }}` | `item["name"].upper()` |
| `{{ $json.name.toLowerCase() }}` | `item["name"].lower()` |
| `{{ $json.text.trim() }}` | `item["text"].strip()` |
| `{{ $json.text.includes("word") }}` | `"word" in item["text"]` |
| `{{ $json.list.filter(i => i.active) }}` | `[i for i in item["list"] if i["active"]]` |
| `{{ $json.list.map(i => i.name) }}` | `[i["name"] for i in item["list"]]` |
| `{{ $json.count + 1 }}` | `item["count"] + 1` |
| `{{ $json.a === $json.b }}` | `item["a"] == item["b"]` |
| `{{ $json.a !== $json.b }}` | `item["a"] != item["b"]` |
| `{{ $json.field.toString() }}` | `str(item["field"])` |
| `{{ parseInt($json.value) }}` | `int(item["value"])` |
| `{{ parseFloat($json.value) }}` | `float(item["value"])` |
| `{{ JSON.stringify($json) }}` | `json.dumps(item)` |
| `{{ JSON.parse($json.raw) }}` | `json.loads(item["raw"])` |
| `{{ $now }}` | `datetime.now(timezone.utc)` |
| `{{ $now.toISOString() }}` | `datetime.now(timezone.utc).isoformat()` |
| `{{ $today }}` | `date.today()` |
| `{{ $runIndex }}` | Loop `index` variable |
| `{{ $itemIndex }}` | `enumerate()` index in list comprehension |
| `{{ $input.item.json.field }}` | `item["field"]` |
| `{{ $input.all() }}` | The full `items` list |
| `{{ $input.first() }}` | `items[0]` |
| `{{ $input.last() }}` | `items[-1]` |
| `{{ $node["Node Name"].json.field }}` | Return value from that node's translated function |
| `{{ $env.VAR_NAME }}` | `settings.VAR_NAME` (via pydantic-settings) |
| `{{ $execution.id }}` | Generate a UUID or pass execution context |
| `{{ $workflow.id }}` | Hardcode as a constant or config value |
| `{{ $workflow.name }}` | Hardcode as a constant or config value |
| `{{ Math.round($json.value) }}` | `round(item["value"])` |
| `{{ Math.floor($json.value) }}` | `math.floor(item["value"])` |
| `{{ Math.ceil($json.value) }}` | `math.ceil(item["value"])` |
| `{{ Math.random() }}` | `random.random()` |
| `{{ Date.now() }}` | `int(datetime.now(timezone.utc).timestamp() * 1000)` |
| `{{ new Date($json.ts).toISOString() }}` | `datetime.fromtimestamp(item["ts"]/1000, tz=timezone.utc).isoformat()` |
| `{{ Object.keys($json) }}` | `list(item.keys())` |
| `{{ Object.values($json) }}` | `list(item.values())` |
| `{{ Object.entries($json) }}` | `list(item.items())` |
| `{{ [...$json.a, ...$json.b] }}` | `item["a"] + item["b"]` |
| `{{ {...$json.a, ...$json.b} }}` | `{**item["a"], **item["b"]}` |
| `{{ $json.text.split(",") }}` | `item["text"].split(",")` |
| `{{ $json.list.join(", ") }}` | `", ".join(item["list"])` |
| `{{ $json.text.replace("a", "b") }}` | `item["text"].replace("a", "b")` |
| `{{ $json.text.match(/regex/) }}` | `re.search(r"regex", item["text"])` |
| `{{ encodeURIComponent($json.text) }}` | `urllib.parse.quote(item["text"])` |
| `{{ decodeURIComponent($json.text) }}` | `urllib.parse.unquote(item["text"])` |

**ALWAYS add an inline comment showing the original n8n expression:**

```python
# TRANSLATED: {{ $json.prayer_count + 1 }}
prayer_count = item["prayer_count"] + 1

# TRANSLATED: {{ $json.items.filter(i => i.completed).length }}
completed_count = len([i for i in item["items"] if i["completed"]])

# TRANSLATED: {{ $json.name ?? "Anonymous" }}
name = item.get("name", "Anonymous")
```

This makes code review easy and bugs traceable back to the original workflow.

---

## n8n Condition Syntax Translation

IF and Switch nodes use a conditions system. Common patterns:

**String conditions:**

| n8n Condition | Python |
|---|---|
| `string.equals` | `value == "target"` |
| `string.notEquals` | `value != "target"` |
| `string.contains` | `"target" in value` |
| `string.notContains` | `"target" not in value` |
| `string.startsWith` | `value.startswith("target")` |
| `string.endsWith` | `value.endswith("target")` |
| `string.isEmpty` | `not value or value == ""` |
| `string.isNotEmpty` | `bool(value)` |
| `string.regex` | `re.search(r"pattern", value)` |

**Number conditions:**

| n8n Condition | Python |
|---|---|
| `number.equals` | `value == target` |
| `number.notEquals` | `value != target` |
| `number.gt` | `value > target` |
| `number.gte` | `value >= target` |
| `number.lt` | `value < target` |
| `number.lte` | `value <= target` |

**Boolean conditions:**

| n8n Condition | Python |
|---|---|
| `boolean.true` | `value is True` |
| `boolean.false` | `value is False` |
| `boolean.exists` | `key in item` |
| `boolean.notExists` | `key not in item` |

**Combining conditions:**

n8n uses `combinator: "and"` or `combinator: "or"` to combine multiple conditions.

```python
# n8n: combinator "and" with 3 conditions
if (item["status"] == "active"
    and item["count"] > 5
    and "admin" in item.get("roles", [])):
    # true branch
```

```python
# n8n: combinator "or" with 2 conditions
if item["type"] == "prayer" or item["type"] == "reminder":
    # true branch
```

---

## Authentication Patterns

n8n Webhook nodes support several auth modes. Translate as follows:

**Header Auth:**
```python
from fastapi import Depends, HTTPException, Header

async def verify_header_auth(x_api_key: str = Header(...)):
    if x_api_key != settings.WEBHOOK_API_KEY:
        raise HTTPException(status_code=401, detail="Invalid API key")

@router.post("/webhook/endpoint")
async def handle(request: Request, _=Depends(verify_header_auth)):
    ...
```

**Basic Auth:**
```python
import base64

async def verify_basic_auth(authorization: str = Header(...)):
    scheme, _, credentials = authorization.partition(" ")
    if scheme.lower() != "basic":
        raise HTTPException(status_code=401)
    decoded = base64.b64decode(credentials).decode()
    username, _, password = decoded.partition(":")
    if username != settings.WEBHOOK_USER or password != settings.WEBHOOK_PASS:
        raise HTTPException(status_code=401)
```

**JWT / Bearer Token:**
```python
from jose import jwt, JWTError

async def verify_bearer(authorization: str = Header(...)):
    scheme, _, token = authorization.partition(" ")
    if scheme.lower() != "bearer":
        raise HTTPException(status_code=401)
    try:
        payload = jwt.decode(token, settings.JWT_SECRET, algorithms=["HS256"])
        return payload
    except JWTError:
        raise HTTPException(status_code=401)
```

**No Auth (public webhook):**
```python
# No Depends() — but add rate limiting
from slowapi import Limiter
limiter = Limiter(key_func=get_remote_address)

@router.post("/webhook/public")
@limiter.limit("60/minute")
async def handle(request: Request):
    ...
```

---

## Scheduled Task Patterns

n8n Schedule/Cron Trigger → APScheduler

**Simple interval:**
```python
from apscheduler.schedulers.asyncio import AsyncIOScheduler

scheduler = AsyncIOScheduler()

# n8n: Run every 30 minutes
scheduler.add_job(my_task, "interval", minutes=30, id="task_name")
```

**Cron expression:**
```python
# n8n: Cron "0 9 * * 1-5" (weekdays at 9 AM)
scheduler.add_job(
    my_task,
    "cron",
    hour=9,
    minute=0,
    day_of_week="mon-fri",
    id="weekday_task",
    timezone=settings.TIMEZONE
)
```

**Register in FastAPI lifespan:**
```python
from contextlib import asynccontextmanager

@asynccontextmanager
async def lifespan(app: FastAPI):
    scheduler.start()
    yield
    scheduler.shutdown()

app = FastAPI(lifespan=lifespan)
```

**IMPORTANT**: Always extract timezone from the original n8n workflow settings
(`settings.timezone` in the JSON). n8n defaults to the server timezone, which
may differ from UTC.