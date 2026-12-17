# Circular Concept (Snowball Sprint demo): Architecture

This is one Flask app that drafts circular-economy business concepts for an organization. A visitor's browser loads server-rendered pages with small Alpine.js components. The visitor either has the research agent draft their five answers (Claude plans searches, Tavily runs them, Claude reads the results) or fills in a five-step survey. On the review page they ask for concepts: the app sends Claude the answers plus three case study knowledge files, streams the reply back as progress, and parses the XML into concept cards. Gemini draws a prototype picture on request. There is no database: per-visitor state lives in the signed session cookie, and results too large for the cookie wait in in-memory caches, which is why the app runs as one gunicorn worker with several threads. In production, Apache on a DigitalOcean droplet forwards requests to gunicorn at https://circular.workshopper.ai, and `deploy.sh` ships `main` there.

This file changes on the same branch as the code that changes the structure. Each milestone's `plan.md` says "Architecture: no change" or names what changes here, and `/review-changes` flags a branch whose plan says it changes but whose diff leaves this file alone.

## System

Every box is a piece that runs or stores something; every arrow is one piece calling or reading another, labeled with what passes along it.

```mermaid
flowchart LR
    browser["Visitor's browser<br/>(Alpine.js pages)"]
    apache["Apache on the droplet"]
    app["Flask app<br/>(gunicorn, one worker)"]
    caches[("In-memory result caches")]
    files[("Prompts and knowledge files")]
    claude["Claude API"]
    tavily["Tavily search API"]
    gemini["Gemini image API"]
    posthog["PostHog<br/>(optional)"]
    browser -->|"page loads, form posts, SSE streams"| apache
    apache -->|"forwards every request"| app
    app -->|"stores and takes results"| caches
    app -->|"reads at request time"| files
    app -->|"prompts, streamed replies"| claude
    app -->|"search queries, results"| tavily
    app -->|"image prompt and reference picture"| gemini
    app -->|"events and AI call records"| posthog
    browser -->|"page views"| posthog
```

## Flows

### Research an organization

```mermaid
sequenceDiagram
    participant Browser
    participant App as Flask app
    participant Claude
    participant Tavily
    participant Cache as Result cache
    Browser->>App: POST /research-stream (organization, industry)
    App->>Claude: Query planner prompt
    Claude-->>App: Search queries
    loop Each query
        App-->>Browser: SSE progress event
        App->>Tavily: Search
        Tavily-->>App: Results
    end
    App->>Claude: Reflector prompt with the results
    Claude-->>App: Done, or more queries
    App->>Claude: Interpreter prompt with all results
    Claude-->>App: Five drafted answers with confidence
    App->>Cache: Stores the answers
    App-->>Browser: SSE done
    Browser->>App: GET /review
    App->>Cache: Takes the answers into the session
    App-->>Browser: Review page
```

### Generate concepts

```mermaid
sequenceDiagram
    participant Browser
    participant App as Flask app
    participant Files as Knowledge files
    participant Claude
    participant Cache as Result cache
    Browser->>App: POST /generate-stream (answers, concept count)
    App->>Files: Loads the three knowledge files
    App->>Claude: System prompt, knowledge, answers (streaming)
    loop Streamed text
        Claude-->>App: Text chunk
        App-->>Browser: SSE concept progress
    end
    App->>App: Parses the XML reply
    App->>Cache: Stores the parsed concepts
    App-->>Browser: SSE done
    Browser->>App: GET /concepts
    App->>Cache: Takes the concepts
    App-->>Browser: Concepts page
```

`POST /generate` does the same in one blocking call, for browsers without JavaScript.

### Visualize a prototype

```mermaid
sequenceDiagram
    participant Browser
    participant App as Flask app
    participant Gemini
    Browser->>App: POST /visualize (concept fields)
    App->>App: Builds the image prompt from image_prompt.md
    App->>Gemini: Prompt and the style reference picture
    Gemini-->>App: Image bytes
    App-->>Browser: Base64 image shown in the card
```

## Where things live

- `app/`: the Flask package. `__init__.py` is the app factory; `routes_*.py` hold the pages and streams; `llm.py`, `research_agent.py`, and `image_gen.py` make the model calls; `parser.py` reads Claude's XML; `rag.py` loads the knowledge files; `result_cache.py` holds the in-memory caches; `analytics.py` sends PostHog events.
- `app/templates/`: Jinja2 pages.
- `app/static/js/`: one Alpine.js component per page, plus the shared `sse_reader.js`.
- `config.py`: loads `.env` and holds every model name, limit, and file path.
- `prompts/`: the prompt files sent to Claude and Gemini.
- `knowledge/`: the three case study XML files, their authoring vocabulary, and the image style reference.
- `server/`: droplet setup script, gunicorn config, systemd unit, and Apache site file.
- `deploy.sh`: ships `main` to the droplet (reads `deploy.env`).
- `scripts/`: agent checks.
- `docs/`: design system, research agent notes, and an older `architecture.md` with more detailed diagrams.
- `test_apis.py`: checks that Claude, Gemini, and Tavily answer.
