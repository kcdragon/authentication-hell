require "test_helper"

class GameCrossOriginIsolationTest < ActiveSupport::TestCase
  def app_responding(status, existing)
    ->(_env) { [ status, existing.dup, [ "ok" ] ] }
  end

  def call(path, existing: {}, status: 200)
    middleware = GameCrossOriginIsolation.new(app_responding(status, existing))
    _status, headers, _body = middleware.call("PATH_INFO" => path)
    headers
  end

  test "stamps cross-origin isolation and immutable cache headers on the game bundle" do
    headers = call("/#{Rails.env}_game_assets/abc123/dragonruby.wasm")

    assert_equal "same-origin", headers["Cross-Origin-Resource-Policy"]
    assert_equal "require-corp", headers["Cross-Origin-Embedder-Policy"]
    assert_equal "same-origin", headers["Cross-Origin-Opener-Policy"]
    assert_equal "public, max-age=#{1.year.to_i}, immutable", headers["cache-control"]
  end

  test "caches partial and not modified game files for a year" do
    [ 206, 304 ].each do |status|
      headers = call("/#{Rails.env}_game_assets/abc123/dragonruby.wasm", status: status)

      assert_equal "public, max-age=#{1.year.to_i}, immutable", headers["cache-control"]
    end
  end

  test "never caches failed game file requests but keeps them cross-origin isolated" do
    [ 404, 416, 500 ].each do |status|
      headers = call("/#{Rails.env}_game_assets/abc123/missing.js", existing: { "cache-control" => "no-cache" }, status: status)

      assert_equal "no-store", headers["cache-control"]
      assert_equal "same-origin", headers["Cross-Origin-Resource-Policy"]
      assert_equal "require-corp", headers["Cross-Origin-Embedder-Policy"]
      assert_equal "same-origin", headers["Cross-Origin-Opener-Policy"]
    end
  end

  test "leaves non-game requests untouched" do
    headers = call("/favicon.ico", existing: { "cache-control" => "public, max-age=3600" })

    assert_nil headers["Cross-Origin-Resource-Policy"]
    assert_equal "public, max-age=3600", headers["cache-control"]
  end
end
