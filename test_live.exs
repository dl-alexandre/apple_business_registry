#!/usr/bin/env elixir

# Run with mix run test_live.exs after exporting the service account configuration.
if System.get_env("APPLE_BUSINESS_REGISTRY_RUN_API") == "true" do
  opts = [
    client_id: System.fetch_env!("APPLE_BUSINESS_CLIENT_ID"),
    client_secret: System.fetch_env!("APPLE_BUSINESS_CLIENT_SECRET"),
    base_url: System.fetch_env!("APPLE_BUSINESS_API_BASE_URL"),
    limit: 1
  ]

  org_id = System.fetch_env!("APPLE_BUSINESS_ORG_ID")
  if String.trim(org_id) == "", do: raise("Set APPLE_BUSINESS_ORG_ID before running this check")

  case AppleBusinessRegistry.list_brands(org_id, opts) do
    {:ok, %{"data" => brands}} when is_list(brands) ->
      IO.puts("Service Account authentication and brand lookup succeeded.")

    {:error, %AppleBusinessRegistry.Error{status: status}} when is_integer(status) ->
      raise "Apple Business Partner API returned HTTP #{status}"

    _ ->
      raise "Brand lookup failed. Check the environment URL, credentials and permissions."
  end
else
  IO.puts("Skipped. Set APPLE_BUSINESS_REGISTRY_RUN_API=true to make a live brand lookup.")
end
