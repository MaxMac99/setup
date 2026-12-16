# Orca (orca.dev) - desktop app for running coding agents in parallel. Lives in
# the vendor's own tap; the cask carries auto_updates.
# ⚠️ Always the full name: bare `orca` is an unrelated Plotly cask.
{inputs, ...}: {
  nix-homebrew.taps."stablyai/homebrew-orca" = inputs.homebrew-orca;
  homebrew.casks = ["stablyai/orca/orca"];
}
