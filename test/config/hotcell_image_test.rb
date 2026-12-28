require "test_helper"

class HotcellImageTest < ActiveSupport::TestCase
  test "the cell's image is tagged with what it's built and configured from" do
    deploy = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/deploy.yml"))

    assert_match(/\Aghcr\.io\/kcdragon\/authentication-hell-hotcell:\h{40}\z/, deploy.dig("accessories", "active_storage", "image"))
  end
end
