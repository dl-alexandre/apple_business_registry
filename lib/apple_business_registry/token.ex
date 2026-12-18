defmodule AppleBusinessRegistry.Token do
  @moduledoc """
  Apple Business Partner API Service Account token exchange.

  The Partner API uses the `client_credentials` grant with the Service Account's
  client ID and client secret. It does not use a developer-key JWT assertion,
  and it does not issue a refresh token. Access-token lifetime comes from the
  `expires_in` value returned by Apple.
  """

  alias AppleBusinessRegistry.{Config, Error}

  @token_path "/api/v1/oauth2/token"
  @scope "business"

  @type jwt :: String.t()

  @doc false
  @deprecated "Apple Business Partner API uses Service Account credentials; call access_token/1 instead."
  @spec generate_jwt(keyword()) ::
          {:error, {:unsupported_auth_flow, :service_account_client_credentials}}
  def generate_jwt(_opts \\ []) do
    {:error, {:unsupported_auth_flow, :service_account_client_credentials}}
  end

  @doc "Exchange Apple Business Partner API Service Account credentials for an access token."
  @spec access_token(keyword()) :: {:ok, String.t()} | {:error, term()}
  def access_token(opts \\ []) do
    with {:ok, token, _expires_at} <- access_token_with_expiry(opts), do: {:ok, token}
  end

  @doc "Like `access_token/1`, but also return the expiry time for token-cache use."
  @spec access_token_with_expiry(keyword()) ::
          {:ok, String.t(), integer()} | {:error, term()}
  def access_token_with_expiry(opts \\ []) do
    exchange(Config.load(opts))
  end

  @doc false
  @spec exchange(Config.t()) :: {:ok, String.t(), integer()} | {:error, term()}
  def exchange(config) do
    with {:ok, client_id} <- require_field(config.client_id, :client_id),
         {:ok, client_secret} <- require_field(config.client_secret, :client_secret),
         {:ok, base_url} <- require_field(config.base_url, :base_url),
         :ok <- Config.validate_url(base_url) do
      req =
        Req.new(config.req_options)
        |> Req.merge(
          base_url: base_url,
          redirect: false,
          retry: false,
          headers: [{"accept", "application/json"}, {"content-type", "application/json"}]
        )

      body = %{
        "client_id" => client_id,
        "client_secret" => client_secret,
        "grant_type" => "client_credentials",
        "scope" => @scope
      }

      case Req.post(req, url: @token_path, json: body) do
        {:ok, %Req.Response{status: 200, body: response}} ->
          parse_token_response(response)

        {:ok, %Req.Response{status: status, body: response}} ->
          {:error, Error.token_failure(status, response)}

        {:error, reason} ->
          {:error, {:transport_error, reason}}
      end
    end
  end

  defp parse_token_response(
         %{
           "access_token" => token,
           "expires_in" => ttl,
           "token_type" => token_type
         } = response
       )
       when is_binary(token) and token != "" and is_integer(ttl) and ttl > 0 and
              is_binary(token_type) do
    if String.downcase(token_type) == "bearer" do
      {:ok, token, System.system_time(:second) + ttl}
    else
      {:error, Error.invalid_token_response(response)}
    end
  end

  defp parse_token_response(response),
    do: {:error, Error.invalid_token_response(response)}

  defp require_field(nil, name), do: {:error, {:missing_config, name}}
  defp require_field("", name), do: {:error, {:missing_config, name}}
  defp require_field(value, _name) when is_binary(value), do: {:ok, value}
  defp require_field(_, name), do: {:error, {:invalid_config, name}}
end
