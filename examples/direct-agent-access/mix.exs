defmodule DirectAgentAccess.MixProject do
  use Mix.Project

  def project do
    [
      app: :direct_agent_access,
      version: "0.0.0",
      elixir: "~> 1.17",
      deps: [{:tama_mcp, "0.2.1"}, {:bandit, "1.15.0"}]
    ]
  end
end
