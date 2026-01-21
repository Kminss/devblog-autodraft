# Contributing to DevBlog AutoDraft

Thank you for considering contributing! Here's how you can help.

---

## Development Setup

1. Fork and clone the repo
2. Make scripts executable:
   ```bash
   chmod +x scripts/*
   ```
3. Set up test environment variables:
   ```bash
   export TISTORY_ACCESS_TOKEN="test_token"
   export TISTORY_BLOG_NAME="testblog"
   ```

---

## Areas for Contribution

### High Priority
- [ ] **Platform adapters**: Medium, Velog, Dev.to
- [ ] **Image generation**: OpenAI DALL-E integration
- [ ] **HTML conversion**: Better table/list support
- [ ] **Tests**: Unit tests for scripts

### Medium Priority
- [ ] **Post templates**: Alternative blog structures
- [ ] **Draft preview**: CLI preview before upload
- [ ] **Multi-language**: i18n support

### Nice to Have
- [ ] **Web dashboard**: Local web UI for topic selection
- [ ] **Analytics**: Track post performance
- [ ] **SEO optimization**: Auto-generate meta descriptions

---

## Code Style

- Python: Follow PEP 8
- Keep scripts standalone (no external dependencies beyond stdlib)
- Add comments for complex logic
- Use type hints where helpful

---

## Testing

Currently manual testing. To test locally:

```bash
# Create test run
scripts/devblog-config ensure test_run_001

# Test topic selection (requires JSON file)
echo '[{"id":1,"title":"Test Topic"}]' > topics.json
scripts/devblog-select topics.json

# Test upload (requires valid token)
echo "---
title: Test Post
tags: test
---

Test content" > draft.md
scripts/tistory-upload draft.md
```

---

## Pull Request Process

1. Create a feature branch: `git checkout -b feature/your-feature`
2. Make your changes
3. Test manually (automated tests coming in v1.1)
4. Update README if adding new features
5. Submit PR with clear description

---

## Reporting Issues

When reporting bugs, include:
- Python version (`python3 --version`)
- OS and version
- Full error message
- Steps to reproduce
- Contents of `.devblog/runs/<run_id>/metadata.json` if relevant

---

## Questions?

Open a [GitHub Discussion](https://github.com/yourusername/devblog-autodraft/discussions)

---

Happy hacking! 🚀
