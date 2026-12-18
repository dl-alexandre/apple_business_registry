defmodule AppleBusinessRegistry do
  @moduledoc """
  Experimental Elixir client for Apple's gated [Apple Business Partner API](https://business.apple.com/docs/onboarding-guide), which manages brands and locations.

  `token/1`, `list_brands/2`, `get_brand/3`, `list_locations/2`, and
  `get_location/3` use the documented Partner API Service Account flow and
  resource paths. The older business CRUD, search, validation, and location
  mutation helpers remain for source compatibility, but their legacy routes
  are not documented by the current Partner API and are deprecated. No live
  Apple account or partner-gated endpoint has been used to verify this package.

  ## Configuration

  The API base URL is assigned during Apple partner onboarding and is not
  published as one universal endpoint. Configure the URL supplied for your
  environment; this library intentionally has no guessed default.

      config :apple_business_registry,
        client_id: System.get_env("APPLE_BUSINESS_CLIENT_ID"),
        client_secret: System.get_env("APPLE_BUSINESS_CLIENT_SECRET"),
        base_url: System.get_env("APPLE_BUSINESS_API_BASE_URL")

  Every function also accepts per-call `opts` that override application config.
  See the README for the authentication distinction and migration notes.
  """

  alias AppleBusinessRegistry.{Client, TokenCache}

  @type opts :: keyword()
  @type response :: {:ok, map()} | {:error, term()}

  @doc "Return a cached Apple Business Partner API Service Account access token."
  @spec token(opts) :: {:ok, String.t()} | {:error, term()}
  def token(opts \\ []), do: TokenCache.fetch(opts)

  @doc "List brand resources for an organization using Apple's documented Partner API path."
  @spec list_brands(String.t(), opts) :: response
  def list_brands(org_id, opts \\ []) when is_binary(org_id) do
    Client.get("/api/v1/orgs/#{path_segment(org_id)}/brands", opts)
  end

  @doc "Get one brand resource by its Apple-generated ID."
  @spec get_brand(String.t(), String.t(), opts) :: response
  def get_brand(org_id, brand_id, opts \\ [])
      when is_binary(org_id) and is_binary(brand_id) do
    Client.get(
      "/api/v1/orgs/#{path_segment(org_id)}/brands/#{path_segment(brand_id)}",
      opts
    )
  end

  @doc """
  Deprecated legacy helper. The `/v1/businesses` route is not documented by
  Apple's current Business Partner API.

  List all businesses registered to your team.

  Returns a list of business maps. Use `decode: true` to get `Business` structs.
  """
  @deprecated "The legacy /v1/businesses route is not documented by Apple's current Business Partner API."
  @spec list_businesses(opts) :: {:ok, list(map())} | {:error, term()}
  def list_businesses(opts \\ []) do
    Client.get("/v1/businesses", opts)
  end

  @doc """
  Deprecated legacy helper. The `/v1/businesses` route is not documented by
  Apple's current Business Partner API.

  Get details for a specific business.

  ## Parameters

    - `business_id`: The unique identifier of the business
  """
  @deprecated "The legacy /v1/businesses route is not documented by Apple's current Business Partner API."
  @spec get_business(String.t(), opts) :: response
  def get_business(business_id, opts \\ []) when is_binary(business_id) do
    Client.get("/v1/businesses/#{business_id}", opts)
  end

  @doc """
  Deprecated legacy helper. This route and payload are not documented by
  Apple's current Business Partner API.

  Create a new business registration.

  ## Parameters

    - `attrs`: Map of business attributes including:
      - `name` (required): Business name
      - `organization_type`: Organization type (e.g., "company", "nonprofit")
      - `primary_phone`: Primary contact phone number
      - `primary_email`: Primary contact email
      - `website`: Business website URL
      - `description`: Business description

  ## Examples

      AppleBusinessRegistry.create_business(%{
        name: "Acme Inc",
        organization_type: "company",
        primary_phone: "+1-555-123-4567",
        primary_email: "contact@acme.com"
      })
  """
  @deprecated "The legacy business registration route is not documented by Apple's current Business Partner API."
  @spec create_business(map(), opts) :: response
  def create_business(attrs, opts \\ []) when is_map(attrs) do
    Client.post("/v1/businesses", attrs, opts)
  end

  @doc """
  Deprecated legacy helper. This route and payload are not documented by
  Apple's current Business Partner API.

  Update an existing business registration.

  ## Parameters

    - `business_id`: The unique identifier of the business
    - `attrs`: Map of business attributes to update
  """
  @deprecated "The legacy business registration route is not documented by Apple's current Business Partner API."
  @spec update_business(String.t(), map(), opts) :: response
  def update_business(business_id, attrs, opts \\ [])
      when is_binary(business_id) and is_map(attrs) do
    Client.patch("/v1/businesses/#{business_id}", attrs, opts)
  end

  @doc """
  Deprecated legacy helper. The `/v1/businesses` route is not documented by
  Apple's current Business Partner API.

  Delete a business registration.

  ## Parameters

    - `business_id`: The unique identifier of the business to delete
  """
  @deprecated "The legacy /v1/businesses route is not documented by Apple's current Business Partner API."
  @spec delete_business(String.t(), opts) :: :ok | {:error, term()}
  def delete_business(business_id, opts \\ []) when is_binary(business_id) do
    Client.delete("/v1/businesses/#{business_id}", opts)
  end

  @doc """
  List location resources for an organization using Apple's documented Partner API path.

  ## Parameters

    - `org_id`: The Apple Business organization ID

  Returns Apple's response map, including the `data`, `pagination`, and `total` fields.
  """
  @spec list_locations(String.t(), opts) :: response
  def list_locations(org_id, opts \\ []) when is_binary(org_id) do
    Client.get("/api/v1/orgs/#{path_segment(org_id)}/locations", opts)
  end

  @doc """
  Get one location resource by its Apple-generated ID.

  ## Parameters

    - `org_id`: The Apple Business organization ID
    - `location_id`: The Apple-generated location ID
  """
  @spec get_location(String.t(), String.t(), opts) :: response
  def get_location(org_id, location_id, opts \\ [])
      when is_binary(org_id) and is_binary(location_id) do
    Client.get(
      "/api/v1/orgs/#{path_segment(org_id)}/locations/#{path_segment(location_id)}",
      opts
    )
  end

  @doc """
  Deprecated legacy helper. This route and payload are not documented by
  Apple's current Business Partner API.

  Create a new location for a business.

  ## Parameters

    - `business_id`: The unique identifier of the business
    - `attrs`: Map of location attributes including:
      - `name` (required): Location name
      - `address` (required): Street address
      - `locality`: City/locality
      - `administrative_area`: State/province
      - `postal_code`: Postal code
      - `country`: ISO country code
      - `phone`: Location phone number
      - `latitude`: Latitude coordinate
      - `longitude`: Longitude coordinate

  ## Examples

      AppleBusinessRegistry.create_location("biz_123", %{
        name: "Acme HQ",
        address: "1 Infinite Loop",
        locality: "Cupertino",
        administrative_area: "CA",
        postal_code: "95014",
        country: "US",
        latitude: 37.3318,
        longitude: -122.0312
      })
  """
  @deprecated "The legacy location mutation routes are not documented by Apple's current Business Partner API."
  @spec create_location(String.t(), map(), opts) :: response
  def create_location(business_id, attrs, opts \\ [])
      when is_binary(business_id) and is_map(attrs) do
    Client.post("/v1/businesses/#{business_id}/locations", attrs, opts)
  end

  @doc """
  Deprecated legacy helper. This route and payload are not documented by
  Apple's current Business Partner API.

  Update an existing location.

  ## Parameters

    - `business_id`: The unique identifier of the business
    - `location_id`: The unique identifier of the location
    - `attrs`: Map of location attributes to update
  """
  @deprecated "The legacy location mutation routes are not documented by Apple's current Business Partner API."
  @spec update_location(String.t(), String.t(), map(), opts) :: response
  def update_location(business_id, location_id, attrs, opts \\ [])
      when is_binary(business_id) and is_binary(location_id) and is_map(attrs) do
    Client.patch("/v1/businesses/#{business_id}/locations/#{location_id}", attrs, opts)
  end

  @doc """
  Deprecated legacy helper. This route is not documented by Apple's current
  Business Partner API.

  Delete a location.

  ## Parameters

    - `business_id`: The unique identifier of the business
    - `location_id`: The unique identifier of the location to delete
  """
  @deprecated "The legacy location mutation routes are not documented by Apple's current Business Partner API."
  @spec delete_location(String.t(), String.t(), opts) :: :ok | {:error, term()}
  def delete_location(business_id, location_id, opts \\ [])
      when is_binary(business_id) and is_binary(location_id) do
    Client.delete("/v1/businesses/#{business_id}/locations/#{location_id}", opts)
  end

  @doc """
  Deprecated legacy helper. The search route is not documented by Apple's
  current Business Partner API.

  Search for businesses by name, phone, or other criteria.

  ## Parameters

    - `query`: Search query string
    - `opts`: Optional search parameters:
      - `:filters`: Map of filter criteria (e.g., `%{country: "US"}`)

  ## Examples

      AppleBusinessRegistry.search_businesses("coffee", filters: %{country: "US", locality: "San Francisco"})
  """
  @deprecated "The legacy business search route is not documented by Apple's current Business Partner API."
  @spec search_businesses(String.t(), opts) :: {:ok, list(map())} | {:error, term()}
  def search_businesses(query, opts \\ []) when is_binary(query) do
    params = Keyword.get(opts, :filters, %{})
    merged_opts = opts |> Keyword.delete(:filters) |> Keyword.put(:q, query)
    Client.get("/v1/businesses/search", Keyword.put(merged_opts, :params, params))
  end

  @doc """
  Deprecated legacy helper. This validation route is not documented by Apple's
  current Business Partner API.

  Validate a business registration before creating it.

  ## Parameters

    - `attrs`: Map of business attributes to validate

  Returns `{:ok, validation_result}` if validation passes, or `{:error, reason}` if it fails.
  """
  @deprecated "The legacy business validation route is not documented by Apple's current Business Partner API."
  @spec validate_business(map(), opts) :: {:ok, map()} | {:error, term()}
  def validate_business(attrs, opts \\ []) when is_map(attrs) do
    Client.post("/v1/businesses/validate", attrs, opts)
  end

  @doc """
  Deprecated legacy helper. This validation route is not documented by Apple's
  current Business Partner API.

  Validate a location before creating it.

  ## Parameters

    - `attrs`: Map of location attributes to validate

  Returns `{:ok, validation_result}` if validation passes, or `{:error, reason}` if it fails.
  """
  @deprecated "The legacy location validation route is not documented by Apple's current Business Partner API."
  @spec validate_location(map(), opts) :: {:ok, map()} | {:error, term()}
  def validate_location(attrs, opts \\ []) when is_map(attrs) do
    Client.post("/v1/locations/validate", attrs, opts)
  end

  defp path_segment(segment), do: URI.encode(segment, &URI.char_unreserved?/1)
end
