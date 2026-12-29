defmodule TamaMCP.Cache.Validator do
  @moduledoc false
  # Compiled validators hold compiled regexes. Since Erlang/OTP 28 those are
  # references that work only in the runtime that created them, so a compiled
  # validator cannot be embedded in a BEAM file. An artifact therefore carries
  # the schema as plain data, and the validator is compiled on a cache miss.

  alias TamaMCP.{Cache, Schema}

  @cache_version 2

  @type artifact :: {Cache.key(), map()}

  @spec artifact(module(), atom(), map()) :: artifact()
  def artifact(namespace, kind, schema) do
    encoded = :erlang.term_to_binary(schema, [:deterministic])
    fingerprint = :crypto.hash(:sha256, encoded) |> Base.url_encode64(padding: false)

    key =
      Enum.join(
        ["tama_mcp", "validator", @cache_version, Atom.to_string(namespace), kind, fingerprint],
        ":"
      )

    {key, schema}
  end

  @spec fetch(artifact(), module(), keyword()) :: Schema.compiled()
  def fetch({key, schema}, cache, cache_options) do
    loader = fn -> {probe(), compile!(schema)} end

    case cache.fetch(runtime_key(key), loader, cache_options) do
      {:ok, {probe, compiled}} -> if intact?(probe), do: compiled, else: compile!(schema)
      {:error, _reason} -> raise Schema.Error, message: "validator cache failed"
      _invalid -> raise Schema.Error, message: "validator cache returned an invalid result"
    end
  end

  defp compile!(schema) do
    case Schema.compile(schema) do
      {:ok, compiled} -> compiled
      {:error, reason} -> raise Schema.Error, message: reason
    end
  end

  # The schema fingerprint is fixed when the caller is compiled. The compiled
  # value also depends on the runtime and the libraries that build it, which can
  # change without recompiling the caller.
  defp runtime_key(key) do
    Enum.join(
      [
        key,
        :erlang.system_info(:version),
        System.version(),
        jsonschex_version()
      ],
      ":"
    )
  end

  # The version is known only once the application is loaded, which a host that
  # starts its applications by hand may not have done.
  defp jsonschex_version do
    with nil <- Application.spec(:jsonschex, :vsn) do
      _ = Application.load(:jsonschex)
      Application.spec(:jsonschex, :vsn)
    end
  end

  # A cache may serialize values or share them between nodes. On OTP 28 that
  # breaks every regex in the value. The probe is a regex stored beside the
  # validator, so it breaks with them and shows this without a walk through the
  # opaque validator.
  defp probe do
    {:ok, probe} = :re.compile("")
    probe
  end

  defp intact?(probe) do
    :re.run("", probe, capture: :none) == :match
  rescue
    ArgumentError -> false
  end
end
