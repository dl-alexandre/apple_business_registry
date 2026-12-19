defmodule AppleBusinessRegistry.Client do
  @moduledoc false

  alias AppleBusinessRegistry.{Business, Config, Error, Location, TokenCache}

  @config_keys [
    :client_id,
    :client_secret,
    :base_url,
    :req_options,
    # Never serialize legacy developer-key settings as GET parameters.
    :team_id,
    :key_id,
    :private_key,
    :private_key_path,
    :token_ttl_seconds
  ]

  @meta_keys [:decode, :params]

  @doc "Make an authenticated GET request to the API."
  @spec get(String.t(), keyword()) :: {:ok, term()} | {:error, term()}
  def get(path, opts) do
    {config, meta, params} = split_opts(opts)
    query = Map.merge(Map.new(Keyword.get(meta, :params, %{})), Map.new(params))
    request(:get, path, config, meta, params: query)
  end

  @doc "Make an authenticated POST request to the API."
  @spec post(String.t(), map(), keyword()) :: {:ok, term()} | {:error, term()}
  def post(path, body, opts) do
    {config, meta, _} = split_opts(opts)
    request(:post, path, config, meta, json: body)
  end

  @doc "Make an authenticated PATCH request to the API."
  @spec patch(String.t(), map(), keyword()) :: {:ok, term()} | {:error, term()}
  def patch(path, body, opts) do
    {config, meta, _} = split_opts(opts)
    request(:patch, path, config, meta, json: body)
  end

  @doc "Make an authenticated DELETE request to the API."
  @spec delete(String.t(), keyword()) :: :ok | {:error, term()}
  def delete(path, opts) do
    {config, _, _} = split_opts(opts)
    request(:delete, path, config, [], [])
  end

  defp split_opts(opts) do
    {config, rest} = Keyword.split(opts, @config_keys)
    {meta, params} = Keyword.split(rest, @meta_keys)
    {Config.load(config), meta, params}
  end

  defp request(method, path, config, meta, payload) do
    with {:ok, token} <- TokenCache.fetch_config(config) do
      req =
        Req.new(config.req_options)
        |> Req.merge(
          base_url: config.base_url,
          headers: [{"accept", "application/json"}],
          auth: {:bearer, token},
          retry: false,
          redirect: false
        )

      case Req.request(req, [method: method, url: path] ++ payload) do
        {:ok, %Req.Response{status: status, body: body}} when status in 200..299 ->
          success(method, meta, body)

        {:ok, %Req.Response{status: 401, body: body}} ->
          TokenCache.invalidate_rejected(config, token)
          {:error, Error.from_http(401, body)}

        {:ok, %Req.Response{status: status, body: body}} ->
          {:error, Error.from_http(status, body)}

        {:error, reason} ->
          {:error, {:transport_error, reason}}
      end
    end
  end

  defp success(:delete, _meta, _body), do: :ok

  defp success(_method, meta, body) do
    if Keyword.get(meta, :decode, false), do: {:ok, decode_body(body)}, else: {:ok, body}
  end

  defp decode_body(body) when is_map(body) do
    cond do
      Map.has_key?(body, "results") && is_list(body["results"]) ->
        %{body | "results" => decode_results(body["results"])}

      Map.has_key?(body, "id") && Map.has_key?(body, "name") ->
        if Map.has_key?(body, "address") do
          Location.from_map(body)
        else
          Business.from_map(body)
        end

      true ->
        body
    end
  end

  defp decode_body(body), do: body

  defp decode_results(results) do
    Enum.map(results, fn item ->
      cond do
        Map.has_key?(item, "address") -> Location.from_map(item)
        Map.has_key?(item, "organizationType") -> Business.from_map(item)
        true -> item
      end
    end)
  end
end
