defmodule TamaMCP.PrecompiledTest do
  @moduledoc """
  Runs tools in an operating system process other than the one that compiled them.

  A compiled regex is a reference on Erlang/OTP 28. It keeps working in the
  runtime that created it, so a test that compiles and calls a tool in one
  runtime cannot show that the tool survives a release or a later start.
  """

  use ExUnit.Case, async: true

  @source ~S'''
  defmodule Precompiled.Tool do
    use TamaMCP.Tool, task: :disabled, scopes: ["precompiled"], description: "Uses patterns."

    raw_input_schema(%{
      "type" => "object",
      "properties" => %{
        "name" => %{"type" => "string", "pattern" => "^[a-z]+$", "x-mcp-header" => "Name"},
        "shard" => %{"type" => "integer", "x-mcp-header" => "Shard"},
        "labels" => %{"type" => "object", "patternProperties" => %{"^x-" => %{"type" => "string"}}}
      },
      "required" => ["name", "shard"],
      "additionalProperties" => false
    })

    output_schema do
      field(:slug, :string, required: true, pattern: "^[a-m]+$")
    end

    @impl true
    def call(%{"name" => name}, _context) do
      {:ok, TamaMCP.Response.success(structured_content: %{"slug" => name})}
    end
  end

  defmodule Precompiled.Server do
    use TamaMCP.Server, name: "precompiled", version: "1.0.0"

    tool(Precompiled.Tool, name: "patterns")
  end

  defmodule Precompiled.Authorization do
    use TamaMCP.Authorization

    @impl true
    def authenticate(_conn, _opts) do
      {:ok,
       %TamaMCP.Authorization.Decision{
         principal: "precompiled",
         claims: %{},
         scopes: ["precompiled"],
         owner_key: "precompiled",
         expires_at: nil
       }}
    end
  end

  defmodule Precompiled.Cache do
    @behaviour TamaMCP.Cache

    @impl true
    def fetch(key, loader, _options) do
      case :persistent_term.get({__MODULE__, key}, :missing) do
        :missing ->
          value = loader.()
          :persistent_term.put({__MODULE__, key}, value)
          {:ok, value}

        value ->
          {:ok, value}
      end
    end
  end

  defmodule Precompiled.Client do
    alias TamaMCP.Protocol
    alias TamaMCP.Transport.StreamableHTTP

    def run do
      {:ok, _apps} = Application.ensure_all_started([:plug, :logger, :crypto])
      :logger.set_primary_config(:level, :none)

      runtime =
        StreamableHTTP.Plug.init(
          server: Precompiled.Server,
          authorization: Precompiled.Authorization,
          cache: Precompiled.Cache
        )

      for arguments <- [
            %{"name" => "abc", "shard" => 42, "labels" => %{"x-team" => "core"}},
            %{"name" => "ABC", "shard" => 42},
            %{"name" => "abc", "shard" => 42, "labels" => %{"x-team" => 1}},
            %{"name" => "xyz", "shard" => 42}
          ] do
        conn = call(runtime, arguments)
        body = Jason.decode!(conn.resp_body)
        IO.puts("#{conn.status} #{body["error"]["code"] || body["result"]["resultType"]}")
      end

      # Nothing here loads jsonschex as an application. The keys name it anyway.
      versions =
        for {{Precompiled.Cache, key}, _value} <- :persistent_term.get(),
            uniq: true,
            do: key |> String.split(":") |> List.last()

      IO.puts("jsonschex #{Enum.join(versions, ",")}")
    end

    defp call(runtime, arguments) do
      method = Protocol.method(:tools_call)

      meta = %{
        Protocol.meta_key(:protocol_version) => Protocol.version(),
        Protocol.meta_key(:client_capabilities) => %{"extensions" => %{}},
        Protocol.meta_key(:client_info) => %{"name" => "client", "version" => "1.0.0"}
      }

      body =
        Jason.encode!(%{
          "jsonrpc" => "2.0",
          "id" => 1,
          "method" => method,
          "params" => %{"name" => "patterns", "arguments" => arguments, "_meta" => meta}
        })

      headers = [
        {"mcp-protocol-version", Protocol.version()},
        {"mcp-method", method},
        {"mcp-name", "patterns"},
        {"mcp-param-name", "=?base64?#{Base.encode64(arguments["name"])}?="},
        {"mcp-param-shard", "4.2e1"},
        {"content-type", "application/json"},
        {"accept", "application/json, text/event-stream"}
      ]

      conn = Plug.Test.conn(:post, "/", body)
      StreamableHTTP.Plug.call(%{conn | req_headers: headers}, runtime)
    end
  end
  '''

  test "patterns work in a runtime that did not compile the tool" do
    # Below the build path, so that runs with different runtimes stay apart.
    directory = Path.join(Mix.Project.build_path(), "precompiled_test")
    on_exit(fn -> File.rm_rf!(directory) end)
    File.mkdir_p!(directory)
    source = Path.join(directory, "precompiled.ex")
    File.write!(source, @source)

    run!("elixirc", ["-o", directory, source])
    output = run!("elixir", ["-pa", directory, "-e", "Precompiled.Client.run()"])

    assert String.split(output, "\n", trim: true) == [
             "200 complete",
             "400 #{TamaMCP.Protocol.error_code(:invalid_params)}",
             "400 #{TamaMCP.Protocol.error_code(:invalid_params)}",
             "500 #{TamaMCP.Protocol.error_code(:internal)}",
             "jsonschex #{Application.spec(:jsonschex, :vsn)}"
           ]
  end

  defp run!(command, arguments) do
    {output, status} =
      System.cmd(command, code_paths() ++ arguments, stderr_to_stdout: true)

    assert status == 0, "#{command} failed:\n#{output}"
    output
  end

  # The dependencies and this library, as Mix compiled them to disk.
  defp code_paths do
    build = Mix.Project.build_path()

    for path <- :code.get_path(),
        path = Path.expand(path),
        String.starts_with?(path, build),
        argument <- ["-pa", path],
        do: argument
  end
end
