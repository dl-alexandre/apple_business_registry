defmodule AppleBusinessRegistry.Error do
  @moduledoc "Structured error returned from Apple Business Partner API requests."

  defexception [:message, :status, :details]

  @type t :: %__MODULE__{
          message: String.t(),
          status: non_neg_integer() | nil,
          details: term()
        }

  @doc "Create an error from an HTTP response."
  @spec from_http(non_neg_integer(), term()) :: t()
  def from_http(status, body) do
    %__MODULE__{
      message: reason_for(status),
      status: status,
      details: body
    }
  end

  @doc false
  @spec invalid_token_response(term()) :: t()
  def invalid_token_response(_body) do
    %__MODULE__{
      message: "Apple Business Partner API returned an invalid Service Account token response",
      status: nil,
      details: nil
    }
  end

  # Keep recognized OAuth error codes without exposing echoed credentials or tokens.
  @doc false
  @spec token_failure(non_neg_integer(), term()) :: t()
  def token_failure(status, %{"error" => code})
      when code in ~w(invalid_request invalid_client invalid_grant unauthorized_client unsupported_grant_type invalid_scope) do
    from_http(status, %{"error" => code})
  end

  def token_failure(status, _body), do: from_http(status, nil)

  defp reason_for(400), do: "bad request — Apple rejected the request format or parameters"
  defp reason_for(401), do: "unauthorized — Apple rejected the credentials or access token"
  defp reason_for(403), do: "forbidden — check partner approval and Service Account permissions"
  defp reason_for(404), do: "not found — the requested resource or route was not found"
  defp reason_for(409), do: "conflict — the resource has a conflicting state"

  defp reason_for(422),
    do: "unprocessable entity — Apple could not process the submitted resource"

  defp reason_for(429), do: "rate limited by Apple Business Partner API"
  defp reason_for(status) when status in 500..599, do: "Apple Business Partner API server error"
  defp reason_for(_), do: "Apple Business Partner API request failed"
end
