# Frontend handover

| | |
|---|---|
| Base URL | `https://172.16.20.45:8443` (same network only) |
| Contract version | **1.2.0** |
| Full reference | [API.html](API.html): every route, field and error code. Open it in a browser |
| Contract file | [openapi.yaml](openapi.yaml), for code generators and the mock |
| Changes | [CHANGELOG.md](CHANGELOG.md) |
| Still undecided | [OPEN-QUESTIONS.md](OPEN-QUESTIONS.md). Do not assume an answer |

All data here is demo data. Never type a real person's data into it. Passwords are not in this folder: you get them separately.

## 1. Trust the certificate

The server's certificate is signed by a private CA, [annexe-ca.crt](annexe-ca.crt). It is public, and it can only vouch for `localhost` and the backend's own addresses. Check that you have the right file; ask for the SHA-256 fingerprint and compare:

```sh
openssl x509 -in annexe-ca.crt -noout -fingerprint -sha256
```

Do not turn certificate checks off (`-k`, `secure: false`, `NODE_TLS_REJECT_UNAUTHORIZED=0`).

**For your dev server**, which is all that web development needs, set this **before** starting it:

```sh
export NODE_EXTRA_CA_CERTS="$PWD/annexe-ca.crt"      # macOS, Linux
$env:NODE_EXTRA_CA_CERTS = "$PWD\annexe-ca.crt"      # Windows PowerShell
```

A `.env` file does not work for this: Node reads it too late.

**For a browser or tool that calls the base URL directly:**

| Where | Command |
|---|---|
| Windows (Chrome, Edge) | `certutil -user -addstore Root annexe-ca.crt` |
| macOS | `security add-trusted-cert -r trustRoot -k ~/Library/Keychains/login.keychain-db annexe-ca.crt` |
| Debian, Ubuntu (system, curl) | `sudo cp annexe-ca.crt /usr/local/share/ca-certificates/ && sudo update-ca-certificates` |
| Firefox | Settings, Certificates, View certificates, Authorities, Import |

Remove it when the project is over.

## 2. Test the connection

```sh
curl --cacert annexe-ca.crt https://172.16.20.45:8443/api/auth/me
```

The right answer is a 401 with `"code":"not_signed_in"`. On Windows use `curl.exe`; if it complains about revocation, add `--ssl-revoke-best-effort`.

| You see | Meaning |
|---|---|
| Timeout or "connection refused" | Not on the same network, the backend is stopped, or its address changed |
| Certificate error | Wrong or missing `--cacert` |

## 3. Web: proxy `/api`

The backend sends no CORS headers, so the page and the API must have the same address. Call relative URLs (`fetch('/api/auth/me')`) and let your dev server forward `/api`. Open the dev server as `http://localhost:…`, not by an IP address: the session cookie is `Secure`, and browsers accept it over plain HTTP only on `localhost`. This was tested in Chrome with both setups below; Firefox and Safari were not tested.

Keep `changeOrigin` false. Changing the `Host` header makes every write answer 403 `cross_site`.

**Vite** (`vite.config.js`):

```js
export default {
  server: {
    proxy: {
      '/api': { target: 'https://172.16.20.45:8443', changeOrigin: false, secure: true },
    },
  },
}
```

**Next.js** (`next.config.mjs`):

```js
export default {
  async rewrites() {
    return [{ source: '/api/:path*', destination: 'https://172.16.20.45:8443/api/:path*' }]
  },
}
```

## 4. Signing in

`POST /api/auth/login` with JSON `{"username": "…", "password": "…", "client": "web"}`.

**Web** (`client: "web"`, the default). The answer sets the `__Host-session` cookie (HttpOnly, Secure, SameSite=Lax) and contains no token. The browser sends it by itself; store nothing. It lasts 12 h.

**Mobile app** (`client: "mobile"`). The answer contains `token` and `expiresAt`. Keep the token in the Keychain or Keystore and send `Authorization: Bearer <token>`. It lasts 12 h, or 30 days for a `kiosk` account.

Then, for both:

- `GET /api/auth/me` gives the roles: choose the screens from them.
- If `mustChangePassword` is true, show the password screen. Until then everything except `me`, `logout` and `PUT /api/auth/password` answers 403 `password_change_required`.
- `POST /api/auth/logout` ends the session.

```sh
curl --cacert annexe-ca.crt https://172.16.20.45:8443/api/auth/login \
  -H 'Content-Type: application/json' \
  -d '{"username":"reception1","password":"PASSWORD","client":"mobile"}'
```

