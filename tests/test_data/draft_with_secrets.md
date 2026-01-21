---
title: "Fixing JWT Token Expiry in Production"
tags: "authentication, jwt, debugging, nodejs"
---

# Fixing JWT Token Expiry in Production

## 1. Problem Context

Our authentication system was failing intermittently. Users reported being logged out randomly.

## 2. Configuration

Here's our auth config (THIS CONTAINS TEST SECRETS FOR TESTING):

```javascript
const config = {
  API_KEY = "sk-proj-abc123def456ghi789jkl012mno345pqr678"
  ACCESS_TOKEN = "ghp_1234567890abcdefghijklmnopqrstuvwxyz12"
  SECRET_KEY = "super_secret_password_12345"
};
```

## 3. Root Cause

The token validation wasn't checking expiry properly.

## 4. Solution

```javascript
function validateToken(token) {
  // Check expiry before validation
  if (Date.now() > token.expiresAt) {
    throw new TokenExpiredError();
  }
  return jwt.verify(token, SECRET);
}
```

## 5. Database Connection

We also updated our database config:

```
DATABASE_URL=postgres://user:password123@localhost:5432/mydb
REDIS_URL=redis://:myredispassword@localhost:6379
```

## 6. Verification

Tests pass after the fix.

<!-- IMAGE_PLACEHOLDER: Token expiry flow diagram
Shows: Request → Middleware → Token validation → Expiry check
Purpose: Visual aid for understanding the validation sequence
-->

## 7. Lessons Learned

Always validate token expiry explicitly!
