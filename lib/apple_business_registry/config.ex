defmodule AppleBusinessRegistry.Config do
  @moduledoc false

  defstruct [:client_id, :client_secret, :base_url, :req_options]

  @type t :: %__MODULE__{
          client_id: String.t() | nil,
          client_secret: String.t() | nil,
          base_url: String.t() | nil,
          req_options: keyword()
        }

  @doc "Build a config struct by merging application env with per-call options. Per-call options win."
  @spec load(keyword()) :: t()
  def load(opts \\ []) do
    merged = Keyword.merge(Application.get_all_env(:apple_business_registry), opts)

    %__MODULE__{
      client_id: fetch(merged, :client_id),
      client_secret: fetch(merged, :client_secret),
      base_url: fetch(merged, :base_url),
      req_options: Keyword.get(merged, :req_options, [])
    }
  end

  @doc "Return a non-reversible key for isolating cached tokens by account and API environment."
  @spec cache_key(t()) :: binary()
  def cache_key(%__MODULE__{} = config) do
    identity = {
      config.client_id,
      config.client_secret,
      normalize_base_url(config.base_url)
    }

    :crypto.hash(:sha256, :erlang.term_to_binary(identity))
  end

  defp normalize_base_url(url) when is_binary(url), do: String.trim_trailing(url, "/")
  defp normalize_base_url(url), do: url

  defp fetch(kw, key) do
    case Keyword.get(kw, key) do
      "" -> nil
      value -> value
    end
  end
end
