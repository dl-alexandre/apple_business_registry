defmodule AppleBusinessRegistry.TokenCache do
  @moduledoc """
  Caches Apple Business Partner API Service Account access tokens.

  Entries are isolated by client ID, client secret, and API base URL. A cached
  token is reused only while it has more than 60 seconds remaining. Service
  Account tokens have no refresh token, so the cache obtains a new token using
  `client_credentials` after expiry.
  """

  use GenServer

  alias AppleBusinessRegistry.{Config, Token}

  @refresh_buffer_seconds 60

  @doc "Start the cache under a supervisor."
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, :ok, Keyword.put_new(opts, :name, __MODULE__))
  end

  @doc "Return a fresh cached token for the application configuration."
  @spec fetch() :: {:ok, String.t()} | {:error, term()}
  def fetch, do: fetch([])

  @doc "Return a fresh cached token for the provided configuration options."
  @spec fetch(keyword() | GenServer.server()) :: {:ok, String.t()} | {:error, term()}
  def fetch(opts) when is_list(opts), do: fetch(opts, __MODULE__)

  @doc false
  def fetch(server) when is_atom(server) or is_pid(server) or is_tuple(server),
    do: fetch([], server)

  @doc false
  @spec fetch(keyword(), GenServer.server()) :: {:ok, String.t()} | {:error, term()}
  def fetch(opts, server) when is_list(opts) do
    fetch_config(Config.load(opts), server)
  end

  @doc false
  def fetch_config(config, server \\ __MODULE__) do
    GenServer.call(server, {:fetch, config}, :infinity)
  end

  @doc "Forget all cached tokens. Primarily useful in tests."
  @spec clear(GenServer.server()) :: :ok
  def clear(server \\ __MODULE__) do
    GenServer.call(server, :clear)
  end

  @doc "Forget the token for one configuration, such as after a 401 response."
  @spec invalidate(keyword(), GenServer.server()) :: :ok
  def invalidate(opts, server \\ __MODULE__) do
    GenServer.call(server, {:invalidate, Config.cache_key(Config.load(opts)), :any})
  end

  @doc false
  def invalidate_rejected(config, token) do
    GenServer.call(__MODULE__, {:invalidate, Config.cache_key(config), token})
  end

  @impl true
  def init(:ok), do: {:ok, %{tokens: %{}}}

  @impl true
  def handle_call({:fetch, config}, _from, %{tokens: tokens} = state) do
    key = Config.cache_key(config)
    now = System.system_time(:second)

    case Map.get(tokens, key) do
      {token, expires_at} when expires_at - now > @refresh_buffer_seconds ->
        {:reply, {:ok, token}, state}

      _expired_or_missing ->
        tokens = Map.reject(tokens, fn {_, {_, expiry}} -> expiry <= now end)

        case Token.exchange(config) do
          {:ok, token, expires_at} ->
            {:reply, {:ok, token}, %{state | tokens: Map.put(tokens, key, {token, expires_at})}}

          {:error, _} = error ->
            {:reply, error, %{state | tokens: tokens}}
        end
    end
  end

  def handle_call({:invalidate, key, rejected}, _from, %{tokens: tokens} = state) do
    # A delayed 401 for an old request must not discard a newer credential.
    case Map.get(tokens, key) do
      {token, _} when rejected == :any or rejected == token ->
        {:reply, :ok, %{state | tokens: Map.delete(tokens, key)}}

      _ ->
        {:reply, :ok, state}
    end
  end

  def handle_call(:clear, _from, state) do
    {:reply, :ok, %{state | tokens: %{}}}
  end
end
