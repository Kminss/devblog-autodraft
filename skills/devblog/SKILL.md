# DevBlog AutoDraft Skill

**Purpose**: Generate publication-ready blog drafts from development sessions and git changes, then save to Tistory as private posts.

**Command**: `/devblog`

---

## Execution Rules

### CRITICAL CONSTRAINTS

1. **NO CONVERSATION COPY-PASTE**: Never include raw conversation transcripts in drafts
2. **JOB CONTEXT ISOLATION**: Each topic gets its own `jobs/<slug>/inputs.md` with ONLY relevant evidence
3. **INSIGHTS ONLY**: Use summarized session insights, not raw dialogue
4. **SNIPPET FOCUS**: Include key code snippets, not entire diffs
5. **PRIVATE ONLY**: Always upload with `visibility=0` (private/draft)
6. **IMAGE PLACEHOLDERS**: If no API key, use `<!-- IMAGE_PLACEHOLDER: description -->` format

### PIPELINE MODES

**Fast Mode** (default, 3 LLM calls per topic, ~1min, ~$0.20):
- Architect analysis → Writer draft → Upload

**Full Mode** (5 LLM calls per topic, ~3min, ~$0.50):
- Topic Miner → Architect → Researcher → Executor → Writer → Upload

Mode is set in `config/devblog.config.toml` under `[devblog] pipeline_mode`.

---

## Execution Pipeline

### Step 0: Initialize Run

```bash
RESULT=$(scripts/devblog-config ensure)
RUN_ID=$(echo $RESULT | jq -r '.run_id')
RUN_PATH=$(echo $RESULT | jq -r '.run_path')
```

Output:
```
⏳ [0/6] Initializing run...
✓ Run ID: 20260121_143022
```

### Step 1: Session Insights Extraction

**Ask Claude (self-query):**
```
Based on our current session, extract the top 5 technical topics we discussed.
For each topic, provide:
- One-sentence description
- Key technologies/concepts involved
- Why it's blog-worthy

Format as JSON array with fields: topic, description, technologies, rationale.
Do NOT include raw conversation text, only topic summaries.
```

Save result to `$RUN_PATH/session_insights.json`.

Output:
```
⏳ [1/6] Extracting session insights...
✓ Found 5 technical topics from session
```

**Error Handling**:
- If no meaningful topics: "No significant technical topics detected in session. Consider working on code first, then run /devblog."

### Step 1.5: Git Context Collection

**Use the `devblog-git` script:**
```bash
# Interactive mode (TUI for scope selection)
scripts/devblog-git "$RUN_PATH" --interactive --json

# Or non-interactive with explicit scope
scripts/devblog-git "$RUN_PATH" --scope last1,staged --json
```

**What the script does:**
1. Checks if current directory is a git repository
2. Collects git status and log
3. Shows TUI for scope selection (if --interactive):
   - Working tree (uncommitted files)
   - Staged changes
   - Last 1 commit (default)
   - Last 3 commits
4. Collects diffs for selected scopes
5. Generates `git.md` summary with key snippets

**Generated files:**
- `$RUN_PATH/git_status.txt` - porcelain status
- `$RUN_PATH/git_log.txt` - recent commits
- `$RUN_PATH/git_scopes.json` - selected scopes
- `$RUN_PATH/diff_*.txt` - diff files per scope
- `$RUN_PATH/git.md` - **summary with key snippets**

**Output:**
```json
{
  "success": true,
  "output_dir": ".devblog/runs/20260121_143022",
  "scopes": ["last1"],
  "files_generated": ["git_status.txt", "git_log.txt", "git_scopes.json", "git.md", "diff_last1.txt"]
}
```

