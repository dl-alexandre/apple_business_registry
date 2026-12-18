defmodule AppleBusinessRegistry.Client do
  @moduledoc false

  alias AppleBusinessRegistry.{Business, Config, Error, Location, TokenCache}

  @config_keys [
    :client_id,
    :client_secret,
    :base_url,
    :req_options
  ]

  @meta_keys [:decode, :params]

  @doc "Make an authenticated GET request to the API."
  @spec get(String.t(), keyword()) :: {:ok, term()} | {:error, term()}
  def get(path, opts) do
    {config_opts, meta, params} = split_opts(opts)
    config = Config.load(config_opts)

    with {:ok, access_token} <- TokenCache.fetch(config_opts) do
      req =
        Req.new(
          base_url: config.base_url,
          headers: [
            {"accept", "application/json"},
            {"content-type", "application/json"}
          ],
          auth: {:bearer, access_token}
        )
        |> Req.merge(config.req_options)

      query_params = Keyword.get(meta, :params, %{})
      merged_params = Map.merge(query_params, Map.new(params))

      req
      |> Req.get(url: path, params: merged_params)
      |> normalize(meta, config_opts)
    end
  end

  @doc "Make an authenticated POST request to the API."
  @spec post(String.t(), map(), keyword()) :: {:ok, term()} | {:error, term()}
  def post(path, body, opts) do
    {config_opts, meta, _params} = split_opts(opts)
    config = Config.load(config_opts)

    with {:ok, access_token} <- TokenCache.fetch(config_opts) do
      req =
        Req.new(
          base_url: config.base_url,
          headers: [
            {"accept", "application/json"},
            {"content-type", "application/json"}
          ],
          auth: {:bearer, access_token}
        )
        |> Req.merge(config.req_options)

      req
      |> Req.post(url: path, json: body)
      |> normalize(meta, config_opts)
    end
  end

  @doc "Make an authenticated PATCH request to the API."
  @spec patch(String.t(), map(), keyword()) :: {:ok, term()} | {:error, term()}
  def patch(path, body, opts) do
    {config_opts, meta, _params} = split_opts(opts)
    config = Config.load(config_opts)

    with {:ok, access_token} <- TokenCache.fetch(config_opts) do
      req =
        Req.new(
          base_url: config.base_url,
          headers: [
            {"accept", "application/json"},
            {"content-type", "application/json"}
          ],
          auth: {:bearer, access_token}
        )
        |> Req.merge(config.req_options)

      req
      |> Req.patch(url: path, json: body)
      |> normalize(meta, config_opts)
    end
  end

  @doc "Make an authenticated DELETE request to the API."
  @spec delete(String.t(), keyword()) :: :ok | {:error, term()}
  def delete(path, opts) do
    {config_opts, _meta, _params} = split_opts(opts)
    config = Config.load(config_opts)

    with {:ok, access_token} <- TokenCache.fetch(config_opts) do
      req =
        Req.new(
          base_url: config.base_url,
          headers: [
            {"accept", "application/json"},
            {"content-type", "application/json"}
          ],
          auth: {:bearer, access_token}
        )
        |> Req.merge(config.req_options)

      case Req.delete(req, url: path) do
        {:ok, %Req.Response{status: status}} when status in 200..299 ->
          :ok

        {:ok, %Req.Response{status: status, body: body}} ->
          invalidate_on_unauthorized(status, config_opts)
          {:error, Error.from_http(status, body)}

        {:error, reason} ->
          {:error, {:transport_error, reason}}
      end
    end
  end

  defp split_opts(opts) do
    {config, rest} = Keyword.split(opts, @config_keys)
    {meta, params} = Keyword.split(rest, @meta_keys)
    {config, meta, params}
  end

  defp normalize({:ok, %Req.Response{status: status, body: body}}, meta, _config_opts)
       when status in 200..299 do
    if Keyword.get(meta, :decode, false) do
      {:ok, decode_body(body)}
    else
      {:ok, body}
    end
  end

  defp normalize({:ok, %Req.Response{status: status, body: body}}, _meta, config_opts) do
    invalidate_on_unauthorized(status, config_opts)
    {:error, Error.from_http(status, body)}
  end

  defp normalize({:error, reason}, _meta, _config_opts),
    do: {:error, {:transport_error, reason}}

  defp invalidate_on_unauthorized(401, config_opts),
    do: TokenCache.invalidate(config_opts)

  defp invalidate_on_unauthorized(_status, _config_opts), do: :ok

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
