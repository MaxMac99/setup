# WhatsApp - Mac App Store only (no cask); the App Store updates it.
#
# ⚠️ Must be declared: brew bundle cleanup (homebrew.onActivation.cleanup =
# "uninstall") also removes undeclared Mac App Store apps, and fails the
# rebuild trying - the .app is root-owned.
{...}: {
  homebrew.masApps.WhatsApp = 310633997;
}