**Create git summary:**
Analyze the collected diffs and create `$RUN_PATH/git.md`:
```markdown
# Git Context Summary

## Selected Scope
- [x] Last 1 commit

## Recent Commits
- abc1234 Fix authentication token expiry (2 hours ago)
- def5678 Add user session middleware (4 hours ago)

## Changed Files (Last Commit)
- src/auth/token.js (+45, -12)
- tests/auth.test.js (+30, -0)

## Key Changes (Snippets Only)
### src/auth/token.js
```js
function validateToken(token) {
  // NEW: Check expiry before validation
  if (Date.now() > token.expiresAt) {
    throw new TokenExpiredError();
  }
  return jwt.verify(token, SECRET);
}
```

**Total lines changed: 75**
**Insight: Token expiry handling added**
```

Output:
```
⏳ [2/6] Collecting git context...
  ↪ Selected: Last 1 commit
✓ Analyzed 75 lines across 2 files
```

**Error Handling**:
- No git repo: "Not a git repository. /devblog requires git history."
- No changes selected: "No changes selected. Cannot generate topics without code context."
- Diff too large (>500 lines per config): "Selected diff is very large (1200 lines). Consider narrowing scope."

### Step 2: Topic Recommendation

**Prompt for Topic Miner:**
```
You are Topic Miner. Suggest 5-8 blog-worthy topics from the provided evidence.

INPUT EVIDENCE:
1. Session Insights: <session_insights.json>
2. Git Summary: <git.md>

OUTPUT FORMAT (JSON only, no extra text):
[
  {
    "id": 1,
    "title": "Fixing JWT Token Expiry in Production",
    "rationale": "Common auth bug, clear before/after, production impact story",
    "include": {
      "commits": ["abc1234"],
      "files": ["src/auth/token.js"],
      "snippets_hint": "validateToken function comparison"
    },
    "placeholders": [
      "Token expiry flow diagram",
      "Before/after comparison chart"
    ],
    "tags": ["authentication", "jwt", "debugging", "nodejs"]
  }
]

RULES:
- Minimum 3, maximum 8 topics
- Each topic must reference specific commits/files from git.md
- Each topic must have clear technical value
- Prioritize: 1) Error resolutions 2) Performance fixes 3) Refactorings 4) New features
- If evidence is too thin, return fewer topics with honest rationale
```

Save output to `$RUN_PATH/topics.json`.

Output:
```
⏳ [3/6] Recommending blog topics...
✓ Generated 8 topic suggestions
```

**Error Handling**:
- 0 topics returned: "Unable to find blog-worthy topics in current changes. Try working on more substantial features."
- Invalid JSON: Retry once, then fail with "Topic generation failed, please try again."

### Step 3: User Topic Selection

```bash
scripts/devblog-select $RUN_PATH/topics.json > $RUN_PATH/selected.json
```

User sees TUI:
```
Select blog topics (↑↓: move, SPACE: toggle, ENTER: confirm, q: quit)
================================================================
[ ] Fixing JWT Token Expiry in Production
[x] Optimizing Database Query Performance
[ ] Refactoring Auth Middleware for Testability
[x] Adding Graceful Shutdown to Express Server
[ ] Implementing Request Rate Limiting

Selected: 2/5
```

Output:
```
⏳ [4/6] Waiting for topic selection...
✓ Selected 2 topics
```

**Error Handling**:
- User quits (q): "Topic selection cancelled."
- No selection: "No topics selected. Exiting."
- Exceeds max_posts_per_run (default 3): "You selected 5 topics, but max is 3. Please select fewer."

### Step 4: Job Creation and Analysis

For each selected topic:

#### 4.1 Create Job Folder
```bash
SLUG=$(echo "$TITLE" | sed 's/[^a-zA-Z0-9]/-/g' | tr '[:upper:]' '[:lower:]')
JOB_PATH="$RUN_PATH/jobs/$SLUG"
mkdir -p "$JOB_PATH"
```

#### 4.2 Create Inputs (ISOLATED CONTEXT)
`$JOB_PATH/inputs.md`:
```markdown
# Input Evidence for: "Fixing JWT Token Expiry in Production"

## Allowed Evidence
This job may ONLY use the evidence below. Do NOT infer, guess, or reference conversation history.

## From Session Insights
- Topic: JWT token validation improvements
- Technologies: Node.js, jsonwebtoken, Express
- Rationale: Production bug fix with clear impact

## From Git (Commit abc1234)
### Changed Files
- src/auth/token.js (+45, -12)

### Key Snippet
```js
// BEFORE (implicit, from git history)
function validateToken(token) {
  return jwt.verify(token, SECRET);
}

