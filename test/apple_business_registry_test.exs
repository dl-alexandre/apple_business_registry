defmodule AppleBusinessRegistryTest do
  use ExUnit.Case, async: true

  alias AppleBusinessRegistry.TokenCache

  setup do
    bypass = Bypass.open()

    opts = [
      client_id: "client-#{System.unique_integer([:positive])}",
      client_secret: "secret",
      base_url: "http://localhost:#{bypass.port}"
    ]

    Bypass.stub(bypass, "POST", "/api/v1/oauth2/token", fn conn ->
      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(
        200,
        Jason.encode!(%{
          "access_token" => "ACCESS",
          "expires_in" => 3600,
          "token_type" => "Bearer"
        })
      )
    end)

    on_exit(fn -> TokenCache.clear() end)
    %{bypass: bypass, opts: opts}
  end

  test "brand and location helpers use documented organization resource paths", %{
    bypass: bypass,
    opts: opts
  } do
    Bypass.expect_once(bypass, "GET", "/api/v1/orgs/org-123/brands", fn conn ->
      assert ["Bearer ACCESS"] = Plug.Conn.get_req_header(conn, "authorization")
      assert Plug.Conn.fetch_query_params(conn).query_params == %{"limit" => "2"}

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(200, Jason.encode!(%{"data" => [], "pagination" => %{}, "total" => 0}))
    end)

    assert {:ok, %{"data" => [], "total" => 0}} =
             AppleBusinessRegistry.list_brands("org-123", Keyword.merge(opts, limit: 2))

    Bypass.expect_once(bypass, "GET", "/api/v1/orgs/org-123/brands/brand-456", fn conn ->
      assert ["Bearer ACCESS"] = Plug.Conn.get_req_header(conn, "authorization")

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(200, Jason.encode!(%{"id" => "brand-456"}))
    end)

    assert {:ok, %{"id" => "brand-456"}} =
             AppleBusinessRegistry.get_brand("org-123", "brand-456", opts)

    Bypass.expect_once(bypass, "GET", "/api/v1/orgs/org-123/locations", fn conn ->
      assert ["Bearer ACCESS"] = Plug.Conn.get_req_header(conn, "authorization")

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(200, Jason.encode!(%{"data" => [], "pagination" => %{}, "total" => 0}))
    end)

    assert {:ok, %{"data" => [], "total" => 0}} =
             AppleBusinessRegistry.list_locations("org-123", opts)

    Bypass.expect_once(bypass, "GET", "/api/v1/orgs/org-123/locations/location-789", fn conn ->
      assert ["Bearer ACCESS"] = Plug.Conn.get_req_header(conn, "authorization")

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(200, Jason.encode!(%{"id" => "location-789"}))
    end)

    assert {:ok, %{"id" => "location-789"}} =
             AppleBusinessRegistry.get_location("org-123", "location-789", opts)
  end
end
