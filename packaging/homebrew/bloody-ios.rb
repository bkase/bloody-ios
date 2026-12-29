# The template of the Homebrew formula. The release workflow fills in the version and the two checksums and
# attaches the result to the release; that file goes into a tap as Formula/bloody-ios.rb.
class BloodyIos < Formula
  desc "Run compiled iOS simulator apps, fast and forkable, on an infinite canvas"
  homepage "https://github.com/bkase/bloody-ios"
  version "@VERSION@"
  license "Apache-2.0"

  depends_on arch: :arm64

  on_macos do
    url "https://github.com/bkase/bloody-ios/releases/download/v@VERSION@/bloody-ios-@VERSION@-macos-arm64.tar.gz"
    sha256 "@SHA256_MACOS_ARM64@"
  end

  on_linux do
    url "https://github.com/bkase/bloody-ios/releases/download/v@VERSION@/bloody-ios-@VERSION@-linux-arm64.tar.gz"
    sha256 "@SHA256_LINUX_ARM64@"
  end

  def install
    # bloody follows the link to itself and finds the canvas and the fonts next to its real file.
    libexec.install "bloody", "web", "fonts"
    bin.install_symlink libexec/"bloody"
  end

  def caveats
    <<~EOS
      An app runs with your rights: bloody is no sandbox. Only run apps you trust.
    EOS
  end

  test do
    assert_match "usage: bloody", shell_output("#{bin}/bloody 2>&1", 2)
    assert_path_exists libexec/"web/viewer.wasm"
    assert_path_exists libexec/"fonts/Inter.ttf"
  end
end
