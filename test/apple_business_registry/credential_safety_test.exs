defmodule AppleBusinessRegistry.CredentialSafetyTest do
  use ExUnit.Case

  alias AppleBusinessRegistry.{Config, Error, Token, TokenCache}

  setup do
    bypass = Bypass.open()

    opts = [
      client_id: "client-#{System.unique_integer([:positive])}",
      client_secret: "fixture-secret",
      base_url: "http://localhost:#{bypass.port}"
    ]

    %{bypass: bypass, opts: opts}
  end

  test "rejects insecure or ambiguous partner URLs before sending credentials", %{opts: opts} do
    for url <- [
          "http://partner.invalid",
          "http://localhost.example.org",
          "https://user@partner.invalid",
          "https://partner.invalid?test=1",
          "https://partner.invalid#fragment",
          "https://"
        ] do
      assert {:error, {:invalid_config, :base_url}} =
               Token.access_token(Keyword.put(opts, :base_url, url))
    end
  end

  test "a redirect cannot forward a token request body", %{bypass: bypass, opts: opts} do
    Bypass.expect_once(bypass, "POST", "/api/v1/oauth2/token", fn conn ->
      conn
      |> Plug.Conn.put_resp_header("location", "/unexpected")
      |> Plug.Conn.resp(307, "")
    end)

    assert {:error, %Error{status: 307}} = Token.access_token(opts)
  end

  test "a malformed token response cannot expose secrets in errors", %{bypass: bypass, opts: opts} do
    Bypass.expect_once(bypass, "POST", "/api/v1/oauth2/token", fn conn ->
      json(conn, 200, %{"access_token" => "fixture-token", "client_secret" => "fixture-secret"})
    end)

    assert {:error, %Error{details: nil}} = Token.access_token(opts)
    refute inspect(Config.load(opts)) =~ "fixture-secret"
  end

  test "legacy developer credentials never reach a GET query", %{bypass: bypass, opts: opts} do
    Bypass.expect_once(bypass, "POST", "/api/v1/oauth2/token", &issue_token/1)

    Bypass.expect_once(bypass, "GET", "/api/v1/orgs/org/brands", fn conn ->
      assert URI.decode_query(conn.query_string) == %{"limit" => "2"}
      json(conn, 200, %{data: []})
    end)

    credentials = [
      private_key: "legacy-value",
      private_key_path: "key.p8",
      team_id: "team",
      key_id: "key"
    ]

    assert {:ok, _} = AppleBusinessRegistry.list_brands("org", opts ++ credentials ++ [limit: 2])
  end

  test "a delayed rejection cannot evict the replacement access token", %{
    bypass: bypass,
    opts: opts
  } do
    Bypass.expect_once(bypass, "POST", "/api/v1/oauth2/token", &issue_token/1)
    assert {:ok, "current"} = TokenCache.fetch(opts)
    assert :ok = TokenCache.invalidate_rejected(Config.load(opts), "previous")
    assert {:ok, "current"} = TokenCache.fetch(opts)
  end

  defp issue_token(conn) do
    json(conn, 200, %{access_token: "current", expires_in: 3600, token_type: "Bearer"})
  end

  defp json(conn, status, body) do
    conn
    |> Plug.Conn.put_resp_content_type("application/json")
    |> Plug.Conn.resp(status, Jason.encode!(body))
  end
end
