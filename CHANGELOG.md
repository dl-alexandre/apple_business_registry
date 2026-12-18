# Changelog

## 0.4.0 (2026-12-18)

### Changed

- Replace the developer-key JWT assertion flow with Apple's documented Apple Business Partner API Service Account `client_credentials` flow.
- Require partner-provided `client_id`, `client_secret`, and `base_url`; remove the guessed base URL and token-lifetime setting.
- Cache tokens by Service Account and API environment, use Apple's `expires_in`, and evict a cached token after a 401 response.
- Add documented brand and organization-scoped location read paths. Deprecate legacy business, search, validation, and location mutation helpers whose routes are absent from the current Partner API specification.
- Keep `Token.generate_jwt/1` as a deprecated compatibility stub that returns an explicit unsupported-flow error.
- Remove the no-longer-needed JOSE dependency.
- Require HTTPS outside local tests, refuse redirects, and keep credentials out of query strings and authentication errors.
- Update the example configuration and opt-in smoke test for Service Account access.

### Migration

- Configure `client_id`, `client_secret`, and the Apple-provided `base_url` instead of developer-key fields.
- See README for the separation between the brands/locations Partner API and Apple's device-management API, whose API-account JWT flow remains separate.

## 0.3.1 (2026-12-18)

### Security

- Raise the minimum Req, JOSE, Mint and HPAX versions to exclude releases with known advisories.

## 0.3.0 (2026-06-10)

- Narrowed token-generation `rescue` to expected error types so programmer errors propagate.

## 0.2.0 (2026-06-09)

- Coordinated version bump across all packages; added missing documentation

## 0.1.0 (2025-04-13)

- Initial release
- Apple Business Registry API client
