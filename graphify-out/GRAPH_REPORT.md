# Graph Report - simple-rss  (2026-12-26)

## Corpus Check
- 154 files · ~21,692 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 651 nodes · 868 edges · 122 communities (55 shown, 67 thin omitted)
- Extraction: 87% EXTRACTED · 13% INFERRED · 0% AMBIGUOUS · INFERRED: 109 edges (avg confidence: 0.8)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `265e0455`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- [[_COMMUNITY_Community 0|Community 0]]
- [[_COMMUNITY_Community 2|Community 2]]
- [[_COMMUNITY_Community 3|Community 3]]
- [[_COMMUNITY_Community 4|Community 4]]
- [[_COMMUNITY_Community 5|Community 5]]
- [[_COMMUNITY_Community 6|Community 6]]
- [[_COMMUNITY_Community 7|Community 7]]
- [[_COMMUNITY_Community 8|Community 8]]
- [[_COMMUNITY_Community 9|Community 9]]
- [[_COMMUNITY_Community 10|Community 10]]
- [[_COMMUNITY_Community 11|Community 11]]
- [[_COMMUNITY_Community 12|Community 12]]
- [[_COMMUNITY_Community 13|Community 13]]
- [[_COMMUNITY_Community 14|Community 14]]
- [[_COMMUNITY_Community 15|Community 15]]
- [[_COMMUNITY_Community 16|Community 16]]
- [[_COMMUNITY_Community 18|Community 18]]
- [[_COMMUNITY_Community 19|Community 19]]
- [[_COMMUNITY_Community 20|Community 20]]
- [[_COMMUNITY_Community 21|Community 21]]
- [[_COMMUNITY_Community 22|Community 22]]
- [[_COMMUNITY_Community 23|Community 23]]
- [[_COMMUNITY_Community 24|Community 24]]
- [[_COMMUNITY_Community 25|Community 25]]
- [[_COMMUNITY_Community 26|Community 26]]
- [[_COMMUNITY_Community 27|Community 27]]
- [[_COMMUNITY_Community 28|Community 28]]
- [[_COMMUNITY_Community 29|Community 29]]
- [[_COMMUNITY_Community 30|Community 30]]
- [[_COMMUNITY_Community 31|Community 31]]
- [[_COMMUNITY_Community 32|Community 32]]
- [[_COMMUNITY_Community 33|Community 33]]
- [[_COMMUNITY_Community 34|Community 34]]
- [[_COMMUNITY_Community 35|Community 35]]
- [[_COMMUNITY_Community 36|Community 36]]
- [[_COMMUNITY_Community 37|Community 37]]
- [[_COMMUNITY_Community 38|Community 38]]
- [[_COMMUNITY_Community 39|Community 39]]
- [[_COMMUNITY_Community 40|Community 40]]
- [[_COMMUNITY_Community 41|Community 41]]
- [[_COMMUNITY_Community 42|Community 42]]
- [[_COMMUNITY_Community 43|Community 43]]
- [[_COMMUNITY_Community 44|Community 44]]
- [[_COMMUNITY_Community 45|Community 45]]
- [[_COMMUNITY_Community 46|Community 46]]
- [[_COMMUNITY_Community 48|Community 48]]
- [[_COMMUNITY_Community 50|Community 50]]
- [[_COMMUNITY_Community 53|Community 53]]
- [[_COMMUNITY_Community 54|Community 54]]
- [[_COMMUNITY_Community 55|Community 55]]
- [[_COMMUNITY_Community 56|Community 56]]
- [[_COMMUNITY_Community 57|Community 57]]
- [[_COMMUNITY_Community 58|Community 58]]
- [[_COMMUNITY_Community 59|Community 59]]
- [[_COMMUNITY_Community 60|Community 60]]
- [[_COMMUNITY_Community 61|Community 61]]
- [[_COMMUNITY_Community 63|Community 63]]
- [[_COMMUNITY_Community 64|Community 64]]
- [[_COMMUNITY_Community 65|Community 65]]
- [[_COMMUNITY_Community 66|Community 66]]
- [[_COMMUNITY_Community 86|Community 86]]
- [[_COMMUNITY_Community 90|Community 90]]
- [[_COMMUNITY_Community 91|Community 91]]
- [[_COMMUNITY_Community 92|Community 92]]
- [[_COMMUNITY_Community 93|Community 93]]
- [[_COMMUNITY_Community 97|Community 97]]
- [[_COMMUNITY_Community 99|Community 99]]
- [[_COMMUNITY_Community 100|Community 100]]
- [[_COMMUNITY_Community 102|Community 102]]
- [[_COMMUNITY_Community 103|Community 103]]
- [[_COMMUNITY_Community 104|Community 104]]
- [[_COMMUNITY_Community 107|Community 107]]
- [[_COMMUNITY_Community 108|Community 108]]
- [[_COMMUNITY_Community 109|Community 109]]
- [[_COMMUNITY_Community 110|Community 110]]
- [[_COMMUNITY_Community 111|Community 111]]
- [[_COMMUNITY_Community 112|Community 112]]
- [[_COMMUNITY_Community 113|Community 113]]
- [[_COMMUNITY_Community 114|Community 114]]
- [[_COMMUNITY_Community 115|Community 115]]
- [[_COMMUNITY_Community 116|Community 116]]
- [[_COMMUNITY_Community 118|Community 118]]
- [[_COMMUNITY_Community 120|Community 120]]
- [[_COMMUNITY_Community 123|Community 123]]

