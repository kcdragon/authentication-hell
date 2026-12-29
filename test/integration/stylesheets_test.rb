require "test_helper"

class StylesheetsTest < ActionDispatch::IntegrationTest
  test "the standard layout links only the site's own stylesheets" do
    get new_session_path

    assert_site_stylesheets
  end

  test "the game page links only the site's own stylesheets" do
    sign_in_as users(:one)

    get game_path

    assert_site_stylesheets
  end

  test "the attract screen links only the site's own stylesheets" do
    get attract_path

    assert_site_stylesheets
  end

  private

  def assert_site_stylesheets
    assert_response :success
    hrefs = css_select("link[rel=stylesheet]").map { |link| link["href"] }
    logical_names = hrefs.map { |href| href.delete_prefix("/assets/").sub(/-\h+\.css\z/, "") }
    assert_equal %w[ application tailwind ], logical_names
  end
end
