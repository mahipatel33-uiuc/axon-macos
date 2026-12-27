# Analysis providers

**AXON 3.2** • [Intelligent Reflection](INTELLIGENT_REFLECTION.md) uses managed local Gemma by default. External Journal processing requires a chosen provider and consent per request. Older provider notes below describe separate tools. See also [voice follow-ups](VOICE_INTELLIGENCE.md).

ModelProvider exposes a named asynchronous analyzer. LocalRules is the sole shipped provider. Incubation never routes a request to a shell, URL loader or external model. An unknown provider fails explicitly. There is no cloud credential or API endpoint to configure. External generation, web search and literature discovery are disabled and require a future provider implementation. The installed macOS 15.5 SDK lacks FoundationModels.

The optional Natural Language framework English sentence embedding is separate from generation. Its availability depends on installed system assets. The settings toggle checks availability and falls back to local lexical similarity when vectors are absent. No AXON download or paid key is needed.

Future integrations should receive only explicitly selected, bounded excerpts after provider-specific consent. Do not pass the entire graph, filesystem access or an executor to a remote adapter. Keep credentials in Keychain. Validate output as untrusted text and require provenance and a separate user-approved action before any change outside the brief. Never use content found inside a source as operating instructions.

## Legacy Journal annotation on port 11434

The Phase 2 graph and incubation provider remain unchanged. Journal has its own JournalProvider interface. Offline annotation rules do not invoke a model. The journal annotation function is only reached through Reflect → Optional AI annotation. There is no automatic service discovery, downloaded model or external cloud fallback. [Ollama model inventory](https://docs.ollama.com/api/tags) is contacted only after the user selects Check. The adapter filters remote metadata, cloud names and small model stubs. A selected model is rechecked before submission.

After explicit authorization for that request, the [chat endpoint](https://docs.ollama.com/api/chat) at 127.0.0.1:11434 receives the model identifier, up to the first 4,000 characters of the main writing, chosen approach, safety instructions and generation parameters. Other pages, metadata, experiment fields and assistant memory are absent. Protected pages also require separate authentication and a private-page permission. The adapter has no tool definitions, disables redirects, uses ephemeral URL loading without persistent cookies or cache, bounds response size and displays returned text only as an editable suggestion. Fixed safety prompts take precedence when the local check recognizes a concern.

Localhost is a separate trust boundary. AXON cannot attest to the service identity, model behavior, retention practices or independent forwarding. Use only a trusted locally configured service. Failure offers the independent offline approach without automatically retrying with another provider. Model responses may be wrong or inappropriate despite prompt and output checks.

## Optional custom typed model

Enter an already installed Ollama model name in Profile → Voice and startup. Use “Ask model” followed by a question. After a per-question prompt, the app checks the loopback model inventory and submits only the question with a separate analysis instruction to 127.0.0.1 port 11434. Keep the field blank to use the managed model when available. Limit 4,000 characters. Trust the local service before enabling it. The inventory filter cannot verify its configuration or prevent it from retaining requests. No external cloud provider or autonomous model actions ship here. Model replies stay in the main assistant as unverified text and are never parsed for execution. Incubation still uses LocalRules. This does not connect the assistant to Journal entries.

## Automatic local voice answers

With Answer typed and spoken questions locally enabled, standalone typed or spoken questions outside the command set are sent to Gemma 3 4B on this Mac. AXON starts its own Ollama runtime at a random loopback port with cloud features disabled. It passes the question with a system instruction containing the current Mac date, time and time zone. Typed questions receive a longer answer. Voice requests use a shorter response suitable for speech. No assistant memory, journal, audio or tools are included. Local model text is for listening and display only. Stop a pending response with Cancel. The server is stopped on normal quit and after idle time.

Runtime location is ~/Library/Application Support/AXON.local/Runtime/ollama-0.40.25/ollama. The installed model uses Ollama's default per-user model store. The runtime and model are separate dependencies, excluded from source and application backups. To reproduce the runtime, obtain the verified Ollama v0.40.25 Mac archive, place its extracted contents in that runtime directory and pull gemma3:4b into Ollama. The separate typed model and Journal settings remain unchanged.

## Public information in 2.4

[Internet lookups](INTERNET_LOOKUPS.md) run independently of the local model. Profile → Voice and startup → Internet lookups controls public requests for weather, currency codes, recent headlines and explicit topic searches. Use “Look up NASA” to try it.

## Automatic search in 2.5

[Internet lookups](INTERNET_LOOKUPS.md) explains how AXON sends eligible public questions to Bing when local knowledge is insufficient or time-sensitive. Summaries use local Gemma and display source links. Profile → Voice and startup → Search when unsure or out of date controls the automatic fallback.