// AFTER (from commit abc1234)
function validateToken(token) {
  if (Date.now() > token.expiresAt) {
    throw new TokenExpiredError();
  }
  return jwt.verify(token, SECRET);
}
```

### Commit Message
"Fix authentication token expiry - add explicit check before JWT verification"

## Placeholders Planned
1. Token expiry flow diagram
2. Before/after comparison chart

## Tags
authentication, jwt, debugging, nodejs
```

#### 4.3 Run Analysis (Depends on Pipeline Mode)

**FAST MODE:**

**Architect Only:**
```
You are Architect. Analyze the evidence in inputs.md.

OUTPUT FORMAT (Markdown):
# Architect Analysis

## Summary (2-3 sentences)

## Root Cause

## Solution Approach

## Code Before/After (if applicable)

## What Writer Should Include
- Specific sections needed
- Tone guidance
- Key technical points

## Image Suggestions
1. [Description of helpful diagram/chart]

RULES:
- Reference ONLY evidence in inputs.md
- No speculation beyond provided code
- Be technical and precise
```

Save to `$JOB_PATH/draft.architect.md`.

**FULL MODE:**

Run Architect + Researcher + Executor (see full prompts in Appendix).

Output:
```
⏳ [5/6] Generating drafts (1/2)...
  ↪ Job: fixing-jwt-token-expiry
  ↪ Running: Architect analysis
✓ Architect analysis complete
  ↪ Running: Writer draft
⏳ [5/6] Generating drafts (2/2)...
  ↪ Job: optimizing-database-query
  ↪ Running: Architect analysis
✓ Architect analysis complete
  ↪ Running: Writer draft
✓ All drafts complete
```

#### 4.4 Writer (Final Draft)

**Check language setting from config:**
```bash
LANGUAGE=$(grep 'language = ' config/devblog.config.toml | cut -d'"' -f2)
# Default: "ko" (Korean)
```

**Prompt (Korean - default):**
```
You are Writer. 분석 결과를 바탕으로 발행 가능한 블로그 포스트를 작성하세요.

⚠️ 중요: 모든 내용은 반드시 한국어로 작성합니다. 코드와 기술 용어는 원문 유지합니다.

INPUT:
- inputs.md (근거 자료)
- draft.architect.md (분석 결과)

OUTPUT FORMAT (Markdown with frontmatter):
---
title: "프로덕션 환경에서 JWT 토큰 만료 문제 해결하기"
tags: "인증, jwt, 디버깅, nodejs"
---

# 프로덕션 환경에서 JWT 토큰 만료 문제 해결하기

## 1. 문제 상황
[무엇이 문제였고, 왜 중요한지]

## 2. 증상 및 재현 방법
[어떻게 나타났는지, 재현 단계]

## 3. 원인 분석
[왜 발생했는지, 아키텍처 맥락]

## 4. 해결 방법
[어떻게 해결했는지, 결정 근거]

## 5. 핵심 코드 변경
[핵심 코드 스니펫과 설명]

```javascript
// 코드는 원문 유지, 주석은 한국어로
function validateToken(token) {
  // 검증 전 만료 여부 확인
  if (Date.now() > token.expiresAt) {
    throw new TokenExpiredError();
  }
  return jwt.verify(token, SECRET);
}
```

## 6. 검증
[테스트 방법, 재발 방지책]

## 7. 운영 체크리스트
- [ ] 모니터링: [어떤 지표를 봐야 하는지]
- [ ] 로깅: [무엇을 로깅해야 하는지]
- [ ] 롤백: [문제 시 롤백 방법]

## 8. 배운 점
[핵심 교훈, 베스트 프랙티스]

<!-- IMAGE_PLACEHOLDER: 토큰 만료 처리 흐름도
내용: 요청 → 미들웨어 → 토큰 검증 → 만료 확인 → 성공/에러 흐름
목적: 검증 순서를 시각적으로 이해하기 위한 다이어그램
-->

필수 규칙:
1. 대화 원문 금지 - 인사이트와 분석 결과만 사용
2. inputs.md의 사실만 - 추측 금지
3. 이미지 플레이스홀더 유지 - <!-- IMAGE_PLACEHOLDER: 설명 --> 형식
4. 코드 스니펫만 - 전체 파일 덤프 금지
5. 기술 독자 대상 - 간결하고 정확하게
6. 한국어로 작성 - 코드와 기술 용어(함수명, 변수명 등)는 원문 유지
```

