defmodule PdfMd.MixProject do
  use Mix.Project

  def project do
    [
      app: :pdf_md,
      version: "0.1.0",
      elixir: "~> 1.18",
      start_permanent: Mix.env() == :prod,
      escript: escript(),
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger, :inets, :ssl]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    []
  end

  defp escript do
    [
      main_module: PdfMd.CLI
    ]
  end
end
