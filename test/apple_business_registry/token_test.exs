defmodule AppleBusinessRegistry.TokenTest do
  use ExUnit.Case, async: true

  alias AppleBusinessRegistry.{Error, Token}

  @account_opts [client_id: "service-client", client_secret: "service-secret"]

  test "requests a documented Service Account token and returns its expiry" do
    bypass = Bypass.open()
    now = System.system_time(:second)

    Bypass.expect_once(bypass, "POST", "/api/v1/oauth2/token", fn conn ->
      assert ["application/json"] = Plug.Conn.get_req_header(conn, "content-type")
      assert ["application/json"] = Plug.Conn.get_req_header(conn, "accept")

      {:ok, body, conn} = Plug.Conn.read_body(conn)
      request = Jason.decode!(body)

      assert request == %{
               "client_id" => "service-client",
               "client_secret" => "service-secret",
               "grant_type" => "client_credentials",
               "scope" => "business"
             }

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(
        200,
        Jason.encode!(%{
          "access_token" => "ACCESS_123",
          "expires_in" => 3600,
          "token_type" => "Bearer"
        })
      )
    end)

    assert {:ok, "ACCESS_123", expires_at} =
             Token.access_token_with_expiry(
               Keyword.put(@account_opts, :base_url, "http://localhost:#{bypass.port}")
             )

    assert expires_at in (now + 3600)..(System.system_time(:second) + 3600)
  end

  test "access_token/1 returns only the bearer token" do
    bypass = Bypass.open()

    Bypass.expect_once(bypass, "POST", "/api/v1/oauth2/token", fn conn ->
      Plug.Conn.resp(
        Plug.Conn.put_resp_content_type(conn, "application/json"),
        200,
        Jason.encode!(%{
          "access_token" => "ACCESS_456",
          "expires_in" => 3600,
          "token_type" => "Bearer"
        })
      )
    end)

    assert {:ok, "ACCESS_456"} =
             Token.access_token(
               Keyword.put(@account_opts, :base_url, "http://localhost:#{bypass.port}")
             )
  end

  test "returns a clear error when required configuration is missing" do
    assert {:error, {:missing_config, :client_id}} = Token.access_token(client_secret: "secret")

    assert {:error, {:missing_config, :client_secret}} =
             Token.access_token(client_id: "client")

    assert {:error, {:missing_config, :base_url}} =
             Token.access_token(client_id: "client", client_secret: "secret")
  end

  test "surfaces an Apple authentication error response" do
    bypass = Bypass.open()

    Bypass.expect_once(bypass, "POST", "/api/v1/oauth2/token", fn conn ->
      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(401, Jason.encode!(%{"error" => "invalid_client"}))
    end)

    assert {:error, %Error{status: 401, details: %{"error" => "invalid_client"}}} =
             Token.access_token(
               Keyword.put(@account_opts, :base_url, "http://localhost:#{bypass.port}")
             )
  end

  test "rejects a successful response that is missing the documented token fields" do
    bypass = Bypass.open()

    Bypass.expect_once(bypass, "POST", "/api/v1/oauth2/token", fn conn ->
      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(200, Jason.encode!(%{"access_token" => "TOKEN", "expires_in" => 3600}))
    end)

    assert {:error, %Error{status: nil, message: message}} =
             Token.access_token(
               Keyword.put(@account_opts, :base_url, "http://localhost:#{bypass.port}")
             )

    assert message =~ "invalid Service Account token response"
  end

  test "rejects non-bearer tokens and invalid expiry values" do
    bypass = Bypass.open()
    base_url = "http://localhost:#{bypass.port}"

    Bypass.expect_once(bypass, "POST", "/api/v1/oauth2/token", fn conn ->
      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(
        200,
        Jason.encode!(%{
          "access_token" => "TOKEN",
          "expires_in" => 0,
          "token_type" => "MAC"
        })
      )
    end)

    assert {:error, %Error{status: nil}} =
             Token.access_token(Keyword.put(@account_opts, :base_url, base_url))
  end

  test "the obsolete JWT entry point reports that this API uses Service Accounts" do
    legacy_signer = Function.capture(Token, :generate_jwt, 1)

    assert {:error, {:unsupported_auth_flow, :service_account_client_credentials}} =
             legacy_signer.([])
  end
end