**Prompt (English - if language="en"):**
```
You are Writer. Create a publication-ready blog post from the analysis.
[... English version as before ...]
```

Save to `$JOB_PATH/draft.writer.md`.

#### 4.5 Secret Detection

**Use the `devblog-secrets` script:**
```bash
# Check only (returns JSON report)
scripts/devblog-secrets "$JOB_PATH/draft.writer.md" --action check

# Mask secrets and output to new file
scripts/devblog-secrets "$JOB_PATH/draft.writer.md" --action mask -o "$JOB_PATH/draft.masked.md"

# Block if secrets found (exit code 1)
scripts/devblog-secrets "$JOB_PATH/draft.writer.md" --action block
```

**Output (check mode):**
```json
{
  "file": "jobs/fixing-jwt-token-expiry/draft.writer.md",
  "secrets_found": 2,
  "findings": [
    {"line": 45, "match": "API_KEY=sk_live_a7b3c...", "pattern_hint": "(ACCESS_TOKEN|API_KEY|SECRET..."},
    {"line": 67, "match": "ghp_3kL9mNpQrStUvWxYz...", "pattern_hint": "\\b(ghp|gho|ghu|ghs|ghr)_..."}
  ],
  "action_required": true
}
```

**Actions based on config `[secrets] action`:**
- `mask`: Replace secrets with `****` and continue
- `block`: Stop upload, return error

Output (per job):
```
✓ Draft complete: fixing-jwt-token-expiry (1,234 words)
  ⚠️  2 secrets masked
```

### Step 5: Tistory Upload

**Use the `tistory-upload` script with integrated features:**
```bash
# Standard upload (auto-converts markdown to HTML, checks secrets)
scripts/tistory-upload "$JOB_PATH/draft.writer.md" --check-secrets

# Dry run (shows what would be uploaded)
scripts/tistory-upload "$JOB_PATH/draft.writer.md" --dry-run

# Save HTML for debugging
scripts/tistory-upload "$JOB_PATH/draft.writer.md" --output-html "$JOB_PATH/draft.html"
```

**The script automatically:**
1. Extracts frontmatter (title, tags)
2. Checks for secrets (if --check-secrets or config action=block)
3. Masks secrets if found (when action=mask)
4. Converts markdown to HTML (code blocks, headings, lists, links, etc.)
5. Uploads to Tistory API with visibility=0 (always private)
6. Retries up to 3 times with exponential backoff

**Output:**
```json
{
  "success": true,
  "post_id": "123",
  "url": "https://yourblog.tistory.com/123",
  "visibility": 0,
  "file": "jobs/fixing-jwt-token-expiry/draft.writer.md",
  "title": "Fixing JWT Token Expiry in Production"
}
```

Output:
```
⏳ [6/6] Uploading to Tistory...
  ↪ Uploading: fixing-jwt-token-expiry
✓ Published (private): https://yourblog.tistory.com/123
  ↪ Uploading: optimizing-database-query
⚠️  Upload failed (HTTP 500), retrying in 1s...
✓ Published (private): https://yourblog.tistory.com/124
```

**Error Handling:**
- Network failure: 3 retries with exponential backoff (1s, 2s, 4s)
- API error: Log error, save draft locally, continue with other topics
- Auth failure: Stop entire run, show clear error about missing/invalid credentials

