---
name: insecure-defaults
description: Audit files, directories, or repos for insecure default configurations (fallback secrets, default credentials, fail-open switches, weak crypto, permissive access, debug leakage) using Trail of Bits reference checklists and trace-before-report verification.
---

# Insecure Defaults Audit (Trail of Bits Checklists)

Audit configuration files, code paths, and deployment manifests for security-relevant defaults that fail open or ship weak/hardcoded values.

## 1. Check Reference Checklists

Before scanning, load the category patterns from `./references/` alongside this skill:
- `references/fallback-secrets.md` — hardcoded fallback JWT/session/signing secrets (`os.getenv("SECRET") or "dev"`)
- `references/default-credentials.md` — seeded admin/default accounts or static test passwords
- `references/fail-open-security.md` — auth/CSRF/TLS/rate-limit checks defaulting to bypass (`REQUIRE_AUTH=false`, `verify=False`)
- `references/weak-crypto.md` — MD5/SHA1 password hashing, ECB mode, non-CSPRNG tokens (`random.*` / `Math.random`)
- `references/permissive-access.md` — `0o666`/`0o777`, `ACL='public-read'`, `0.0.0.0/0`, wildcard CORS with credentials
- `references/debug-features.md` — `DEBUG=True`, stack traces (`traceback.format_exc()`) or env/secret leakage in responses

## 2. Trace Before Reporting (Refuting Verifier)

Never report a regex or pattern hit blindly. For every candidate:
1. Verify it lies inside the requested scope (exclude test fixtures unless specifically auditing tests).
2. Trace the value from definition to the security boundary it governs (signature check, auth middleware, encryption call, bind socket, HTTP response).
3. Confirm whether an upstream guard, non-security usage (e.g., cache key hash vs password hash), or required startup check prevents exploitation.
4. Report only confirmed, security-impacting findings with exact file paths, line numbers, reachability trace, and least-disruptive remediation.
