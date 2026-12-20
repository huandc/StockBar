cask "stockbar" do
  version "1.8.0"
  sha256 "e21be1464aca4c43208f05a6a50ef7a12ab1bdb253951bf946c4632f62bf8342"

  url "https://github.com/huandc/StockBar/releases/download/v#{version}/StockBar-#{version}-macOS.zip"
  name "StockBar"
  desc "Menu bar stock ticker for Yahoo Finance and EastMoney"
  homepage "https://github.com/huandc/StockBar"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :ventura

  app "StockBar.app"

  zap trash: [
    "~/Library/Preferences/com.huandc.StockBar.plist",
    "~/Library/Saved Application State/com.huandc.StockBar.savedState",
  ]

  caveats <<~EOS
    StockBar 未做 Apple 公证,首次启动请右键 App →「打开」确认一次,
    或在「系统设置 → 隐私与安全性」里点「仍要打开」。
  EOS
end