## God Nodes (most connected - your core abstractions)
1. `ce` - 94 edges
2. `User` - 36 edges
3. `ArticlesController` - 17 edges
4. `FoldersController` - 17 edges
5. `FeedsController` - 15 edges
6. `UsersController` - 13 edges
7. `Error` - 12 edges
8. `Current` - 11 edges
9. `t` - 11 edges
10. `ArticleReading` - 10 edges

## Surprising Connections (you probably didn't know these)
- `open_article_in_new_tab?()` --calls--> `Feed`  [INFERRED]
  app/helpers/articles_helper.rb → app/models/feed.rb
- `resume_session()` --calls--> `Session`  [INFERRED]
  app/controllers/concerns/authentication.rb → app/models/session.rb
- `start_new_session_for()` --calls--> `Session`  [INFERRED]
  app/controllers/concerns/authentication.rb → app/models/session.rb
- `terminate_session()` --calls--> `Session`  [INFERRED]
  app/controllers/concerns/authentication.rb → app/models/session.rb
- `render_content()` --calls--> `Feed`  [INFERRED]
  app/helpers/articles_helper.rb → app/models/feed.rb

## Import Cycles
- None detected.

## Communities (122 total, 67 thin omitted)

### Community 0 - "Community 0"
Cohesion: 0.60
Nodes (3): clear(), setVisible(), toggle()

### Community 2 - "Community 2"
Cohesion: 0.16
Nodes (3): AdminConstraint, SummarizeArticleJob, User

### Community 3 - "Community 3"
Cohesion: 0.13
Nodes (5): resume_session(), start_new_session_for(), terminate_session(), SessionsController, Session

### Community 4 - "Community 4"
Cohesion: 0.09
Nodes (4): Article, Client, Exporter, SaveArticleToRaindrop

### Community 7 - "Community 7"
Cohesion: 0.27
Nodes (10): connect(), destroyTomSelect(), destroyTomSelects(), disconnect(), fetchModels(), initTomSelect(), providerChanged(), setTesting() (+2 more)

### Community 8 - "Community 8"
Cohesion: 0.15
Nodes (9): open_article_in_new_tab?(), render_content(), render_image(), render_youtube_actions(), render_youtube_content(), render_youtube_description(), render_youtube_hero(), Feed (+1 more)

### Community 9 - "Community 9"
Cohesion: 0.32
Nodes (4): getContent(), startSpeech(), togglePlayPause(), updatePlayPauseButton()

### Community 10 - "Community 10"
Cohesion: 0.46
Nodes (7): get_session(), main(), page_error(), Closed-loop HTTP client for bin/benchmark. Uses only the Python standard library, request(), run_stage(), snapshot()

### Community 11 - "Community 11"
Cohesion: 0.06
Nodes (11): UsersController, ApplicationJob, Current, RaindropController, ApiError, Error, RateLimited, TokenRefreshed (+3 more)

### Community 12 - "Community 12"
Cohesion: 0.60
Nodes (3): disconnect(), markAsRead(), stopWatching()

### Community 13 - "Community 13"
Cohesion: 0.39
Nodes (6): closeDrawer(), dismissBackdrop(), drawerClosed(), resize(), toggleDesktop(), toggleShortcut()

### Community 18 - "Community 18"
Cohesion: 0.50
Nodes (3): confirmButton, dialog, messageElement

### Community 44 - "Community 44"
Cohesion: 0.17
Nodes (11): command, enabled, type, mcp, grepika, tilth, plugin, $schema (+3 more)

### Community 53 - "Community 53"
Cohesion: 0.36
Nodes (4): connect(), syncSelectAll(), toggleAll(), updateSelection()

### Community 63 - "Community 63"
Cohesion: 0.12
Nodes (4): e(), le(), S, t

### Community 103 - "Community 103"
Cohesion: 0.29
Nodes (3): reading_item_options(), render_summary(), SummarizeArticle

### Community 104 - "Community 104"
Cohesion: 0.15
Nodes (4): HomeController, reading_list_path(), ArticlePage, ArticleReading

## Knowledge Gaps
- **35 isolated node(s):** `$schema`, `type`, `enabled`, `command`, `type` (+30 more)
  These have ≤1 connection - possible missing edges or undocumented components.
- **67 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `User` connect `Community 2` to `Community 99`, `Community 6`, `Community 103`, `Community 104`, `Community 11`, `Community 112`, `Community 50`, `Community 115`, `Community 86`?**
  _High betweenness centrality (0.062) - this node is a cross-community bridge._
- **Why does `Error` connect `Community 11` to `Community 99`, `Community 104`, `Community 108`, `Community 50`, `Community 116`?**
  _High betweenness centrality (0.029) - this node is a cross-community bridge._
- **Why does `ce` connect `Community 15` to `Community 63`?**
  _High betweenness centrality (0.024) - this node is a cross-community bridge._
- **Are the 28 inferred relationships involving `User` (e.g. with `.set_current_user()` and `.matches?()`) actually correct?**
  _`User` has 28 INFERRED edges - model-reasoned connections that need verification._
- **What connects `$schema`, `type`, `enabled` to the rest of the system?**
  _36 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Community 3` be split into smaller, more focused modules?**
  _Cohesion score 0.1323529411764706 - nodes in this community are weakly interconnected._
- **Should `Community 4` be split into smaller, more focused modules?**
  _Cohesion score 0.09230769230769231 - nodes in this community are weakly interconnected._