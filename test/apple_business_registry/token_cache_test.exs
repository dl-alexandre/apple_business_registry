defmodule AppleBusinessRegistry.TokenCacheTest do
  use ExUnit.Case

  alias AppleBusinessRegistry.TokenCache

  setup do
    TokenCache.clear()

    original_env = Application.get_all_env(:apple_business_registry)

    on_exit(fn ->
      Application.put_all_env(apple_business_registry: original_env)
      TokenCache.clear()
    end)

    :ok
  end

  test "fetch/0 uses the application Service Account configuration" do
    bypass = Bypass.open()
    call_count = :atomics.new(1, signed: false)

    Bypass.stub(bypass, "POST", "/api/v1/oauth2/token", fn conn ->
      :atomics.add(call_count, 1, 1)

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(
        200,
        Jason.encode!(%{
          "access_token" => "APP_CONFIG_TOKEN",
          "expires_in" => 3600,
          "token_type" => "Bearer"
        })
      )
    end)

    Application.put_all_env(
      apple_business_registry: [
        client_id: "application-client",
        client_secret: "application-secret",
        base_url: "http://localhost:#{bypass.port}"
      ]
    )

    assert {:ok, "APP_CONFIG_TOKEN"} = TokenCache.fetch()
    assert {:ok, "APP_CONFIG_TOKEN"} = TokenCache.fetch()
    assert :atomics.get(call_count, 1) == 1
  end

  test "fetch/1 reuses an unexpired Service Account token" do
    bypass = Bypass.open()
    call_count = :atomics.new(1, signed: false)

    Bypass.stub(bypass, "POST", "/api/v1/oauth2/token", fn conn ->
      :atomics.add(call_count, 1, 1)

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(
        200,
        Jason.encode!(%{
          "access_token" => "CACHED_TOKEN",
          "expires_in" => 3600,
          "token_type" => "Bearer"
        })
      )
    end)

    opts = service_account_opts(bypass, "client-a", "secret-a")

    assert {:ok, "CACHED_TOKEN"} = TokenCache.fetch(opts)
    assert {:ok, "CACHED_TOKEN"} = TokenCache.fetch(opts)
    assert :atomics.get(call_count, 1) == 1
  end

  test "cached tokens do not cross Service Account credentials" do
    bypass = Bypass.open()
    call_count = :atomics.new(1, signed: false)

    Bypass.stub(bypass, "POST", "/api/v1/oauth2/token", fn conn ->
      :atomics.add(call_count, 1, 1)
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      client_id = Jason.decode!(body)["client_id"]

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(
        200,
        Jason.encode!(%{
          "access_token" => String.upcase(client_id),
          "expires_in" => 3600,
          "token_type" => "Bearer"
        })
      )
    end)

    first = service_account_opts(bypass, "client-a", "secret-a")
    second = service_account_opts(bypass, "client-b", "secret-b")

    assert {:ok, "CLIENT-A"} = TokenCache.fetch(first)
    assert {:ok, "CLIENT-B"} = TokenCache.fetch(second)
    assert {:ok, "CLIENT-A"} = TokenCache.fetch(first)
    assert :atomics.get(call_count, 1) == 2
  end

  test "cached tokens do not cross API environments" do
    first_bypass = Bypass.open()
    second_bypass = Bypass.open()

    stub_token(first_bypass, "AIE_TOKEN")
    stub_token(second_bypass, "PRODUCTION_TOKEN")

    first = service_account_opts(first_bypass, "client", "secret")
    second = service_account_opts(second_bypass, "client", "secret")

    assert {:ok, "AIE_TOKEN"} = TokenCache.fetch(first)
    assert {:ok, "PRODUCTION_TOKEN"} = TokenCache.fetch(second)
    assert {:ok, "AIE_TOKEN"} = TokenCache.fetch(first)
  end

  test "invalidate/1 clears only the selected account and short-lived tokens refresh" do
    bypass = Bypass.open()
    call_count = :atomics.new(1, signed: false)

    Bypass.stub(bypass, "POST", "/api/v1/oauth2/token", fn conn ->
      count = :atomics.add_get(call_count, 1, 1)

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(
        200,
        Jason.encode!(%{
          "access_token" => "TOKEN_#{count}",
          "expires_in" => 30,
          "token_type" => "Bearer"
        })
      )
    end)

    first = service_account_opts(bypass, "client-a", "secret-a")
    second = service_account_opts(bypass, "client-b", "secret-b")

    assert {:ok, "TOKEN_1"} = TokenCache.fetch(first)
    assert {:ok, "TOKEN_2"} = TokenCache.fetch(first)
    assert {:ok, "TOKEN_3"} = TokenCache.fetch(second)
    assert :ok = TokenCache.invalidate(first)
    assert {:ok, "TOKEN_4"} = TokenCache.fetch(first)
  end

  defp service_account_opts(bypass, client_id, client_secret) do
    [
      client_id: client_id,
      client_secret: client_secret,
      base_url: "http://localhost:#{bypass.port}"
    ]
  end

  defp stub_token(bypass, token) do
    Bypass.stub(bypass, "POST", "/api/v1/oauth2/token", fn conn ->
      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(
        200,
        Jason.encode!(%{
          "access_token" => token,
          "expires_in" => 3600,
          "token_type" => "Bearer"
        })
      )
    end)
  end
end
