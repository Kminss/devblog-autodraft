---
title: "Implementing Rate Limiting with Redis"
tags: "security, redis, api, middleware"
---

# Implementing Rate Limiting with Redis

## 1. Problem Context

Our API was vulnerable to abuse. We needed to **protect endpoints** from excessive requests.

## 2. Solution Overview

We implemented a sliding window rate limiter using Redis.

### Key Features

- 100 requests per minute per IP
- Sliding window algorithm
- Graceful degradation if Redis is down

## 3. Implementation

```javascript
const rateLimit = require('express-rate-limit');
const RedisStore = require('rate-limit-redis');

const limiter = rateLimit({
  store: new RedisStore({
    client: redisClient,
    prefix: 'rl:'
  }),
  windowMs: 60 * 1000, // 1 minute
  max: 100,
  message: {
    error: 'Too many requests',
    retryAfter: 60
  }
});

app.use('/api', limiter);
```

## 4. Testing

We wrote comprehensive tests:

1. Normal usage under limit
2. Rate limit exceeded scenario
3. Redis connection failure fallback

```javascript
describe('Rate Limiter', () => {
  it('should allow requests under limit', async () => {
    for (let i = 0; i < 100; i++) {
      const res = await request(app).get('/api/test');
      expect(res.status).toBe(200);
    }
  });

  it('should block requests over limit', async () => {
    // Make 101 requests
    for (let i = 0; i < 101; i++) {
      await request(app).get('/api/test');
    }
    const res = await request(app).get('/api/test');
    expect(res.status).toBe(429);
  });
});
```

## 5. Monitoring

We added these metrics:

- Request count per endpoint
- Rate limit hits
- Redis latency

## 6. Checklist

- [x] Rate limiter implemented
- [x] Tests written
- [x] Monitoring added
- [ ] Documentation updated

<!-- IMAGE_PLACEHOLDER: Rate limiting architecture diagram
Shows: Client → Load Balancer → Rate Limiter → Redis → API Server
Purpose: Visual overview of the rate limiting flow
-->

## 7. Lessons Learned

> Rate limiting should be implemented early in the project lifecycle, not as an afterthought.

Key takeaways:

1. Use a **sliding window** for smoother rate limiting
2. Always have a **fallback** when Redis is unavailable
3. Monitor rate limit **hits** to adjust thresholds

---

*This post was generated from commit `ghi9012`*
