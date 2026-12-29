defmodule TamaMCP.Cache do
  @moduledoc """
  Application-owned cache adapter used for compiled validators.

  TamaMCP checks tool and fixed protocol schemas while it compiles, embeds them
  as plain data, and compiles each validator when the cache does not hold it. It
  owns the versioned cache keys, which also name the runtime that compiled the
  value. The host application owns storage, concurrency, expiry, and any
  serialization required by its cache engine. Cached values are opaque Erlang
  terms and may contain functions.

  Keep the values in the memory of the runtime where possible. Since Erlang/OTP
  28 a compiled pattern works only in the runtime that created it. When an
  adapter serializes values or shares them between nodes, TamaMCP recognizes a
  validator that no longer works and compiles it again for that call, so results
  stay correct but the cache saves nothing.
  """

  @type key :: String.t()
  @type loader :: (-> term())
  @type options :: keyword()

  @doc """
  Returns the value stored for `key`, invoking `loader` when it is absent.

  The adapter must return the opaque loaded value unchanged. It may invoke the
  loader more than once during a concurrent miss, but must never return a value
  stored under a different key.
  """
  @callback fetch(key(), loader(), options()) :: {:ok, term()} | {:error, term()}
end
