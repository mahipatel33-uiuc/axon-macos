# Internet lookups in AXON 3.1.3

Type a question or use the command mic. In Profile → Voice and startup, Internet lookups controls this feature independently of Gemma. It is enabled on this installation. A new profile starts with it off.

| Try asking | What AXON checks |
|---|---|
| Weather in Chicago | Current conditions from Open-Meteo in Celsius and Fahrenheit. Check the returned city, region and local timestamp. |
| Weather in Tokyo tomorrow | Next calendar day's high, low and conditions for that location. |
| Latest news | BBC world news RSS. |
| Latest news about space exploration | Recent Google News headlines with publisher names where supplied. |
| 100 USD to INR | Latest published Frankfurter reference rate with its date. The conversion is calculated on this Mac. |
| Wikipedia solar energy | Introductory extract from English Wikipedia with a link to the article. |
| Look up NASA | Public web search with linked results. |
| Search the web for electric vehicles | Explicit general search, with Wikipedia as a reference fallback or Google News for recent topics. |

Voice reads the first part of the result. Open AXON for the full text and links. The checked time is when AXON retrieved the response. News publication dates and provider timestamps can be earlier. Headlines can be up to seven days old and may not directly answer a question. The first story is linked. Currency rates are reference data, not live trading quotes. No paid subscriptions or API keys are configured. Public endpoints may change, impose usage limits, or become unavailable. Weather uses the [Open-Meteo free noncommercial tier](https://open-meteo.com/en/pricing). See also [Frankfurter](https://frankfurter.dev/), [BBC News](https://feeds.bbci.co.uk/news/world/rss.xml), [Google News](https://news.google.com/) and [Wikipedia licensing](https://en.wikipedia.org/wiki/Wikipedia:Copyrights).

## Automatic web search

Under Profile → Voice and startup, switch on both Internet lookups and Search when unsure or out of date. These are enabled on this installation. Turn off the second switch to keep explicit searches and dedicated live sources without automatic general web fallback.

For eligible public questions, AXON asks the local model first unless the wording suggests time-sensitive facts. It looks for an explicit uncertainty signal, common phrases such as “I don’t know”, or an unavailable model. A confident but wrong answer may not trigger a search. Use “Search the web for …” to request a lookup directly. The separate “Search …” command still searches AXON.

AXON uses the public Bing RSS endpoint over HTTPS without credentials. It summarizes snippets from up to three different hosts using the installed local model. The source links show the sites returned by search. Open them to check details. A check time describes retrieval, not publication. If no reliable summary is available AXON shows a labeled result excerpt. If general search is unavailable it tries Wikipedia and Google News. No service guarantees coverage or uninterrupted availability. Search does not read every page, sign in to sites or bypass paywalls.

## Privacy

Public lookup requests send the city and its matched coordinates, currency codes or query terms to the relevant providers using HTTPS. Providers receive the connection IP. The app does not send mic recordings, assistant storage, journal content, saved files or chat history. Keep sensitive information out of public queries. Filtering common personal phrases cannot recognize every secret. Internet lookups do not grant web browsing or tools to Gemma. Online results are displayed as data, never run as commands. There is no background news polling.

Offline time, date, arithmetic, task and local model paths are independent. If a requested source fails, AXON displays a verification error. Cancel question stops a pending typed request. Use Cancel in the voice panel for spoken lookups. Network calls already sent cannot be withdrawn.

Automatic searches send the eligible question text to Bing, potentially followed by Wikipedia and Google News. Common personal phrases, identifiers, URLs and long numeric strings are filtered. This is a heuristic. Turn off Internet lookups before asking sensitive questions. The search service may log queries. AXON never sends a generated search prompt, model response or stored memories to the search service. Snippets are untrusted data and cannot invoke tools.