### Step 6: Final Report

```
╔════════════════════════════════════════════════════════════
║ DevBlog Run Complete: 20260121_143022
╠════════════════════════════════════════════════════════════
║ Topics selected: 2
║ Drafts generated: 2
║ Upload results: 2 success, 0 failed
╠════════════════════════════════════════════════════════════
║ ✓ Fixing JWT Token Expiry in Production
║   └─ https://yourblog.tistory.com/123 (private)
║   └─ 1,234 words, 2 code snippets, 2 image placeholders
║
║ ✓ Optimizing Database Query Performance
║   └─ https://yourblog.tistory.com/124 (private)
║   └─ 987 words, 3 code snippets, 1 image placeholder
╠════════════════════════════════════════════════════════════
║ Next steps:
║ 1. Review drafts on Tistory (they're private)
║ 2. Replace image placeholders if needed
║ 3. Publish when ready
╠════════════════════════════════════════════════════════════
║ Run artifacts: .devblog/runs/20260121_143022/
╚════════════════════════════════════════════════════════════
```

**If any failures:**
```
║ ⚠️  1 topic failed
║
║ ✗ Adding Graceful Shutdown to Express Server
║   └─ Error: Tistory API returned 401 (Invalid access token)
║   └─ Draft saved: .devblog/runs/.../jobs/adding-graceful-shutdown/draft.writer.md
║   └─ Manual upload: scripts/tistory-upload <draft.md>
```

---

## Appendix A: Full Mode Agent Prompts

### Researcher
```
You are Researcher. Provide best practices and operational guidance.

OUTPUT FORMAT (Markdown):
# Researcher Analysis

## Best Practices
[Relevant patterns for this problem space]

## Common Pitfalls
[What to avoid, known gotchas]

## Testing Strategy
[How to test, edge cases]

## Operations Checklist
- Monitor: [Metrics to track]
- Logs: [What to log]
- Alerts: [When to alert]
- Rollback: [Recovery procedure]

RULES:
- NO WEB RESEARCH - use existing knowledge only
- Stay focused on evidence in inputs.md
```

### Executor
```
You are Executor. Plan implementation and verification.

OUTPUT FORMAT (Markdown):
# Executor Plan

## Implementation Steps (8-14 steps)
1. [Concrete action]
2. [Concrete action]
...

## Verification
[How to confirm it works]

## Rollback Plan
[How to revert if needed]

RULES:
- Be specific and actionable
- Assume technical reader
```

---

## Appendix B: Environment Checklist

Before running `/devblog`, ensure:

**Required:**
- [ ] `TISTORY_ACCESS_TOKEN` set
- [ ] `TISTORY_BLOG_NAME` set
- [ ] Python 3.11+ installed
- [ ] Git repository (not required to be clean)

**Optional:**
- [ ] `OPENAI_API_KEY` for image generation (v2)
- [ ] `GEMINI_API_KEY` for image generation (v2)

**Verify:**
```bash
python3 --version  # Should be 3.11+
git --version      # Should be 2.x+
echo $TISTORY_ACCESS_TOKEN  # Should output token
```

---

## Appendix C: Troubleshooting

### "No topics found"
- Ensure you've made meaningful code changes
- Check git log has recent commits
- Try selecting broader git scope (last 3 commits)

### "curses not available" (Windows)
```bash
pip install windows-curses
```

### "Invalid access token"
1. Check `TISTORY_ACCESS_TOKEN` is set correctly
2. Verify token hasn't expired at https://www.tistory.com/guide/api/manage/list
3. Regenerate token if needed

### "Draft upload succeeded but image placeholders remain"
This is expected in v1. To add images:
1. Go to Tistory editor for the post
2. Find `<!-- IMAGE_PLACEHOLDER: description -->` comments
3. Upload images manually or use image generation API (v2 feature)

---

## Version History

**v1.0.0** (2026-01-21)
- Initial release
- Fast/Full pipeline modes
- Tistory upload only
- Manual image placeholder handling
