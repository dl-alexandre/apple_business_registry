# AppleBusinessRegistry

An experimental Elixir client for the gated [Apple Business Partner API](https://business.apple.com/docs/onboarding-guide), which lets approved third-party partners manage brand and location data.

## Status and access

This package implements the documented Service Account token exchange and has local HTTP tests for the request and response handling. It has not been tested with a live Apple account or partner environment. Apple requires partner approval before Service Accounts or Partner API resource access can be used. A successful local test does not establish that a Service Account, environment, permission, or endpoint is enabled for your partner.

Apple's current documentation exposes `list_brands/2`, `get_brand/3`, `list_locations/2`, and `get_location/3` paths. Those requests still require the organization, API environment, and account permissions assigned by Apple. The older business CRUD, search, validation, and location mutation helpers from 0.3 remain callable for source compatibility, but they use routes that are not documented by the current Partner API and are deprecated.

Apple documents OAuth Apps for a user-authorized link to a specific organization's data. This package implements Service Accounts for automated partner-side access; it does not implement the OAuth App authorization-code and refresh-token flow.

## Which Apple API is this?

Apple uses similar names for two separate products:

- **Apple Business Partner API** manages brands and locations. Its Service Account flow sends `client_id` and `client_secret` directly in a JSON `client_credentials` request. This is the API implemented here. See [Service Account overview](https://business.apple.com/docs/api/v1/service_accounts/overview), [Request Service Account Token](https://business.apple.com/docs/api/v1/service_accounts/request_token), and Apple's [Partner API access guide](https://support.apple.com/guide/business/apple-business-partner-api-access-abcb4226f877/web), which distinguishes it from the device, Blueprints, and Configuration API.
- **Apple Business API / Admin API** manages devices, users, audit data, and device-management services. Apple's [OAuth guide](https://developer.apple.com/documentation/apple-school-and-business-manager-api/implementing-oauth-for-the-apple-school-manager-and-apple-business-api) documents API-account credentials and a signed JWT client assertion for that separate API. Those credentials, JWTs, scopes, and token endpoints are not interchangeable with Partner API Service Accounts.

## Install

```elixir
def deps do
  [
    {:apple_business_registry, "~> 0.4.0"}
  ]
end
```

## Configure a Partner API Service Account

An Apple-approved partner administrator creates a Service Account in Apple Business under **Settings → Integrations → API**. Apple displays the client ID and client secret when the account is created; store the secret securely. The Service Account's access level is configured in Apple Business as Read Only or Read + Write and applies across the APIs the partner is approved to use.

Configure the values issued for your partner and environment:

```elixir
config :apple_business_registry,
  client_id: System.get_env("APPLE_BUSINESS_CLIENT_ID"),
  client_secret: System.get_env("APPLE_BUSINESS_CLIENT_SECRET"),
  base_url: System.get_env("APPLE_BUSINESS_API_BASE_URL")
```

The Apple Partner API guide documents its paths relative to `{url}` and does not publish one universal base URL for every partner environment. Obtain the correct API Integration Environment or production URL through Apple's onboarding process and set it as `base_url`. This package intentionally has no default base URL. Use a trusted HTTPS URL. Plain HTTP is accepted only on loopback for local tests. The client does not follow redirects. Pass overrides only from trusted application code, since the configured host receives your credentials.

## Authentication and token lifecycle

The token request is `POST {base_url}/api/v1/oauth2/token` with JSON fields `client_id`, `client_secret`, `grant_type: "client_credentials"`, and the fixed required `scope: "business"`. The scope is not a permission selector; Apple's Service Account settings and partner approval determine access.

Apple documents a 60-minute access token and no refresh token for this grant. The client uses the response's required `expires_in` value, caches tokens by client ID, client secret, and base URL, and obtains a new token when 60 seconds or less remain. A 401 response evicts only that configuration's cached token; the failed request is returned to the caller, and a later call requests a new token. The client does not retry a failed API request automatically.

```elixir
AppleBusinessRegistry.token()

AppleBusinessRegistry.list_brands("APPLE_ORG_ID", base_url: System.fetch_env!("APPLE_BUSINESS_API_BASE_URL"))
AppleBusinessRegistry.get_brand("APPLE_ORG_ID", "APPLE_BRAND_ID")
AppleBusinessRegistry.list_locations("APPLE_ORG_ID", limit: 100)
AppleBusinessRegistry.get_location("APPLE_ORG_ID", "APPLE_LOCATION_ID")
```

Collection methods return Apple's response map (`data`, `pagination`, and `total`) so callers can follow the cursors described in the API documentation. Query parameters such as `limit`, `after`, and `ql` can be supplied as keyword options.

## Read-only smoke test

Export the variables in `.env.example`, including the Apple organization ID.
Run `APPLE_BUSINESS_REGISTRY_RUN_API=true mix run test_live.exs` to authenticate
and request one brand. The script omits credentials, token values and business
data from its output. With the flag unset, it skips all requests.

## Migrating from 0.3

Replace the developer-key JWT configuration with the Service Account configuration above:

| 0.3 setting/API | 0.4 setting/API |
| --- | --- |
| `team_id`, `key_id`, `private_key`, `private_key_path` | `client_id`, `client_secret` |
| guessed default `base_url` | required Apple-provided `base_url` |
| `token_ttl_seconds` | removed; use Apple's `expires_in` response |
| `Token.generate_jwt/1` | deprecated and returns `{:error, {:unsupported_auth_flow, :service_account_client_credentials}}` |
| `AppleBusinessRegistry.token/0` | retained; now obtains a Partner API Service Account token |

The brand and location read helpers use the documented organization resource paths. Legacy business and mutation helpers remain in the module but are deprecated because their old paths and payloads are not part of the current Partner API specification. Migrate those calls against the current [brand](https://business.apple.com/docs/api/v1/brand/get) and [location](https://business.apple.com/docs/api/v1/location/get) references after confirming the operations and access enabled for your partner.

## License

MIT
