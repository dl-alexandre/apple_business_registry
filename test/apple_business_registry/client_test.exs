defmodule AppleBusinessRegistry.ClientTest do
  use ExUnit.Case, async: true

  alias AppleBusinessRegistry.{Client, Error}

  setup do
    bypass = Bypass.open()

    opts = [
      client_id: "client-#{System.unique_integer([:positive])}",
      client_secret: "secret",
      base_url: "http://localhost:#{bypass.port}"
    ]

    %{bypass: bypass, opts: opts}
  end

  defp stub_token(bypass) do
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
  end

  test "get/2 sends access token and returns the API body", %{bypass: bypass, opts: opts} do
    stub_token(bypass)

    Bypass.expect_once(bypass, "GET", "/api/v1/orgs/org-123/brands", fn conn ->
      assert ["Bearer ACCESS"] = Plug.Conn.get_req_header(conn, "authorization")

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(200, Jason.encode!(%{"data" => [], "pagination" => %{}, "total" => 0}))
    end)

    assert {:ok, %{"data" => [], "total" => 0}} =
             Client.get("/api/v1/orgs/org-123/brands", opts)
  end

  test "get/2 maps non-2xx responses to Error", %{bypass: bypass, opts: opts} do
    stub_token(bypass)

    Bypass.expect_once(bypass, "GET", "/api/v1/orgs/org-123/brands/brand-123", fn conn ->
      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(404, Jason.encode!(%{"error" => "not_found"}))
    end)

    assert {:error, %Error{status: 404, details: %{"error" => "not_found"}}} =
             Client.get("/api/v1/orgs/org-123/brands/brand-123", opts)
  end

  test "post/3 sends bearer auth and JSON for a generic request", %{bypass: bypass, opts: opts} do
    stub_token(bypass)

    Bypass.expect_once(bypass, "POST", "/test/post", fn conn ->
      assert ["Bearer ACCESS"] = Plug.Conn.get_req_header(conn, "authorization")
      assert ["application/json"] = Plug.Conn.get_req_header(conn, "content-type")
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      assert Jason.decode!(body) == %{"sample" => true}

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(201, Jason.encode!(%{"ok" => true}))
    end)

    assert {:ok, %{"ok" => true}} = Client.post("/test/post", %{"sample" => true}, opts)
  end

  test "patch/3 sends bearer auth and returns the response body", %{
    bypass: bypass,
    opts: opts
  } do
    stub_token(bypass)

    Bypass.expect_once(bypass, "PATCH", "/test/patch", fn conn ->
      assert ["Bearer ACCESS"] = Plug.Conn.get_req_header(conn, "authorization")

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(200, Jason.encode!(%{"id" => "brand-123"}))
    end)

    assert {:ok, %{"id" => "brand-123"}} =
             Client.patch("/test/patch", %{}, opts)
  end

  test "delete/2 returns :ok on success", %{bypass: bypass, opts: opts} do
    stub_token(bypass)

    Bypass.expect_once(bypass, "DELETE", "/test/delete", fn conn ->
      assert ["Bearer ACCESS"] = Plug.Conn.get_req_header(conn, "authorization")
      Plug.Conn.resp(conn, 204, "")
    end)

    assert :ok = Client.delete("/test/delete", opts)
  end

  test "a 401 invalidates only the cached token so the next call gets a new one", %{
    bypass: bypass,
    opts: opts
  } do
    token_count = :atomics.new(1, signed: false)
    request_count = :atomics.new(1, signed: false)

    Bypass.stub(bypass, "POST", "/api/v1/oauth2/token", fn conn ->
      token_number = :atomics.add_get(token_count, 1, 1)

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(
        200,
        Jason.encode!(%{
          "access_token" => "ACCESS_#{token_number}",
          "expires_in" => 3600,
          "token_type" => "Bearer"
        })
      )
    end)

    Bypass.stub(bypass, "GET", "/api/v1/orgs/org-123/brands", fn conn ->
      request_number = :atomics.add_get(request_count, 1, 1)

      case Plug.Conn.get_req_header(conn, "authorization") do
        ["Bearer ACCESS_1"] ->
          conn
          |> Plug.Conn.put_resp_content_type("application/json")
          |> Plug.Conn.resp(401, Jason.encode!(%{"error" => "expired"}))

        ["Bearer ACCESS_2"] ->
          conn
          |> Plug.Conn.put_resp_content_type("application/json")
          |> Plug.Conn.resp(200, Jason.encode!(%{"request" => request_number}))
      end
    end)

    assert {:error, %Error{status: 401}} = Client.get("/api/v1/orgs/org-123/brands", opts)
    assert {:ok, %{"request" => 2}} = Client.get("/api/v1/orgs/org-123/brands", opts)
    assert :atomics.get(token_count, 1) == 2
  end

  test "get/2 maps transport failure", %{bypass: bypass, opts: opts} do
    stub_token(bypass)
    Bypass.down(bypass)

    no_retry = Keyword.put(opts, :req_options, retry: false)

    assert {:error, _reason} = Client.get("/api/v1/orgs/org-123/brands", no_retry)
  end
end
