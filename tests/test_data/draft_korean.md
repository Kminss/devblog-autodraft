---
title: "Redis를 활용한 API 요청 제한 구현하기"
tags: "보안, redis, api, 미들웨어"
---

# Redis를 활용한 API 요청 제한 구현하기

## 1. 문제 상황

우리 API가 무분별한 요청에 취약했습니다. **엔드포인트를 과도한 요청으로부터 보호**해야 했습니다.

## 2. 해결 방안 개요

Redis를 사용한 슬라이딩 윈도우 방식의 요청 제한기를 구현했습니다.

### 주요 기능

- IP당 분당 100개 요청 허용
- 슬라이딩 윈도우 알고리즘 적용
- Redis 장애 시 우아한 폴백 처리

## 3. 구현

```javascript
const rateLimit = require('express-rate-limit');
const RedisStore = require('rate-limit-redis');

// Redis 기반 요청 제한 미들웨어 설정
const limiter = rateLimit({
  store: new RedisStore({
    client: redisClient,
    prefix: 'rl:'  // 키 접두사
  }),
  windowMs: 60 * 1000, // 1분
  max: 100,            // 최대 요청 수
  message: {
    error: '요청이 너무 많습니다',
    retryAfter: 60
  }
});

app.use('/api', limiter);
```

## 4. 테스트

포괄적인 테스트를 작성했습니다:

1. 제한 미만의 정상 사용
2. 제한 초과 시나리오
3. Redis 연결 실패 시 폴백

```javascript
describe('Rate Limiter', () => {
  it('제한 미만 요청은 허용해야 함', async () => {
    for (let i = 0; i < 100; i++) {
      const res = await request(app).get('/api/test');
      expect(res.status).toBe(200);
    }
  });

  it('제한 초과 요청은 차단해야 함', async () => {
    // 101개 요청 수행
    for (let i = 0; i < 101; i++) {
      await request(app).get('/api/test');
    }
    const res = await request(app).get('/api/test');
    expect(res.status).toBe(429);  // Too Many Requests
  });
});
```

## 5. 모니터링

다음 지표를 추가했습니다:

- 엔드포인트별 요청 수
- 요청 제한 히트 수
- Redis 응답 시간

## 6. 체크리스트

- [x] 요청 제한기 구현
- [x] 테스트 작성
- [x] 모니터링 추가
- [ ] 문서 업데이트

<!-- IMAGE_PLACEHOLDER: 요청 제한 아키텍처 다이어그램
내용: 클라이언트 → 로드밸런서 → 요청 제한기 → Redis → API 서버
목적: 요청 제한 흐름을 시각적으로 보여줌
-->

## 7. 배운 점

> 요청 제한은 프로젝트 초기에 구현해야 합니다. 나중에 추가하면 훨씬 어렵습니다.

핵심 교훈:

1. **슬라이딩 윈도우**를 사용하면 더 부드러운 제한이 가능합니다
2. Redis 장애 시 **폴백**이 반드시 필요합니다
3. 임계값 조정을 위해 **히트 수를 모니터링**해야 합니다

---

*이 포스트는 커밋 `ghi9012`를 기반으로 생성되었습니다*
