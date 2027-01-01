require "test_helper"

class MissingGameFileTest < ActionDispatch::IntegrationTest
  test "a missing game file is not cached" do
    get "/#{Rails.env}_game_assets/missing/dragonruby-html5-loader.js"

    assert_response :not_found
    assert_equal "no-store", response.headers["cache-control"]
    assert_equal "same-origin", response.headers["Cross-Origin-Resource-Policy"]
  end
end
