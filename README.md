# DevBlog AutoDraft

**Claude Code plugin that auto-generates blog drafts from your development sessions and git changes, then saves them to Tistory as private posts.**

---

## Features

- 🤖 **AI-powered topic extraction** from your coding session and git history
- 📝 **Multi-topic selection** with interactive TUI (keyboard navigation)
- 🔒 **Job context isolation** ensures each draft uses only relevant evidence
- 🚀 **Two pipeline modes**: Fast (3 LLM calls, ~1min) or Full (5 calls, ~3min)
- 🔐 **Secret detection** with masking or blocking options
- 📤 **Tistory upload** as private/draft posts (no auto-publish)
- 🖼️ **Image placeholders** with descriptions for later manual addition

---

## Requirements

### System
- **Python 3.11+** (uses `tomllib` from standard library)
- **Git 2.x+**
- **Unix-like OS** (macOS, Linux) or Windows with `windows-curses`

### Tistory API
- Tistory blog account
- API access token (get from [Tistory API Management](https://www.tistory.com/guide/api/manage/list))

---

## Installation

### 1. Clone/Copy Plugin
```bash
# Option A: Clone this repo into Claude Code plugins directory
cd ~/.claude/plugins/
git clone https://github.com/yourusername/devblog-autodraft.git

# Option B: Copy plugin folder manually
cp -r devblog-autodraft ~/.claude/plugins/
```

### 2. Install Dependencies (Windows only)
```bash
# Windows: Install curses compatibility
pip install windows-curses

# Unix/macOS: No additional dependencies needed
```

### 3. Make Scripts Executable
```bash
cd ~/.claude/plugins/devblog-autodraft
chmod +x scripts/*
```

### 4. Configure Environment Variables
Add to your shell profile (`~/.bashrc`, `~/.zshrc`, etc.):

```bash
export TISTORY_ACCESS_TOKEN="your_access_token_here"
export TISTORY_BLOG_NAME="yourblog"  # Just the name, not full URL
```

Apply changes:
```bash
source ~/.bashrc  # or ~/.zshrc
```

### 5. Verify Installation
```bash
python3 --version  # Should show 3.11+
git --version      # Should show 2.x+
echo $TISTORY_ACCESS_TOKEN  # Should output your token
```

---

## Quick Start

### Basic Usage

1. **Work on your code** as usual in a git repository
2. **Commit your changes** (or at least have staged/working changes)
3. **Run the plugin** in Claude Code:
   ```
   /devblog
   ```

4. **Follow the interactive prompts**:
   - Select which git changes to analyze (default: last commit)
   - Review suggested blog topics (5-8 topics)
   - Use arrow keys + space to select topics (up to 3 by default)
   - Press Enter to generate drafts

5. **Wait for generation** (1-3 minutes per topic)

6. **Check results**:
   - Drafts uploaded to Tistory as **private posts**
   - URLs printed in final report
   - Local copies in `.devblog/runs/<run_id>/jobs/`

### Example Session

```
You: /devblog

Claude:
⏳ [0/6] Initializing run...
✓ Run ID: 20260121_143022

⏳ [1/6] Extracting session insights...
✓ Found 5 technical topics from session

⏳ [2/6] Collecting git context...
Which changes should be the basis for blog posts?
  [ ] Working tree (uncommitted files)
  [ ] Staged changes
  [x] Last 1 commit (default)
  [ ] Last 3 commits
  ↪ Selected: Last 1 commit
✓ Analyzed 75 lines across 2 files

⏳ [3/6] Recommending blog topics...
✓ Generated 8 topic suggestions

⏳ [4/6] Waiting for topic selection...

[TUI appears with topic list]
Select blog topics (↑↓: move, SPACE: toggle, ENTER: confirm, q: quit)
================================================================
[x] Fixing JWT Token Expiry in Production
[ ] Optimizing Database Query Performance
[x] Refactoring Auth Middleware for Testability

Selected: 2/8

✓ Selected 2 topics

⏳ [5/6] Generating drafts (1/2)...
  ↪ Job: fixing-jwt-token-expiry
  ↪ Running: Architect analysis
✓ Architect analysis complete
  ↪ Running: Writer draft
✓ Draft complete: fixing-jwt-token-expiry (1,234 words)

⏳ [5/6] Generating drafts (2/2)...
  ↪ Job: refactoring-auth-middleware
  ↪ Running: Architect analysis
✓ Architect analysis complete
  ↪ Running: Writer draft
✓ Draft complete: refactoring-auth-middleware (987 words)

⏳ [6/6] Uploading to Tistory...
  ↪ Uploading: fixing-jwt-token-expiry
✓ Published (private): https://yourblog.tistory.com/123
  ↪ Uploading: refactoring-auth-middleware
✓ Published (private): https://yourblog.tistory.com/124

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
║ ✓ Refactoring Auth Middleware for Testability
║   └─ https://yourblog.tistory.com/124 (private)
║   └─ 987 words, 3 code snippets, 1 image placeholder
╠════════════════════════════════════════════════════════════
║ Next steps:
║ 1. Review drafts on Tistory (they're private)
║ 2. Replace image placeholders if needed
║ 3. Publish when ready
╚════════════════════════════════════════════════════════════
```

---

## Configuration

### Config File: `config/devblog.config.toml`

```toml
[devblog]
runs_dir = ".devblog/runs"
max_topics_suggested = 8
max_posts_per_run = 3
mask_secrets = true
pipeline_mode = "fast"  # fast | full

[tistory]
enabled = true
visibility = 0  # 0=private (REQUIRED for v1)
category_id = 0
accept_comment = 0
content_type = "markdown"  # markdown | html

[image]
enabled = true
provider = "none"  # none | openai | gemini (v2 feature)
max_images_per_post = 2
placeholder_format = "comment"  # comment | markdown

[secrets]
patterns = [
    "(ACCESS_TOKEN|API_KEY|SECRET|PASSWORD)[\\s]*=[\\s]*[\"']([^\"']+)",
    "-----BEGIN (RSA |)PRIVATE KEY-----",
    "\\b[A-Fa-f0-9]{32,}\\b"
]
action = "mask"  # mask | block

[git]
include_working_tree = false
include_staged = false
include_last_commit = true
include_last_3_commits = false
max_diff_lines = 500
```

### Pipeline Modes

| Mode | Agents | LLM Calls | Time | Cost | Best For |
|------|--------|-----------|------|------|----------|
| **fast** | Architect + Writer | 3 per topic | ~1 min | ~$0.20 | Quick drafts, clear problems |
| **full** | Topic Miner + Architect + Researcher + Executor + Writer | 5 per topic | ~3 min | ~$0.50 | Complex topics, thorough analysis |

### Secret Handling

- **mask** (default): Replace secrets with `***` and continue upload
- **block**: Stop upload if secrets detected, warn user

---

## Project Structure

After running `/devblog`, you'll see:

```
your-project/
└── .devblog/
    └── runs/
        └── 20260121_143022/          # Run ID (timestamp)
            ├── metadata.json          # Run config and status
            ├── session_insights.json  # Extracted topics from session
            ├── git_status.txt         # Git status
            ├── git_log.txt            # Recent commits
            ├── git.md                 # Git summary with snippets
            ├── topics.json            # Suggested topics (5-8)
            ├── selected.json          # User-selected topic IDs
            └── jobs/
                ├── fixing-jwt-token-expiry/
                │   ├── inputs.md            # ISOLATED evidence for this topic only
                │   ├── draft.architect.md   # Architect analysis
                │   ├── draft.writer.md      # FINAL DRAFT (sent to Tistory)
                │   └── publish.tistory.json # Upload result (URL, post ID)
                └── refactoring-auth-middleware/
                    ├── inputs.md
                    ├── draft.architect.md
                    ├── draft.writer.md
                    └── publish.tistory.json
```

**Key Principle: Job Context Isolation**
- Each `jobs/<slug>/inputs.md` contains ONLY relevant evidence for that topic
- Writers cannot reference conversation history or other jobs
- This ensures focused, high-quality drafts

---

## Troubleshooting

### "No topics found"
**Cause**: Not enough meaningful changes in git history

**Solutions**:
- Make sure you've committed recent work
- Try selecting "Last 3 commits" instead of "Last 1 commit"
- Work on more substantial features before running `/devblog`

---

### "curses not available" (Windows)
**Cause**: Python `curses` module not available on Windows by default

**Solution**:
```bash
pip install windows-curses
```

---

### "Invalid access token" or "401 Unauthorized"
**Cause**: Tistory API token is missing, expired, or invalid

**Solutions**:
1. Check environment variable is set:
   ```bash
   echo $TISTORY_ACCESS_TOKEN
   ```

2. Verify token at [Tistory API Management](https://www.tistory.com/guide/api/manage/list)

3. Regenerate token if expired:
   - Go to Tistory settings
   - Navigate to "개발자 센터" (Developer Center)
   - Generate new access token
   - Update your environment variable

4. Restart your shell after updating `.bashrc`/`.zshrc`

---

### "Draft uploaded but images are placeholders"
**Cause**: This is expected behavior in v1 (no image generation yet)

**Solution**:
1. Go to your Tistory blog admin
2. Find the draft post (it's private)
3. Look for comments like:
   ```html
   <!-- IMAGE_PLACEHOLDER: Token expiry flow diagram
   Shows: Request → Middleware → Token validation → Error handling
   Purpose: Visual aid for understanding the validation sequence
   -->
   ```
4. Upload images manually or use design tools

**v2 Feature**: OpenAI/Gemini image generation will auto-replace placeholders

---

### "Selected diff is very large (1200 lines)"
**Cause**: Git diff exceeds `max_diff_lines` in config (default 500)

**Solutions**:
- Option A: Narrow your selection (use "Last 1 commit" instead of "Last 3")
- Option B: Increase limit in `config/devblog.config.toml`:
  ```toml
  [git]
  max_diff_lines = 2000
  ```
- Option C: Commit smaller, focused changes before running `/devblog`

---

### Upload retries then fails
**Cause**: Network issues or Tistory API downtime

**What happens**:
- Script automatically retries 3 times with exponential backoff (1s, 2s, 4s)
- If all retries fail, draft is saved locally

**Solution**:
1. Check your internet connection
2. Verify Tistory is accessible: https://www.tistory.com
3. Retry manually:
   ```bash
   scripts/tistory-upload .devblog/runs/<run_id>/jobs/<slug>/draft.writer.md
   ```

---

### "Detected secrets in draft"
**Cause**: Draft contains API keys, tokens, or other sensitive data

**What happens** (if `action = "mask"`):
```
⚠️  WARNING: Detected 2 potential secrets in draft:
  - API_KEY=sk_live_a7b3c...
  - ACCESS_TOKEN=ghp_3kL9m...

Action: mask
  [✓] Masked secrets with ***
```

**What happens** (if `action = "block"`):
```
🛑 BLOCKED: Draft contains secrets and config is set to block upload.
   Review: .devblog/runs/.../jobs/.../draft.writer.md
   Remove secrets and re-run.
```

**Solution**:
1. Review the draft file
2. Manually remove/redact secrets
3. Re-run upload:
   ```bash
   scripts/tistory-upload <draft.md>
   ```

---

## Advanced Usage

### Manual Script Execution

```bash
# Create new run
scripts/devblog-config ensure
# Output: {"run_id": "20260121_150000", "run_path": ".devblog/runs/20260121_150000"}

# Select topics interactively
scripts/devblog-select .devblog/runs/<run_id>/topics.json
# Output: [1, 3, 5]

# Upload single draft
scripts/tistory-upload .devblog/runs/<run_id>/jobs/<slug>/draft.writer.md
# Output: {"success": true, "post_id": "123", "url": "https://..."}
```

### Customizing Post Structure

Edit `skills/devblog/SKILL.md` → "Writer" section to change the blog post template.

Default structure:
1. Problem Context
2. Symptoms and Reproduction
3. Root Cause Analysis
4. Solution
5. Key Code Changes
6. Verification
7. Operational Checklist
8. Lessons Learned

### Adding Custom Secret Patterns

Edit `config/devblog.config.toml`:
```toml
[secrets]
patterns = [
    # Default patterns
    "(ACCESS_TOKEN|API_KEY|SECRET|PASSWORD)[\\s]*=[\\s]*[\"']([^\"']+)",

    # Add your custom patterns
    "mongodb://[^\\s]+",           # MongoDB connection strings
    "postgres://[^\\s]+",          # PostgreSQL URLs
    "Bearer [A-Za-z0-9\\-._~+/]+", # Bearer tokens
]
```

---

## Roadmap

### v1.0 (Current)
- [x] Session insights extraction
- [x] Git context collection
- [x] Interactive topic selection (TUI)
- [x] Fast/Full pipeline modes
- [x] Job context isolation
- [x] Tistory upload (private only)
- [x] Secret detection and masking
- [x] Image placeholders

### v1.1 (Next)
- [ ] HTML conversion improvements (better table/list support)
- [ ] Tag suggestions from topic analysis
- [ ] Draft preview before upload
- [ ] Batch upload resume (if interrupted)

### v2.0 (Future)
- [ ] OpenAI DALL-E image generation
- [ ] Gemini image generation
- [ ] Auto-replace image placeholders
- [ ] Medium/Velog platform support
- [ ] Custom post templates
- [ ] Multi-language support

---

## FAQ

### Q: Can I publish posts automatically?
**A**: No. v1 only saves as **private drafts** (`visibility=0`). You must manually review and publish from Tistory admin. This is by design to prevent accidental public posts.

### Q: Why are conversation transcripts not included?
**A**: To protect privacy and keep drafts focused. Instead, we extract "insights" (topic summaries) from the session, never raw dialogue.

### Q: How much does it cost per run?
**A**: Depends on mode and number of topics:
- Fast mode: ~$0.20 per topic (3 LLM calls)
- Full mode: ~$0.50 per topic (5 LLM calls)
- Example: 2 topics in fast mode = ~$0.40

### Q: Can I use this without Tistory?
**A**: Not in v1. Tistory is the only supported platform. v2 will add Medium/Velog.

### Q: What if I don't have git commits?
**A**: You need at least one of:
- Uncommitted changes (working tree)
- Staged changes
- Recent commits

The plugin analyzes code changes, so some git context is required.

### Q: Can I edit drafts before upload?
**A**: Currently no (v1.1 feature). Workaround:
1. Let upload complete
2. Edit the private post on Tistory
3. Or manually edit `.devblog/runs/.../draft.writer.md` and re-upload with:
   ```bash
   scripts/tistory-upload <edited_draft.md>
   ```

---

## Contributing

Contributions welcome! Please:
1. Fork the repo
2. Create a feature branch
3. Submit a pull request

**Priority areas:**
- Platform adapters (Medium, Velog)
- Image generation providers
- Post template variations
- Better HTML conversion

---

## License

MIT License - see LICENSE file

---

## Credits

Built for [Claude Code](https://claude.com/code) by developers who believe in frictionless blogging.

**Philosophy**: Your coding session contains blog-worthy stories. Extract them effortlessly, review privately, publish confidently.

---

## Support

- **Issues**: [GitHub Issues](https://github.com/yourusername/devblog-autodraft/issues)
- **Discussions**: [GitHub Discussions](https://github.com/yourusername/devblog-autodraft/discussions)
- **Documentation**: [skills/devblog/SKILL.md](skills/devblog/SKILL.md)

---

**Happy blogging! 📝✨**