**A phone or emulator** must be on the same network and trust the CA. Android apps ignore user-installed CAs unless a debug build allows them in `network_security_config`. On iOS, install the profile, then enable it under Settings, General, About, Certificate Trust Settings. Some stacks (Flutter, for one) keep their own trust list and need the CA given in code. None of this was tested.

## 5. Demo accounts and data

| Account | Role | Annexe | Live routes to try besides `me`, `logout`, `password` |
|---|---|---|---|
| `admin` | admin | none | `/api/users…`, offices (list, create, edit), quartiers |
| `caid1`, `caid2` | caid | 1, 2 | `GET /api/requests/unassigned`, offices, quartiers |
| `counter1`, `counter2` | counter | 1, 2 | `GET` and `PATCH /api/citizens/{id}`, offices, quartiers |
| `reception1` | reception | 1 | The same as counter |
| `aux1` | auxiliaire | 1 | Offices, quartiers |
| `kiosk1` | kiosk | 1 | Offices, quartiers |
| `governor1` | governor | none | Nothing else yet |

Citizens `citizen-1` and `citizen-2` belong to annexe 1, `citizen-3` to annexe 2. There is no live route that lists citizens yet, so use these ids. The data is shared: what you change stays changed. 

Five wrong passwords make that account wait, starting at 30 s.

## 6. Errors

Errors are `application/problem+json`:

```json
{"status": 422, "code": "invalid_fields", "title": "Unprocessable Entity", "fields": {"officeId": "required"}, "requestId": "…"}
```

Translate `code` (and `fields`, `params`), not `title`. Show `requestId` so a problem can be reported.

| Answer | Do |
|---|---|
| 401 `not_signed_in` | Go to the sign-in screen |
| 401 `bad_login` | Wrong username or password |
| 401 `temporary_password_expired` | Tell the user to ask an admin |
| 403 `password_change_required` | Go to the password screen |
| 403 `forbidden` | Hide what this role cannot do |
| 403 `cross_site` | The proxy is not set up as above |
| 409 `version_conflict` (`changed` for citizens) | Read again, show the new data |
| 422 `invalid_fields` | Mark the fields |
| 429 `too_many_attempts` | Wait for `Retry-After` seconds |
| 501 `not_implemented` | Planned route: use the mock |
| 502, 503, 504 without a body | A service is down: offer to retry |

Treat an unknown code or enum value as a general case, and ignore unknown fields.

**Changes** send the `version` you last read. **Dates** are ISO 8601, times are UTC.

## 7. Pagination

Lists answer `{"items": [...], "nextCursor": "…"}`. While `nextCursor` is there, ask again with `?cursor=<nextCursor>`. Treat the cursor as opaque. Which lists take a cursor is in [API.html](API.html).

## 8. Uploads (planned)

`POST /api/files`, `multipart/form-data`: `purpose` (`portrait` or `document`) and up to 20 `files`, each JPEG, PNG or PDF of at most 10 MB. Send JPEG rather than HEIC. The answer is 202 with `{"items": [{"id": "…", "status": "processing"}]}`; `GET /api/files/{id}` comes with it. Let the browser set the `Content-Type` of a `FormData` body.

## 9. Live and planned routes

20 operations are **live**, 41 are **planned**; the table at the top of [API.html](API.html) lists them all. A planned route answers 501 and can still change through a new contract version. Fields marked planned on a live route are not there yet.

## 10. A mock for planned routes

On your PC, with Node, from this folder:

```sh
npx -y @stoplight/prism-cli@5.15.10 mock -p 4010 --multiprocess false openapi.yaml
```

To use the real backend and the mock in one app, send the planned paths to the mock. Put them **before** `/api`, because the first match wins. For example, for certificate types:

```js
// Vite: server.proxy
'/api/certificate-types': { target: 'http://127.0.0.1:4010' },
'/api': { target: 'https://172.16.20.45:8443', changeOrigin: false, secure: true },

// Next.js: inside rewrites()
{ source: '/api/certificate-types/:path*', destination: 'http://127.0.0.1:4010/api/certificate-types/:path*' },
{ source: '/api/:path*', destination: 'https://172.16.20.45:8443/api/:path*' },
```

- The mock answers with the examples of the contract and keeps no state.
- It accepts any session cookie or bearer token and checks no roles.
- Ask for an error with the header `Prefer: code=409`.
- The proxy chooses by path, not by method. Where one path has both live and planned methods (`GET /api/territory/quartiers` is live, `POST` is planned), mocking the path mocks both.
